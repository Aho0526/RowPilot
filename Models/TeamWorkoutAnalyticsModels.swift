import Foundation

// MARK: - Rich Workout Summary Payloads

struct TeamWorkoutSplitItem: Codable, Equatable, Identifiable {
    var id: Int { index }
    var index: Int
    var label: String?
    var distanceM: Double
    var durationSec: Double
    var paceSec: Double
    var spm: Int?
    var watt: Int?
    var heartRate: Int?
    var isRest: Bool?

    init(
        index: Int,
        label: String? = nil,
        distanceM: Double,
        durationSec: Double,
        paceSec: Double,
        spm: Int? = nil,
        watt: Int? = nil,
        heartRate: Int? = nil,
        isRest: Bool? = nil
    ) {
        self.index = index
        self.label = label
        self.distanceM = distanceM
        self.durationSec = durationSec
        self.paceSec = paceSec
        self.spm = spm
        self.watt = watt
        self.heartRate = heartRate
        self.isRest = isRest
    }
}

struct TeamWorkoutSeriesPoint: Codable, Equatable, Identifiable {
    var id: String { "\(t)_\(d ?? -1)" }
    var t: Double
    var d: Double?
    var p: Double?
    var s: Int?
    var w: Int?
    var hr: Int?

    enum CodingKeys: String, CodingKey {
        case t, d, p, s, w, hr
    }

    init(t: Double, d: Double? = nil, p: Double? = nil, s: Int? = nil, w: Int? = nil, hr: Int? = nil) {
        self.t = t
        self.d = d
        self.p = p
        self.s = s
        self.w = w
        self.hr = hr
    }
}

struct TeamRoutePoint: Codable, Equatable {
    var lat: Double
    var lon: Double
    var gap: Bool?

    init(lat: Double, lon: Double, gap: Bool? = nil) {
        self.lat = lat
        self.lon = lon
        self.gap = gap
    }
}

struct WorkoutWeatherSnapshot: Codable, Equatable {
    var weatherCode: Int
    var label: String
    var temperatureC: Double?
    var precipitationProb: Int?

    init(weatherCode: Int, label: String, temperatureC: Double? = nil, precipitationProb: Int? = nil) {
        self.weatherCode = weatherCode
        self.label = label
        self.temperatureC = temperatureC
        self.precipitationProb = precipitationProb
    }
}

struct WorkoutTideSnapshot: Codable, Equatable {
    var stationId: String
    var stationName: String
    var tideType: String
    var tideLevelCm: Int?
    var phase: String?

    init(stationId: String, stationName: String, tideType: String, tideLevelCm: Int? = nil, phase: String? = nil) {
        self.stationId = stationId
        self.stationName = stationName
        self.tideType = tideType
        self.tideLevelCm = tideLevelCm
        self.phase = phase
    }
}

struct WorkoutExtendedMeta: Codable, Equatable {
    var splits: [TeamWorkoutSplitItem]?
    var weather: WorkoutWeatherSnapshot?
    var tide: WorkoutTideSnapshot?
    var rpe: Int?
    var weightKg: Double?
}

// MARK: - Coaching Feedback & Team Assignments

struct WorkoutFeedbackItem: Codable, Equatable, Identifiable {
    let id: String
    let workout_id: String
    let team_id: String
    let author_kind: String
    let author_id: String
    let author_name: String
    let author_role: String
    let stamp_type: String?
    let comment: String?
    let created_at: String

    var createdDate: Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: created_at) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: created_at)
    }
}

struct TeamFeedbackStampsSummary: Codable, Equatable {
    var reviewed: Int?
    var good: Int?
    var nice_fight: Int?
}

struct TeamAssignment: Codable, Equatable, Identifiable {
    let id: String
    let team_id: String
    let title: String
    let description: String?
    let target_kind: String
    let piece_key: String?
    let workout_mode: String
    let target_value: Double?
    let start_date: String
    let due_date: String
    let created_by_id: String
    let created_by_name: String
    let is_archived: Int?
    let created_at: String
}

// MARK: - Standard Pieces & Rowing Tag Presets

enum StandardRowingPiece: String, CaseIterable, Codable, Identifiable {
    case m500 = "500m"
    case m1000 = "1000m"
    case m2000 = "2000m"
    case m5000 = "5000m"
    case m6000 = "6000m"
    case min20 = "20min"
    case min30 = "30min"
    case min60 = "60min"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var isTimeBased: Bool {
        switch self {
        case .min20, .min30, .min60: return true
        default: return false
        }
    }

    var sortOrder: Int {
        switch self {
        case .m500: return 0
        case .m1000: return 1
        case .m2000: return 2
        case .m5000: return 3
        case .m6000: return 4
        case .min20: return 5
        case .min30: return 6
        case .min60: return 7
        }
    }
}

enum RowingTagPreset {
    static let allPresets: [String] = [
        "UT2", "UT1", "AT", "TR", "AN",
        "TT", "Interval", "Seat Race", "Race",
        "Tech", "朝練", "午後練"
    ]

    static let internalSystemTags: Set<String> = [
        "PracticeMode", "ManagerMode", "Indoor", "distance", "time", "interval", "calories", "justRow"
    ]

    static func visibleUserTags(from rawTags: [String]?) -> [String] {
        guard let rawTags else { return [] }
        return rawTags.filter { !internalSystemTags.contains($0) }
    }

    static func mergePreservingSystemTags(existing: [String]?, editedVisibleTags: [String]) -> [String] {
        let preservedSystem = (existing ?? []).filter { internalSystemTags.contains($0) }
        var seen = Set<String>()
        var result: [String] = []
        for tag in preservedSystem + editedVisibleTags {
            let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            result.append(trimmed)
        }
        return result
    }
}
