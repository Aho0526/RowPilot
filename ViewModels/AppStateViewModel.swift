import Foundation
import SwiftUI
import Combine

@MainActor
class AppViewModel: ObservableObject {
    @Published var isSplashVisible: Bool = true  // アプリ起動時はスプラッシュを表示
    @Published var activeTab: Int = 0 // 0: Home, 1: Tide, 2: RowMode, 3: Practice, 4: Setting

    @Published var showSettings: Bool = false
    @Published var coverColor: Color = .blue // 初期カバー色
    
    // Navigation State
    @Published var practiceNavigationPath = NavigationPath()
    @Published var settingsNavigationPath = NavigationPath()
    @Published var lastPracticeTabLeaveTime: Date?
    
    // SOS Shared State
    @Published var pendingSOSMessage: String?
    @Published var showSOSFromLandscape: Bool = false

    // 共有ViewModels
    let motionManager = MotionManager()
    let locationManager = LocationManager()
    let recordManager = RecordManager()
    let tideManager = TideManager()
    let weatherManager = WeatherManager()
    let liveTrackingManager = LiveTrackingManager()
    
    // 共有 BLE マネージャー
    let ergManager = RowErgManager()
    let pm5Manager = PM5ManagerViewModel()
    
    // バックグラウンド管理
    private var lastBackgroundTime: Date?
    private var isAutoStartStandby: Bool = false
    private var wasAutoStartStandbyBeforeBackground: Bool = false
    
    // セッション状態
    @Published var isSessionActive: Bool = false
    @Published var isRecording: Bool = false
    @Published var sessionStartTime: Date?
    @Published var sessionStartLocation: LocationData?
    @Published var elapsedTime: TimeInterval = 0
    @Published var showingRowModeSaveAlert: Bool = false
    var wasRecordingBeforeSaveAlert: Bool = false

    func requestRowModeSaveConfirmation() {
        wasRecordingBeforeSaveAlert = isRecording
        stopSession()
        showingRowModeSaveAlert = true
    }

    func saveCurrentRowModeRecord() {
        guard let startTime = sessionStartTime else {
            resetSession()
            return
        }
        let avgSpeed = elapsedTime > 0
            ? (locationManager.totalDistance / elapsedTime) * LocationConstants.metersPerSecondToKmPerHour
            : 0.0
        let avgPace: TimeInterval = {
            guard locationManager.totalDistance > 0 && elapsedTime > 0 else { return 0 }
            let pace = (elapsedTime / locationManager.totalDistance) * 500.0
            return pace.isFinite ? pace : 0
        }()
        let endLoc: LocationData? = locationManager.previousLocation.map {
            LocationData(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude)
        }
        var record = RowingRecord(
            date: startTime,
            duration: elapsedTime,
            distance: locationManager.totalDistance,
            averageSPM: motionManager.averageSPM,
            averageSpeed: avgSpeed,
            averagePace: avgPace,
            startLocation: sessionStartLocation,
            endLocation: endLoc,
            averageHeartRate: rowModeAverageHeartRate,
            maxHeartRate: rowModeMaxHeartRate,
            dataPoints: sessionDataPoints.isEmpty ? nil : sessionDataPoints,
            routePoints: locationManager.routePoints.isEmpty ? nil : locationManager.routePoints,
            weather: captureWeatherSnapshot(),
            tide: captureTideSnapshot(),
            weightKg: SettingsManager.shared.settings.bodyWeightKg
        )
        let derivedSplits = WorkoutPayloadBuilder.deriveSplits(from: record)
        if !derivedSplits.isEmpty {
            record.splits = derivedSplits
        }
        recordManager.addRecord(record)
        resetSession()
    }
    
    private var accumulatedTime: TimeInterval = 0
    private var currentSegmentStartTime: Date?
    private var sessionTimer: Timer?
    private var sessionHeartRateSamples: [Int] = []
    private var lastHRSampleTime: TimeInterval = -1
    private(set) var sessionDataPoints: [WorkoutDataPoint] = []
    private var lastDataPointSampleTime: TimeInterval = -2.0
    private var cancellables = Set<AnyCancellable>()

    var rowModeAverageHeartRate: Int? {
        guard !sessionHeartRateSamples.isEmpty else {
            let live = HeartRateSensorManager.shared.heartRate
            return live > 0 ? live : nil
        }
        return Int(round(Double(sessionHeartRateSamples.reduce(0, +)) / Double(sessionHeartRateSamples.count)))
    }

    var rowModeMaxHeartRate: Int? {
        guard !sessionHeartRateSamples.isEmpty else {
            let live = HeartRateSensorManager.shared.heartRate
            return live > 0 ? live : nil
        }
        return sessionHeartRateSamples.max()
    }
    
    init() {
        // 子ViewModelの変更を親のobjectWillChangeに転送してSwiftUIの再描画を保証
        locationManager.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
            
        motionManager.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        liveTrackingManager.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        motionManager.onYawRateUpdated = { [weak self] yawRateDegPerSec, timestamp in
            Task { @MainActor [weak self] in
                guard let self = self, self.isRecording else { return }
                self.locationManager.updateYawRate(yawRateDegPerSec, at: timestamp)
            }
        }
            
        // 位置情報の更新を監視して TideManager に伝える
        locationManager.$previousLocation
            .compactMap { $0 }
            .sink { [weak self] location in
                self?.tideManager.findNearestStation(location: location)
                self?.weatherManager.fetchWeather(for: location)
            }
            .store(in: &cancellables)
            
        // 既に位置情報が許可されている場合は起動時に取得を開始（スプラッシュ表示中にプリフェッチ）
        if locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways {
            locationManager.requestPermission()
        }
            
        // バッテリー監視を有効化
        UIDevice.current.isBatteryMonitoringEnabled = true
    }
    
    /// スプラッシュ画面終了時に呼び出される処理
    func onSplashFinished() {
        // 未許可/初回起動時などにGPS許可リクエスト・位置取得を開始
        locationManager.requestPermission()
    }
    
    // MARK: - Session Management

    func startAutoStartStandbyIfNeeded() {
        let settings = SettingsManager.shared.settings
        guard settings.autoStartOnMotion, !isSessionActive, !isAutoStartStandby else { return }
        isAutoStartStandby = true
        motionManager.reset()
        motionManager.onStrokeDetected = { [weak self] in
            Task { @MainActor [weak self] in
                guard let self = self, self.isAutoStartStandby, !self.isSessionActive else { return }
                let minSPM = max(1, SettingsManager.shared.settings.minSPMThreshold)
                if self.motionManager.strokeCount >= 2 && self.motionManager.spm >= minSPM {
                    self.startSession(preserveMotionState: true)
                }
            }
        }
        motionManager.startMonitoring()
    }

    func stopAutoStartStandby() {
        guard isAutoStartStandby else { return }
        isAutoStartStandby = false
        motionManager.onStrokeDetected = nil
        if !isSessionActive {
            motionManager.stopMonitoring()
            motionManager.reset()
        }
    }
    
    func startSession(preserveMotionState: Bool = false) {
        guard !isSessionActive else { return }
        if isAutoStartStandby {
            isAutoStartStandby = false
            motionManager.onStrokeDetected = nil
            if !preserveMotionState {
                motionManager.stopMonitoring()
                motionManager.reset()
            }
        }
        
        let now = Date()
        isSessionActive = true
        isRecording = true
        sessionStartTime = now
        sessionStartLocation = getCurrentLocation()
        accumulatedTime = 0
        currentSegmentStartTime = now
        elapsedTime = 0
        showingRowModeSaveAlert = false
        sessionHeartRateSamples = []
        lastHRSampleTime = -1
        sessionDataPoints = []
        lastDataPointSampleTime = -2.0
        let initialHR = HeartRateSensorManager.shared.heartRate
        if initialHR > 0 {
            sessionHeartRateSamples.append(initialHR)
            lastHRSampleTime = 0
        }
        
        if !preserveMotionState {
            motionManager.reset()
            motionManager.startMonitoring()
        }
        locationManager.startTracking()
        liveTrackingManager.beginSession(startedAt: now) { [weak self] sessionId, startedAt, status in
            self?.buildLiveSessionPayload(sessionId: sessionId, startedAt: startedAt, status: status)
        }
        
        sessionTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self, let segStart = self.currentSegmentStartTime else { return }
                let newElapsed = self.accumulatedTime + Date().timeIntervalSince(segStart)
                self.elapsedTime = newElapsed
                if newElapsed - self.lastHRSampleTime >= 1.0 {
                    let hr = HeartRateSensorManager.shared.heartRate
                    if hr > 0 {
                        self.sessionHeartRateSamples.append(hr)
                    }
                    self.lastHRSampleTime = newElapsed
                }
                self.sampleRowModeDataPointIfNeeded(at: newElapsed)
            }
        }
    }
    
    func stopSession() {
        guard isSessionActive else { return }
        if let segStart = currentSegmentStartTime {
            accumulatedTime += Date().timeIntervalSince(segStart)
            elapsedTime = accumulatedTime
            currentSegmentStartTime = nil
        }
        isRecording = false
        motionManager.stopMonitoring()
        locationManager.stopTracking()
        liveTrackingManager.setPaused(true)
        sessionTimer?.invalidate()
        sessionTimer = nil
    }
    
    func endSession() {
        stopSession()
        liveTrackingManager.endSession()
        isSessionActive = false
        isRecording = false
    }
    
    func resetSession() {
        stopSession()
        liveTrackingManager.endSession()
        isSessionActive = false
        isRecording = false
        elapsedTime = 0
        accumulatedTime = 0
        currentSegmentStartTime = nil
        sessionStartTime = nil
        sessionStartLocation = nil
        sessionHeartRateSamples = []
        lastHRSampleTime = -1
        sessionDataPoints = []
        lastDataPointSampleTime = -2.0
        showingRowModeSaveAlert = false
        motionManager.reset()
        locationManager.reset()
        if activeTab == 2 && UIDevice.current.userInterfaceIdiom != .pad {
            startAutoStartStandbyIfNeeded()
        }
    }
    
    func resumeSession() {
        guard isSessionActive, sessionTimer == nil else { return }
        isRecording = true
        currentSegmentStartTime = Date()
        motionManager.startMonitoring()
        locationManager.resumeTracking()
        liveTrackingManager.setPaused(false)
        
        sessionTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self, let segStart = self.currentSegmentStartTime else { return }
                let newElapsed = self.accumulatedTime + Date().timeIntervalSince(segStart)
                self.elapsedTime = newElapsed
                if newElapsed - self.lastHRSampleTime >= 1.0 {
                    let hr = HeartRateSensorManager.shared.heartRate
                    if hr > 0 {
                        self.sessionHeartRateSamples.append(hr)
                    }
                    self.lastHRSampleTime = newElapsed
                }
                self.sampleRowModeDataPointIfNeeded(at: newElapsed)
            }
        }
    }

    private func sampleRowModeDataPointIfNeeded(at elapsed: TimeInterval) {
        guard elapsed - lastDataPointSampleTime >= 2.0, sessionDataPoints.count < 7200 else { return }
        lastDataPointSampleTime = elapsed
        let speedKmh = locationManager.currentSpeed
        let speedMps = speedKmh / LocationConstants.metersPerSecondToKmPerHour
        let paceSec: TimeInterval
        if speedMps >= LocationConstants.minDisplaySpeedMps && speedMps <= LocationConstants.maxDisplaySpeedMps {
            paceSec = LocationConstants.paceReferenceDistance / speedMps
        } else {
            paceSec = 0
        }
        let hr = HeartRateSensorManager.shared.heartRate
        let validHR = (1..<255).contains(hr) ? hr : nil
        sessionDataPoints.append(
            WorkoutDataPoint(
                timeOffset: elapsed,
                pace: paceSec,
                spm: max(0, motionManager.spm),
                power: 0,
                distance: max(0, locationManager.totalDistance),
                heartRate: validHR
            )
        )
    }

    func captureWeatherSnapshot() -> WorkoutWeatherSnapshot? {
        guard let code = weatherManager.weatherCode else { return nil }
        let info = WeatherManager.symbolAndLabel(for: code)
        return WorkoutWeatherSnapshot(
            weatherCode: code,
            label: info.label,
            temperatureC: weatherManager.temperature,
            precipitationProb: weatherManager.precipitationProbability
        )
    }

    func captureTideSnapshot() -> WorkoutTideSnapshot? {
        guard let data = tideManager.currentTideData else { return nil }
        let station = tideManager.selectedStation ?? tideManager.nearestStation ?? data.station
        guard station.id == data.station.id else { return nil }

        var jstCal = Calendar(identifier: .gregorian)
        if let tz = TimeZone(identifier: "Asia/Tokyo") {
            jstCal.timeZone = tz
        }
        let hour = jstCal.component(.hour, from: Date())
        let levelNow = data.hourlyLevels.first(where: { $0.hour == hour })?.level
        let levelNext = data.hourlyLevels.first(where: { $0.hour == (hour + 1) % 24 })?.level
        let levelPrev = data.hourlyLevels.first(where: { $0.hour == (hour + 23) % 24 })?.level

        let phase: String? = {
            if let cur = levelNow, let next = levelNext {
                if next - cur >= 3 { return "rising" }
                if cur - next >= 3 { return "falling" }
                return "slack"
            }
            if let prev = levelPrev, let cur = levelNow {
                if cur - prev >= 3 { return "rising" }
                if prev - cur >= 3 { return "falling" }
                return "slack"
            }
            return nil
        }()

        return WorkoutTideSnapshot(
            stationId: station.id,
            stationName: station.name,
            tideType: data.tideType,
            tideLevelCm: levelNow,
            phase: phase
        )
    }
    
    private func getCurrentLocation() -> LocationData? {
        guard let location = locationManager.previousLocation else { return nil }
        return LocationData(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
    }

    private func buildLiveSessionPayload(sessionId: String, startedAt: Date, status: String) -> LiveRowSessionPayload? {
        guard let location = locationManager.previousLocation else { return nil }
        let speedKmh = locationManager.currentSpeed
        let speedMps = speedKmh / LocationConstants.metersPerSecondToKmPerHour
        let paceSec: Double?
        if speedMps >= LocationConstants.minDisplaySpeedMps && speedMps <= LocationConstants.maxDisplaySpeedMps {
            let p = LocationConstants.paceReferenceDistance / speedMps
            paceSec = p.isFinite ? p : nil
        } else {
            paceSec = nil
        }

        let hr = HeartRateSensorManager.shared.heartRate
        let validHR = (20...250).contains(hr) ? hr : nil
        let batteryRaw = UIDevice.current.batteryLevel
        let batteryLevel: Double? = (batteryRaw >= 0 && batteryRaw <= 1) ? Double(batteryRaw) : nil

        return LiveRowSessionPayload(
            session_id: sessionId,
            status: status,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            altitude: location.verticalAccuracy >= 0 ? location.altitude : nil,
            course: location.course >= 0 ? location.course : nil,
            horizontal_accuracy: location.horizontalAccuracy >= 0 ? location.horizontalAccuracy : nil,
            speed_kmh: speedKmh >= 0 ? speedKmh : nil,
            pace_500m_sec: paceSec,
            spm: max(0, motionManager.spm),
            distance_m: max(0, locationManager.totalDistance),
            elapsed_sec: max(0, elapsedTime),
            heart_rate: validHR,
            battery_level: batteryLevel,
            started_at: LiveTrackingManager.formatISO8601(startedAt)
        )
    }
    
    // MARK: - Lifecycle & Timeout Management
    
    /// アプリの状態変化を処理
    func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .background:
            lastBackgroundTime = Date()
            if isAutoStartStandby {
                wasAutoStartStandbyBeforeBackground = true
                stopAutoStartStandby()
            }
            print("AppViewModel: Entered background at \(lastBackgroundTime!)")
        case .active:
            // Check subscription expiration and sync shared plan
            SubscriptionManager.shared.checkSubscriptionStatus()
            
            var didTriggerFullReset = false
            if let lastTime = lastBackgroundTime {
                let diff = Date().timeIntervalSince(lastTime)
                print("AppViewModel: Returned to active. Stayed in background for \(Int(diff))s")
                // 15分（900秒）以上経過しており、計測セッション中・PM5接続中のいずれでもない場合のみリセット (H-11)
                let isErgoBusy = ergManager.connectionState != .disconnected
                    || !pm5Manager.connectedDevices.isEmpty
                    || !pm5Manager.connectingDeviceIDs.isEmpty
                if diff > 900 && !isSessionActive && !isErgoBusy {
                    print("AppViewModel: Timeout reached (15min+). Triggering full reset.")
                    fullReset()
                    didTriggerFullReset = true
                }
            }
            if !didTriggerFullReset && wasAutoStartStandbyBeforeBackground {
                wasAutoStartStandbyBeforeBackground = false
                if activeTab == 2 && !isSessionActive && UIDevice.current.userInterfaceIdiom != .pad {
                    startAutoStartStandbyIfNeeded()
                }
            } else {
                wasAutoStartStandbyBeforeBackground = false
            }
            lastBackgroundTime = nil
        default:
            break
        }
    }
    
    /// 全ての接続を解除し、初期状態（スプラッシュ画面）に戻す
    func fullReset() {
        // BLE接続解除およびワークアウト画面の確実な終了
        ergManager.disconnect()
        ergManager.resetWorkout()
        ergManager.showingWorkoutExecution = false
        pm5Manager.disconnectAll()
        
        // セッション・計測リセット
        resetSession()
        
        // UI状態リセット
        practiceNavigationPath = NavigationPath()
        AppDelegate.orientationLock = .portrait
        UIApplication.shared.isIdleTimerDisabled = false
        activeTab = 0
        showSettings = false
        isSplashVisible = true
        
        print("AppViewModel: Full reset completed.")
    }
    
    // MARK: - Navigation Helpers
    
    func navigateToSOSSettings() {
        activeTab = 4 // Settings tab
        settingsNavigationPath.append("SOSSettings")
    }
    
    // MARK: - SOS Logic
    
    func triggerSOS() {
        SoundManager.shared.playSOSTone()
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.error)
        
        let settings = SettingsManager.shared.settings
        let userName = settings.sosUserName.isEmpty ? "RowPilot User" : settings.sosUserName
        
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let timeStr = formatter.string(from: Date())
        
        let level = UIDevice.current.batteryLevel
        let batteryStr = level >= 0 ? "\(Int(level * 100))%" : "Unknown"
        
        var locationStr = "Unknown".localized
        if let loc = locationManager.previousLocation {
            let lat = loc.coordinate.latitude
            let lon = loc.coordinate.longitude
            
            var components = URLComponents(string: "https://maps.apple.com/")
            components?.queryItems = [
                URLQueryItem(name: "q", value: "SOS Location".localized),
                URLQueryItem(name: "ll", value: "\(lat),\(lon)")
            ]
            let appleMapsURL = components?.url?.absoluteString ?? "https://maps.apple.com/?ll=\(lat),\(lon)"
            var googleComponents = URLComponents(string: "https://www.google.com/maps/search/")
            googleComponents?.queryItems = [
                URLQueryItem(name: "api", value: "1"),
                URLQueryItem(name: "query", value: "\(lat),\(lon)")
            ]
            let googleMapsURL = googleComponents?.url?.absoluteString ?? "https://www.google.com/maps/search/?api=1&query=\(lat),\(lon)"
            
            switch settings.sosMapSelection {
            case .appleMaps:
                locationStr = appleMapsURL
            case .googleMaps:
                locationStr = googleMapsURL
            case .both:
                locationStr = """
                
                Apple Maps: \(appleMapsURL)
                Google Maps: \(googleMapsURL)
                """
            }
        }
        
        let message = """
        RowPilot SOS
        \("User Name".localized): \(userName)
        \("Location Info".localized): \(locationStr)
        \("Time".localized): \(timeStr)
        \("Battery".localized): \(batteryStr)
        \("No response. Please check.".localized)
        """
        
        if !settings.sosContactPhone.isEmpty {
            self.pendingSOSMessage = message
        }
    }
}
