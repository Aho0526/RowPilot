import Foundation
import CoreLocation

// MARK: - Motion Sensing Constants
enum MotionConstants {
    /// 加速度センサーの閾値（ストローク検出用）
    static let accelerationThreshold: Double = 1.2
    
    /// ストロークのダブルカウント防止間隔（秒）
    static let strokeDebounceInterval: TimeInterval = 0.6
    
    /// SPM計算用のタイムウィンドウ（秒）
    static let strokeWindowSeconds: TimeInterval = 10.0
    
    /// センサー更新間隔（秒）
    static let sensorUpdateInterval: TimeInterval = 0.02
}

// MARK: - Location Tracking Constants
enum LocationConstants {
    /// GPS距離フィルター（メートル）
    /// この距離以上移動した場合のみ位置情報を更新
    static let distanceFilterMeters: CLLocationDistance = 5
    
    /// GPS精度設定
    static let defaultAccuracy = kCLLocationAccuracyBest

    /// 計測中の連続速度取得用精度設定
    static let trackingAccuracy: CLLocationAccuracy = kCLLocationAccuracyBestForNavigation

    /// 計測中の連続速度取得用距離フィルター（1Hz連続取得）
    static let trackingDistanceFilterMeters: CLLocationDistance = kCLDistanceFilterNone

    /// 通常直進時の距離積算・航跡記録の最小移動距離（メートル）
    static let distanceAccumulationMinMeters: CLLocationDistance = 5.0

    /// 旋回・停止中のドリフト除外用最小移動距離（メートル）
    static let distanceAccumulationTurningMinMeters: CLLocationDistance = 10.0

    /// 計測に許容する最大水平精度誤差（メートル）
    static let maxTrackingHorizontalAccuracy: CLLocationAccuracy = 20.0

    /// 速度サンプルに許容する最大速度誤差（m/s）
    static let maxValidSpeedAccuracyMps: CLLocationSpeedAccuracy = 2.5

    /// 旋回復帰直後のクリーン判定に使う速度誤差閾値（m/s）
    static let postTurnMaxSpeedAccuracyMps: CLLocationSpeedAccuracy = 1.5

    /// ペース表示する最小速度（m/s）: 9:59 /500m 相当
    static let minDisplaySpeedMps: Double = 500.0 / 599.0

    /// ペース表示する最大速度（m/s）: 約 0:55 /500m を超えるスパイクを除外
    static let maxDisplaySpeedMps: Double = 9.0

    /// 距離積算用の最大許容速度（m/s）
    static let maxPlausibleSpeedMps: Double = 12.0

    /// 直進中の最大許容加速度変化率（m/s²）
    static let maxPlausibleAccelerationMps2: Double = 3.5

    /// 有効な速度更新が途絶えたとみなすタイムアウト（秒）
    static let speedStaleTimeoutSeconds: TimeInterval = 4.0

    /// 500mペース表示の有効最小秒数（0:50）
    static let minValidPaceSeconds: TimeInterval = 50.0

    /// 500mペース表示の有効最大秒数（9:59）
    static let maxValidPaceSeconds: TimeInterval = 599.0

    /// 平均ペース算出に必要な最小積算距離（メートル）
    static let minDistanceForAveragePaceMeters: Double = 10.0
    
    /// 速度をkm/hに変換する係数
    static let metersPerSecondToKmPerHour: Double = 3.6
    
    /// 500mペース計算用の基準距離（メートル）
    static let paceReferenceDistance: Double = 500.0
    
    /// 潮汐情報検索に使用するGPS精度の閾値（メートル）
    static let tideAccuracyThreshold: CLLocationDistance = 100
}

// MARK: - UI Constants
enum UIConstants {
    /// ステータス更新間隔（秒）
    static let statusUpdateInterval: TimeInterval = 60
    
    /// スプラッシュ画面表示時間（秒）
    static let splashDuration: TimeInterval = 2.0
    
    /// アニメーション時間（秒）
    static let animationDuration: TimeInterval = 0.8
}

// MARK: - Color Constants
enum AppColors {
    // 今後カスタムカラーを定義する場合はここに追加
    // 例:
    // static let primaryBlue = Color(red: 0.0, green: 0.5, blue: 1.0)
    // static let accentGreen = Color(red: 0.0, green: 0.8, blue: 0.4)
}

// MARK: - Sound & Feedback Constants
enum FeedbackConstants {
    /// デフォルトの音声フィードバック間隔（秒）
    static let defaultVoiceFeedbackInterval: TimeInterval = 60
    
    /// デフォルトのSPM最小閾値
    static let defaultMinSPMThreshold: Int = 10
    
    /// 音声ファイル名（将来的に使用）
    enum SoundFiles {
        static let strokeSound = "stroke.wav"
        static let startSound = "start.wav"
        static let stopSound = "stop.wav"
        static let warningSound = "warning.wav"
    }
}

// MARK: - Data Persistence Constants
enum PersistenceConstants {
    /// UserDefaults キー
    static let userSettingsKey = "RowPilotUserSettings"
    
    /// 記録データの保存先ファイル名
    static let recordsFileName = "rowing_records.json"
    
    /// iCloud コンテナ識別子（必要に応じて設定）
    static let iCloudContainerIdentifier = "iCloud.com.yourcompany.RowPilot"
}

// MARK: - Validation Constants
enum ValidationConstants {
    /// 有効なSPMの範囲
    static let validSPMRange = 0...60
    
    /// 有効な速度の範囲（km/h）
    static let validSpeedRange = 0.0...50.0
    
    /// 最小記録時間（秒）
    static let minimumRecordDuration: TimeInterval = 10
}
