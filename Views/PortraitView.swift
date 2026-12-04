import SwiftUI
import MessageUI

struct PortraitView: View {
    @EnvironmentObject var app: AppViewModel
    
    // Oberve Theme Changes
    @ObservedObject var themeManager = ThemeManager.shared
    
    // 共有ViewModelsを使用
    private var motionManager: MotionManager { app.motionManager }
    private var locationManager: LocationManager { app.locationManager }
    private var recordManager: RecordManager { app.recordManager }

    @State private var showingHelp = false
    @State private var showingSOSWarningAlert = false
    @State private var showingSOSButtonWarningAlert = false
    
    @State private var showSOSOverlay = false
    @State private var batteryLevel: Float = UIDevice.current.batteryLevel
    
    // Observe Settings
    @ObservedObject var settingsManager = SettingsManager.shared
    @ObservedObject private var hrSensorManager = HeartRateSensorManager.shared
    @State private var showingRowModeSettings = false
    @State private var showingHRSensorSheet = false
    @State private var showingLiveSharingAlert = false
    @State private var wasRecordingBeforeSaveAlert = false

    // UIスロット設定の保存 (UserDefaults / AppStorage)
    @AppStorage("rowModePortraitLeftMetric") private var leftMetricRaw: String = RowModeMetric.distance.rawValue
    @AppStorage("rowModePortraitRightMetric") private var rightMetricRaw: String = RowModeMetric.chrono.rawValue
    
    private var leftMetric: RowModeMetric {
        RowModeMetric(rawValue: leftMetricRaw) ?? .distance
    }
    
    private var rightMetric: RowModeMetric {
        RowModeMetric(rawValue: rightMetricRaw) ?? .chrono
    }

    // セッション状態はAppViewModelから取得
    private var isRunning: Bool { app.isRecording }
    private var isPaused: Bool { app.isSessionActive && !app.isRecording }
    private var elapsedTime: TimeInterval { app.elapsedTime }

    private var formattedTime: String {
        let hours = Int(elapsedTime) / 3600
        let minutes = (Int(elapsedTime) % 3600) / 60
        let seconds = Int(elapsedTime) % 60
        let tenths = Int((elapsedTime.truncatingRemainder(dividingBy: 1)) * 10)
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d.%d", hours, minutes, seconds, tenths)
        } else {
            return String(format: "%02d:%02d.%d", minutes, seconds, tenths)
        }
    }

    private var formattedPace: String {
        PaceFormatter.formatPace(fromSpeedKmPerHour: locationManager.currentSpeed)
    }

    private var formattedDistance: String {
        return settingsManager.settings.distanceUnit.formatValue(app.isSessionActive ? locationManager.totalDistance : 0.0, decimalsForMeters: 1)
    }

    private var formattedAveragePace: String {
        PaceFormatter.formatAveragePace(elapsedTime: elapsedTime, distanceMeters: locationManager.totalDistance)
    }

    private var formattedStrokeCount: String {
        return "\(motionManager.strokeCount)"
    }

    private var formattedDistPerStroke: String {
        let count = motionManager.strokeCount
        guard count > 0 else { return "0.00" }
        let val = locationManager.totalDistance / Double(count)
        return String(format: "%.2f", val)
    }

    private func metricLabel(for metric: RowModeMetric) -> String {
        return metric.label
    }

    private func metricValue(for metric: RowModeMetric) -> String {
        guard app.isSessionActive else {
            switch metric {
            case .chrono: return "00:00.0"
            case .distance: return "0"
            case .averagePace: return "--:--"
            case .strokeCount: return "0"
            case .distPerStroke: return "0.00"
            }
        }
        
        switch metric {
        case .chrono: return formattedTime
        case .distance: return formattedDistance
        case .averagePace: return formattedAveragePace
        case .strokeCount: return formattedStrokeCount
        case .distPerStroke: return formattedDistPerStroke
        }
    }

    private func metricUnit(for metric: RowModeMetric) -> String? {
        switch metric {
        case .distance:
            return settingsManager.settings.distanceUnit.shortLabel
        case .distPerStroke:
            return "m"
        case .averagePace:
            return "/500m"
        default:
            return nil
        }
    }

    private func metricColor(for metric: RowModeMetric) -> Color {
        switch metric {
        case .chrono, .distance, .distPerStroke:
            return .white
        case .averagePace:
            return Theme.secondaryAccent
        case .strokeCount:
            return Theme.accent
        }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    // 1. SPM (Top Large)
                    ZStack(alignment: .topLeading) {
                        MetricCell(
                            label: "SPM".localized,
                            value: app.isSessionActive ? "\(motionManager.spm)" : "0",
                            color: Theme.accent,
                            width: geometry.size.width,
                            height: geometry.size.height * 0.30
                        )
                        
                        // GPS & Battery Indicator (Top Left)
                        HStack(spacing: 8) {
                            if settingsManager.settings.showGPSAccuracy {
                                let accuracy = locationManager.currentGPSAccuracy ?? -1
                                HStack(spacing: 6) {
                                    Image(systemName: "location.fill")
                                        .font(.caption)
                                    if DeveloperModeManager.shared.isEnabled && accuracy >= 0 {
                                        Text(String(format: "%.1fm", accuracy))
                                            .font(.caption).bold()
                                    } else {
                                        Text(gpsLabel(accuracy: accuracy))
                                            .font(.caption).bold()
                                    }
                                }
                                .foregroundColor(gpsColor(accuracy: accuracy))
                                .padding(12)
                                .background(Theme.cardBackground)
                                .cornerRadius(20)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20)
                                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                )
                            }
                            
                            if settingsManager.settings.showPortraitBatteryStatus && batteryLevel >= 0 {
                                HStack(spacing: 4) {
                                    Image(systemName: batteryIcon(level: batteryLevel))
                                        .font(.caption)
                                        .foregroundColor(batteryColor(level: batteryLevel))
                                    Text("\(Int(batteryLevel * 100))%")
                                        .font(.caption).bold().monospacedDigit()
                                        .foregroundColor(Theme.textMain)
                                }
                                .padding(12)
                                .background(Theme.cardBackground)
                                .cornerRadius(20)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20)
                                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                )
                            }

                            Button(action: { showingHRSensorSheet = true }) {
                                HStack(spacing: 4) {
                                    Image(systemName: hrSensorManager.connectionState == .connected ? "heart.fill" : "heart")
                                        .font(.caption)
                                        .foregroundColor(hrSensorManager.connectionState == .connected ? .pink : Theme.textSecondary)
                                    if hrSensorManager.connectionState == .connected {
                                        Text(hrSensorManager.heartRate > 0 ? "\(hrSensorManager.heartRate)" : "--")
                                            .font(.caption).bold().monospacedDigit()
                                            .foregroundColor(.pink)
                                    }
                                }
                                .padding(12)
                                .background(Theme.cardBackground)
                                .cornerRadius(20)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20)
                                        .stroke(hrSensorManager.connectionState == .connected ? Color.pink.opacity(0.35) : Color.white.opacity(0.1), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)

                            if app.liveTrackingManager.isSharingActive {
                                Button(action: { showingLiveSharingAlert = true }) {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(app.liveTrackingManager.lastSendSucceeded ? Color.green : Color.orange)
                                            .frame(width: 7, height: 7)
                                        Text("LIVE")
                                            .font(.caption).bold()
                                            .foregroundColor(app.liveTrackingManager.lastSendSucceeded ? .green : .orange)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 12)
                                    .background(Theme.cardBackground)
                                    .cornerRadius(20)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20)
                                            .stroke((app.liveTrackingManager.lastSendSucceeded ? Color.green : Color.orange).opacity(0.45), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.leading, 16)
                        .padding(.top, 16)
                        
                        // Help, SOS & Settings Buttons (Top Right)
                        HStack(spacing: 12) {
                            Spacer()
                            
                            // SOS Entry Button
                            Button(action: {
                                checkSOSAndShowOverlay()
                            }) {
                                let isSOSConfigured = !settingsManager.settings.sosContactPhone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !settingsManager.settings.sosUserName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                Image(systemName: "sos")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 38, height: 38)
                                    .background(isSOSConfigured ? Color.red : Color.gray)
                                    .clipShape(Circle())
                                    .opacity(isSOSConfigured ? 1.0 : 0.6)
                            }
                            
                            if SettingsManager.shared.settings.showHelpButtons {
                                HelpCircleButton {
                                    showingHelp = true
                                }
                            }

                            // Settings Gear Button
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    showingRowModeSettings = true
                                }
                            }) {
                                Image(systemName: "gearshape.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(Theme.textMain)
                                    .frame(width: 38, height: 38)
                                    .background(Theme.cardBackground)
                                    .clipShape(Circle())
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                    )
                            }
                        }
                        .padding(16)
                    }
                    
                    Divider().overlay(Theme.textSecondary.opacity(0.3))
                    
                    // 2. Pace (Middle Large)
                    MetricCell(
                        label: "Pace".localized,
                        value: app.isSessionActive ? formattedPace : "--:--",
                        color: Theme.secondaryAccent,
                        width: geometry.size.width,
                        height: geometry.size.height * 0.26
                    )
                    
                    Divider().overlay(Theme.textSecondary.opacity(0.3))
                    
                    // 3. Dynamic Bottom Split Metrics
                    HStack(spacing: 0) {
                        MetricCell(
                            label: metricLabel(for: leftMetric),
                            value: metricValue(for: leftMetric),
                            unit: metricUnit(for: leftMetric),
                            color: metricColor(for: leftMetric),
                            width: geometry.size.width / 2,
                            height: geometry.size.height * 0.2
                        )
                        
                        Divider().overlay(Theme.textSecondary.opacity(0.3))

                        MetricCell(
                            label: metricLabel(for: rightMetric),
                            value: metricValue(for: rightMetric),
                            unit: metricUnit(for: rightMetric),
                            color: metricColor(for: rightMetric),
                            width: geometry.size.width / 2,
                            height: geometry.size.height * 0.2
                        )
                    }
                    .frame(height: geometry.size.height * 0.2)
                    
                    Divider().overlay(Theme.textSecondary.opacity(0.3))
                    
                    // 4. Controls (Bottom Area)
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        
                        if isPaused {
                            HStack(spacing: 16) {
                                Button(action: {
                                    app.resumeSession()
                                }) {
                                    Text("Resume".localized)
                                        .font(Theme.headerFont())
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 60)
                                        .background(Theme.accent)
                                        .foregroundColor(Color.white)
                                        .cornerRadius(30)
                                        .shadow(color: Theme.accent.opacity(0.5), radius: 10, x: 0, y: 5)
                                }
                                
                                Button(action: {
                                    stopSession()
                                }) {
                                    Text("End".localized)
                                        .font(Theme.headerFont())
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 60)
                                        .background(Color.red)
                                        .foregroundColor(Color.white)
                                        .cornerRadius(30)
                                        .shadow(color: Color.red.opacity(0.5), radius: 10, x: 0, y: 5)
                                }
                            }
                            .padding(.horizontal, 24)
                        } else if isRunning {
                            HStack(spacing: 16) {
                                Button(action: {
                                    app.stopSession()
                                }) {
                                    Text("Pause".localized)
                                        .font(Theme.headerFont())
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 60)
                                        .background(Color.orange)
                                        .foregroundColor(Color.white)
                                        .cornerRadius(30)
                                        .shadow(color: Color.orange.opacity(0.5), radius: 10, x: 0, y: 5)
                                }
                                
                                Button(action: {
                                    stopSession()
                                }) {
                                    Text("Stop".localized)
                                        .font(Theme.headerFont())
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 60)
                                        .background(Color.red)
                                        .foregroundColor(Color.white)
                                        .cornerRadius(30)
                                        .shadow(color: Color.red.opacity(0.5), radius: 10, x: 0, y: 5)
                                }
                            }
                            .padding(.horizontal, 24)
                        } else {
                            Button(action: {
                                checkSOSAndStart()
                            }) {
                                Text("Start Rowing".localized)
                                    .font(Theme.headerFont())
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 60)
                                    .background(Theme.accent)
                                    .foregroundColor(Color.white)
                                    .cornerRadius(30)
                                    .shadow(color: Theme.accent.opacity(0.5), radius: 10, x: 0, y: 5)
                                    .padding(.horizontal, 40)
                            }
                        }
                        
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        ZStack {
                            Rectangle().fill(Theme.cardBackground)
                            LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.3)], startPoint: .top, endPoint: .bottom)
                        }
                        .ignoresSafeArea(edges: .bottom)
                    )
                }
                
                // SOS Overlay
                if showSOSOverlay {
                    SOSOverlayView(isPresented: $showSOSOverlay) {
                        app.triggerSOS()
                    }
                    .zIndex(100)
                }
            }
            
            // RowMode Settings Modal
            if showingRowModeSettings {
                ZStack {
                    Color.black.opacity(0.6)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation { showingRowModeSettings = false }
                        }
                    
                    VStack(spacing: 20) {
                        Text("Display Settings".localized)
                            .font(.title3)
                            .bold()
                            .foregroundColor(Theme.textMain)
                        
                        HStack(spacing: 20) {
                            // Left Element
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Left Element".localized)
                                    .font(.caption)
                                    .foregroundColor(Theme.textSecondary)
                                
                                Picker("", selection: $leftMetricRaw) {
                                    ForEach(RowModeMetric.allCases) { metric in
                                        Text(metric.label).tag(metric.rawValue)
                                    }
                                }
                                .pickerStyle(.menu)
                                .tint(Theme.accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Theme.cardBackground)
                                .cornerRadius(8)
                            }
                            
                            // Right Element
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Right Element".localized)
                                    .font(.caption)
                                    .foregroundColor(Theme.textSecondary)
                                
                                Picker("", selection: $rightMetricRaw) {
                                    ForEach(RowModeMetric.allCases) { metric in
                                        Text(metric.label).tag(metric.rawValue)
                                    }
                                }
                                .pickerStyle(.menu)
                                .tint(Theme.accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Theme.cardBackground)
                                .cornerRadius(8)
                            }
                        }
                        .padding(.horizontal)
                        
                        Divider()
                            .background(Color.white.opacity(0.2))
                            .padding(.horizontal)

                        MotionSensitivitySliderView()

                        Divider()
                            .background(Color.white.opacity(0.2))
                            .padding(.horizontal)

                        Toggle(isOn: $settingsManager.settings.showPortraitBatteryStatus) {
                            Text("Show Battery in Portrait".localized)
                                .font(.subheadline)
                                .foregroundColor(Theme.textMain)
                        }
                        .tint(Theme.accent)
                        .padding(.horizontal)

                        if app.liveTrackingManager.isTeamEligibleForLiveTracking {
                            Divider()
                                .background(Color.white.opacity(0.2))
                                .padding(.horizontal)

                            Toggle(isOn: $settingsManager.settings.liveTrackingEnabled) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("チームへライブ位置共有")
                                        .font(.subheadline)
                                        .foregroundColor(Theme.textMain)
                                    Text("計測中の位置とレートをチームに共有")
                                        .font(.caption2)
                                        .foregroundColor(Theme.textSecondary)
                                }
                            }
                            .tint(.green)
                            .padding(.horizontal)
                        }

                        Button(action: {
                            withAnimation { showingRowModeSettings = false }
                        }) {
                            Text("Close".localized)
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(width: 120, height: 40)
                                .background(Theme.accent)
                                .cornerRadius(20)
                        }
                        .padding(.top, 10)
                    }
                    .padding(24)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Theme.cardBackground)
                            .shadow(color: Color.black.opacity(0.3), radius: 10, x: 0, y: 5)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
                    .frame(maxWidth: 320)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
                .zIndex(200)
            }
        }
        // Removed local sheet as it's now in ContainerView
        // Removed onChange as it's now in ContainerView
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            batteryLevel = UIDevice.current.batteryLevel
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in
            batteryLevel = UIDevice.current.batteryLevel
        }
        .onDisappear {
            // ...
        }
        .alert("SOS Warning".localized, isPresented: $showingSOSWarningAlert) {
            Button("Set Contact".localized, role: .cancel) {
                app.navigateToSOSSettings()
            }
            Button("Start Anyway".localized, role: .destructive) {
                app.startSession()
            }
        } message: {
            Text("SOS Warning Message".localized)
        }
        .alert(
            LocalizationManager.shared.language == .japanese ? "緊急連絡先の未設定" : "Emergency Contact Not Set",
            isPresented: $showingSOSButtonWarningAlert
        ) {
            Button(LocalizationManager.shared.language == .japanese ? "設定する" : "Set Contact", role: .none) {
                app.navigateToSOSSettings()
            }
            Button(LocalizationManager.shared.language == .japanese ? "キャンセル" : "Cancel", role: .cancel) {}
        } message: {
            Text(LocalizationManager.shared.language == .japanese ? "緊急連絡先または使用者氏名が設定されていません。今すぐ入力しますか？" : "Emergency contact or user name is not configured. Would you like to enter it now?")
        }
        .sheet(isPresented: $showingHelp) {
            RowModePortraitHelpView()
        }
        .sheet(isPresented: $showingHRSensorSheet) {
            HeartRateSensorSheet()
        }
        .alert("ライブ位置共有中", isPresented: $showingLiveSharingAlert) {
            Button("このセッションの共有を停止", role: .destructive) {
                app.liveTrackingManager.stopSharingForCurrentSession(alsoDisableSetting: false)
            }
            Button("共有設定をオフにして停止", role: .destructive) {
                app.liveTrackingManager.stopSharingForCurrentSession(alsoDisableSetting: true)
            }
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(
                app.liveTrackingManager.lastSendSucceeded
                    ? "現在、位置情報と計測データをチームのライブマップへ送信しています。"
                    : "現在、ライブ位置共有が有効ですが直近の送信に失敗しました。電波回復後に自動で再開します。"
            )
        }
    }
    
    // Logic Helpers
    private func gpsLabel(accuracy: Double) -> String {
        if accuracy < 0 { return "No Signal" }
        if accuracy <= 10 { return "High" }
        if accuracy <= 20 { return "Mid" }
        return "Low"
    }
    
    private func gpsColor(accuracy: Double) -> Color {
        if accuracy < 0 { return .red }
        if accuracy <= 10 { return .green }
        if accuracy <= 20 { return .yellow }
        return .orange
    }

    private func checkSOSAndShowOverlay() {
        let settings = SettingsManager.shared.settings
        if settings.sosContactPhone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || settings.sosUserName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            showingSOSButtonWarningAlert = true
        } else {
            withAnimation { showSOSOverlay = true }
        }
    }

    private func checkSOSAndStart() {
        let settings = SettingsManager.shared.settings
        if settings.sosContactPhone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || settings.sosUserName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            showingSOSWarningAlert = true
        } else {
            app.startSession()
        }
    }

    private func startSession() {
        app.startSession()
    }

    private func stopSession() {
        app.requestRowModeSaveConfirmation()
    }
    
    private func saveRecord() {
        guard let startTime = app.sessionStartTime else { return }
        
        let avgSpeed = elapsedTime > 0
            ? (locationManager.totalDistance / elapsedTime) * LocationConstants.metersPerSecondToKmPerHour
            : 0.0
        
        var record = RowingRecord(
            date: startTime,
            duration: elapsedTime,
            distance: locationManager.totalDistance,
            averageSPM: motionManager.averageSPM,
            averageSpeed: avgSpeed,
            averagePace: calculateAveragePace(),
            startLocation: app.sessionStartLocation,
            endLocation: getCurrentLocation(),
            averageHeartRate: app.rowModeAverageHeartRate,
            maxHeartRate: app.rowModeMaxHeartRate,
            dataPoints: app.sessionDataPoints.isEmpty ? nil : app.sessionDataPoints,
            routePoints: locationManager.routePoints.isEmpty ? nil : locationManager.routePoints,
            weather: app.captureWeatherSnapshot(),
            tide: app.captureTideSnapshot(),
            weightKg: SettingsManager.shared.settings.bodyWeightKg
        )
        let derivedSplits = WorkoutPayloadBuilder.deriveSplits(from: record)
        if !derivedSplits.isEmpty {
            record.splits = derivedSplits
        }
        
        recordManager.addRecord(record)
        discardSession()
    }
    
    private func discardSession() {
        app.resetSession()
    }
    
    private func getCurrentLocation() -> LocationData? {
        guard let location = locationManager.previousLocation else { return nil }
        return LocationData(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
    }
    
    private func calculateAveragePace() -> TimeInterval {
        guard locationManager.totalDistance > 0 && elapsedTime > 0 else { return 0 }
        return (elapsedTime / locationManager.totalDistance) * LocationConstants.paceReferenceDistance
    }
    
    private func batteryIcon(level: Float) -> String {
        if level <= 0.2 { return "battery.25" }
        if level <= 0.5 { return "battery.50" }
        if level <= 0.75 { return "battery.75" }
        return "battery.100"
    }
    
    private func batteryColor(level: Float) -> Color {
        if level <= 0.2 { return .red }
        if level <= 0.5 { return .yellow }
        return .green
    }
    
    
}

// Styled Metric Cell
struct MetricCell: View {
    let label: String
    let value: String
    var unit: String? = nil
    let color: Color
    let width: CGFloat
    let height: CGFloat
    
    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            Spacer()
            
            Text(label)
                .font(.headline)
                .foregroundColor(Theme.textSecondary)
                .padding(.bottom, 4)
            
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 70, weight: .bold, design: .monospaced))
                    .foregroundColor(color)
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                
                if let unit = unit {
                    Text(unit)
                        .font(.title3)
                        .foregroundColor(Theme.textSecondary)
                }
            }
            .padding(.horizontal)
            
            Spacer()
        }
        .frame(width: width, height: height)
        .background(Theme.cardBackground)
    }
}

