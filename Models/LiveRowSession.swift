import Foundation
import CoreLocation

/// RowMode ライブ位置共有の送信ペイロード
struct LiveRowSessionPayload: Encodable {
    let session_id: String
    let status: String
    let latitude: Double
    let longitude: Double
    let altitude: Double?
    let course: Double?
    let horizontal_accuracy: Double?
    let speed_kmh: Double?
    let pace_500m_sec: Double?
    let spm: Int?
    let distance_m: Double?
    let elapsed_sec: Double?
    let heart_rate: Int?
    let battery_level: Double?
    let started_at: String
}

/// 送信 API のレスポンス
struct LiveRowSessionUpdateResponse: Decodable {
    let ok: Bool
    let throttled: Bool?
    let updated_at: String?
    let next_interval_sec: Int?
}

/// ライブセッションの接続状態
enum LiveSessionConnectionState: String, Codable {
    case active
    case stale
    case lost

    var displayLabel: String {
        switch self {
        case .active: return "受信中"
        case .stale: return "更新遅延"
        case .lost: return "信号途絶"
        }
    }
}

/// チーム内のアクティブなライブセッション情報
struct LiveRowSession: Codable, Identifiable, Equatable {
    let user_id: String
    let display_name: String
    let role: String
    let session_id: String
    let status: String
    let latitude: Double
    let longitude: Double
    let altitude: Double?
    let course: Double?
    let horizontal_accuracy: Double?
    let speed_kmh: Double?
    let pace_500m_sec: Double?
    let spm: Int?
    let distance_m: Double?
    let elapsed_sec: Double?
    let heart_rate: Int?
    let battery_level: Double?
    let started_at: String
    let updated_at: String
    let age_sec: Int
    let connection_state: String

    var id: String { user_id }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var connectionState: LiveSessionConnectionState {
        LiveSessionConnectionState(rawValue: connection_state) ?? .active
    }

    var isPaused: Bool {
        status == "paused"
    }

    var statusLabel: String {
        if connectionState == .lost {
            return "信号途絶"
        }
        if isPaused {
            return "一時停止"
        }
        if connectionState == .stale {
            return "更新遅延"
        }
        return "航行中"
    }

    var formattedPace: String {
        guard let pace = pace_500m_sec, pace.isFinite, pace > 0, pace < 3600 else {
            return "--:--"
        }
        let totalTenths = Int((pace * 10).rounded())
        let mins = totalTenths / 600
        let secs = (totalTenths % 600) / 10
        let tenths = totalTenths % 10
        return String(format: "%d:%02d.%d", mins, secs, tenths)
    }

    var formattedSpeed: String {
        guard let speed = speed_kmh, speed.isFinite, speed >= 0 else {
            return "--"
        }
        return String(format: "%.1f km/h", speed)
    }

    var formattedDistance: String {
        guard let dist = distance_m, dist.isFinite, dist >= 0 else {
            return "0 m"
        }
        if dist >= 1000 {
            return String(format: "%.2f km", dist / 1000.0)
        }
        return "\(Int(dist.rounded())) m"
    }

    var formattedElapsed: String {
        guard let sec = elapsed_sec, sec.isFinite, sec >= 0 else {
            return "00:00"
        }
        let total = Int(sec)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    var formattedBattery: String? {
        guard let level = battery_level, level.isFinite, level >= 0, level <= 1 else {
            return nil
        }
        return "\(Int((level * 100).rounded()))%"
    }

    var formattedAge: String {
        if age_sec < 5 {
            return "たった今"
        } else if age_sec < 60 {
            return "\(age_sec)秒前"
        } else {
            let mins = age_sec / 60
            let rem = age_sec % 60
            return rem > 0 ? "\(mins)分\(rem)秒前" : "\(mins)分前"
        }
    }
}

/// ライブセッション一覧 API レスポンス
struct LiveSessionsResponse: Codable {
    let team_id: String
    let server_time: String
    let poll_interval_sec: Int
    let visibility: String
    let sessions: [LiveRowSession]
}

/// ライブ位置共有の閲覧権限設定
enum LiveTrackingVisibility: String, Codable, CaseIterable, Identifiable {
    case staffOnly = "staff_only"
    case allMembers = "all_members"

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .staffOnly: return "指導者・管理者・マネージャーのみ"
        case .allMembers: return "チームメンバー全員"
        }
    }

    var descriptionText: String {
        switch self {
        case .staffOnly:
            return "オーナー、管理者、マネージャー、および Web コーチのみがライブマップを閲覧できます。"
        case .allMembers:
            return "承認済みの全チームメンバーがライブマップを閲覧できます。"
        }
    }
}
