import Foundation

// MARK: - Analytics View Models

enum LeaderboardSortMode: String, CaseIterable, Identifiable {
    case rawPace = "raw"
    case weightAdjustedPace = "weightAdjusted"
    case wattsPerKg = "wkg"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rawPace: return "生タイム順"
        case .weightAdjustedPace: return "体重補正順"
        case .wattsPerKg: return "W/kg順"
        }
    }
}

struct TeamLeaderboardEntry: Identifiable, Equatable {
    var id: String { workout.id }
    let rank: Int
    let piece: StandardRowingPiece
    let isErg: Bool
    let athleteId: String
    let athleteName: String
    let workout: CloudflareWorkoutRecord
    let rawSplitSec: Double
    let weightKg: Double?
    let adjustedSplitSec: Double?
    let adjustedDurationSec: Double?
    let wattsPerKg: Double?
    let wattPerBpm: Double?
}

struct TeamSessionParticipantEntry: Identifiable, Equatable {
    var id: String { workout.id }
    let rank: Int
    let workout: CloudflareWorkoutRecord
    let deltaSplitSec: Double?
    let deltaDurationSec: Double?
    let weightKg: Double?
    let adjustedSplitSec: Double?
    let wattsPerKg: Double?
    let wattPerBpm: Double?
}

struct TeamManagerSessionGroup: Identifiable, Equatable {
    var id: String { sessionId }
    let sessionId: String
    let date: Date?
    let recordedOn: String
    let format: String
    let entries: [TeamSessionParticipantEntry]
}

struct TeamAthleteSummary: Identifiable, Equatable {
    var id: String { athleteId }
    let athleteId: String
    let displayName: String
    let role: String
    let weightKg: Double?
    let workoutCount: Int
    let ownCount: Int
    let crewLinkedCount: Int
    let totalDistanceM: Double
    let totalDurationSec: TimeInterval
    let ergDistanceM: Double
    let onWaterDistanceM: Double
    let avgSplitSec: Double?
    let avgWatt: Double?
    let avgWattsPerKg: Double?
    let avgWattPerBpm: Double?
    let best2000mErgSplitSec: Double?
}

struct AssignmentMemberProgress: Identifiable, Equatable {
    var id: String { member.id }
    let member: CloudflareUser
    let isCompleted: Bool
    let progressRatio: Double
    let matchedWorkoutsCount: Int
    let accumulatedDistanceM: Double
    let bestWorkout: CloudflareWorkoutRecord?
}

struct AssignmentEvaluation: Identifiable, Equatable {
    var id: String { assignment.id }
    let assignment: TeamAssignment
    let completedCount: Int
    let totalCount: Int
    let memberStatuses: [AssignmentMemberProgress]
}

// MARK: - Analytics Engine

enum TeamWorkoutAnalyticsEngine {
    static let concept2ReferenceWeightKg = 122.47 // 270 lbs
    static let weightExponent = 0.222

    // MARK: - Concept2 Weight Adjustment & Physiological Efficiency

    static func weightAdjustmentFactor(weightKg: Double) -> Double? {
        guard weightKg.isFinite, weightKg >= 20, weightKg <= 250 else { return nil }
        return pow(weightKg / concept2ReferenceWeightKg, weightExponent)
    }

    static func adjustedSplitSec(rawSplitSec: Double, weightKg: Double) -> Double? {
        guard rawSplitSec.isFinite, rawSplitSec > 0, let wf = weightAdjustmentFactor(weightKg: weightKg) else {
            return nil
        }
        return rawSplitSec * wf
    }

    static func adjustedDurationSec(rawDurationSec: Double, weightKg: Double) -> Double? {
        guard rawDurationSec.isFinite, rawDurationSec > 0, let wf = weightAdjustmentFactor(weightKg: weightKg) else {
            return nil
        }
        return rawDurationSec * wf
    }

    static func adjustedDistanceM(rawDistanceM: Double, weightKg: Double) -> Double? {
        guard rawDistanceM.isFinite, rawDistanceM > 0, let wf = weightAdjustmentFactor(weightKg: weightKg), wf > 0 else {
            return nil
        }
        return rawDistanceM / wf
    }

    static func wattsPerKg(watt: Double, weightKg: Double) -> Double? {
        guard watt.isFinite, watt > 0, weightKg.isFinite, weightKg >= 20, weightKg <= 250 else { return nil }
        return watt / weightKg
    }

    static func wattsPerBpm(watt: Double, heartRate: Double) -> Double? {
        guard watt.isFinite, watt > 0, heartRate.isFinite, heartRate > 20, heartRate < 255 else { return nil }
        return watt / heartRate
    }

    static func effectiveWeightKg(for workout: CloudflareWorkoutRecord, members: [CloudflareUser]) -> Double? {
        if let w = workout.effective_weight_kg, w >= 20, w <= 250 { return w }
        if let w = workout.weight_kg, w >= 20, w <= 250 { return w }
        if let w = workout.decodedSummary?.weightKg, w >= 20, w <= 250 { return w }
        if let memberWeight = members.first(where: { $0.id == workout.athlete_id })?.weight_kg,
           memberWeight >= 20, memberWeight <= 250 {
            return memberWeight
        }
        return nil
    }

    // MARK: - Piece Classification

    static func isErgType(_ type: String) -> Bool {
        let t = type.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return t == "erg" || t == "indoor"
    }

    static func isOnWaterType(_ type: String) -> Bool {
        let t = type.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return t == "onwater" || t == "water" || t == "gps" || t == "outdoor"
    }

    static func classifyStandardPiece(_ workout: CloudflareWorkoutRecord) -> StandardRowingPiece? {
        let fmt = workout.format.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let tags = workout.allTags.map { $0.lowercased() }
        if fmt == "interval" || tags.contains("interval") {
            return nil
        }

        let matchDistance: StandardRowingPiece? = {
            guard let dist = workout.distance_m, dist.isFinite, dist > 0 else { return nil }
            if abs(dist - 500) <= 5 { return .m500 }
            if abs(dist - 1000) <= 10 { return .m1000 }
            if abs(dist - 2000) <= 10 { return .m2000 }
            if abs(dist - 5000) <= 15 { return .m5000 }
            if abs(dist - 6000) <= 20 { return .m6000 }
            return nil
        }()

        let matchTime: StandardRowingPiece? = {
            guard let dur = workout.duration_sec, dur.isFinite, dur > 0 else { return nil }
            if abs(dur - 1200) <= 10 { return .min20 }
            if abs(dur - 1800) <= 15 { return .min30 }
            if abs(dur - 3600) <= 30 { return .min60 }
            return nil
        }()

        if fmt == "time" && isErgType(workout.type) {
            return matchTime
        }
        if fmt == "distance" {
            return matchDistance
        }
        return matchDistance ?? matchTime
    }

    // MARK: - Crew Linking Helpers

    static func participatingAthleteIds(for workout: CloudflareWorkoutRecord) -> [String] {
        var out: [String] = []
        var seen = Set<String>()
        if !workout.athlete_id.isEmpty, seen.insert(workout.athlete_id).inserted {
            out.append(workout.athlete_id)
        }
        for memberId in workout.linkedCrewMemberIds where !memberId.isEmpty {
            if seen.insert(memberId).inserted {
                out.append(memberId)
            }
        }
        return out
    }

    static func athleteParticipates(_ workout: CloudflareWorkoutRecord, athleteId: String) -> Bool {
        guard !athleteId.isEmpty else { return true }
        return workout.athlete_id == athleteId || workout.linkedCrewMemberIds.contains(athleteId)
    }

    // MARK: - Personal Records (PR) & Leaderboards

    static func personalRecordIds(in workouts: [CloudflareWorkoutRecord]) -> Set<String> {
        var bestByKey: [String: CloudflareWorkoutRecord] = [:]
        for w in workouts {
            guard let piece = classifyStandardPiece(w),
                  let split = w.split_500m_sec, split.isFinite, split > 0,
                  !w.athlete_id.isEmpty else {
                continue
            }
            let modeKey = isErgType(w.type) ? "erg" : "water"
            let key = "\(w.athlete_id)::\(piece.rawValue)::\(modeKey)"
            if let existing = bestByKey[key], let prevSplit = existing.split_500m_sec {
                if split < prevSplit {
                    bestByKey[key] = w
                }
            } else {
                bestByKey[key] = w
            }
        }
        return Set(bestByKey.values.map(\.id))
    }

    static func leaderboard(
        for piece: StandardRowingPiece,
        typeFilter: TeamWorkoutTypeFilter,
        sortMode: LeaderboardSortMode,
        workouts: [CloudflareWorkoutRecord],
        members: [CloudflareUser]
    ) -> [TeamLeaderboardEntry] {
        var bestPerAthlete: [String: (workout: CloudflareWorkoutRecord, metric: Double, rawSplit: Double, weightKg: Double?, adjSplit: Double?, adjDur: Double?, wkg: Double?, wbpm: Double?)] = [:]

        for w in workouts {
            guard classifyStandardPiece(w) == piece,
                  typeFilter.matches(recordType: w.type),
                  let split = w.split_500m_sec, split.isFinite, split > 0 else {
                continue
            }
            let wKg = effectiveWeightKg(for: w, members: members)
            let isErg = isErgType(w.type)
            let adjSplit = isErg ? wKg.flatMap { adjustedSplitSec(rawSplitSec: split, weightKg: $0) } : nil
            let adjDur = isErg ? w.duration_sec.flatMap { d in wKg.flatMap { adjustedDurationSec(rawDurationSec: d, weightKg: $0) } } : nil
            let wkg = (w.average_watt.flatMap { watt in wKg.flatMap { wattsPerKg(watt: watt, weightKg: $0) } })
            let wbpm = (w.average_watt.flatMap { watt in w.avg_heart_rate.flatMap { wattsPerBpm(watt: watt, heartRate: $0) } })

            let sortScore: Double
            let isHigherBetter: Bool
            switch sortMode {
            case .rawPace:
                sortScore = split
                isHigherBetter = false
            case .weightAdjustedPace:
                guard let adjSplit else { continue }
                sortScore = adjSplit
                isHigherBetter = false
            case .wattsPerKg:
                guard let wkg else { continue }
                sortScore = wkg
                isHigherBetter = true
            }

            let athleteKey = w.athlete_id.isEmpty ? (w.athlete_name ?? w.id) : w.athlete_id
            if let existing = bestPerAthlete[athleteKey] {
                let isBetter = isHigherBetter ? (sortScore > existing.metric) : (sortScore < existing.metric)
                if isBetter {
                    bestPerAthlete[athleteKey] = (w, sortScore, split, wKg, adjSplit, adjDur, wkg, wbpm)
                }
            } else {
                bestPerAthlete[athleteKey] = (w, sortScore, split, wKg, adjSplit, adjDur, wkg, wbpm)
            }
        }

        let sorted = bestPerAthlete.values.sorted { lhs, rhs in
            switch sortMode {
            case .wattsPerKg:
                return lhs.metric > rhs.metric
            case .rawPace, .weightAdjustedPace:
                return lhs.metric < rhs.metric
            }
        }

        return sorted.enumerated().map { idx, item in
            let w = item.workout
            return TeamLeaderboardEntry(
                rank: idx + 1,
                piece: piece,
                isErg: isErgType(w.type),
                athleteId: w.athlete_id,
                athleteName: w.athlete_name ?? members.first(where: { $0.id == w.athlete_id })?.display_name ?? "不明",
                workout: w,
                rawSplitSec: item.rawSplit,
                weightKg: item.weightKg,
                adjustedSplitSec: item.adjSplit,
                adjustedDurationSec: item.adjDur,
                wattsPerKg: item.wkg,
                wattPerBpm: item.wbpm
            )
        }
    }

    // MARK: - Manager Mode Session Grouping

    static func groupManagerSessions(
        workouts: [CloudflareWorkoutRecord],
        members: [CloudflareUser]
    ) -> [TeamManagerSessionGroup] {
        var buckets: [String: [CloudflareWorkoutRecord]] = [:]
        for w in workouts {
            guard let sid = w.resolvedManagerSessionId, !sid.isEmpty else { continue }
            buckets[sid, default: []].append(w)
        }

        let groups: [TeamManagerSessionGroup] = buckets.compactMap { sid, items in
            guard !items.isEmpty else { return nil }
            let ranked = items.sorted { lhs, rhs in
                let ls = (lhs.split_500m_sec ?? 0) > 0 ? (lhs.split_500m_sec ?? 99999) : 99999
                let rs = (rhs.split_500m_sec ?? 0) > 0 ? (rhs.split_500m_sec ?? 99999) : 99999
                if ls != rs { return ls < rs }
                return (lhs.distance_m ?? 0) > (rhs.distance_m ?? 0)
            }
            let leader = ranked[0]
            let leaderSplit = (leader.split_500m_sec ?? 0) > 0 ? leader.split_500m_sec : nil
            let leaderDur = (leader.duration_sec ?? 0) > 0 ? leader.duration_sec : nil

            let entries: [TeamSessionParticipantEntry] = ranked.enumerated().map { idx, w in
                let wKg = effectiveWeightKg(for: w, members: members)
                let adjSplit = isErgType(w.type) ? w.split_500m_sec.flatMap { sp in wKg.flatMap { adjustedSplitSec(rawSplitSec: sp, weightKg: $0) } } : nil
                let wkg = w.average_watt.flatMap { watt in wKg.flatMap { wattsPerKg(watt: watt, weightKg: $0) } }
                let wbpm = w.average_watt.flatMap { watt in w.avg_heart_rate.flatMap { wattsPerBpm(watt: watt, heartRate: $0) } }
                let deltaSplit: Double? = {
                    guard idx > 0, let ls = leaderSplit, let s = w.split_500m_sec, s > 0 else { return idx == 0 ? 0.0 : nil }
                    return s - ls
                }()
                let deltaDur: Double? = {
                    guard idx > 0, let ld = leaderDur, let d = w.duration_sec, d > 0 else { return idx == 0 ? 0.0 : nil }
                    return d - ld
                }()

                return TeamSessionParticipantEntry(
                    rank: idx + 1,
                    workout: w,
                    deltaSplitSec: deltaSplit,
                    deltaDurationSec: deltaDur,
                    weightKg: wKg,
                    adjustedSplitSec: adjSplit,
                    wattsPerKg: wkg,
                    wattPerBpm: wbpm
                )
            }

            let earliestDate = items.compactMap(\.recordedDate).min()
            return TeamManagerSessionGroup(
                sessionId: sid,
                date: earliestDate,
                recordedOn: leader.recorded_on,
                format: leader.format,
                entries: entries
            )
        }

        return groups.sorted { lhs, rhs in
            if let ld = lhs.date, let rd = rhs.date {
                return ld > rd
            }
            return lhs.recordedOn > rhs.recordedOn
        }
    }

    // MARK: - Athlete Summaries (with Crew Participation)

    static func athleteSummaries(
        workouts: [CloudflareWorkoutRecord],
        members: [CloudflareUser]
    ) -> [TeamAthleteSummary] {
        var memberLookup: [String: CloudflareUser] = [:]
        for m in members where m.role != "pending" {
            memberLookup[m.id] = m
        }

        struct Accum {
            var displayName: String
            var role: String
            var weightKg: Double?
            var seenWorkoutIds: Set<String> = []
            var ownCount = 0
            var crewLinkedCount = 0
            var totalDist = 0.0
            var totalDur = 0.0
            var ergDist = 0.0
            var waterDist = 0.0
            var splits: [Double] = []
            var watts: [Double] = []
            var wkgs: [Double] = []
            var wbpms: [Double] = []
            var best2k: Double? = nil
        }

        var map: [String: Accum] = [:]
        for m in members where m.role != "pending" {
            map[m.id] = Accum(displayName: m.display_name, role: m.role, weightKg: m.weight_kg)
        }

        for w in workouts {
            let participants = participatingAthleteIds(for: w)
            let wDist = w.distance_m ?? 0
            let wDur = w.duration_sec ?? 0
            let isErg = isErgType(w.type)
            let isWater = isOnWaterType(w.type)
            let piece = classifyStandardPiece(w)

            for aid in participants {
                let member = memberLookup[aid]
                var acc = map[aid] ?? Accum(
                    displayName: aid == w.athlete_id ? (w.athlete_name ?? "不明") : (member?.display_name ?? "不明"),
                    role: member?.role ?? "athlete",
                    weightKg: member?.weight_kg
                )
                guard acc.seenWorkoutIds.insert(w.id).inserted else { continue }

                if aid == w.athlete_id {
                    acc.ownCount += 1
                } else {
                    acc.crewLinkedCount += 1
                }
                acc.totalDist += wDist
                acc.totalDur += wDur
                if isErg { acc.ergDist += wDist }
                if isWater { acc.waterDist += wDist }

                // スプリット・W/kg・自己記録は本人のエルゴまたは登録レコードを対象にするか、同乗記録も平均ペースに寄与させる
                if let sp = w.split_500m_sec, sp > 0, sp < 1200 {
                    acc.splits.append(sp)
                    if piece == .m2000 && isErg && aid == w.athlete_id {
                        if let prev = acc.best2k {
                            acc.best2k = min(prev, sp)
                        } else {
                            acc.best2k = sp
                        }
                    }
                }
                if aid == w.athlete_id, let watt = w.average_watt, watt > 0 {
                    acc.watts.append(watt)
                    if let weightKg = acc.weightKg ?? w.weight_kg, let wkg = wattsPerKg(watt: watt, weightKg: weightKg) {
                        acc.wkgs.append(wkg)
                    }
                    if let hr = w.avg_heart_rate, let wbpm = wattsPerBpm(watt: watt, heartRate: hr) {
                        acc.wbpms.append(wbpm)
                    }
                }
                map[aid] = acc
            }
        }

        return map.map { aid, acc in
            TeamAthleteSummary(
                athleteId: aid,
                displayName: acc.displayName,
                role: acc.role,
                weightKg: acc.weightKg,
                workoutCount: acc.seenWorkoutIds.count,
                ownCount: acc.ownCount,
                crewLinkedCount: acc.crewLinkedCount,
                totalDistanceM: acc.totalDist,
                totalDurationSec: acc.totalDur,
                ergDistanceM: acc.ergDist,
                onWaterDistanceM: acc.waterDist,
                avgSplitSec: acc.splits.isEmpty ? nil : (acc.splits.reduce(0, +) / Double(acc.splits.count)),
                avgWatt: acc.watts.isEmpty ? nil : (acc.watts.reduce(0, +) / Double(acc.watts.count)),
                avgWattsPerKg: acc.wkgs.isEmpty ? nil : (acc.wkgs.reduce(0, +) / Double(acc.wkgs.count)),
                avgWattPerBpm: acc.wbpms.isEmpty ? nil : (acc.wbpms.reduce(0, +) / Double(acc.wbpms.count)),
                best2000mErgSplitSec: acc.best2k
            )
        }
        .sorted { $0.totalDistanceM > $1.totalDistanceM }
    }

    // MARK: - Assignment Progress Evaluation

    static func evaluateAssignment(
        _ assignment: TeamAssignment,
        members: [CloudflareUser],
        workouts: [CloudflareWorkoutRecord]
    ) -> AssignmentEvaluation {
        let activeMembers = members.filter { $0.role.lowercased() != "pending" }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"
        let startDate = df.date(from: assignment.start_date)
        let dueEndDate = df.date(from: assignment.due_date).map {
            Calendar.current.date(byAdding: .day, value: 1, to: $0) ?? $0.addingTimeInterval(86400)
        }

        let eligibleWorkouts = workouts.filter { w in
            if assignment.workout_mode == "erg" && !isErgType(w.type) { return false }
            if assignment.workout_mode == "onwater" && !isOnWaterType(w.type) { return false }
            guard let recDate = w.recordedDate else { return false }
            if let startDate, recDate < startDate { return false }
            if let dueEndDate, recDate >= dueEndDate { return false }
            return true
        }

        let statuses: [AssignmentMemberProgress] = activeMembers.map { member in
            let matched = eligibleWorkouts.filter { w in
                guard athleteParticipates(w, athleteId: member.id) else { return false }
                if assignment.target_kind == "standard_piece" {
                    guard let pieceKey = assignment.piece_key,
                          let classified = classifyStandardPiece(w) else {
                        return false
                    }
                    return classified.rawValue == pieceKey
                }
                return true
            }

            let dist = matched.reduce(0.0) { $0 + ($1.distance_m ?? 0) }
            let best = matched.min { lhs, rhs in
                let ls = (lhs.split_500m_sec ?? 0) > 0 ? (lhs.split_500m_sec ?? 99999) : 99999
                let rs = (rhs.split_500m_sec ?? 0) > 0 ? (rhs.split_500m_sec ?? 99999) : 99999
                return ls < rs
            }

            let isCompleted: Bool
            let progressRatio: Double
            switch assignment.target_kind {
            case "distance_total":
                let target = max(1.0, assignment.target_value ?? 1.0)
                isCompleted = dist >= target
                progressRatio = min(1.0, dist / target)
            case "workout_count":
                let target = max(1.0, assignment.target_value ?? 1.0)
                isCompleted = Double(matched.count) >= target
                progressRatio = min(1.0, Double(matched.count) / target)
            default: // standard_piece
                isCompleted = !matched.isEmpty
                progressRatio = isCompleted ? 1.0 : 0.0
            }

            return AssignmentMemberProgress(
                member: member,
                isCompleted: isCompleted,
                progressRatio: progressRatio,
                matchedWorkoutsCount: matched.count,
                accumulatedDistanceM: dist,
                bestWorkout: best
            )
        }
        .sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted {
                return lhs.isCompleted && !rhs.isCompleted
            }
            return lhs.progressRatio > rhs.progressRatio
        }

        let completedCount = statuses.filter(\.isCompleted).count
        return AssignmentEvaluation(
            assignment: assignment,
            completedCount: completedCount,
            totalCount: statuses.count,
            memberStatuses: statuses
        )
    }

    // MARK: - Formatting Helpers

    static func formatSplit(_ sec: Double?) -> String {
        guard let sec, sec.isFinite, sec > 0 else { return "-" }
        let tenths = max(0, Int((sec * 10).rounded()))
        let m = tenths / 600
        let s = (tenths % 600) / 10
        let t = tenths % 10
        return String(format: "%d:%02d.%d", m, s, t)
    }

    static func formatDuration(_ sec: Double?) -> String {
        guard let sec, sec.isFinite, sec >= 0 else { return "-" }
        let tenths = max(0, Int((sec * 10).rounded()))
        let h = tenths / 36000
        let m = (tenths % 36000) / 600
        let s = (tenths % 600) / 10
        let t = tenths % 10
        if h > 0 {
            return String(format: "%d:%02d:%02d.%d", h, m, s, t)
        }
        return String(format: "%d:%02d.%d", m, s, t)
    }
}
