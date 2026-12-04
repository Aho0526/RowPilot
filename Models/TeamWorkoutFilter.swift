import Foundation

enum TeamWorkoutTypeFilter: String, CaseIterable, Identifiable, Equatable {
    case all = ""
    case erg = "erg"
    case onwater = "onwater"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: return "すべて"
        case .erg: return "エルゴ"
        case .onwater: return "水上"
        }
    }

    func matches(recordType: String) -> Bool {
        let normalized = recordType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch self {
        case .all:
            return true
        case .erg:
            return normalized == "erg" || normalized == "indoor"
        case .onwater:
            return normalized == "onwater" || normalized == "water" || normalized == "gps" || normalized == "outdoor"
        }
    }
}

enum TeamWorkoutPeriodFilter: String, CaseIterable, Identifiable, Equatable {
    case all = "all"
    case days7 = "7"
    case days30 = "30"
    case days90 = "90"
    case custom = "custom"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: return "すべて"
        case .days7: return "直近7日"
        case .days30: return "直近30日"
        case .days90: return "直近90日"
        case .custom: return "日付指定"
        }
    }
}

enum TeamWorkoutReviewFilter: String, CaseIterable, Identifiable, Equatable {
    case all = "all"
    case reviewedOnly = "reviewed"
    case unreviewedOnly = "unreviewed"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: return "すべて"
        case .reviewedOnly: return "確認済のみ"
        case .unreviewedOnly: return "未確認のみ"
        }
    }
}

struct TeamWorkoutAthleteOption: Identifiable, Equatable {
    let id: String
    let name: String
}

struct TeamWorkoutFilterState: Equatable {
    var query: String = ""
    var athleteId: String = ""
    var type: TeamWorkoutTypeFilter = .all
    var period: TeamWorkoutPeriodFilter = .all
    var selectedTag: String = ""
    var minRPE: Int? = nil
    var maxRPE: Int? = nil
    var standardPiece: StandardRowingPiece? = nil
    var reviewStatus: TeamWorkoutReviewFilter = .all
    var useCustomFrom: Bool = true
    var customFromDate: Date = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
    var useCustomTo: Bool = true
    var customToDate: Date = Date()

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var activeCount: Int {
        var count = 0
        if !trimmedQuery.isEmpty { count += 1 }
        if !athleteId.isEmpty { count += 1 }
        if type != .all { count += 1 }
        if period != .all { count += 1 }
        if !selectedTag.isEmpty { count += 1 }
        if minRPE != nil || maxRPE != nil { count += 1 }
        if standardPiece != nil { count += 1 }
        if reviewStatus != .all { count += 1 }
        return count
    }

    var isActive: Bool {
        activeCount > 0
    }

    mutating func reset() {
        query = ""
        athleteId = ""
        type = .all
        period = .all
        selectedTag = ""
        minRPE = nil
        maxRPE = nil
        standardPiece = nil
        reviewStatus = .all
        useCustomFrom = true
        customFromDate = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        useCustomTo = true
        customToDate = Date()
    }

    func apply(to workouts: [CloudflareWorkoutRecord]) -> [CloudflareWorkoutRecord] {
        let calendar = Calendar.current
        let q = trimmedQuery.lowercased()

        let rangeBounds: (from: Date?, toExclusive: Date?) = {
            switch period {
            case .all:
                return (nil, nil)
            case .days7:
                let start = calendar.startOfDay(for: Date().addingTimeInterval(-7 * 24 * 60 * 60))
                return (start, nil)
            case .days30:
                let start = calendar.startOfDay(for: Date().addingTimeInterval(-30 * 24 * 60 * 60))
                return (start, nil)
            case .days90:
                let start = calendar.startOfDay(for: Date().addingTimeInterval(-90 * 24 * 60 * 60))
                return (start, nil)
            case .custom:
                let from = useCustomFrom ? calendar.startOfDay(for: customFromDate) : nil
                let toExclusive: Date? = useCustomTo
                    ? calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: customToDate))
                    : nil
                return (from, toExclusive)
            }
        }()

        return workouts.filter { record in
            if !athleteId.isEmpty && !TeamWorkoutAnalyticsEngine.athleteParticipates(record, athleteId: athleteId) {
                return false
            }

            if !type.matches(recordType: record.type) {
                return false
            }

            if !selectedTag.isEmpty && !record.allTags.contains(selectedTag) {
                return false
            }

            if let minRPE {
                guard let rpe = record.resolvedRPE, rpe >= minRPE else { return false }
            }
            if let maxRPE {
                guard let rpe = record.resolvedRPE, rpe <= maxRPE else { return false }
            }

            if let standardPiece {
                guard TeamWorkoutAnalyticsEngine.classifyStandardPiece(record) == standardPiece else {
                    return false
                }
            }

            switch reviewStatus {
            case .all:
                break
            case .reviewedOnly:
                guard (record.review_count ?? 0) > 0 else { return false }
            case .unreviewedOnly:
                guard (record.review_count ?? 0) == 0 else { return false }
            }

            if rangeBounds.from != nil || rangeBounds.toExclusive != nil {
                guard let recordedDate = record.recordedDate else { return false }
                if let from = rangeBounds.from, recordedDate < from {
                    return false
                }
                if let toExclusive = rangeBounds.toExclusive, recordedDate >= toExclusive {
                    return false
                }
            }

            if !q.isEmpty {
                let haystack = ([
                    record.athlete_name ?? "",
                    record.notes ?? "",
                    record.boat_type ?? "",
                    record.format,
                    record.workoutSummary
                ] + record.visibleTags)
                .joined(separator: " ")
                .lowercased()
                if !haystack.contains(q) {
                    return false
                }
            }

            return true
        }
    }

    static func tagOptions(from workouts: [CloudflareWorkoutRecord]) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for preset in RowingTagPreset.allPresets {
            seen.insert(preset)
            out.append(preset)
        }
        for w in workouts {
            for tag in w.visibleTags where seen.insert(tag).inserted {
                out.append(tag)
            }
        }
        return out
    }

    static func athleteOptions(
        members: [CloudflareUser],
        workouts: [CloudflareWorkoutRecord]
    ) -> [TeamWorkoutAthleteOption] {
        var seen = Set<String>()
        var options: [TeamWorkoutAthleteOption] = []

        for member in members where member.role != "pending" {
            if seen.insert(member.id).inserted {
                options.append(TeamWorkoutAthleteOption(id: member.id, name: member.display_name))
            }
        }

        for workout in workouts {
            guard !workout.athlete_id.isEmpty else { continue }
            if seen.insert(workout.athlete_id).inserted {
                options.append(
                    TeamWorkoutAthleteOption(
                        id: workout.athlete_id,
                        name: workout.athlete_name ?? "不明"
                    )
                )
            }
        }

        return options
    }
}
