import Foundation
import SwiftUI

/// ユーザー設定を管理する構造体
struct UserSettings: Codable {
    // 音声フィードバック設定
    var soundEnabled: Bool
    var voiceFeedbackEnabled: Bool
    var feedbackInterval: TimeInterval // 秒単位（例: 60秒ごと）
    
    // 表示設定
    var preferredColorScheme: ColorSchemePreference
    var showGPSAccuracy: Bool
    var showBatteryStatus: Bool
    private var _showPortraitBatteryStatus: Bool?
    var showPortraitBatteryStatus: Bool {
        get { _showPortraitBatteryStatus ?? false }
        set { _showPortraitBatteryStatus = newValue }
    }
    
    // 計測設定
    var autoStartOnMotion: Bool
    var minSPMThreshold: Int // SPM計測の最小閾値
    var gpsAccuracy: GPSAccuracyLevel
    private var _accelerationThreshold: Double?
    var accelerationThreshold: Double {
        get { min(max(_accelerationThreshold ?? 0.10, 0.03), 0.30) }
        set { _accelerationThreshold = min(max(newValue, 0.03), 0.30) }
    }
    
    // データ同期
    var iCloudSyncEnabled: Bool
    
    // 単位設定
    var distanceUnit: DistanceUnit
    var speedUnit: SpeedUnit
    
    // 言語設定
    var language: AppLanguage
    
    // ヘルプ表示設定
    var showHelpButtons: Bool
    
    // SOS設定
    var sosContactName: String
    var sosContactPhone: String
    var sosUserName: String
    var sosMapSelection: SOSMapSelection
    
    // 画面暗転防止設定
    private var _preventScreenDimming: Bool?
    var preventScreenDimming: Bool {
        get { _preventScreenDimming ?? true }
        set { _preventScreenDimming = newValue }
    }
    
    // マネージャー設定
    var saveZeroRecordPM5s: Bool
    
    // 天気表示設定
    var weatherDisplayMode: WeatherDisplayMode
    
    // 共有設定
    var autoShareAfterManagerSave: Bool
    var importBehavior: ImportBehavior
    
    // 共有時の名前設定
    var sharingName: String

    // 選手体重設定 (kg)
    private var _bodyWeightKg: Double?
    var bodyWeightKg: Double? {
        get {
            guard let w = _bodyWeightKg, w.isFinite, (20.0...250.0).contains(w) else { return nil }
            return w
        }
        set {
            if let v = newValue, v.isFinite, (20.0...250.0).contains(v) {
                _bodyWeightKg = (v * 10.0).rounded() / 10.0
            } else {
                _bodyWeightKg = nil
            }
        }
    }

    // 目標設定
    var monthlyTargetDistance: Double // メートル単位

    // チーム設定
    var autoUploadToTeam: Bool

    // MAXプラン向け RowMode ライブ位置共有設定
    private var _liveTrackingEnabled: Bool?
    var liveTrackingEnabled: Bool {
        get { _liveTrackingEnabled ?? false }
        set { _liveTrackingEnabled = newValue }
    }

    private var _liveTrackingIntervalSec: Int?
    var liveTrackingIntervalSec: Int {
        get {
            let val = _liveTrackingIntervalSec ?? 5
            return val == 10 ? 10 : 5
        }
        set {
            _liveTrackingIntervalSec = (newValue == 10) ? 10 : 5
        }
    }

    init(
        soundEnabled: Bool = false,
        voiceFeedbackEnabled: Bool = false,
        feedbackInterval: TimeInterval = 60,
        preferredColorScheme: ColorSchemePreference = .system,
        showGPSAccuracy: Bool = true,
        showBatteryStatus: Bool = true,
        showPortraitBatteryStatus: Bool = false,
        autoStartOnMotion: Bool = false,
        minSPMThreshold: Int = 10,
        gpsAccuracy: GPSAccuracyLevel = .best,
        accelerationThreshold: Double = 0.10,
        iCloudSyncEnabled: Bool = true,
        distanceUnit: DistanceUnit = .meters,
        speedUnit: SpeedUnit = .kilometersPerHour,
        language: AppLanguage = .japanese,
        showHelpButtons: Bool = true,
        sosContactName: String = "",
        sosContactPhone: String = "",
        sosUserName: String = "",
        sosMapSelection: SOSMapSelection = .both,
        preventScreenDimming: Bool = true,
        saveZeroRecordPM5s: Bool = false,
        weatherDisplayMode: WeatherDisplayMode = .iconAndTemp,
        autoShareAfterManagerSave: Bool = false,
        importBehavior: ImportBehavior = .askEachTime,
        monthlyTargetDistance: Double = 50000.0,
        sharingName: String = "",
        bodyWeightKg: Double? = nil,
        autoUploadToTeam: Bool = true,
        liveTrackingEnabled: Bool = false,
        liveTrackingIntervalSec: Int = 5
    ) {
        self.soundEnabled = soundEnabled
        self.voiceFeedbackEnabled = voiceFeedbackEnabled
        self.feedbackInterval = feedbackInterval
        self.preferredColorScheme = preferredColorScheme
        self.showGPSAccuracy = showGPSAccuracy
        self.showBatteryStatus = showBatteryStatus
        self._showPortraitBatteryStatus = showPortraitBatteryStatus
        self.autoStartOnMotion = autoStartOnMotion
        self.minSPMThreshold = minSPMThreshold
        self.gpsAccuracy = gpsAccuracy
        self._accelerationThreshold = accelerationThreshold
        self.iCloudSyncEnabled = iCloudSyncEnabled
        self.distanceUnit = distanceUnit
        self.speedUnit = speedUnit
        self.language = language
        self.showHelpButtons = showHelpButtons
        self.sosContactName = sosContactName
        self.sosContactPhone = sosContactPhone
        self.sosUserName = sosUserName
        self.sosMapSelection = sosMapSelection
        self._preventScreenDimming = preventScreenDimming
        self.saveZeroRecordPM5s = saveZeroRecordPM5s
        self.weatherDisplayMode = weatherDisplayMode
        self.autoShareAfterManagerSave = autoShareAfterManagerSave
        self.importBehavior = importBehavior
        self.monthlyTargetDistance = monthlyTargetDistance
        self.sharingName = sharingName
        self._bodyWeightKg = bodyWeightKg
        self.autoUploadToTeam = autoUploadToTeam
        self._liveTrackingEnabled = liveTrackingEnabled
        self._liveTrackingIntervalSec = (liveTrackingIntervalSec == 10) ? 10 : 5
    }
}

/// ワークアウト受信時のインポート挙動
enum ImportBehavior: String, Codable, CaseIterable, Identifiable {
    case autoImport = "自動インポート"
    case askEachTime = "毎回確認"
    case reject = "受信しない"
    
    var id: String { rawValue }
}

// MARK: - Enums
enum SOSMapSelection: String, Codable, CaseIterable {
    case appleMaps = "Apple Maps"
    case googleMaps = "Google Maps"
    case both = "Apple Maps & Google Maps"
}

/// ホームの天気表示モード
enum WeatherDisplayMode: String, Codable, CaseIterable, Identifiable {
    case hidden = "非表示"
    case iconOnly = "アイコンのみ"
    case iconAndTemp = "アイコン + 気温"
    case iconTempRain = "アイコン + 気温 + 降水確率"
    case full = "フル表示"
    
    var id: String { rawValue }
    
    var showIcon: Bool { self != .hidden }
    var showTemp: Bool { self == .iconAndTemp || self == .iconTempRain || self == .full }
    var showRain: Bool { self == .iconTempRain || self == .full }
    var showLabel: Bool { self == .full }
}
enum ColorSchemePreference: String, Codable, CaseIterable {
    case light = "ライト"
    case dark = "ダーク"
    case system = "システム設定"
}

enum GPSAccuracyLevel: String, Codable, CaseIterable {
    case best = "最高精度"
    case tenMeters = "10m"
    case hundredMeters = "100m"
    case kilometer = "1km"
    
    var clLocationAccuracy: Double {
        switch self {
        case .best: return -1 // kCLLocationAccuracyBest
        case .tenMeters: return 10
        case .hundredMeters: return 100
        case .kilometer: return 1000
        }
    }
}

enum DistanceUnit: String, Codable, CaseIterable {
    case meters = "メートル"
    case kilometers = "キロメートル"
    case miles = "マイル"

    var shortLabel: String {
        switch self {
        case .meters: return "m"
        case .kilometers: return "km"
        case .miles: return "mi"
        }
    }

    func convert(fromMeters meters: Double) -> Double {
        switch self {
        case .meters: return meters
        case .kilometers: return meters / 1000.0
        case .miles: return meters / 1609.344
        }
    }

    func formatValue(_ meters: Double, decimalsForMeters: Int = 0) -> String {
        let converted = convert(fromMeters: meters)
        switch self {
        case .meters:
            return String(format: "%.\(decimalsForMeters)f", converted)
        case .kilometers, .miles:
            return String(format: "%.2f", converted)
        }
    }

    func format(_ meters: Double, decimalsForMeters: Int = 0) -> String {
        return "\(formatValue(meters, decimalsForMeters: decimalsForMeters)) \(shortLabel)"
    }
}

enum SpeedUnit: String, Codable, CaseIterable {
    case kilometersPerHour = "km/h"
    case milesPerHour = "mph"
    case metersPerSecond = "m/s"

    func convert(fromKmPerHour kmh: Double) -> Double {
        switch self {
        case .kilometersPerHour: return kmh
        case .milesPerHour: return kmh * 0.621371
        case .metersPerSecond: return kmh / 3.6
        }
    }

    func format(_ kmh: Double) -> String {
        let converted = convert(fromKmPerHour: kmh)
        switch self {
        case .kilometersPerHour, .milesPerHour:
            return String(format: "%.1f %@", converted, rawValue)
        case .metersPerSecond:
            return String(format: "%.2f %@", converted, rawValue)
        }
    }
}

// MARK: - UserDefaults Integration
extension UserSettings {
    private static let userDefaultsKey = "RowPilotUserSettings"
    
    private static var fileURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("user_settings.json")
    }
    
    /// UserDefaultsおよびJSONファイルから設定を読み込む
    static func load() -> UserSettings {
        // 1. まずJSONファイルからの読み込みを試みる
        if let fileURL = fileURL,
           let data = try? Data(contentsOf: fileURL),
           let settings = try? JSONDecoder().decode(UserSettings.self, from: data) {
            return settings
        }
        
        // 2. なければUserDefaultsからの読み込みを試みる（後方互換性）
        if let data = UserDefaults.standard.data(forKey: userDefaultsKey),
           let settings = try? JSONDecoder().decode(UserSettings.self, from: data) {
            // 次回の高速アクセスのためにJSONファイルにも保存しておく
            settings.save()
            return settings
        }
        
        return UserSettings() // デフォルト設定を返す
    }
    
    /// UserDefaultsおよびJSONファイルに設定を保存する
    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        
        // 1. JSONファイルに保存する
        if let fileURL = UserSettings.fileURL {
            try? data.write(to: fileURL)
        }
        
        // 2. バックアップとしてUserDefaultsにも保存する
        UserDefaults.standard.set(data, forKey: UserSettings.userDefaultsKey)
    }
    
    /// 設定をリセット（デフォルトに戻す）
    static func reset() {
        UserDefaults.standard.removeObject(forKey: userDefaultsKey)
        if let fileURL = fileURL {
            try? FileManager.default.removeItem(at: fileURL)
        }
    }
}

// MARK: - Settings Manager
class SettingsManager: ObservableObject {
    static let shared = SettingsManager()
    
    @Published var settings: UserSettings {
        didSet {
            saveSettings()
        }
    }
    
    init() {
        let loadedSettings = UserSettings.load()
        self.settings = loadedSettings
        // 起動時に保存された言語でLocalizationManagerを初期化
        LocalizationManager.shared.setLanguage(self.settings.language)
    }
    
    private func saveSettings() {
        settings.save()
    }
    
    func resetToDefaults() {
        UserSettings.reset()
        settings = UserSettings()
        LocalizationManager.shared.setLanguage(settings.language)
    }
}
