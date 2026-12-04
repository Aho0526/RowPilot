import Foundation
import Combine

/// MAXプランのチーム向けに RowMode 計測中の位置情報・計測データを定期送信するマネージャー
@MainActor
final class LiveTrackingManager: ObservableObject {
    @Published private(set) var isSharingActive: Bool = false
    @Published private(set) var lastSentAt: Date? = nil
    @Published private(set) var lastSendSucceeded: Bool = true
    @Published private(set) var lastErrorMessage: String? = nil

    private var currentSessionId: String?
    private var currentSessionStartedAt: Date?
    private var currentTeamId: String?
    private var isPaused: Bool = false
    private var isSessionRunning: Bool = false
    private var suppressedForCurrentSession: Bool = false
    private var serverSuggestedIntervalSec: Int? = nil

    private var payloadProvider: ((_ sessionId: String, _ startedAt: Date, _ status: String) -> LiveRowSessionPayload?)?
    private var sendTimer: Timer?
    private var isSending: Bool = false
    private var currentTimerInterval: TimeInterval = 5.0
    private var cancellables = Set<AnyCancellable>()

    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    init() {
        SettingsManager.shared.$settings
            .receive(on: RunLoop.main)
            .sink { [weak self] settings in
                self?.handleSettingsChanged(settings)
            }
            .store(in: &cancellables)
    }

    deinit {
        sendTimer?.invalidate()
    }

    // MARK: - Eligibility

    /// 現在のユーザーが所属する MAX プラン稼働中チームの ID を返す
    private func eligibleTeamID() -> String? {
        let teamVM = CloudflareTeamViewModel.shared
        guard let team = teamVM.myTeam else { return nil }
        guard let role = teamVM.myRole, !role.isEmpty, role != "pending" else { return nil }
        guard !team.isSuspended else { return nil }
        let effectivePlan = TeamDisplayHelper.effectivePlan(for: team, members: teamVM.members)
        guard SubscriptionPlan.parse(effectivePlan).hasLiveTracking else { return nil }
        return team.id
    }

    var isTeamEligibleForLiveTracking: Bool {
        eligibleTeamID() != nil
    }

    private func desiredIntervalSeconds(isStationary: Bool) -> TimeInterval {
        if isPaused || isStationary {
            return 15.0
        }
        let userSec = SettingsManager.shared.settings.liveTrackingIntervalSec
        let baseSec = userSec == 10 ? 10 : 5
        if let suggested = serverSuggestedIntervalSec, suggested > baseSec {
            return TimeInterval(suggested)
        }
        return TimeInterval(baseSec)
    }

    // MARK: - Lifecycle Hooks

    /// RowMode セッション開始時に呼び出す
    func beginSession(
        startedAt: Date,
        payloadProvider: @escaping (_ sessionId: String, _ startedAt: Date, _ status: String) -> LiveRowSessionPayload?
    ) {
        self.payloadProvider = payloadProvider
        self.isSessionRunning = true
        self.isPaused = false
        self.suppressedForCurrentSession = false
        self.currentSessionId = UUID().uuidString
        self.currentSessionStartedAt = startedAt
        self.serverSuggestedIntervalSec = nil
        self.lastErrorMessage = nil

        activateIfEligible(sendImmediately: true)
    }

    /// RowMode 一時停止 / 再開時に呼び出す
    func setPaused(_ paused: Bool) {
        guard isSessionRunning else { return }
        self.isPaused = paused
        guard isSharingActive else { return }
        rescheduleTimer(interval: desiredIntervalSeconds(isStationary: false))
        Task {
            await sendLatestSnapshotOnce()
        }
    }

    /// RowMode 終了・保存・破棄時に呼び出し、D1 上のセッションデータを即座に削除する
    func endSession() {
        let teamToDelete = currentTeamId
        isSessionRunning = false
        isPaused = false
        suppressedForCurrentSession = false
        payloadProvider = nil
        stopTimerAndClearLocalState()
        currentSessionId = nil
        currentSessionStartedAt = nil

        if let teamID = teamToDelete {
            Task {
                await sendDeleteSession(teamID: teamID)
            }
        }
    }

    /// RowMode 画面上の LIVE インジケーターからユーザーが手動停止した場合
    func stopSharingForCurrentSession(alsoDisableSetting: Bool = false) {
        let teamToDelete = currentTeamId
        suppressedForCurrentSession = true
        stopTimerAndClearLocalState()

        if alsoDisableSetting {
            SettingsManager.shared.settings.liveTrackingEnabled = false
        }
        if let teamID = teamToDelete {
            Task {
                await sendDeleteSession(teamID: teamID)
            }
        }
    }

    // MARK: - Internal Scheduling

    private func handleSettingsChanged(_ settings: UserSettings) {
        guard isSessionRunning else { return }
        if !settings.liveTrackingEnabled {
            if isSharingActive {
                let teamToDelete = currentTeamId
                stopTimerAndClearLocalState()
                if let teamID = teamToDelete {
                    Task {
                        await sendDeleteSession(teamID: teamID)
                    }
                }
            }
        } else if !suppressedForCurrentSession {
            if isSharingActive {
                let targetInterval = desiredIntervalSeconds(isStationary: false)
                if abs(targetInterval - currentTimerInterval) > 0.1 {
                    rescheduleTimer(interval: targetInterval)
                }
            } else {
                activateIfEligible(sendImmediately: true)
            }
        }
    }

    private func activateIfEligible(sendImmediately: Bool) {
        guard isSessionRunning, !suppressedForCurrentSession else { return }
        guard SettingsManager.shared.settings.liveTrackingEnabled else { return }
        guard let teamID = eligibleTeamID() else { return }

        currentTeamId = teamID
        isSharingActive = true
        lastSendSucceeded = true
        rescheduleTimer(interval: desiredIntervalSeconds(isStationary: false))

        if sendImmediately {
            Task {
                await sendLatestSnapshotOnce()
            }
        }
    }

    private func rescheduleTimer(interval: TimeInterval) {
        sendTimer?.invalidate()
        currentTimerInterval = interval
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.sendLatestSnapshotOnce()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        sendTimer = timer
    }

    private func stopTimerAndClearLocalState() {
        sendTimer?.invalidate()
        sendTimer = nil
        isSharingActive = false
        currentTeamId = nil
        lastSentAt = nil
        lastSendSucceeded = true
        lastErrorMessage = nil
    }

    // MARK: - Networking

    private func endpointURL(teamID: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "rowpilot-api.rowpilot-jp.workers.dev"
        let encodedTeam = teamID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? teamID
        components.percentEncodedPath = "/teams/\(encodedTeam)/live-session"
        return components.url
    }

    private func authorizedRequest(for originalRequest: URLRequest) async throws -> (Data, URLResponse) {
        await SubscriptionManager.shared.awaitPendingPlanSync()
        await SubscriptionManager.shared.ensureValidApiToken()

        var request = originalRequest
        let token = SubscriptionManager.shared.apiToken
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

    /// 失敗時は古いデータをキューに残さず破棄し、次回周期で最新状態のみを送る
    private func sendLatestSnapshotOnce() async {
        guard isSharingActive, isSessionRunning else { return }
        guard !isSending else { return }
        guard let teamID = currentTeamId ?? eligibleTeamID(),
              let sessionId = currentSessionId,
              let startedAt = currentSessionStartedAt,
              let provider = payloadProvider else {
            return
        }

        let status = isPaused ? "paused" : "rowing"
        guard let payload = provider(sessionId, startedAt, status) else {
            // GPS 未測位時はスキップして次周期を待つ
            return
        }

        // 停止状態なら更新間隔を自動延長し、動き出したら設定間隔へ戻す
        let isStationary = (payload.speed_kmh ?? 0) < 0.8 && (payload.spm ?? 0) == 0
        let nextInterval = desiredIntervalSeconds(isStationary: isStationary)
        if abs(nextInterval - currentTimerInterval) > 0.1 {
            rescheduleTimer(interval: nextInterval)
        }

        guard let url = endpointURL(teamID: teamID) else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.timeoutInterval = 4.5
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONEncoder().encode(payload)
        } catch {
            return
        }

        isSending = true
        defer { isSending = false }

        do {
            let (data, response) = try await authorizedRequest(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                lastSendSucceeded = false
                return
            }

            if (200...299).contains(httpResponse.statusCode) {
                lastSentAt = Date()
                lastSendSucceeded = true
                lastErrorMessage = nil
                if let decoded = try? JSONDecoder().decode(LiveRowSessionUpdateResponse.self, from: data),
                   let suggested = decoded.next_interval_sec,
                   (5...60).contains(suggested) {
                    serverSuggestedIntervalSec = suggested
                }
            } else if httpResponse.statusCode == 403 || httpResponse.statusCode == 404 {
                // プラン変更・チーム脱退などで利用不可になった場合は送信を停止
                lastSendSucceeded = false
                lastErrorMessage = "ライブ位置共有の権限が確認できませんでした。"
                stopTimerAndClearLocalState()
            } else {
                lastSendSucceeded = false
            }
        } catch {
            // 電波途絶時は失敗フラグのみ立てて次周期の最新データに任せる
            lastSendSucceeded = false
        }
    }

    private func sendDeleteSession(teamID: String) async {
        guard let url = endpointURL(teamID: teamID) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.timeoutInterval = 6.0

        do {
            _ = try await authorizedRequest(for: request)
        } catch {
            // 終了時の削除が電波断で届かなくてもサーバー側 TTL で自動削除される
            print("LiveTrackingManager: DELETE live-session failed: \(error.localizedDescription)")
        }
    }

    static func formatISO8601(_ date: Date) -> String {
        isoFormatter.string(from: date)
    }
}
