import Foundation
import CoreLocation

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()
    @Published var previousLocation: CLLocation?
    /// リアルタイムのGPS精度表示用（距離加算用の previousLocation とは独立して最新受信精度を反映）
    @Published var currentGPSAccuracy: Double?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    @Published var totalDistance: Double = 0.0
    @Published var currentSpeed: Double = 0.0
    @Published var routePoints: [LocationData] = []
    @Published var isTracking: Bool = false
    @Published var isTurning: Bool = false

    private var wasGpsLost = false
    private var lastRecordedPointTime: Date?
    private let paceSpeedFilter = PaceSpeedFilter()
    private var lastSpeedLocation: CLLocation?
    private var lastDistanceLocation: CLLocation?
    private var staleSpeedTimer: Timer?

    private var isPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    override init() {
        super.init()
        locationManager.delegate = self
        // 非計測時は省電力設定で潮汐・天気用の位置のみ取得 (M-7)
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        locationManager.distanceFilter = 500
        locationManager.activityType = .other
        locationManager.allowsBackgroundLocationUpdates = false
        locationManager.pausesLocationUpdatesAutomatically = true
        authorizationStatus = locationManager.authorizationStatus
    }

    deinit {
        staleSpeedTimer?.invalidate()
    }

    private var isFirstUpdateAfterStart = false

    /// 位置情報の権限をリクエストし、許可済みであれば位置情報の更新を開始する
    func requestPermission() {
        guard !isPreview else {
            print("Previewモードでは位置情報を使用しません。")
            return
        }

        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()

        case .authorizedWhenInUse, .authorizedAlways:
            beginLocationUpdates()

        case .restricted, .denied:
            print("位置情報の使用が制限・拒否されています。")

        @unknown default:
            print("未知の認可状態")
        }
    }

    private func configureAccuracy(forTracking active: Bool) {
        if active {
            locationManager.desiredAccuracy = LocationConstants.trackingAccuracy
            locationManager.distanceFilter = LocationConstants.trackingDistanceFilterMeters
            locationManager.activityType = .fitness
            locationManager.pausesLocationUpdatesAutomatically = false
            // UIBackgroundModes に location が定義されている環境で計測中のみバックグラウンド更新を有効化 (C-7)
            locationManager.allowsBackgroundLocationUpdates = true
            locationManager.showsBackgroundLocationIndicator = true
        } else {
            locationManager.allowsBackgroundLocationUpdates = false
            locationManager.showsBackgroundLocationIndicator = false
            locationManager.pausesLocationUpdatesAutomatically = true
            locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            locationManager.distanceFilter = 500
            locationManager.activityType = .other
        }
    }

    private func startStaleSpeedTimer() {
        staleSpeedTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, self.isTracking else { return }
            if let resetSpeedMps = self.paceSpeedFilter.checkStaleness(at: Date()) {
                let newSpeedKmh = resetSpeedMps * LocationConstants.metersPerSecondToKmPerHour
                if self.currentSpeed != newSpeedKmh {
                    self.currentSpeed = newSpeedKmh
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        staleSpeedTimer = timer
    }

    private func stopStaleSpeedTimer() {
        staleSpeedTimer?.invalidate()
        staleSpeedTimer = nil
    }

    /// ワークアウト計測中のトラッキングを開始する
    func startTracking() {
        guard !isPreview else {
            print("Previewモードでは位置情報を使用しません。")
            return
        }

        isTracking = true
        totalDistance = 0.0
        currentSpeed = 0.0
        isTurning = false
        routePoints = []
        isFirstUpdateAfterStart = true
        wasGpsLost = false
        lastRecordedPointTime = nil
        lastSpeedLocation = nil
        lastDistanceLocation = nil
        paceSpeedFilter.reset()
        configureAccuracy(forTracking: true)
        startStaleSpeedTimer()

        requestPermission()
    }
    
    /// 一時停止から距離・航跡を保持したままトラッキングを再開する (C-6)
    func resumeTracking() {
        guard !isPreview else {
            print("Previewモードでは位置情報を使用しません。")
            return
        }
        
        isTracking = true
        currentSpeed = 0.0
        isTurning = false
        isFirstUpdateAfterStart = true
        wasGpsLost = false
        lastSpeedLocation = nil
        lastDistanceLocation = nil
        paceSpeedFilter.reset()
        configureAccuracy(forTracking: true)
        startStaleSpeedTimer()
        
        requestPermission()
    }
    
    /// ワークアウト計測中のトラッキングを停止する
    func stopTracking() {
        isTracking = false
        currentSpeed = 0.0
        isTurning = false
        lastSpeedLocation = nil
        paceSpeedFilter.reset()
        stopStaleSpeedTimer()
        configureAccuracy(forTracking: false)
    }

    /// MotionManagerからの鉛直軸ヨー角速度を速度フィルタへ転送する
    func updateYawRate(_ degPerSec: Double, at date: Date = Date()) {
        guard isTracking else { return }
        let turning = paceSpeedFilter.updateYawRate(degPerSec: degPerSec, at: date)
        if isTurning != turning {
            isTurning = turning
        }
        if turning && currentSpeed != 0.0 {
            currentSpeed = 0.0
        }
    }
    
    // 許可変更時に呼ばれる（iOS 14+）
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
        }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            beginLocationUpdates()
        case .denied, .restricted:
            print("位置情報が拒否または制限されています。")
        default:
            break
        }
    }
    
    private func beginLocationUpdates() {
        locationManager.startUpdatingLocation()
    }

    // 毎回位置情報が更新されるたびに呼ばれる
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !locations.isEmpty else { return }
        let sortedLocations = locations.sorted { $0.timestamp < $1.timestamp }

        DispatchQueue.main.async {
            if !self.isTracking {
                guard let newLocation = sortedLocations.last else { return }
                let isAccuracyOkForTide = newLocation.horizontalAccuracy >= 0 && newLocation.horizontalAccuracy <= LocationConstants.tideAccuracyThreshold
                let isRecentOk = abs(newLocation.timestamp.timeIntervalSinceNow) < 10

                if !isRecentOk || newLocation.horizontalAccuracy < 0 {
                    self.currentGPSAccuracy = nil
                    self.wasGpsLost = true
                    return
                }

                self.currentGPSAccuracy = newLocation.horizontalAccuracy
                guard isAccuracyOkForTide else {
                    self.wasGpsLost = true
                    return
                }

                if self.currentSpeed != 0.0 {
                    self.currentSpeed = 0.0
                }
                self.previousLocation = newLocation
                return
            }

            for newLocation in sortedLocations {
                let isRecentOk = abs(newLocation.timestamp.timeIntervalSinceNow) < 10
                if !isRecentOk || newLocation.horizontalAccuracy < 0 {
                    if self.currentGPSAccuracy != nil {
                        self.currentGPSAccuracy = nil
                    }
                    self.wasGpsLost = true
                    continue
                }

                self.currentGPSAccuracy = newLocation.horizontalAccuracy

                // 1. 速度パイプライン（1Hz連続取得・旋回保護・精度検証）
                let deltaDist = self.lastSpeedLocation.map { newLocation.distance(from: $0) }
                let deltaTime = self.lastSpeedLocation.map { newLocation.timestamp.timeIntervalSince($0.timestamp) }
                let sample = SpeedSample(
                    timestamp: newLocation.timestamp,
                    speedMps: newLocation.speed,
                    speedAccuracyMps: newLocation.speedAccuracy,
                    horizontalAccuracy: newLocation.horizontalAccuracy,
                    courseDegrees: newLocation.course,
                    courseAccuracyDegrees: newLocation.courseAccuracy,
                    coordinateDeltaDistance: deltaDist,
                    coordinateDeltaTime: deltaTime
                )
                let output = self.paceSpeedFilter.process(sample)
                let newSpeedKmh = output.displaySpeedMps * LocationConstants.metersPerSecondToKmPerHour
                if abs(self.currentSpeed - newSpeedKmh) > 0.01 || (newSpeedKmh == 0 && self.currentSpeed != 0) {
                    self.currentSpeed = newSpeedKmh
                }
                if self.isTurning != output.isTurning {
                    self.isTurning = output.isTurning
                }
                if newLocation.horizontalAccuracy <= LocationConstants.maxTrackingHorizontalAccuracy {
                    let isCoordinateTeleport = (deltaDist != nil && deltaTime != nil && deltaTime! > 0 && deltaTime! <= 3.5
                        && (deltaDist! / deltaTime!) > LocationConstants.maxPlausibleSpeedMps)
                    if !isCoordinateTeleport {
                        self.lastSpeedLocation = newLocation
                    }
                }

                // 2. 距離・航跡パイプライン（5m間引き＋旋回・停止時ドリフト除外）
                let isAccuracyOkForTraining = newLocation.horizontalAccuracy <= LocationConstants.maxTrackingHorizontalAccuracy
                if !self.isFirstUpdateAfterStart, let anchor = self.lastDistanceLocation {
                    let timeDelta = newLocation.timestamp.timeIntervalSince(anchor.timestamp)
                    if isAccuracyOkForTraining && timeDelta > 0 {
                        let distance = newLocation.distance(from: anchor)
                        let minMove: Double = (output.isTurning || output.displaySpeedMps < LocationConstants.minDisplaySpeedMps)
                            ? max(LocationConstants.distanceAccumulationTurningMinMeters, newLocation.horizontalAccuracy)
                            : LocationConstants.distanceAccumulationMinMeters
                        let impliedSpeed = distance / timeDelta

                        if impliedSpeed > LocationConstants.maxPlausibleSpeedMps {
                            self.wasGpsLost = true
                        } else if distance >= minMove {
                            self.totalDistance += distance

                            var isGap = self.wasGpsLost
                            if let lastTime = self.lastRecordedPointTime {
                                let timeDiff = newLocation.timestamp.timeIntervalSince(lastTime)
                                if timeDiff > 15 {
                                    isGap = true
                                }
                            }

                            self.routePoints.append(LocationData(
                                latitude: newLocation.coordinate.latitude,
                                longitude: newLocation.coordinate.longitude,
                                isPostGap: isGap
                            ))

                            self.lastRecordedPointTime = newLocation.timestamp
                            self.wasGpsLost = false
                            self.lastDistanceLocation = newLocation
                            self.previousLocation = newLocation
                        }
                    } else if !isAccuracyOkForTraining {
                        self.wasGpsLost = true
                    }
                } else {
                    if isAccuracyOkForTraining {
                        let isResumeGap = !self.routePoints.isEmpty
                        self.routePoints.append(LocationData(
                            latitude: newLocation.coordinate.latitude,
                            longitude: newLocation.coordinate.longitude,
                            isPostGap: isResumeGap
                        ))
                        self.isFirstUpdateAfterStart = false
                        self.lastRecordedPointTime = newLocation.timestamp
                        self.wasGpsLost = false
                        self.lastDistanceLocation = newLocation
                        self.previousLocation = newLocation
                    } else {
                        self.wasGpsLost = true
                    }
                }

                if self.previousLocation == nil && newLocation.horizontalAccuracy <= LocationConstants.tideAccuracyThreshold {
                    self.previousLocation = newLocation
                }
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("LocationManager Error: \(error.localizedDescription)")
    }

    func reset() {
        // 位置情報はクリアせず、積算値のみリセット
        totalDistance = 0.0
        currentSpeed = 0.0
        isTurning = false
        routePoints = []
        isTracking = false
        isFirstUpdateAfterStart = true 
        wasGpsLost = false
        lastRecordedPointTime = nil
        lastSpeedLocation = nil
        lastDistanceLocation = nil
        paceSpeedFilter.reset()
        stopStaleSpeedTimer()
        configureAccuracy(forTracking: false)
    }
}
