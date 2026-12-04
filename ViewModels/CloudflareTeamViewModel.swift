import Foundation
import Combine

private struct LossyDecodableArray<Element: Decodable>: Decodable {
    private struct AnyDecodable: Decodable {}
    let elements: [Element]

    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var decoded: [Element] = []
        while !container.isAtEnd {
            if let element = try? container.decode(Element.self) {
                decoded.append(element)
            } else {
                _ = try? container.decode(AnyDecodable.self)
            }
        }
        self.elements = decoded
    }
}

@MainActor
class CloudflareTeamViewModel: ObservableObject {
    static let shared = CloudflareTeamViewModel()

    @Published var teams: [Team] = []
    @Published var members: [CloudflareUser] = []
    @Published var teamWorkouts: [CloudflareWorkoutRecord] = []
    @Published var assignments: [TeamAssignment] = []
    @Published var hasLoadedTeamWorkouts = false
    @Published var teamWorkoutsLoadFailed = false
    @Published var hasMoreTeamWorkouts = false
    @Published var isLoadingMoreWorkouts = false
    @Published var webCoaches: [WebCoachAccount] = []
    @Published var pendingWebAuthCode: String? = nil
    @Published var isLoading = false
    @Published var errorMessage: String? = nil

    private let workoutPageSize = 500
    private var cancellables = Set<AnyCancellable>()

    private func endpointURL(pathSegments: [String], queryItems: [URLQueryItem] = []) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "rowpilot-api.rowpilot-jp.workers.dev"
        let encodedPath = pathSegments
            .map { $0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? $0 }
            .joined(separator: "/")
        components.percentEncodedPath = "/" + encodedPath
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        return components.url
    }
    
    init() {
        print("▶ init Cloudflare VM")
        NotificationCenter.default.publisher(for: NSNotification.Name("D1TeamPlanSynced"))
            .sink { [weak self] _ in
                Task {
                    await self?.fetchMyTeam()
                }
            }
            .store(in: &cancellables)
    }
    
    @Published var myTeam: Team? = nil
    @Published var myRole: String? = nil
    
    private func ensureValidToken() async -> String {
        await SubscriptionManager.shared.awaitPendingPlanSync()
        await SubscriptionManager.shared.ensureValidApiToken()
        return SubscriptionManager.shared.apiToken
    }

    private func authorizedData(for originalRequest: URLRequest) async throws -> (Data, URLResponse) {
        var request = originalRequest
        let token = await ensureValidToken()
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 401 {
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
    
    /// 旧 `GET /teams`（全チーム公開）はサーバー側で廃止済み(H2)。
    /// 互換のため残し、自分のチームの再取得に委譲する。
    func fetchTeams() async {
        await fetchMyTeam()
    }
    
    func fetchMyTeam() async {
        let userID = SubscriptionManager.shared.myUserRecordId
        guard !userID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard let url = endpointURL(pathSegments: ["users", userID, "team"]) else { return }
        
        let request = URLRequest(url: url)
        
        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse {
                if (200...299).contains(httpResponse.statusCode) {
                    // 返り値が null (所属チームなし) の場合を考慮
                    let responseString = String(data: data, encoding: .utf8) ?? ""
                    if responseString == "null" {
                        clearLocalTeamMembershipState()
                        return
                    }
                    
                    let decodedTeam = try JSONDecoder().decode(Team.self, from: data)
                    self.myTeam = decodedTeam
                    self.myRole = decodedTeam.my_role
                    print("▶ fetchMyTeam Success: \(decodedTeam.name), role: \(self.myRole ?? "unknown")")
                    
                    // アーカイブ猶予期間（30日間）終了後は権限共有を停止する
                    SubscriptionManager.shared.setCloudflareTeamRole(
                        role: self.myRole?.lowercased(),
                        hasManagerShare: decodedTeam.hasMyManagerShare,
                        teamPlan: SubscriptionPlan.parse(decodedTeam.plan),
                        isSuspended: decodedTeam.isSuspended
                    )
                } else if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 || httpResponse.statusCode == 404 {
                    clearLocalTeamMembershipState()
                }
            }
        } catch {
            print("Fetch My Team Error:", error)
            // ネットワークエラー等の場合はキャッシュ状態を維持するため、上書きしない
        }
    }

    private func clearLocalTeamMembershipState() {
        self.myTeam = nil
        self.myRole = nil
        self.members = []
        self.teamWorkouts = []
        self.assignments = []
        self.hasLoadedTeamWorkouts = false
        self.teamWorkoutsLoadFailed = false
        self.hasMoreTeamWorkouts = false
        SubscriptionManager.shared.setCloudflareTeamRole(role: nil, teamPlan: nil, isSuspended: false)
    }

    func deleteAccount() async -> (success: Bool, errorMessage: String?) {
        guard let url = endpointURL(pathSegments: ["users", "me"]) else {
            return (false, "Invalid URL")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                self.myTeam = nil
                self.myRole = nil
                self.members = []
                self.teamWorkouts = []
                self.assignments = []
                self.webCoaches = []
                self.hasLoadedTeamWorkouts = false
                self.teamWorkoutsLoadFailed = false
                self.hasMoreTeamWorkouts = false
                SubscriptionManager.shared.clearLocalAccountDataAfterDeletion()
                return (true, nil)
            } else {
                let errStr = cleanErrorMessage(from: data, fallback: "アカウントの削除に失敗しました。")
                return (false, errStr)
            }
        } catch {
            return (false, error.localizedDescription)
        }
    }
    
    func deleteTeam(teamID: String) async {
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        
        let ownerID = SubscriptionManager.shared.myUserRecordId
        guard let url = endpointURL(
            pathSegments: ["teams"],
            queryItems: [
                URLQueryItem(name: "id", value: teamID),
                URLQueryItem(name: "requester_id", value: ownerID)
            ]
        ) else {
            errorMessage = "Invalid URL"
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        
        do {
            let (data, response) = try await authorizedData(for: request)
            
            if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
                let errStr = cleanErrorMessage(from: data, fallback: "Unknown Error")
                errorMessage = "Delete Error (\(httpResponse.statusCode)): \(errStr)"
                return
            }
            
            self.myTeam = nil
            self.myRole = nil
            self.members = []
            self.teamWorkouts = []
            SubscriptionManager.shared.setCloudflareTeamRole(role: nil, teamPlan: nil, isSuspended: false)
            await fetchTeams()
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }
    
    func updateTeamName(teamID: String, newName: String) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        guard let url = endpointURL(pathSegments: ["teams", teamID]) else {
            errorMessage = "Invalid URL"
            isLoading = false
            return false
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body = [
            "name": newName,
            "requester_id": SubscriptionManager.shared.myUserRecordId
        ]
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            let (data, response) = try await authorizedData(for: request)
            
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchMyTeam()
                isLoading = false
                return true
            } else {
                let errStr = cleanErrorMessage(from: data, fallback: "Unknown Error")
                errorMessage = "Update Team Name Error: \(errStr)"
                isLoading = false
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            isLoading = false
            return false
        }
    }
    
    func createTeam(name: String) async {
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        
        guard let url = endpointURL(pathSegments: ["teams", "create"]) else {
            errorMessage = "Invalid URL"
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let ownerID = SubscriptionManager.shared.myUserRecordId
        guard !ownerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "ユーザー情報の取得中です。少し待ってから再度お試しください。"
            return
        }
        let plan = SubscriptionManager.shared.ownPlan.rawValue
        
        let displayName = SettingsManager.shared.settings.sharingName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !displayName.isEmpty {
            _ = await createUser(
                userID: ownerID,
                displayName: displayName,
                email: nil,
                isGhost: 0,
                entitlement: plan
            )
            errorMessage = nil
        }
        
        let body: [String: Any] = [
            "name": name,
            "plan": plan,
            "owner_id": ownerID
        ]
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: body, options: .prettyPrinted)
            request.httpBody = jsonData
            
            let (data, response) = try await authorizedData(for: request)
            let responseString = String(data: data, encoding: .utf8) ?? ""
            
            if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
                let errStr = cleanErrorMessage(from: data, fallback: responseString)
                errorMessage = errStr
                return
            }
            
            // 作成成功後に再フェッチ
            await fetchTeams()
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }
    
    // MARK: - Users Management
    
    func fetchMembers(teamID: String) async {
        guard let url = endpointURL(pathSegments: ["teams", teamID, "members"]) else { return }
        
        let request = URLRequest(url: url)
        
        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                let decoded = try JSONDecoder().decode([CloudflareUser].self, from: data)
                self.members = decoded
            }
        } catch {
            print("Fetch Members Error:", error)
        }
    }
    
    func createUser(
        userID: String,
        displayName: String,
        email: String?,
        isGhost: Int,
        entitlement: String,
        weightKg: Double? = nil,
        includeWeight: Bool = false
    ) async -> Bool {
        guard let url = endpointURL(pathSegments: ["users"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var body: [String: Any] = [
            "id": userID,
            "display_name": displayName,
            "is_ghost": isGhost,
            "entitlement": entitlement,
            "created_at": Int(Date().timeIntervalSince1970)
        ]
        if let email = email {
            body["email"] = email
        }
        if includeWeight {
            body["weight_kg"] = weightKg as Any? ?? NSNull()
        }
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: body, options: .prettyPrinted)
            request.httpBody = jsonData
            
            let (data, response) = try await authorizedData(for: request)
            let responseString = String(data: data, encoding: .utf8) ?? ""
            
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                return true
            } else {
                let errStr = cleanErrorMessage(from: data, fallback: responseString)
                self.errorMessage = "Create User Error: \(errStr)"
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
    
    func joinTeam(inviteCode: String, userID: String) async -> Bool {
        guard let url = endpointURL(pathSegments: ["teams", "join"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "invite_code": inviteCode,
            "user_id": userID
        ]
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            let (data, response) = try await authorizedData(for: request)
            
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                // ★ fetchMyTeam()を先に呼び、myTeam/myRoleを正しく更新する
                await fetchMyTeam()
                if let team = self.myTeam, self.myRole != "pending" {
                    await fetchMembers(teamID: team.id)
                }
                return true
            } else {
                let errStr = cleanErrorMessage(from: data, fallback: "Unknown Error")
                self.errorMessage = "Join Team Error: \(errStr)"
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
    
    /// チームの最新状態をポーリング（承認待ちユーザーが承認されたかを確認するために使用）
    func refreshMyTeamStatus() async {
        await fetchMyTeam()
        if let team = self.myTeam, myRole != "pending" {
            await fetchMembers(teamID: team.id)
            await fetchTeamWorkouts(teamID: team.id)
            await fetchAssignments(teamID: team.id)
        }
    }
    
    func deleteMember(userID: String, teamID: String, deleteRecords: Bool = false) async -> Bool {
        let requesterId = SubscriptionManager.shared.myUserRecordId
        var queryItems = [URLQueryItem(name: "requester_id", value: requesterId)]
        if deleteRecords {
            queryItems.append(URLQueryItem(name: "delete_records", value: "1"))
        }
        guard let url = endpointURL(pathSegments: ["teams", teamID, "members", userID], queryItems: queryItems) else {
            self.errorMessage = "Invalid URL"
            return false
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        
        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                if userID == SubscriptionManager.shared.myUserRecordId {
                    self.myTeam = nil
                    self.myRole = nil
                    self.members = []
                    self.teamWorkouts = []
                    SubscriptionManager.shared.setCloudflareTeamRole(role: nil, teamPlan: nil, isSuspended: false)
                    NotificationCenter.default.post(name: NSNotification.Name("TeamJoinStatusChanged"), object: nil)
                } else {
                    await fetchMembers(teamID: teamID)
                    if deleteRecords {
                        await fetchTeamWorkouts(teamID: teamID)
                    }
                }
                return true
            } else {
                let errStr = cleanErrorMessage(from: data, fallback: "Unknown Error")
                self.errorMessage = "Delete Member Error: \(errStr)"
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
    
    func leaveTeam(teamID: String) async -> Bool {
        isLoading = true
        defer { isLoading = false }
        let myID = SubscriptionManager.shared.myUserRecordId
        let success = await deleteMember(userID: myID, teamID: teamID, deleteRecords: false)
        if success {
            self.myTeam = nil
            self.myRole = nil
            self.members = []
            self.teamWorkouts = []
            SubscriptionManager.shared.setCloudflareTeamRole(role: nil, teamPlan: nil, isSuspended: false)
            NotificationCenter.default.post(name: NSNotification.Name("TeamJoinStatusChanged"), object: nil)
        }
        return success
    }
    
    func updateMemberRole(userID: String, role: String, hasManagerShare: Bool? = nil, teamID: String) async -> Bool {
        guard let url = endpointURL(pathSegments: ["teams", teamID, "members", userID, "role"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        var body: [String: Any] = [
            "role": role,
            "requester_id": SubscriptionManager.shared.myUserRecordId
        ]
        if let hasManagerShare = hasManagerShare {
            body["has_manager_share"] = hasManagerShare
        }
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchMembers(teamID: teamID)
                return true
            } else {
                let errStr = cleanErrorMessage(from: data, fallback: "Unknown Error")
                self.errorMessage = "Update Role Error: \(errStr)"
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    func transferOwnership(teamID: String, targetUserID: String) async -> Bool {
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil

        guard let url = endpointURL(pathSegments: ["teams", teamID, "transfer-ownership"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: ["target_user_id": targetUserID], options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchMyTeam()
                await fetchMembers(teamID: teamID)
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "オーナー移譲に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    func resetInviteCode(teamID: String) async -> String? {
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil

        guard let url = endpointURL(pathSegments: ["teams", teamID, "reset-invite-code"]) else {
            self.errorMessage = "Invalid URL"
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let newCode = json["invite_code"] as? String {
                await fetchMyTeam()
                return newCode
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "招待コードの再生成に失敗しました。")
                return nil
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return nil
        }
    }

    func resetMemberAuth(teamID: String, userID: String) async -> Bool {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["teams", teamID, "members", userID, "reset-auth"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "端末認証のリセットに失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
    
    // MARK: - Workouts
    
    func fetchTeamWorkouts(teamID: String, reset: Bool = true) async {
        let offset = reset ? 0 : self.teamWorkouts.count
        guard let url = endpointURL(
            pathSegments: ["teams", teamID, "workouts"],
            queryItems: [
                URLQueryItem(name: "limit", value: "\(workoutPageSize)"),
                URLQueryItem(name: "offset", value: "\(offset)")
            ]
        ) else { return }
        
        let request = URLRequest(url: url)
        
        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                let decoded = (try? JSONDecoder().decode(LossyDecodableArray<CloudflareWorkoutRecord>.self, from: data).elements) ?? []
                if reset {
                    self.teamWorkouts = decoded
                } else {
                    let existingIds = Set(self.teamWorkouts.map { $0.id })
                    let appended = decoded.filter { !existingIds.contains($0.id) }
                    self.teamWorkouts.append(contentsOf: appended)
                }
                self.hasLoadedTeamWorkouts = true
                self.teamWorkoutsLoadFailed = false
                self.hasMoreTeamWorkouts = decoded.count >= workoutPageSize
                print("▶ fetchTeamWorkouts Success: loaded \(decoded.count) workouts (total=\(self.teamWorkouts.count))")
            } else {
                self.teamWorkoutsLoadFailed = true
                print("▶ fetchTeamWorkouts Error: HTTP Status mismatch")
            }
        } catch {
            self.teamWorkoutsLoadFailed = true
            print("Fetch Workouts Error:", error)
        }
    }

    func fetchMoreTeamWorkouts(teamID: String) async {
        guard hasMoreTeamWorkouts && !isLoadingMoreWorkouts else { return }
        isLoadingMoreWorkouts = true
        defer { isLoadingMoreWorkouts = false }
        await fetchTeamWorkouts(teamID: teamID, reset: false)
    }
    
    func saveWorkout(_ record: CloudflareWorkoutRecord) async -> Bool {
        guard let url = endpointURL(pathSegments: ["workouts"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        do {
            request.httpBody = try JSONEncoder().encode(record)
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                print("▶ saveWorkout Success")
                return true
            } else {
                let errStr = cleanErrorMessage(from: data, fallback: "Unknown Error")
                self.errorMessage = "Save Workout Error: \(errStr)"
                print("▶ saveWorkout Error: \(errStr)")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            print("▶ saveWorkout Error: \(error)")
            return false
        }
    }

    func deleteWorkout(recordID: String, teamID: String) async -> Bool {
        let requesterId = SubscriptionManager.shared.myUserRecordId
        guard let url = endpointURL(
            pathSegments: ["workouts", recordID],
            queryItems: [URLQueryItem(name: "requester_id", value: requesterId)]
        ) else { return false }
        
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        
        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                print("▶ deleteWorkout Success")
                // 再取得して一覧を更新
                await fetchTeamWorkouts(teamID: teamID)
                return true
            } else {
                let errStr = cleanErrorMessage(from: data, fallback: "Unknown Error")
                self.errorMessage = "Delete Workout Error: \(errStr)"
                print("▶ deleteWorkout Error: \(errStr)")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            print("▶ deleteWorkout Error: \(error)")
            return false
        }
    }

    // MARK: - Web Dashboard & Web Coaches

    func updateTeamSlug(teamID: String, slug: String) async -> Bool {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["teams", teamID, "slug"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: ["slug": slug], options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchMyTeam()
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "チームURLの更新に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    func fetchWebCoaches(teamID: String) async {
        guard let url = endpointURL(pathSegments: ["teams", teamID, "web-coaches"]) else { return }

        let request = URLRequest(url: url)
        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                let decoded = try JSONDecoder().decode([WebCoachAccount].self, from: data)
                self.webCoaches = decoded
            }
        } catch {
            print("Fetch Web Coaches Error:", error)
        }
    }

    func inviteWebCoach(teamID: String, displayName: String, email: String, role: String = "coach") async -> WebCoachInviteResult? {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["teams", teamID, "web-coaches"]) else {
            self.errorMessage = "Invalid URL"
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "display_name": displayName,
            "email": email,
            "role": role
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                let result = try JSONDecoder().decode(WebCoachInviteResult.self, from: data)
                await fetchWebCoaches(teamID: teamID)
                return result
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "Webコーチの招待に失敗しました。")
                return nil
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return nil
        }
    }

    func reinviteWebCoach(teamID: String, coachID: String) async -> WebCoachInviteResult? {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["teams", teamID, "web-coaches", coachID, "reinvite"]) else {
            self.errorMessage = "Invalid URL"
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                return try JSONDecoder().decode(WebCoachInviteResult.self, from: data)
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "再招待に失敗しました。")
                return nil
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return nil
        }
    }

    func deleteWebCoach(teamID: String, coachID: String) async -> Bool {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["teams", teamID, "web-coaches", coachID]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchWebCoaches(teamID: teamID)
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "Webコーチの削除に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    func approveWebSession(code: String) async -> WebAppApprovalResult? {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["web-auth", "app-session", "approve"]) else {
            self.errorMessage = "Invalid URL"
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: ["code": code], options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                return try JSONDecoder().decode(WebAppApprovalResult.self, from: data)
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "Webログインの承認に失敗しました。")
                return nil
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return nil
        }
    }

    // MARK: - Workout Metadata, Feedback & Assignments

    func updateWorkoutMeta(
        workoutID: String,
        teamID: String,
        notes: String?,
        rpe: Int?,
        tags: [String],
        weightKg: Double?,
        crewInfo: CrewInfo? = nil,
        includeCrew: Bool = false
    ) async -> Bool {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["workouts", workoutID, "meta"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var body: [String: Any] = [
            "notes": notes as Any? ?? NSNull(),
            "rpe": rpe as Any? ?? NSNull(),
            "weight_kg": weightKg as Any? ?? NSNull(),
            "tags": tags
        ]
        if includeCrew {
            if let crewInfo,
               let data = try? JSONEncoder().encode(crewInfo),
               let json = String(data: data, encoding: .utf8) {
                body["crew_info"] = json
                body["crew_member_ids"] = crewInfo.linkedAthleteIds
            } else {
                body["crew_info"] = NSNull()
                body["crew_member_ids"] = []
            }
        }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchTeamWorkouts(teamID: teamID)
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "記録の更新に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    private struct FeedbackListResponse: Decodable {
        let items: [WorkoutFeedbackItem]
    }

    func fetchWorkoutFeedback(workoutID: String) async -> [WorkoutFeedbackItem] {
        guard let url = endpointURL(pathSegments: ["workouts", workoutID, "feedback"]) else { return [] }
        do {
            let (data, response) = try await authorizedData(for: URLRequest(url: url))
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                return (try? JSONDecoder().decode(FeedbackListResponse.self, from: data).items) ?? []
            }
        } catch {
            print("Fetch Workout Feedback Error:", error)
        }
        return []
    }

    func postWorkoutFeedback(
        workoutID: String,
        teamID: String,
        stampType: String?,
        comment: String?
    ) async -> Bool {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["workouts", workoutID, "feedback"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var body: [String: Any] = [:]
        if let stampType, !stampType.isEmpty {
            body["stamp_type"] = stampType
        }
        if let comment, !comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body["comment"] = comment
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchTeamWorkouts(teamID: teamID)
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "フィードバックの送信に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    func deleteWorkoutFeedback(workoutID: String, teamID: String, feedbackID: String) async -> Bool {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["workouts", workoutID, "feedback", feedbackID]) else {
            self.errorMessage = "Invalid URL"
            return false
        }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchTeamWorkouts(teamID: teamID)
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "コメントの削除に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    func fetchAssignments(teamID: String, includeArchived: Bool = false) async {
        let query = includeArchived ? [URLQueryItem(name: "include_archived", value: "1")] : []
        guard let url = endpointURL(pathSegments: ["teams", teamID, "assignments"], queryItems: query) else { return }
        do {
            let (data, response) = try await authorizedData(for: URLRequest(url: url))
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                let decoded = (try? JSONDecoder().decode(LossyDecodableArray<TeamAssignment>.self, from: data).elements) ?? []
                self.assignments = decoded
            }
        } catch {
            print("Fetch Assignments Error:", error)
        }
    }

    func createAssignment(
        teamID: String,
        title: String,
        description: String?,
        targetKind: String,
        pieceKey: String?,
        workoutMode: String,
        targetValue: Double?,
        startDate: String,
        dueDate: String
    ) async -> Bool {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["teams", teamID, "assignments"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var body: [String: Any] = [
            "title": title,
            "target_kind": targetKind,
            "workout_mode": workoutMode,
            "start_date": startDate,
            "due_date": dueDate
        ]
        if let description, !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body["description"] = description
        }
        if let pieceKey, !pieceKey.isEmpty {
            body["piece_key"] = pieceKey
        }
        if let targetValue {
            body["target_value"] = targetValue
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchAssignments(teamID: teamID)
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "課題の作成に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    func deleteAssignment(teamID: String, assignmentID: String, archive: Bool = false) async -> Bool {
        errorMessage = nil
        let query = archive ? [URLQueryItem(name: "archive", value: "1")] : []
        guard let url = endpointURL(pathSegments: ["teams", teamID, "assignments", assignmentID], queryItems: query) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchAssignments(teamID: teamID)
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "課題の削除に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }
    
    // MARK: - Live Tracking (MAX)

    func fetchLiveSessions(teamID: String) async -> (response: LiveSessionsResponse?, errorMessage: String?) {
        guard let url = endpointURL(pathSegments: ["teams", teamID, "live-sessions"]) else {
            return (nil, "Invalid URL")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8.0

        do {
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                let decoded = try JSONDecoder().decode(LiveSessionsResponse.self, from: data)
                return (decoded, nil)
            } else {
                let msg = cleanErrorMessage(from: data, fallback: "ライブ位置情報の取得に失敗しました。")
                return (nil, msg)
            }
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    func updateLiveTrackingVisibility(teamID: String, visibility: LiveTrackingVisibility) async -> Bool {
        errorMessage = nil
        guard let url = endpointURL(pathSegments: ["teams", teamID, "live-tracking-settings"]) else {
            self.errorMessage = "Invalid URL"
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = ["visibility": visibility.rawValue]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
            let (data, response) = try await authorizedData(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) {
                await fetchMyTeam()
                return true
            } else {
                self.errorMessage = cleanErrorMessage(from: data, fallback: "閲覧権限の更新に失敗しました。")
                return false
            }
        } catch {
            self.errorMessage = error.localizedDescription
            return false
        }
    }

    private func cleanErrorMessage(from data: Data, fallback: String) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
            if let error = json["error"] as? String, !error.isEmpty {
                return error
            }
            if let message = json["message"] as? String, !message.isEmpty {
                return message
            }
        }
        guard let errStr = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return fallback
        }
        if errStr.lowercased().contains("<!doctype html") || errStr.lowercased().contains("<html") {
            return "不明なエラーが発生しました。しばらく経ってから再度お試しください。"
        }
        if errStr.count > 300 {
            return "不明なエラーが発生しました。(エラーコードまたはメッセージが長すぎます)"
        }
        return errStr
    }
}
