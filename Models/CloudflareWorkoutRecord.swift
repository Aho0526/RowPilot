import Foundation

struct CloudflareWorkoutRecord: Identifiable, Codable, Equatable {
    var id: String
    var athlete_id: String
    var recorded_by_id: String
    var team_id: String
    var type: String
    var format: String
    var distance_m: Double?
    var duration_sec: Double?
    var split_500m_sec: Double?
    var stroke_rate: Double?
    var boat_type: String?
    var recorded_on: String
    var created_at: String
    var athlete_name: String? // JOINで取得した表示名
    var crew_info: String? // クルー情報 (JSON)
    var average_watt: Double?
    var notes: String?
    var calories: Double?
    var is_manager_mode: Int?
    var summary_json: String?
    var avg_heart_rate: Double?
    var max_heart_rate: Double?
    var manager_session_id: String?
    var rpe: Int?
    var tags_json: String?
    var weight_kg: Double?
    var effective_weight_kg: Double?
    var crew_member_ids_json: String?
    var review_count: Int?
    var comment_count: Int?
    var latest_reviewer_name: String?
    var my_reviewed: Bool?
    var my_stamps: [String]?
    var stamps_summary: TeamFeedbackStampsSummary?

    enum CodingKeys: String, CodingKey {
        case id, athlete_id, recorded_by_id, team_id, type, format
        case distance_m, duration_sec, split_500m_sec, stroke_rate, boat_type
        case recorded_on, created_at, athlete_name, crew_info, average_watt
        case notes, calories, is_manager_mode, summary_json
        case avg_heart_rate, max_heart_rate
        case manager_session_id, rpe, tags_json, weight_kg, effective_weight_kg, crew_member_ids_json
        case review_count, comment_count, latest_reviewer_name, my_reviewed, my_stamps, stamps_summary
    }

    init(
        id: String,
        athlete_id: String,
        recorded_by_id: String,
        team_id: String,
        type: String,
        format: String,
        distance_m: Double? = nil,
        duration_sec: Double? = nil,
        split_500m_sec: Double? = nil,
        stroke_rate: Double? = nil,
        boat_type: String? = nil,
        recorded_on: String,
        created_at: String,
        athlete_name: String? = nil,
        crew_info: String? = nil,
        average_watt: Double? = nil,
        notes: String? = nil,
        calories: Double? = nil,
        is_manager_mode: Int? = nil,
        summary_json: String? = nil,
        avg_heart_rate: Double? = nil,
        max_heart_rate: Double? = nil,
        manager_session_id: String? = nil,
        rpe: Int? = nil,
        tags_json: String? = nil,
        weight_kg: Double? = nil,
        effective_weight_kg: Double? = nil,
        crew_member_ids_json: String? = nil,
        review_count: Int? = nil,
        comment_count: Int? = nil,
        latest_reviewer_name: String? = nil,
        my_reviewed: Bool? = nil,
        my_stamps: [String]? = nil,
        stamps_summary: TeamFeedbackStampsSummary? = nil
    ) {
        self.id = id
        self.athlete_id = athlete_id
        self.recorded_by_id = recorded_by_id
        self.team_id = team_id
        self.type = type
        self.format = format
        self.distance_m = distance_m
        self.duration_sec = duration_sec
        self.split_500m_sec = split_500m_sec
        self.stroke_rate = stroke_rate
        self.boat_type = boat_type
        self.recorded_on = recorded_on
        self.created_at = created_at
        self.athlete_name = athlete_name
        self.crew_info = crew_info
        self.average_watt = average_watt
        self.notes = notes
        self.calories = calories
        self.is_manager_mode = is_manager_mode
        self.summary_json = summary_json
        self.avg_heart_rate = avg_heart_rate
        self.max_heart_rate = max_heart_rate
        self.manager_session_id = manager_session_id
        self.rpe = rpe
        self.tags_json = tags_json
        self.weight_kg = weight_kg
        self.effective_weight_kg = effective_weight_kg
        self.crew_member_ids_json = crew_member_ids_json
        self.review_count = review_count
        self.comment_count = comment_count
        self.latest_reviewer_name = latest_reviewer_name
        self.my_reviewed = my_reviewed
        self.my_stamps = my_stamps
        self.stamps_summary = stamps_summary
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.athlete_id = (try? c.decodeIfPresent(String.self, forKey: .athlete_id)) ?? ""
        self.recorded_by_id = (try? c.decodeIfPresent(String.self, forKey: .recorded_by_id)) ?? ""
        self.team_id = (try? c.decodeIfPresent(String.self, forKey: .team_id)) ?? ""
        self.type = (try? c.decodeIfPresent(String.self, forKey: .type)) ?? "erg"
        self.format = (try? c.decodeIfPresent(String.self, forKey: .format)) ?? "time"
        self.distance_m = try? c.decodeIfPresent(Double.self, forKey: .distance_m)
        self.duration_sec = try? c.decodeIfPresent(Double.self, forKey: .duration_sec)
        self.split_500m_sec = try? c.decodeIfPresent(Double.self, forKey: .split_500m_sec)
        self.stroke_rate = try? c.decodeIfPresent(Double.self, forKey: .stroke_rate)
        self.boat_type = try? c.decodeIfPresent(String.self, forKey: .boat_type)
        self.recorded_on = (try? c.decodeIfPresent(String.self, forKey: .recorded_on)) ?? ""
        self.created_at = (try? c.decodeIfPresent(String.self, forKey: .created_at)) ?? ""
        self.athlete_name = try? c.decodeIfPresent(String.self, forKey: .athlete_name)
        self.crew_info = try? c.decodeIfPresent(String.self, forKey: .crew_info)
        self.average_watt = try? c.decodeIfPresent(Double.self, forKey: .average_watt)
        self.notes = try? c.decodeIfPresent(String.self, forKey: .notes)
        self.calories = try? c.decodeIfPresent(Double.self, forKey: .calories)
        self.is_manager_mode = try? c.decodeIfPresent(Int.self, forKey: .is_manager_mode)
        self.summary_json = try? c.decodeIfPresent(String.self, forKey: .summary_json)
        self.avg_heart_rate = try? c.decodeIfPresent(Double.self, forKey: .avg_heart_rate)
        self.max_heart_rate = try? c.decodeIfPresent(Double.self, forKey: .max_heart_rate)
        self.manager_session_id = try? c.decodeIfPresent(String.self, forKey: .manager_session_id)
        self.rpe = try? c.decodeIfPresent(Int.self, forKey: .rpe)
        self.tags_json = try? c.decodeIfPresent(String.self, forKey: .tags_json)
        self.weight_kg = try? c.decodeIfPresent(Double.self, forKey: .weight_kg)
        self.effective_weight_kg = try? c.decodeIfPresent(Double.self, forKey: .effective_weight_kg)
        self.crew_member_ids_json = try? c.decodeIfPresent(String.self, forKey: .crew_member_ids_json)
        self.review_count = try? c.decodeIfPresent(Int.self, forKey: .review_count)
        self.comment_count = try? c.decodeIfPresent(Int.self, forKey: .comment_count)
        self.latest_reviewer_name = try? c.decodeIfPresent(String.self, forKey: .latest_reviewer_name)
        self.my_reviewed = try? c.decodeIfPresent(Bool.self, forKey: .my_reviewed)
        self.my_stamps = try? c.decodeIfPresent([String].self, forKey: .my_stamps)
        self.stamps_summary = try? c.decodeIfPresent(TeamFeedbackStampsSummary.self, forKey: .stamps_summary)
    }

    var decodedSummary: TeamWorkoutSummaryPayload? {
        guard let summary_json, let data = summary_json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(TeamWorkoutSummaryPayload.self, from: data)
    }

    var decodedCrewInfo: CrewInfo? {
        guard let crew_info, let data = crew_info.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(CrewInfo.self, from: data)
    }

    var resolvedManagerSessionId: String? {
        if let s = manager_session_id?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
            return s
        }
        if let s = decodedSummary?.managerSessionId?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
            return s
        }
        return nil
    }

    var resolvedRPE: Int? {
        rpe ?? decodedSummary?.rpe
    }

    var allTags: [String] {
        if let tags_json,
           let data = tags_json.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            return decoded
        }
        return decodedSummary?.tags ?? []
    }

    var visibleTags: [String] {
        RowingTagPreset.visibleUserTags(from: allTags)
    }

    var linkedCrewMemberIds: [String] {
        if let crew_member_ids_json,
           let data = crew_member_ids_json.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            return decoded
        }
        if let fromSummary = decodedSummary?.crewMemberIds, !fromSummary.isEmpty {
            return fromSummary
        }
        return decodedCrewInfo?.linkedAthleteIds ?? []
    }

    var isManagerModeRecord: Bool {
        (is_manager_mode ?? 0) != 0
    }

    var recordedDate: Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: recorded_on) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: recorded_on)
    }
    
    var formattedDuration: String {
        guard let duration = duration_sec else { return "--:--" }
        let totalTenths = max(0, Int((duration * 10).rounded()))
        let hours = totalTenths / 36000
        let minutes = (totalTenths % 36000) / 600
        let seconds = (totalTenths % 600) / 10
        let tenths = totalTenths % 10
        if hours > 0 {
            return String(format: "%02d:%02d:%02d.%d", hours, minutes, seconds, tenths)
        } else {
            return String(format: "%02d:%02d.%d", minutes, seconds, tenths)
        }
    }
    
    var formattedDistance: String {
        let unit = SettingsManager.shared.settings.distanceUnit
        guard let distance = distance_m else { return "-- \(unit.shortLabel)" }
        switch unit {
        case .meters:
            if distance >= 1000 {
                return String(format: "%.1f km", distance / 1000.0)
            } else if abs(distance.rounded() - distance) > 0.05 {
                return String(format: "%.1f m", distance)
            } else {
                return String(format: "%d m", Int(distance.rounded()))
            }
        case .kilometers, .miles:
            return unit.format(distance)
        }
    }
    
    var formattedSplit: String {
        guard let split = split_500m_sec, split > 0 else { return "--:--.- /500m" }
        let totalTenths = max(0, Int((split * 10).rounded()))
        let minutes = totalTenths / 600
        let seconds = (totalTenths % 600) / 10
        let tenths = totalTenths % 10
        return String(format: "%d:%02d.%d /500m", minutes, seconds, tenths)
    }
    
    // MARK: - Format Helpers for List
    
    var workoutSummary: String {
        switch format.lowercased() {
        case "time":
            if let duration = duration_sec {
                let mins = Int((duration / 60.0).rounded())
                return "\(mins)min"
            }
            return "Time"
        case "distance":
            if let distance = distance_m {
                return "\(Int(distance.rounded()))m"
            }
            return "Distance"
        case "interval":
            return "interval"
        default:
            return format
        }
    }
    
    var formattedDurationShort: String {
        guard let duration = duration_sec else { return "--:--" }
        let totalTenths = max(0, Int((duration * 10).rounded()))
        let hours = totalTenths / 36000
        let minutes = (totalTenths % 36000) / 600
        let seconds = (totalTenths % 600) / 10
        let tenths = totalTenths % 10
        if hours > 0 {
            return String(format: "%d:%02d:%02d.%d", hours, minutes, seconds, tenths)
        } else {
            return String(format: "%d:%02d.%d", minutes, seconds, tenths)
        }
    }
    
    var formattedSplitShort: String {
        guard let split = split_500m_sec, split > 0 else { return "-" }
        let totalTenths = max(0, Int((split * 10).rounded()))
        let minutes = totalTenths / 600
        let seconds = (totalTenths % 600) / 10
        let tenths = totalTenths % 10
        return String(format: "%d:%02d.%d", minutes, seconds, tenths)
    }
    
    var recordSummaryText: String {
        let dist = distance_m.map { "\(Int($0.rounded()))m" } ?? "--m"
        let dur = formattedDurationShort
        let split = (split_500m_sec ?? 0) > 0 ? formattedSplitShort : "-"
        return "\(dist)/\(dur)/\(split)"
    }
}
