import Foundation
import Testing
@testable import RowPilot

struct TeamFeaturesTests {

    private func makeWorkout(
        id: String = UUID().uuidString,
        athleteId: String = "u1",
        athleteName: String = "Taro",
        type: String = "indoor",
        format: String = "distance",
        distanceM: Double? = 2000,
        durationSec: Double? = 400,
        splitSec: Double? = 100.0,
        strokeRate: Double? = 32,
        watt: Double? = 350,
        avgHr: Double? = 175,
        recordedOn: String = "2026-12-01T10:00:00.000Z",
        managerSessionId: String? = nil,
        rpe: Int? = nil,
        tagsJson: String? = nil,
        weightKg: Double? = nil,
        crewMemberIdsJson: String? = nil,
        reviewCount: Int? = 0,
        summaryJson: String? = nil
    ) -> CloudflareWorkoutRecord {
        CloudflareWorkoutRecord(
            id: id,
            athlete_id: athleteId,
            recorded_by_id: athleteId,
            team_id: "team1",
            type: type,
            format: format,
            distance_m: distanceM,
            duration_sec: durationSec,
            split_500m_sec: splitSec,
            stroke_rate: strokeRate,
            boat_type: "1x",
            recorded_on: recordedOn,
            created_at: recordedOn,
            athlete_name: athleteName,
            crew_info: nil,
            average_watt: watt,
            notes: nil,
            calories: nil,
            is_manager_mode: managerSessionId == nil ? 0 : 1,
            summary_json: summaryJson,
            avg_heart_rate: avgHr,
            max_heart_rate: avgHr,
            manager_session_id: managerSessionId,
            rpe: rpe,
            tags_json: tagsJson,
            weight_kg: weightKg,
            effective_weight_kg: weightKg,
            crew_member_ids_json: crewMemberIdsJson,
            review_count: reviewCount,
            comment_count: 0
        )
    }

    @Test func payloadDownsamplingPreservesEndpointsAndGapsAndDerivesSplits() {
        let points: [WorkoutDataPoint] = (0...200).map { i in
            let t = Double(i) * 2.0
            let dist = Double(i) * 10.0 // 0 .. 2000m in 400s
            return WorkoutDataPoint(
                timeOffset: t,
                pace: 100.0 + Double(i % 5),
                spm: 30 + (i % 4),
                power: 320 + (i % 10),
                distance: dist,
                heartRate: 160 + (i % 15)
            )
        }
        let series = WorkoutPayloadBuilder.downsampleSeries(points, maxPoints: 80)
        #expect(series.count <= 80)
        #expect(series.first?.t == 0.0)
        #expect(series.last?.t == 400.0)

        var route: [LocationData] = (0..<250).map { i in
            LocationData(latitude: 35.0 + Double(i) * 0.0001, longitude: 139.0 + Double(i) * 0.0001, isPostGap: i == 123 ? true : nil)
        }
        let downRoute = WorkoutPayloadBuilder.downsampleRoute(route, maxPoints: 100)
        #expect(downRoute.count <= 100)
        #expect(downRoute.contains(where: { $0.gap == true }))
        #expect(downRoute.first != nil)
        #expect(downRoute.last != nil)

        route.removeAll()
        let record = RowingRecord(
            date: Date(),
            duration: 400.0,
            distance: 2000.0,
            averageSPM: 31,
            averageSpeed: 18.0,
            averagePace: 100.0,
            dataPoints: points
        )
        let splits = WorkoutPayloadBuilder.deriveSplits(from: record)
        #expect(splits.count == 4)
        #expect(abs(splits[0].distanceM - 500.0) < 0.5)
        #expect(abs(splits[0].durationSec - 100.0) < 0.5)
        #expect(abs(splits[0].paceSec - 100.0) < 0.5)
    }

    @Test func weightAdjustmentFactorAndPhysiologicalEfficiency() throws {
        let refFactor = try #require(TeamWorkoutAnalyticsEngine.weightAdjustmentFactor(weightKg: 122.47))
        #expect(abs(refFactor - 1.0) < 0.0001)

        // 軽量選手 (70kg) は基準よりファクター < 1 となり補正ペースが速く(小さく)なる
        let lightSplit = try #require(TeamWorkoutAnalyticsEngine.adjustedSplitSec(rawSplitSec: 120.0, weightKg: 70.0))
        #expect(lightSplit < 120.0)
        #expect(lightSplit > 95.0)

        let wkg = try #require(TeamWorkoutAnalyticsEngine.wattsPerKg(watt: 350.0, weightKg: 70.0))
        #expect(abs(wkg - 5.0) < 0.0001)

        let wbpm = try #require(TeamWorkoutAnalyticsEngine.wattsPerBpm(watt: 350.0, heartRate: 175.0))
        #expect(abs(wbpm - 2.0) < 0.0001)

        #expect(TeamWorkoutAnalyticsEngine.weightAdjustmentFactor(weightKg: 10.0) == nil)
    }

    @Test func standardPieceClassificationLeaderboardsAndPRs() {
        let erg2kFast = makeWorkout(id: "e1", athleteId: "u1", athleteName: "A", type: "indoor", format: "distance", distanceM: 2000, durationSec: 390, splitSec: 97.5, watt: 380, weightKg: 75.0)
        let erg2kSlow = makeWorkout(id: "e2", athleteId: "u1", athleteName: "A", type: "indoor", format: "distance", distanceM: 2000, durationSec: 410, splitSec: 102.5, watt: 330, weightKg: 75.0)
        let erg2kOther = makeWorkout(id: "e3", athleteId: "u2", athleteName: "B", type: "indoor", format: "distance", distanceM: 2002, durationSec: 400, splitSec: 99.9, watt: 350, weightKg: 65.0)
        let water2k = makeWorkout(id: "w1", athleteId: "u1", athleteName: "A", type: "outdoor", format: "distance", distanceM: 2000, durationSec: 430, splitSec: 107.5)
        let interval2k = makeWorkout(id: "i1", athleteId: "u1", athleteName: "A", type: "indoor", format: "interval", distanceM: 2000, durationSec: 380, splitSec: 95.0)
        let min20 = makeWorkout(id: "t20", athleteId: "u1", athleteName: "A", type: "indoor", format: "time", distanceM: 5000, durationSec: 1200, splitSec: 120.0)

        #expect(TeamWorkoutAnalyticsEngine.classifyStandardPiece(erg2kFast) == .m2000)
        #expect(TeamWorkoutAnalyticsEngine.classifyStandardPiece(erg2kOther) == .m2000)
        #expect(TeamWorkoutAnalyticsEngine.classifyStandardPiece(water2k) == .m2000)
        #expect(TeamWorkoutAnalyticsEngine.classifyStandardPiece(interval2k) == nil)
        #expect(TeamWorkoutAnalyticsEngine.classifyStandardPiece(min20) == .min20)
        // interval記録でも split_500m_sec > 0 なら一覧表示が "-" ではなくなる
        #expect(interval2k.recordSummaryText.hasSuffix("/1:35.0"))

        let all = [erg2kFast, erg2kSlow, erg2kOther, water2k, interval2k, min20]
        let prs = TeamWorkoutAnalyticsEngine.personalRecordIds(in: all)
        #expect(prs.contains("e1"))
        #expect(!prs.contains("e2"))
        #expect(prs.contains("e3"))
        #expect(prs.contains("w1"))
        #expect(prs.contains("t20"))
        #expect(!prs.contains("i1"))

        let board = TeamWorkoutAnalyticsEngine.leaderboard(
            for: .m2000,
            typeFilter: .erg,
            sortMode: .rawPace,
            workouts: all,
            members: []
        )
        #expect(board.count == 2)
        #expect(board[0].athleteId == "u1")
        #expect(board[0].rank == 1)
        #expect(board[1].athleteId == "u2")
        #expect(board[1].rank == 2)
    }

    @Test func managerSessionGroupingCalculatesDeltas() {
        let s1 = makeWorkout(id: "s1", athleteId: "u2", athleteName: "B", distanceM: 2000, durationSec: 408.0, splitSec: 102.0, managerSessionId: "sess-1")
        let s2 = makeWorkout(id: "s2", athleteId: "u1", athleteName: "A", distanceM: 2000, durationSec: 400.0, splitSec: 100.0, managerSessionId: "sess-1")
        let groups = TeamWorkoutAnalyticsEngine.groupManagerSessions(workouts: [s1, s2], members: [])

        #expect(groups.count == 1)
        #expect(groups[0].entries.count == 2)
        #expect(groups[0].entries[0].workout.athlete_id == "u1")
        #expect(groups[0].entries[0].rank == 1)
        #expect(groups[0].entries[0].deltaSplitSec == 0.0)
        #expect(groups[0].entries[1].workout.athlete_id == "u2")
        #expect(groups[0].entries[1].rank == 2)
        #expect(abs((groups[0].entries[1].deltaSplitSec ?? 0) - 2.0) < 0.001)
        #expect(abs((groups[0].entries[1].deltaDurationSec ?? 0) - 8.0) < 0.001)
    }

    @Test func crewBackwardCompatibilityAndMemberAttribution() throws {
        // memberIds なしの旧JSONをデコードできること
        let legacyJson = #"{"boatType":"2x","members":["Taro","Jiro"]}"#.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(CrewInfo.self, from: legacyJson)
        #expect(decodedLegacy.boatType == .doubleSculls)
        #expect(decodedLegacy.members == ["Taro", "Jiro"])
        #expect(decodedLegacy.linkedAthleteIds.isEmpty)

        let crewWorkout = makeWorkout(
            id: "crew1",
            athleteId: "u1",
            athleteName: "Taro",
            type: "outdoor",
            distanceM: 6000,
            durationSec: 1500,
            splitSec: 125,
            crewMemberIdsJson: #"["u1","u2"]"#
        )
        let members = [
            CloudflareUser(id: "u1", display_name: "Taro", role: "athlete"),
            CloudflareUser(id: "u2", display_name: "Jiro", role: "athlete")
        ]
        let summaries = TeamWorkoutAnalyticsEngine.athleteSummaries(workouts: [crewWorkout], members: members)
        let u1Summary = try #require(summaries.first(where: { $0.athleteId == "u1" }))
        let u2Summary = try #require(summaries.first(where: { $0.athleteId == "u2" }))

        // 登録本人 u1 は重複加算されず 6000m のまま、同乗者 u2 も 6000m をクレジットされる
        #expect(u1Summary.workoutCount == 1)
        #expect(u1Summary.totalDistanceM == 6000)
        #expect(u2Summary.workoutCount == 1)
        #expect(u2Summary.crewLinkedCount == 1)
        #expect(u2Summary.totalDistanceM == 6000)

        var filter = TeamWorkoutFilterState()
        filter.athleteId = "u2"
        #expect(filter.apply(to: [crewWorkout]).count == 1)
    }

    @Test func assignmentEvaluationAndAdvancedFilters() throws {
        let members = [
            CloudflareUser(id: "u1", display_name: "Taro", role: "athlete"),
            CloudflareUser(id: "u2", display_name: "Jiro", role: "athlete")
        ]
        let w1 = makeWorkout(
            id: "w1",
            athleteId: "u1",
            type: "indoor",
            format: "distance",
            distanceM: 2000,
            durationSec: 400,
            splitSec: 100,
            recordedOn: "2026-12-01T12:00:00.000Z",
            rpe: 9,
            tagsJson: #"["TT","Indoor"]"#,
            reviewCount: 1
        )
        let assignment = TeamAssignment(
            id: "a1",
            team_id: "team1",
            title: "2000m TT",
            description: nil,
            target_kind: "standard_piece",
            piece_key: "2000m",
            workout_mode: "erg",
            target_value: nil,
            start_date: "2026-11-30",
            due_date: "2026-12-07",
            created_by_id: "coach1",
            created_by_name: "Coach",
            is_archived: 0,
            created_at: "2026-11-30T00:00:00Z"
        )

        let eval = TeamWorkoutAnalyticsEngine.evaluateAssignment(assignment, members: members, workouts: [w1])
        #expect(eval.totalCount == 2)
        #expect(eval.completedCount == 1)
        let u1St = try #require(eval.memberStatuses.first(where: { $0.member.id == "u1" }))
        let u2St = try #require(eval.memberStatuses.first(where: { $0.member.id == "u2" }))
        #expect(u1St.isCompleted == true)
        #expect(u2St.isCompleted == false)

        var filter = TeamWorkoutFilterState()
        filter.selectedTag = "TT"
        filter.minRPE = 8
        filter.reviewStatus = .reviewedOnly
        filter.standardPiece = .m2000
        #expect(filter.apply(to: [w1]).count == 1)
        filter.reviewStatus = .unreviewedOnly
        #expect(filter.apply(to: [w1]).isEmpty)
    }

    @Test func maxPlanAdminManagerCombinableAndOwnerExcludedMemberLimit() throws {
        let owner = CloudflareUser(id: "owner", display_name: "Owner", role: "owner", entitlement: "max")
        let adminWithShare = CloudflareUser(id: "a1", display_name: "Admin+Mgr", role: "admin", has_manager_share: 1, entitlement: "free")
        let adminOnly = CloudflareUser(id: "a2", display_name: "AdminOnly", role: "admin", has_manager_share: 0, entitlement: "free")
        let sharedMgr = CloudflareUser(id: "m1", display_name: "SharedMgr", role: "manager", has_manager_share: 1, entitlement: "free")
        let personalMgr = CloudflareUser(id: "m2", display_name: "PersonalMgr", role: "manager", has_manager_share: 1, entitlement: "manager")
        let athlete = CloudflareUser(id: "u1", display_name: "Athlete", role: "athlete", entitlement: "free")
        let pending = CloudflareUser(id: "p1", display_name: "Pending", role: "pending", entitlement: "free")

        let members = [owner, adminWithShare, adminOnly, sharedMgr, personalMgr, athlete, pending]

        // オーナーとpendingは除外し、他5名（admin 2 + manager 2 + athlete 1）がメンバー数としてカウントされる
        #expect(TeamDisplayHelper.activeMemberCount(members: members) == 5)
        // 管理者枠は2名
        #expect(TeamDisplayHelper.usedAdminSlots(members: members) == 2)
        // Manager共有枠は adminWithShare + sharedMgr の2枠（personalMgrは個人契約のため枠を消費しない）
        #expect(TeamDisplayHelper.usedManagerSlots(members: members) == 2)
        #expect(adminWithShare.hasManagerShareBenefit == true)
        #expect(adminOnly.hasManagerShareBenefit == false)

        // 水上RowModeの2000m記録（format="time"でも水上なら距離メニューとして2000mに分類される）
        let onWater2k = makeWorkout(
            id: "ow2k",
            athleteId: "u1",
            athleteName: "Athlete",
            type: "outdoor",
            format: "time",
            distanceM: 2002,
            durationSec: 450,
            splitSec: 112.5
        )
        #expect(TeamWorkoutAnalyticsEngine.classifyStandardPiece(onWater2k) == .m2000)
    }
}
