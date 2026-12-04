import Foundation

struct TeamWorkoutSummaryPayload: Codable {
    var averageWatt: Double?
    var averageSPM: Int?
    var calories: Double?
    var averageHeartRate: Int?
    var maxHeartRate: Int?
    var notes: String?
    var intervalDetails: String?
    var isManagerMode: Bool?
    var splits: [TeamWorkoutSplitItem]?
    var series: [TeamWorkoutSeriesPoint]?
    var route: [TeamRoutePoint]?
    var weather: WorkoutWeatherSnapshot?
    var tide: WorkoutTideSnapshot?
    var managerSessionId: String?
    var rpe: Int?
    var tags: [String]?
    var weightKg: Double?
    var crewMemberIds: [String]?
}

struct TeamBatchUploadProgress {
    let total: Int
    let completed: Int
    let succeeded: Int
    let failed: Int
}

struct TeamBatchUploadResult {
    let total: Int
    let succeeded: Int
    let failed: Int
    let failureMessage: String?
}

private struct PendingTeamUploadItem: Codable, Equatable {
    let record: RowingRecord
    let targetAthleteId: String?

    init(record: RowingRecord, targetAthleteId: String?) {
        // グラフ・ルート情報を保ちつつキュー肥大化を防ぐため事前圧縮して保持
        self.record = WorkoutPayloadBuilder.compactRecordForQueue(record)
        self.targetAthleteId = targetAthleteId
    }
}

private struct TeamUploadHistoryStore: Codable {
    var uploadedPairs: Set<String> = [] // "<teamID>::<recordUUID>"
    var proxyServerIdsByLocalId: [String: [String]] = [:]
}

/// チーム向けワークアウト記録のD1アップロード／削除とオフライン再送キューを管理する
class TeamRecordUploader {
    static let shared = TeamRecordUploader()

    private let pendingUploadsKey = "RowPilot_PendingTeamUploads"
    private let pendingDeletesKey = "RowPilot_PendingTeamDeletes"
    private let queueLock = NSLock()
    private var isFlushing = false

    private var storageDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("RowPilot/TeamQueue", isDirectory: true)
    }

    private var pendingUploadsFileURL: URL { storageDirectory.appendingPathComponent("pending_uploads.json") }
    private var pendingDeletesFileURL: URL { storageDirectory.appendingPathComponent("pending_deletes.json") }
    private var uploadHistoryFileURL: URL { storageDirectory.appendingPathComponent("upload_history.json") }

    private var didMigrateUserDefaultsQueue = false

    private func isRetryableHTTPStatus(_ statusCode: Int) -> Bool {
        if statusCode == 401 || statusCode == 408 || statusCode == 429 {
            return true
        }
        return !(400...499).contains(statusCode)
    }

    func isUploaded(recordID: UUID, teamID: String) -> Bool {
        queueLock.lock()
        defer { queueLock.unlock() }
        let history = readHistoryUnlocked()
        return history.uploadedPairs.contains("\(teamID)::\(recordID.uuidString)")
    }

    func clearAllPendingAndUploadedCaches() {
        queueLock.lock()
        defer { queueLock.unlock() }
        writePendingUploadsUnlocked([])
        writePendingDeletesUnlocked([])
        writeHistoryUnlocked(TeamUploadHistoryStore())
        UserDefaults.standard.removeObject(forKey: pendingUploadsKey)
        UserDefaults.standard.removeObject(forKey: pendingDeletesKey)
    }

    private init() {
        migrateLegacyUserDefaultsIfNeeded()
    }

    func uploadIfNeeded(record: RowingRecord) {
        if !SettingsManager.shared.settings.autoUploadToTeam { return }
        // マネージャーの複数台セッション記録は選手を割り当てる前に個人成績として自動送信しない (C1)
        if record.managerSessionId != nil { return }
        uploadToTeam(record: record, targetAthleteId: nil, notifyUser: false)
    }

    // 手動または代理でアップロードを実行する
    func uploadManual(record: RowingRecord, targetAthleteId: String? = nil) {
        uploadToTeam(record: record, targetAthleteId: targetAthleteId, notifyUser: true)
    }

    /// 選択されたローカル記録をまとめてチームへアップロードする
    func uploadRecordsBatch(
        records: [RowingRecord],
        onProgress: @escaping @MainActor (TeamBatchUploadProgress) -> Void
    ) async -> TeamBatchUploadResult {
        guard !records.isEmpty else {
            return TeamBatchUploadResult(total: 0, succeeded: 0, failed: 0, failureMessage: nil)
        }

        let userID = SubscriptionManager.shared.myUserRecordId
        guard !userID.isEmpty else {
            return TeamBatchUploadResult(
                total: records.count,
                succeeded: 0,
                failed: records.count,
                failureMessage: "ユーザーIDを取得できていません。少し待ってから再度お試しください。"
            )
        }

        let teamCheck = await fetchActiveTeamForUpload(userID: userID)
        switch teamCheck {
        case .retryableFailure(let message), .permanentFailure(let message):
            return TeamBatchUploadResult(
                total: records.count,
                succeeded: 0,
                failed: records.count,
                failureMessage: message
            )
        case .success(let team):
            await syncSharingNameIfNeeded(userID: userID)

            var succeeded = 0
            var failed = 0
            var lastErrorMessage: String? = nil

            for (index, record) in records.enumerated() {
                let result = await postWorkoutRecord(
                    record: record,
                    teamID: team.id,
                    userID: userID,
                    targetAthleteId: nil
                )
                switch result {
                case .succeeded:
                    succeeded += 1
                    removePendingUpload(recordID: record.id, targetAthleteId: nil)
                case .retryableFailure(let message), .permanentFailure(let message):
                    failed += 1
                    if let message, !message.isEmpty {
                        lastErrorMessage = message
                    }
                }

                let progress = TeamBatchUploadProgress(
                    total: records.count,
                    completed: index + 1,
                    succeeded: succeeded,
                    failed: failed
                )
                await onProgress(progress)
            }

            return TeamBatchUploadResult(
                total: records.count,
                succeeded: succeeded,
                failed: failed,
                failureMessage: lastErrorMessage
            )
        }
    }

    /// オフライン時に保留されたアップロード・削除を再送する
    func flushPendingOperations() {
        queueLock.lock()
        if isFlushing {
            queueLock.unlock()
            return
        }
        isFlushing = true
        queueLock.unlock()

        Task {
            defer {
                self.queueLock.lock()
                self.isFlushing = false
                self.queueLock.unlock()
            }

            let uploads = loadPendingUploads()
            for item in uploads {
                let outcome = await performUpload(record: item.record, targetAthleteId: item.targetAthleteId, notifyUser: false)
                if outcome == .succeeded || outcome == .permanentFailure {
                    removePendingUpload(recordID: item.record.id, targetAthleteId: item.targetAthleteId)
                }
            }

            let deletes = loadPendingDeletes()
            for idStr in deletes {
                let outcome = await performDelete(recordIDString: idStr)
                if outcome == .succeeded || outcome == .permanentFailure {
                    removePendingDelete(recordIDString: idStr)
                }
            }
        }
    }

    // MARK: - Upload Implementation

    private enum SyncOutcome {
        case succeeded
        case retryableFailure
        case permanentFailure
    }

    private func authorizedData(for originalRequest: URLRequest) async throws -> (Data, URLResponse) {
        await SubscriptionManager.shared.ensureValidApiToken()
        var request = originalRequest
        let token = SubscriptionManager.shared.apiToken
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            let refreshed = await SubscriptionManager.shared.refreshApiToken()
            if refreshed {
                var retryRequest = originalRequest
                let newToken = SubscriptionManager.shared.apiToken
                if !newToken.isEmpty {
                    retryRequest.setValue("Bearer \(newToken)", forHTTPHeaderField: "Authorization")
                }
                return try await URLSession.shared.data(for: retryRequest)
            }
        }
        return (data, response)
    }

    private func uploadToTeam(record: RowingRecord, targetAthleteId: String?, notifyUser: Bool) {
        Task {
            let outcome = await performUpload(record: record, targetAthleteId: targetAthleteId, notifyUser: notifyUser)
            if outcome == .retryableFailure {
                enqueuePendingUpload(record: record, targetAthleteId: targetAthleteId)
            } else if outcome == .succeeded {
                removePendingUpload(recordID: record.id, targetAthleteId: targetAthleteId)
            }
        }
    }

    private enum TeamFetchOutcome {
        case success(Team)
        case retryableFailure(String)
        case permanentFailure(String)
    }

    private enum PostOutcome {
        case succeeded
        case retryableFailure(String?)
        case permanentFailure(String?)
    }

    private func fetchActiveTeamForUpload(userID: String) async -> TeamFetchOutcome {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "rowpilot-api.rowpilot-jp.workers.dev"
        let encodedUser = userID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? userID
        components.percentEncodedPath = "/users/\(encodedUser)/team"
        guard let url = components.url else {
            return .permanentFailure("チーム情報のURLが不正です。")
        }

        do {
            let (data, response) = try await authorizedData(for: URLRequest(url: url))
            guard let httpResponse = response as? HTTPURLResponse else {
                return .retryableFailure("通信レスポンスが取得できませんでした。")
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                let msg = "チーム情報の取得に失敗しました (HTTP \(httpResponse.statusCode))"
                return isRetryableHTTPStatus(httpResponse.statusCode)
                    ? .retryableFailure(msg)
                    : .permanentFailure(msg)
            }

            let responseString = String(data: data, encoding: .utf8) ?? ""
            if responseString == "null" {
                return .permanentFailure("チームに所属していません。")
            }

            let decodedTeam = try JSONDecoder().decode(Team.self, from: data)
            if decodedTeam.my_role == "pending" {
                print("TeamRecordUploader: Membership is pending. Skipping upload.")
                return .permanentFailure("チームへの参加承認待ちのためアップロードできません。")
            }
            if decodedTeam.isSuspended {
                print("TeamRecordUploader: Team is suspended (archived). Skipping upload.")
                return .permanentFailure("チームがアーカイブ中のためアップロードできません。")
            }
            return .success(decodedTeam)
        } catch {
            return .retryableFailure("通信エラーのためチーム情報を取得できませんでした。")
        }
    }

    private func syncSharingNameIfNeeded(userID: String) async {
        let sharingName = SettingsManager.shared.settings.sharingName.trimmingCharacters(in: .whitespacesAndNewlines)
        let weightKg = SettingsManager.shared.settings.bodyWeightKg
        guard (!sharingName.isEmpty || weightKg != nil),
              let userUrl = URL(string: "https://rowpilot-api.rowpilot-jp.workers.dev/users") else {
            return
        }
        var userReq = URLRequest(url: userUrl)
        userReq.httpMethod = "POST"
        userReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var userBody: [String: Any] = [
            "id": userID,
            "display_name": sharingName,
            "is_ghost": 0,
            "entitlement": SubscriptionManager.shared.ownPlan.rawValue,
            "created_at": Int(Date().timeIntervalSince1970)
        ]
        if let weightKg {
            userBody["weight_kg"] = weightKg
        }
        if let userData = try? JSONSerialization.data(withJSONObject: userBody, options: []) {
            userReq.httpBody = userData
            _ = try? await authorizedData(for: userReq)
        }
    }

    func syncUpdatedMetadata(record: RowingRecord) {
        if !SettingsManager.shared.settings.autoUploadToTeam { return }
        if record.managerSessionId != nil { return }
        Task {
            let userID = SubscriptionManager.shared.myUserRecordId
            guard !userID.isEmpty else { return }
            let teamCheck = await fetchActiveTeamForUpload(userID: userID)
            guard case .success(let team) = teamCheck else {
                if case .retryableFailure = teamCheck {
                    enqueuePendingUpload(record: record, targetAthleteId: nil)
                }
                return
            }

            let serverID = record.id.uuidString
            if isUploaded(recordID: record.id, teamID: team.id) {
                let updated = await performMetaUpdate(record: record, serverID: serverID)
                if updated == .succeeded {
                    return
                }
                if updated == .retryableFailure {
                    enqueuePendingUpload(record: record, targetAthleteId: nil)
                    return
                }
            }
            // 未送信またはメタ更新対象外(404等)の場合は通常アップロードへフォールバック
            let outcome = await performUpload(record: record, targetAthleteId: nil, notifyUser: false)
            if outcome == .retryableFailure {
                enqueuePendingUpload(record: record, targetAthleteId: nil)
            } else if outcome == .succeeded {
                removePendingUpload(recordID: record.id, targetAthleteId: nil)
            }
        }
    }

    private func performMetaUpdate(record: RowingRecord, serverID: String) async -> SyncOutcome {
        let encodedId = serverID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? serverID
        guard let url = URL(string: "https://rowpilot-api.rowpilot-jp.workers.dev/workouts/\(encodedId)/meta") else {
            return .permanentFailure
        }
        let resolved = WorkoutShareManager.shared.resolvedRecordForExport(record)
        var body: [String: Any] = [
            "notes": resolved.notes as Any? ?? NSNull(),
            "rpe": resolved.rpe as Any? ?? NSNull(),
            "weight_kg": resolved.weightKg as Any? ?? NSNull(),
            "tags": resolved.tags ?? []
        ]
        if let crewInfo = resolved.crewInfo,
           let crewData = try? JSONEncoder().encode(crewInfo),
           let crewJson = String(data: crewData, encoding: .utf8) {
            body["crew_info"] = crewJson
            body["crew_member_ids"] = crewInfo.linkedAthleteIds
        } else {
            body["crew_info"] = NSNull()
            body["crew_member_ids"] = []
        }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])

        do {
            let (_, response) = try await authorizedData(for: request)
            if let http = response as? HTTPURLResponse {
                if (200...299).contains(http.statusCode) {
                    return .succeeded
                }
                if http.statusCode == 404 {
                    return .permanentFailure
                }
                return isRetryableHTTPStatus(http.statusCode) ? .retryableFailure : .permanentFailure
            }
            return .retryableFailure
        } catch {
            return .retryableFailure
        }
    }

    /// マネージャーセッション全体 (複数PM5) を選手割当ごとにチームへ一括代理アップロードする
    func uploadManagerSessionRecords(
        records: [RowingRecord],
        athleteByRecordID: [UUID: String]
    ) async -> TeamBatchUploadResult {
        let assigned = records.compactMap { rec -> (RowingRecord, String)? in
            guard let targetId = athleteByRecordID[rec.id], !targetId.isEmpty else { return nil }
            return (rec, targetId)
        }
        guard !assigned.isEmpty else {
            return TeamBatchUploadResult(total: 0, succeeded: 0, failed: 0, failureMessage: "割り当てられた選手がありません。")
        }

        let userID = SubscriptionManager.shared.myUserRecordId
        guard !userID.isEmpty else {
            return TeamBatchUploadResult(total: assigned.count, succeeded: 0, failed: assigned.count, failureMessage: "ユーザーIDを取得できていません。")
        }

        let teamCheck = await fetchActiveTeamForUpload(userID: userID)
        switch teamCheck {
        case .retryableFailure(let message), .permanentFailure(let message):
            return TeamBatchUploadResult(total: assigned.count, succeeded: 0, failed: assigned.count, failureMessage: message)
        case .success(let team):
            var succeeded = 0
            var failed = 0
            var lastError: String? = nil
            for (rec, targetId) in assigned {
                let prepared = WorkoutShareManager.shared.prepareManagerRecord(rec)
                let outcome = await postWorkoutRecord(record: prepared, teamID: team.id, userID: userID, targetAthleteId: targetId)
                switch outcome {
                case .succeeded:
                    succeeded += 1
                case .retryableFailure(let msg), .permanentFailure(let msg):
                    failed += 1
                    if let msg, !msg.isEmpty { lastError = msg }
                }
            }
            return TeamBatchUploadResult(total: assigned.count, succeeded: succeeded, failed: failed, failureMessage: lastError)
        }
    }

    private func buildWorkoutPayload(
        record rawRecord: RowingRecord,
        teamID: String,
        userID: String,
        targetAthleteId: String?
    ) -> CloudflareWorkoutRecord {
        let record = WorkoutShareManager.shared.resolvedRecordForExport(rawRecord)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let isIndoor = (record.tags?.contains("Indoor") == true) || record.isManagerMode || (record.pm5SerialNumber != nil)
        let workoutType = isIndoor ? "indoor" : "outdoor"

        let workoutFormat: String = {
            if record.notes?.localizedCaseInsensitiveContains("interval") == true || record.tags?.contains("interval") == true {
                return "interval"
            }
            if record.tags?.contains("distance") == true || record.isDistanceWorkout {
                return "distance"
            }
            if record.tags?.contains("time") == true {
                return "time"
            }
            if record.tags?.contains("calories") == true {
                return "calories"
            }
            if !isIndoor {
                return "justRow"
            }
            return "time"
        }()

        var crewInfoJsonString: String? = nil
        var crewMemberIds: [String] = []
        if let crewInfo = record.crewInfo {
            crewMemberIds = crewInfo.linkedAthleteIds
            if let jsonData = try? JSONEncoder().encode(crewInfo) {
                crewInfoJsonString = String(data: jsonData, encoding: .utf8)
            }
        }
        let crewMemberIdsJsonString: String? = {
            guard !crewMemberIds.isEmpty,
                  let data = try? JSONEncoder().encode(crewMemberIds) else { return nil }
            return String(data: data, encoding: .utf8)
        }()

        let tagsJsonString: String? = {
            guard let tags = record.tags, !tags.isEmpty,
                  let data = try? JSONEncoder().encode(tags) else { return nil }
            return String(data: data, encoding: .utf8)
        }()

        let avgWattValue = record.averageWatt.map { Double($0) }
        let caloriesValue = record.calories.map { Double($0) }
        let avgHeartRateValue: Int? = {
            if let hr = record.averageHeartRate, (1..<255).contains(hr) { return hr }
            return nil
        }()
        let maxHeartRateValue: Int? = {
            if let hr = record.maxHeartRate, (1..<255).contains(hr) { return hr }
            return nil
        }()

        let derivedSplits = WorkoutPayloadBuilder.deriveSplits(from: record)
        let seriesPoints = record.dataPoints.map { WorkoutPayloadBuilder.downsampleSeries($0) }
        let routePoints = record.routePoints.map { WorkoutPayloadBuilder.downsampleRoute($0) }
        let resolvedWeightKg: Double? = {
            if let w = record.weightKg, (20.0...250.0).contains(w) { return w }
            if targetAthleteId == nil || targetAthleteId == userID {
                return SettingsManager.shared.settings.bodyWeightKg
            }
            return nil
        }()
        let sessionIdStr = record.managerSessionId?.uuidString

        let summaryPayload = TeamWorkoutSummaryPayload(
            averageWatt: avgWattValue,
            averageSPM: record.averageSPM > 0 ? record.averageSPM : nil,
            calories: caloriesValue,
            averageHeartRate: avgHeartRateValue,
            maxHeartRate: maxHeartRateValue,
            notes: record.notes,
            intervalDetails: nil,
            isManagerMode: record.isManagerMode,
            splits: derivedSplits.isEmpty ? nil : derivedSplits,
            series: (seriesPoints?.isEmpty == false) ? seriesPoints : nil,
            route: (routePoints?.isEmpty == false) ? routePoints : nil,
            weather: record.weather,
            tide: record.tide,
            managerSessionId: sessionIdStr,
            rpe: record.rpe,
            tags: record.tags,
            weightKg: resolvedWeightKg,
            crewMemberIds: crewMemberIds.isEmpty ? nil : crewMemberIds
        )
        let summaryJsonString = (try? JSONEncoder().encode(summaryPayload)).flatMap { String(data: $0, encoding: .utf8) }

        let safeDistance = record.distance.isFinite && record.distance >= 0 ? record.distance : 0
        let safeDuration = record.duration.isFinite && record.duration >= 0 ? record.duration : 0
        let safePace = record.averagePace.isFinite && record.averagePace >= 0 ? record.averagePace : 0
        let athleteIdToSave = targetAthleteId ?? userID
        let recordIdToSave: String = {
            if let target = targetAthleteId, target != userID {
                return "\(record.id.uuidString)_\(target)"
            }
            return record.id.uuidString
        }()

        return CloudflareWorkoutRecord(
            id: recordIdToSave,
            athlete_id: athleteIdToSave,
            recorded_by_id: userID,
            team_id: teamID,
            type: workoutType,
            format: workoutFormat,
            distance_m: safeDistance,
            duration_sec: safeDuration,
            split_500m_sec: safePace,
            stroke_rate: record.averageSPM > 0 ? Double(record.averageSPM) : nil,
            boat_type: record.crewInfo?.boatType.rawValue ?? "1x",
            recorded_on: formatter.string(from: record.date),
            created_at: formatter.string(from: Date()),
            athlete_name: nil,
            crew_info: crewInfoJsonString,
            average_watt: avgWattValue,
            notes: record.notes,
            calories: caloriesValue,
            is_manager_mode: record.isManagerMode ? 1 : 0,
            summary_json: summaryJsonString,
            avg_heart_rate: avgHeartRateValue.map { Double($0) },
            max_heart_rate: maxHeartRateValue.map { Double($0) },
            manager_session_id: sessionIdStr,
            rpe: record.rpe,
            tags_json: tagsJsonString,
            weight_kg: resolvedWeightKg,
            effective_weight_kg: resolvedWeightKg,
            crew_member_ids_json: crewMemberIdsJsonString
        )
    }

    private func postWorkoutRecord(
        record: RowingRecord,
        teamID: String,
        userID: String,
        targetAthleteId: String?
    ) async -> PostOutcome {
        guard let saveUrl = URL(string: "https://rowpilot-api.rowpilot-jp.workers.dev/workouts") else {
            return .permanentFailure("アップロード先URLが不正です。")
        }

        do {
            let workout = buildWorkoutPayload(
                record: record,
                teamID: teamID,
                userID: userID,
                targetAthleteId: targetAthleteId
            )

            var request = URLRequest(url: saveUrl)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(workout)

            let (saveData, saveResponse) = try await authorizedData(for: request)
            guard let saveHttp = saveResponse as? HTTPURLResponse else {
                return .retryableFailure("通信エラーが発生しました。")
            }

            if (200...299).contains(saveHttp.statusCode) {
                print("TeamRecordUploader: Uploaded workout successfully to Cloudflare D1.")
                recordUploadedMapping(recordID: record.id, teamID: teamID, serverID: workout.id)
                return .succeeded
            }

            let responseString = String(data: saveData, encoding: .utf8) ?? ""
            print("TeamRecordUploader: Failed to upload workout (\(saveHttp.statusCode)). Response: \(responseString)")

            let finalErrorMsg: String
            if let dict = try? JSONSerialization.jsonObject(with: saveData, options: []) as? [String: Any],
               let serverError = dict["error"] as? String {
                finalErrorMsg = "記録の共有に失敗しました: \(serverError)"
            } else {
                finalErrorMsg = "記録の共有に失敗しました"
            }
            return isRetryableHTTPStatus(saveHttp.statusCode)
                ? .retryableFailure(finalErrorMsg)
                : .permanentFailure(finalErrorMsg)
        } catch {
            print("TeamRecordUploader: Error \(error)")
            return .retryableFailure(nil)
        }
    }

    private func performUpload(record: RowingRecord, targetAthleteId: String?, notifyUser: Bool) async -> SyncOutcome {
        let userID = SubscriptionManager.shared.myUserRecordId
        guard !userID.isEmpty else { return .retryableFailure }

        let teamCheck = await fetchActiveTeamForUpload(userID: userID)
        let decodedTeam: Team
        switch teamCheck {
        case .success(let team):
            decodedTeam = team
        case .permanentFailure:
            return .permanentFailure
        case .retryableFailure:
            if notifyUser {
                await MainActor.run {
                    NotificationCenter.default.post(
                        name: NSNotification.Name("TeamWorkoutUploadFailed"),
                        object: nil,
                        userInfo: ["error": "通信エラーのため送信待ちキューに保存しました。オンライン時に自動再送されます。"]
                    )
                }
            }
            return .retryableFailure
        }

        await syncSharingNameIfNeeded(userID: userID)

        let outcome = await postWorkoutRecord(
            record: record,
            teamID: decodedTeam.id,
            userID: userID,
            targetAthleteId: targetAthleteId
        )

        switch outcome {
        case .succeeded:
            if notifyUser {
                await MainActor.run {
                    NotificationCenter.default.post(
                        name: NSNotification.Name("TeamWorkoutUploadSuccess"),
                        object: nil,
                        userInfo: ["message": "記録が正常に共有されました"]
                    )
                }
            }
            return .succeeded
        case .permanentFailure(let message):
            if notifyUser {
                await MainActor.run {
                    NotificationCenter.default.post(
                        name: NSNotification.Name("TeamWorkoutUploadFailed"),
                        object: nil,
                        userInfo: ["error": message ?? "記録の共有に失敗しました"]
                    )
                }
            }
            return .permanentFailure
        case .retryableFailure(let message):
            if notifyUser {
                await MainActor.run {
                    NotificationCenter.default.post(
                        name: NSNotification.Name("TeamWorkoutUploadFailed"),
                        object: nil,
                        userInfo: ["error": message ?? "通信エラーのため送信待ちキューに保存しました。オンライン時に自動再送されます。"]
                    )
                }
            }
            return .retryableFailure
        }
    }

    // D1からワークアウトを削除する
    func deleteFromTeam(recordID: UUID) {
        let rawId = recordID.uuidString
        // オフライン中の未送信アップロードが存在する場合は即座に破棄し、オンライン復帰時の復活を防ぐ
        removePendingUploads(for: recordID)
        let targetServerIDs = popAllMappedServerIDs(for: recordID)
        Task {
            for idString in targetServerIDs {
                let outcome = await performDelete(recordIDString: idString)
                if outcome == .retryableFailure {
                    enqueuePendingDelete(recordIDString: idString)
                } else if outcome == .succeeded {
                    removePendingDelete(recordIDString: idString)
                }
            }
        }
        _ = rawId
    }

    private func performDelete(recordIDString: String) async -> SyncOutcome {
        let requesterId = SubscriptionManager.shared.myUserRecordId
        guard !requesterId.isEmpty else { return .retryableFailure }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "rowpilot-api.rowpilot-jp.workers.dev"
        let encodedId = recordIDString.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? recordIDString
        components.percentEncodedPath = "/workouts/\(encodedId)"
        components.queryItems = [URLQueryItem(name: "requester_id", value: requesterId)]
        guard let url = components.url else { return .permanentFailure }

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse {
                if (200...299).contains(httpResponse.statusCode) {
                    print("TeamRecordUploader: Deleted workout successfully from Cloudflare D1.")
                    return .succeeded
                }
                let responseString = String(data: data, encoding: .utf8) ?? ""
                print("TeamRecordUploader: Failed to delete workout (\(httpResponse.statusCode)). Response: \(responseString)")
                return isRetryableHTTPStatus(httpResponse.statusCode) ? .retryableFailure : .permanentFailure
            }
            return .retryableFailure
        } catch {
            print("TeamRecordUploader: Error deleting workout: \(error)")
            return .retryableFailure
        }
    }

    // MARK: - Pending Queue Persistence (Application Support File Storage)

    private func migrateLegacyUserDefaultsIfNeeded() {
        queueLock.lock()
        defer { queueLock.unlock() }
        guard !didMigrateUserDefaultsQueue else { return }
        didMigrateUserDefaultsQueue = true

        if let data = UserDefaults.standard.data(forKey: pendingUploadsKey),
           let legacyUploads = try? JSONDecoder().decode([PendingTeamUploadItem].self, from: data),
           !legacyUploads.isEmpty {
            var existing = readPendingUploadsUnlocked()
            for item in legacyUploads {
                if !existing.contains(where: { $0.record.id == item.record.id && $0.targetAthleteId == item.targetAthleteId }) {
                    existing.append(PendingTeamUploadItem(record: item.record, targetAthleteId: item.targetAthleteId))
                }
            }
            writePendingUploadsUnlocked(existing)
        }
        UserDefaults.standard.removeObject(forKey: pendingUploadsKey)

        if let legacyDeletes = UserDefaults.standard.stringArray(forKey: pendingDeletesKey), !legacyDeletes.isEmpty {
            var existing = readPendingDeletesUnlocked()
            for idStr in legacyDeletes where !existing.contains(idStr) {
                existing.append(idStr)
            }
            writePendingDeletesUnlocked(existing)
        }
        UserDefaults.standard.removeObject(forKey: pendingDeletesKey)
    }

    private func ensureStorageDirectoryUnlocked() {
        try? FileManager.default.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
    }

    private func readPendingUploadsUnlocked() -> [PendingTeamUploadItem] {
        guard let data = try? Data(contentsOf: pendingUploadsFileURL),
              let items = try? JSONDecoder().decode([PendingTeamUploadItem].self, from: data) else {
            return []
        }
        return items
    }

    private func writePendingUploadsUnlocked(_ items: [PendingTeamUploadItem]) {
        ensureStorageDirectoryUnlocked()
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: pendingUploadsFileURL, options: .atomic)
        }
    }

    private func readPendingDeletesUnlocked() -> [String] {
        guard let data = try? Data(contentsOf: pendingDeletesFileURL),
              let ids = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return ids
    }

    private func writePendingDeletesUnlocked(_ ids: [String]) {
        ensureStorageDirectoryUnlocked()
        if let data = try? JSONEncoder().encode(ids) {
            try? data.write(to: pendingDeletesFileURL, options: .atomic)
        }
    }

    private func readHistoryUnlocked() -> TeamUploadHistoryStore {
        guard let data = try? Data(contentsOf: uploadHistoryFileURL),
              let history = try? JSONDecoder().decode(TeamUploadHistoryStore.self, from: data) else {
            return TeamUploadHistoryStore()
        }
        return history
    }

    private func writeHistoryUnlocked(_ history: TeamUploadHistoryStore) {
        ensureStorageDirectoryUnlocked()
        if let data = try? JSONEncoder().encode(history) {
            try? data.write(to: uploadHistoryFileURL, options: .atomic)
        }
    }

    private func recordUploadedMapping(recordID: UUID, teamID: String, serverID: String) {
        queueLock.lock()
        defer { queueLock.unlock() }
        var history = readHistoryUnlocked()
        history.uploadedPairs.insert("\(teamID)::\(recordID.uuidString)")
        if serverID != recordID.uuidString {
            var mapped = history.proxyServerIdsByLocalId[recordID.uuidString] ?? []
            if !mapped.contains(serverID) {
                mapped.append(serverID)
                history.proxyServerIdsByLocalId[recordID.uuidString] = mapped
            }
        }
        writeHistoryUnlocked(history)
    }

    private func popAllMappedServerIDs(for recordID: UUID) -> [String] {
        queueLock.lock()
        defer { queueLock.unlock() }
        var history = readHistoryUnlocked()
        let rawId = recordID.uuidString
        var ids: [String] = [rawId]
        if let proxyIds = history.proxyServerIdsByLocalId.removeValue(forKey: rawId) {
            for pid in proxyIds where !ids.contains(pid) {
                ids.append(pid)
            }
        }
        history.uploadedPairs = history.uploadedPairs.filter { !$0.hasSuffix("::\(rawId)") }
        writeHistoryUnlocked(history)
        return ids
    }

    private func loadPendingUploads() -> [PendingTeamUploadItem] {
        queueLock.lock()
        defer { queueLock.unlock() }
        return readPendingUploadsUnlocked()
    }

    private func enqueuePendingUpload(record: RowingRecord, targetAthleteId: String?) {
        queueLock.lock()
        defer { queueLock.unlock() }
        var items = readPendingUploadsUnlocked()
        items.removeAll { $0.record.id == record.id && $0.targetAthleteId == targetAthleteId }
        items.append(PendingTeamUploadItem(record: record, targetAthleteId: targetAthleteId))
        writePendingUploadsUnlocked(items)
    }

    private func removePendingUpload(recordID: UUID, targetAthleteId: String?) {
        queueLock.lock()
        defer { queueLock.unlock() }
        var items = readPendingUploadsUnlocked()
        let before = items.count
        items.removeAll { $0.record.id == recordID && $0.targetAthleteId == targetAthleteId }
        if items.count != before {
            writePendingUploadsUnlocked(items)
        }
    }

    private func removePendingUploads(for recordID: UUID) {
        queueLock.lock()
        defer { queueLock.unlock() }
        var items = readPendingUploadsUnlocked()
        let before = items.count
        items.removeAll { $0.record.id == recordID }
        if items.count != before {
            writePendingUploadsUnlocked(items)
        }
    }

    private func loadPendingDeletes() -> [String] {
        queueLock.lock()
        defer { queueLock.unlock() }
        return readPendingDeletesUnlocked()
    }

    private func enqueuePendingDelete(recordIDString: String) {
        queueLock.lock()
        defer { queueLock.unlock() }
        var ids = readPendingDeletesUnlocked()
        if !ids.contains(recordIDString) {
            ids.append(recordIDString)
            writePendingDeletesUnlocked(ids)
        }
    }

    private func removePendingDelete(recordIDString: String) {
        queueLock.lock()
        defer { queueLock.unlock() }
        var ids = readPendingDeletesUnlocked()
        let before = ids.count
        ids.removeAll { $0 == recordIDString }
        if ids.count != before {
            writePendingDeletesUnlocked(ids)
        }
    }
}
