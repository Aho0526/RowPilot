import SwiftUI

struct CloudflareTeamListView: View {
    @EnvironmentObject var app: AppViewModel
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared
    @ObservedObject private var subManager = SubscriptionManager.shared

    @State private var teamToLeave: Team?
    @State private var showLeaveConfirm = false
    @State private var showCreateAlert = false
    @State private var newTeamName = ""
    @State private var showUpgradeRequiredAlert = false
    @State private var showSubscriptionSheet = false

    // Polling
    @State private var pollingTimer: Timer?
    @State private var previousRole: String? = nil
    @State private var showApprovedBanner = false

    // Error
    @State private var showErrorAlert = false

    // Sheets & Filter
    @State private var showAdvancedSettingsSheet = false
    @State private var showBatchUploadSheet = false
    @State private var showFilterSheet = false
    @State private var showWebApproveSheet = false
    @State private var workoutFilter = TeamWorkoutFilterState()

    private var isAdminOrOwner: Bool {
        viewModel.myRole == "owner" || viewModel.myRole == "admin"
    }

    private var filteredWorkouts: [CloudflareWorkoutRecord] {
        workoutFilter.apply(to: viewModel.teamWorkouts)
    }

    private var personalRecordIDs: Set<String> {
        TeamWorkoutAnalyticsEngine.personalRecordIds(in: viewModel.teamWorkouts)
    }

    private var sessionGroupCount: Int {
        TeamWorkoutAnalyticsEngine.groupManagerSessions(
            workouts: viewModel.teamWorkouts,
            members: viewModel.members
        ).count
    }

    private var athleteOptions: [TeamWorkoutAthleteOption] {
        TeamWorkoutFilterState.athleteOptions(
            members: viewModel.members,
            workouts: viewModel.teamWorkouts
        )
    }

    private var unuploadedLocalRecordsCount: Int {
        guard let team = viewModel.myTeam,
              viewModel.hasLoadedTeamWorkouts,
              !viewModel.teamWorkoutsLoadFailed else {
            return 0
        }
        let uploadedIds = Set(viewModel.teamWorkouts.map { $0.id })
        let myId = subManager.myUserRecordId
        return app.recordManager.records.filter { record in
            guard record.managerSessionId == nil else { return false }
            guard !app.recordManager.isExternalImport(recordID: record.id) else { return false }
            if TeamRecordUploader.shared.isUploaded(recordID: record.id, teamID: team.id) { return false }
            let rawId = record.id.uuidString
            if uploadedIds.contains(rawId) { return false }
            if !myId.isEmpty && uploadedIds.contains("\(rawId)_\(myId)") { return false }
            return true
        }.count
    }

    var body: some View {
        teamAlertsContent
            .environmentObject(viewModel)
            .sheet(isPresented: $showSubscriptionSheet) {
                SubscriptionView()
            }
            .sheet(isPresented: $showAdvancedSettingsSheet) {
                TeamAdvancedSettingsSheet()
            }
            .sheet(isPresented: $showWebApproveSheet) {
                WebLoginApproveSheet(initialCode: nil)
            }
            .sheet(isPresented: $showBatchUploadSheet) {
                if let team = viewModel.myTeam {
                    TeamBatchUploadSheet(team: team)
                        .environmentObject(app)
                }
            }
            .sheet(isPresented: $showFilterSheet) {
                TeamWorkoutFilterSheet(
                    filter: $workoutFilter,
                    athleteOptions: athleteOptions,
                    allWorkouts: viewModel.teamWorkouts
                )
            }
    }

    private var navigationConfiguredContent: some View {
        mainContent
            .navigationTitle("チーム管理".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    trailingToolbarButtons
                }
            }
            .task { await initialLoad() }
            .onDisappear { stopApprovalPolling() }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("TeamJoinStatusChanged"))) { _ in
                Task { await viewModel.refreshMyTeamStatus() }
            }
            .onChange(of: viewModel.myRole) { _, newRole in handleRoleChange(newRole: newRole) }
            .onChange(of: viewModel.errorMessage) { _, error in
                if error != nil && !showAdvancedSettingsSheet {
                    showErrorAlert = true
                }
            }
    }

    @ViewBuilder
    private var trailingToolbarButtons: some View {
        HStack(spacing: 14) {
            Button(action: { Task { await viewModel.refreshMyTeamStatus() } }) {
                Image(systemName: "arrow.clockwise")
                    .foregroundColor(Theme.accent)
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel("更新")

            if viewModel.myTeam != nil && viewModel.myRole != "pending" && isAdminOrOwner {
                let pendingCount = viewModel.members.filter { $0.role == "pending" }.count
                Button(action: { showAdvancedSettingsSheet = true }) {
                    Image(systemName: "gearshape.fill")
                        .foregroundColor(Theme.accent)
                        .frame(width: 28, height: 28)
                        .overlay(alignment: .topTrailing) {
                            if pendingCount > 0 {
                                Text("\(pendingCount)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(Color.red)
                                    .clipShape(Capsule())
                                    .offset(x: 4, y: -3)
                            }
                        }
                }
                .accessibilityLabel("高度な設定")
            }
        }
    }

    private var teamAlertsContent: some View {
        navigationConfiguredContent
            .alert("エラー", isPresented: $showErrorAlert) {
                Button("OK", role: .cancel) { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "不明なエラーが発生しました")
            }
            .alert("チームからの脱退", isPresented: $showLeaveConfirm, presenting: teamToLeave) { team in
                Button("脱退する", role: .destructive) {
                    Task {
                        _ = await viewModel.leaveTeam(teamID: team.id)
                    }
                }
                Button("キャンセル", role: .cancel) {}
            } message: { team in
                Text("チーム「\(team.name)」から脱退しますか？")
            }
            .alert("チーム作成", isPresented: $showCreateAlert) {
                TextField("チーム名を入力", text: $newTeamName)
                Button("作成") { handleCreateTeam() }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("作成するチームの名前を入力してください。")
            }
            .alert("チーム作成にはプランのアップグレードが必要です", isPresented: $showUpgradeRequiredAlert) {
                Button("プランを確認する") {
                    showSubscriptionSheet = true
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("チームの作成・管理機能を利用するには、TeamプランまたはMAXプランへのご加入が必要です。")
            }
    }

    // MARK: - Main Content

    private var mainContent: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    if viewModel.myTeam == nil {
                        headerSection
                    }
                    teamStateContent
                    if showApprovedBanner {
                        approvedBanner
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .refreshable { await viewModel.refreshMyTeamStatus() }
            .animation(.spring(response: 0.4), value: viewModel.myRole)
        }
    }

    @ViewBuilder
    private var teamStateContent: some View {
        if viewModel.isLoading && viewModel.myTeam == nil {
            ProgressView()
                .scaleEffect(1.5)
                .tint(Theme.accent)
                .padding(.top, 50)
        } else if let team = viewModel.myTeam {
            if viewModel.myRole == "pending" {
                pendingDashboard(team: team)
            } else {
                myTeamDashboard(team: team)
                    .onAppear {
                        Task {
                            await viewModel.fetchMembers(teamID: team.id)
                            await viewModel.fetchTeamWorkouts(teamID: team.id)
                            await viewModel.fetchAssignments(teamID: team.id)
                        }
                    }
            }
        } else {
            createTeamSection
        }
    }

    // MARK: - Action Handlers

    private func handleCreateTeam() {
        guard subManager.ownPlan.hasTeamFeature else {
            showUpgradeRequiredAlert = true
            return
        }
        let name = newTeamName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        Task {
            await viewModel.createTeam(name: name)
            await viewModel.fetchMyTeam()
        }
    }

    private func handleRoleChange(newRole: String?) {
        if newRole != "pending" {
            stopApprovalPolling()
        }
        if previousRole == "pending" && newRole != nil && newRole != "pending" {
            withAnimation(.spring(response: 0.5)) { showApprovedBanner = true }
            Task {
                if let team = viewModel.myTeam {
                    await viewModel.fetchMembers(teamID: team.id)
                    await viewModel.fetchTeamWorkouts(teamID: team.id)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                withAnimation { showApprovedBanner = false }
            }
        }
        previousRole = newRole
    }

    // MARK: - Polling

    private func initialLoad() async {
        await viewModel.fetchMyTeam()
        previousRole = viewModel.myRole
        if viewModel.myRole == "pending" {
            startApprovalPolling()
        } else if let team = viewModel.myTeam {
            await viewModel.fetchMembers(teamID: team.id)
            await viewModel.fetchTeamWorkouts(teamID: team.id)
            await viewModel.fetchAssignments(teamID: team.id)
        }
    }

    private func startApprovalPolling() {
        stopApprovalPolling()
        pollingTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { _ in
            Task { @MainActor in
                await viewModel.fetchMyTeam()
            }
        }
    }

    private func stopApprovalPolling() {
        pollingTimer?.invalidate()
        pollingTimer = nil
    }

    // MARK: - Approved Banner

    private var approvedBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.title3)
                .foregroundColor(.green)
            VStack(alignment: .leading, spacing: 2) {
                Text("チーム参加が承認されました！")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                Text("チームダッシュボードが利用できます")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))
            }
            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.green.opacity(0.2))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.green.opacity(0.4), lineWidth: 1)
                )
        )
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.3.fill")
                .font(.system(size: 56))
                .foregroundStyle(Theme.primaryGradient)
                .padding(.top, 24)

            Text("チームダッシュボード")
                .font(.title2)
                .fontWeight(.black)
                .foregroundColor(.white)

            Text("あなたのチームとメンバーを管理します")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Create Team Section

    private var createTeamSection: some View {
        VStack(spacing: 24) {
            VStack(spacing: 12) {
                Image(systemName: "shield.righthalf.filled")
                    .font(.system(size: 60))
                    .foregroundColor(Theme.accent)
                    .shadow(color: Theme.accent.opacity(0.5), radius: 10)

                Text("チームが見つかりません")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(Theme.textMain)

                Text("D1データベースにあなたのチームが登録されていません。\n新しいチームを作成してメンバーを招待しましょう！")
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding(.top, 20)

            if subManager.ownPlan.hasTeamFeature {
                Button(action: { newTeamName = ""; showCreateAlert = true }) {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("チームを新規作成").fontWeight(.bold)
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Theme.primaryGradient)
                    .cornerRadius(16)
                    .shadow(color: Theme.accent.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .padding(.horizontal, 20)
            } else {
                Button(action: { showUpgradeRequiredAlert = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "crown.fill")
                            .foregroundColor(.yellow)
                        Text("チーム機能を開放する (Team / MAX)").fontWeight(.bold)
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "10B981"), Color(hex: "065F46")],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                    .shadow(color: Color.green.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .padding(.horizontal, 20)
            }
        }
        .padding(24)
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.1, cornerRadius: 24)
    }

    // MARK: - My Team Dashboard

    private func myTeamDashboard(team: Team) -> some View {
        VStack(spacing: 20) {
            if let scheduledDeletion = team.scheduled_for_deletion_at,
               (viewModel.myRole == "owner" || viewModel.myRole == "admin" || viewModel.myRole == "manager") {
                archiveWarningBanner(team: team, scheduledDeletion: scheduledDeletion)
            }

            if let membersScheduledDeletion = team.members_scheduled_for_deletion_at,
               (viewModel.myRole == "owner" || viewModel.myRole == "admin" || viewModel.myRole == "manager") {
                memberLimitWarningBanner(team: team, membersScheduledDeletion: membersScheduledDeletion)
            }

            teamSummaryCard(team: team)
            liveTrackingBannerCard(team: team)
            teamToolsGridCard
            batchUploadCard(team: team)
            recordFeedSection

            if viewModel.myRole != "owner" && viewModel.myRole != nil && viewModel.myRole != "pending" {
                leaveButton(team: team)
            }
        }
    }

    @ViewBuilder
    private func archiveWarningBanner(team: Team, scheduledDeletion: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if team.isSuspended {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                        .font(.title2)
                    Text("【重要】チームのアーカイブ中")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                Text("猶予期間が終了したため、現在チームはアーカイブ（閲覧のみ）されています。新規の練習記録や管理操作を行うには、プランの継続（再登録）が必要です。")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.8))

                if let formattedDate = formatISO8601Date(scheduledDeletion) {
                    Text("アーカイブ開始日: \(formattedDate)")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.red)
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                        .font(.title2)
                    Text("【重要】チームのアーカイブ猶予期間中")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                Text("サブスクリプションの変更により、現在チームはアーカイブ猶予期間に入っています。期間中は通常通り記録や操作を行えますが、期限を過ぎるとアーカイブ状態（閲覧のみ）となります。")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.8))

                if let graceDate = team.gracePeriodEndDate {
                    Text("アーカイブ開始予定日: \(formatDate(graceDate))")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.orange)
                }
            }
        }
        .padding()
        .background(team.isSuspended ? Color.red.opacity(0.15) : Color.orange.opacity(0.15))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(team.isSuspended ? Color.red.opacity(0.4) : Color.orange.opacity(0.4), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func memberLimitWarningBanner(team: Team, membersScheduledDeletion: String) -> some View {
        let owner = viewModel.members.first(where: { $0.role == "owner" })
        let targetPlan = owner?.entitlement ?? team.plan
        let targetLimit = TeamDisplayHelper.memberLimit(for: targetPlan)
        let activeCount = TeamDisplayHelper.activeMemberCount(members: viewModel.members)
        let isOverLimit = !viewModel.members.isEmpty && activeCount > targetLimit

        if isOverLimit {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                        .font(.title2)
                    Text("【警告】チームメンバー超過")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                Text("移行先プランの上限人数（\(targetLimit)名）を超えています。期限までに手動でメンバーを削減してください。")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.8))

                if let formattedDate = formatISO8601Date(membersScheduledDeletion) {
                    Text("自動削減実行日: \(formattedDate)\n期日を過ぎると、後から追加されたメンバーが自動的に削除されます。")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.red)
                }
            }
            .padding()
            .background(Color.red.opacity(0.15))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.red.opacity(0.4), lineWidth: 1)
            )
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.yellow)
                        .font(.title2)
                    Text("【注意】プラン移行の猶予期間中")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                Text("ダウングレード移行の猶予期間に入っています。移行後は追加可能人数・マネージャー共有枠の減少があります。")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.8))

                if let formattedDate = formatISO8601Date(membersScheduledDeletion) {
                    Text("移行完了日: \(formattedDate)\nまでに再度元のプランに復帰すれば、移行はキャンセルされます。")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.yellow)
                }
            }
            .padding()
            .background(Color.yellow.opacity(0.15))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.yellow.opacity(0.4), lineWidth: 1)
            )
        }
    }

    private func leaveButton(team: Team) -> some View {
        Button(role: .destructive) {
            teamToLeave = team
            showLeaveConfirm = true
        } label: {
            HStack {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                Text("チームから脱退する").fontWeight(.semibold)
            }
            .foregroundColor(.red)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.red.opacity(0.1))
            .cornerRadius(16)
        }
    }

    // MARK: - Team Info Card

    private func teamSummaryCard(team: Team) -> some View {
        let activeCount = TeamDisplayHelper.activeMemberCount(members: viewModel.members)
        let currentEffectivePlan = TeamDisplayHelper.effectivePlan(for: team, members: viewModel.members)
        let limit = TeamDisplayHelper.memberLimit(for: currentEffectivePlan)
        let planColor = TeamDisplayHelper.planColor(for: currentEffectivePlan)
        let adminLimit = TeamDisplayHelper.adminLimit(for: currentEffectivePlan)

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("チーム名")
                        .font(.caption2).fontWeight(.bold).foregroundColor(Theme.accent)
                    Text(team.name)
                        .font(.title2).fontWeight(.black).foregroundColor(.white)
                }
                Spacer()
                Text(currentEffectivePlan.uppercased())
                    .font(.caption).fontWeight(.bold)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(planColor.opacity(0.2))
                    .foregroundColor(planColor)
                    .clipShape(Capsule())
            }

            HStack(spacing: 12) {
                statBadge(value: "\(activeCount) / \(limit)", label: "メンバー", icon: "person.2.fill", color: Theme.accent)
                if adminLimit > 0 {
                    statBadge(
                        value: "\(TeamDisplayHelper.usedAdminSlots(members: viewModel.members)) / \(adminLimit)",
                        label: "管理者",
                        icon: "shield.fill",
                        color: .orange
                    )
                }
                if TeamDisplayHelper.hasManagerShareFeature(for: currentEffectivePlan) {
                    statBadge(
                        value: "\(TeamDisplayHelper.usedManagerSlots(members: viewModel.members)) / \(TeamDisplayHelper.managerLimit(for: currentEffectivePlan))",
                        label: "Manager",
                        icon: "star.fill",
                        color: .blue
                    )
                }
            }

            // 一般メンバー(manager / athlete)を含む全メンバーがメンバー一覧とWebログイン承認へ遷移できる導線 (H-2)
            HStack(spacing: 10) {
                let pendingCount = viewModel.members.filter { $0.role == "pending" }.count
                NavigationLink(destination: TeamMembersManagementView()) {
                    HStack(spacing: 6) {
                        Image(systemName: "person.2.fill")
                        Text(isAdminOrOwner ? "メンバー管理" : "メンバー一覧")
                        if isAdminOrOwner && pendingCount > 0 {
                            Text("\(pendingCount)")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.red)
                                .clipShape(Capsule())
                        }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )
                }

                if !team.isSuspended {
                    Button(action: { showWebApproveSheet = true }) {
                        HStack(spacing: 6) {
                            Image(systemName: "qrcode.viewfinder")
                            Text("Webログイン承認")
                        }
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Theme.accent.opacity(0.22))
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Theme.accent.opacity(0.45), lineWidth: 1)
                        )
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }

    private func statBadge(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.caption).foregroundColor(color)
            Text(value).font(.subheadline).fontWeight(.bold).foregroundColor(.white)
            Text(label).font(.caption2).foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.08))
        .cornerRadius(10)
    }

    // MARK: - Team Tools Hub Card

    @ViewBuilder
    private func liveTrackingBannerCard(team: Team) -> some View {
        let effectivePlan = TeamDisplayHelper.effectivePlan(for: team, members: viewModel.members)
        let isMaxActive = !team.isSuspended && SubscriptionPlan.parse(effectivePlan).hasLiveTracking
        let canView = isMaxActive && team.canViewLiveTracking(role: viewModel.myRole)

        if canView {
            NavigationLink(destination: TeamLiveTrackingMapView(team: team)) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.green.opacity(0.18))
                            .frame(width: 42, height: 42)
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.green)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("チーム内の艇を監視する")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(.white)
                            Text("MAX")
                                .font(.caption2.weight(.black))
                                .foregroundColor(.green)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.18))
                                .clipShape(Capsule())
                        }
                        Text("RowMode 計測中の現在地・レート・ペースをマップで確認")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.7))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white.opacity(0.5))
                }
                .padding()
                .glassCardStyle(glowColor: .green, opacity: 0.08, cornerRadius: 18)
            }
            .buttonStyle(.plain)
        } else if isMaxActive {
            HStack(spacing: 12) {
                Image(systemName: "lock.fill")
                    .foregroundColor(.white.opacity(0.5))
                VStack(alignment: .leading, spacing: 2) {
                    Text("ライブ位置監視（指導者・管理者限定）")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white.opacity(0.85))
                    Text("閲覧は指導者・管理者のみ許可されています。設定から自分の位置共有をオンにできます。")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.6))
                }
                Spacer()
            }
            .padding()
            .glassCardStyle(glowColor: Theme.accent, opacity: 0.04, cornerRadius: 16)
        } else if !team.isSuspended {
            Button(action: { showSubscriptionSheet = true }) {
                HStack(spacing: 12) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .foregroundColor(.yellow)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("チーム内の艇をリアルタイム監視 (MAX 限定)")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.white)
                        Text("MAX プランにアップグレードすると RowMode 中の位置と指標をマップで監視できます")
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.65))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.4))
                }
                .padding()
                .glassCardStyle(glowColor: .yellow, opacity: 0.05, cornerRadius: 16)
            }
            .buttonStyle(.plain)
        }
    }

    private var teamToolsGridCard: some View {
        HStack(spacing: 10) {
            NavigationLink(destination: TeamAnalyticsHubView()) {
                toolQuickButton(
                    icon: "trophy.fill",
                    title: "ランキング・分析",
                    subtitle: "PR・効率・比較",
                    color: Theme.accent
                )
            }
            .buttonStyle(.plain)

            NavigationLink(destination: TeamSessionComparisonView()) {
                toolQuickButton(
                    icon: "person.3.sequence.fill",
                    title: "セッション比較",
                    subtitle: sessionGroupCount > 0 ? "\(sessionGroupCount) 件" : "複数台比較",
                    color: .purple
                )
            }
            .buttonStyle(.plain)

            NavigationLink(destination: TeamAssignmentsView()) {
                toolQuickButton(
                    icon: "checklist",
                    title: "課題・提出",
                    subtitle: viewModel.assignments.isEmpty ? "管理" : "\(viewModel.assignments.count) 件中",
                    color: .green
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func toolQuickButton(icon: String, title: String, subtitle: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundColor(color)
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundColor(.white)
                .lineLimit(1)
            Text(subtitle)
                .font(.caption2)
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassCardStyle(glowColor: color, opacity: 0.08, cornerRadius: 16)
    }

    // MARK: - Batch Upload Card

    private func batchUploadCard(team: Team) -> some View {
        let pendingUploadCount = unuploadedLocalRecordsCount

        return Button(action: { showBatchUploadSheet = true }) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.14))
                        .frame(width: 42, height: 42)
                    Image(systemName: "icloud.and.arrow.up.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("記録を一括アップロード")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)

                    if team.isSuspended {
                        Text("アーカイブ中のためアップロード停止中")
                            .font(.caption)
                            .foregroundColor(.orange)
                    } else if pendingUploadCount > 0 {
                        Text("未送信の記録が \(pendingUploadCount) 件あります")
                            .font(.caption)
                            .foregroundColor(Theme.accent)
                    } else {
                        Text("端末内の記録をチームへまとめて共有")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.6))
                    }
                }

                Spacer()

                if pendingUploadCount > 0 && !team.isSuspended {
                    Text("\(pendingUploadCount)")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.accent.opacity(0.8))
                        .clipShape(Capsule())
                }

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding()
            .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Pending Dashboard（申請者側）

    private func pendingDashboard(team: Team) -> some View {
        let planColor = TeamDisplayHelper.planColor(for: team.plan)

        return VStack(spacing: 24) {
            VStack(spacing: 16) {
                ZStack {
                    Circle().fill(Color.orange.opacity(0.15)).frame(width: 88, height: 88)
                    Image(systemName: "hourglass.circle.fill")
                        .font(.system(size: 44)).foregroundColor(.orange)
                        .shadow(color: Color.orange.opacity(0.5), radius: 10)
                }
                .padding(.top, 20)

                Text("参加承認待ち").font(.title3).fontWeight(.bold).foregroundColor(Theme.textMain)

                VStack(spacing: 6) {
                    Text("「\(team.name)」への参加をリクエスト中です。")
                        .font(.subheadline).foregroundColor(Theme.textSecondary).multilineTextAlignment(.center)
                    Text("チームの管理者が承認するまでお待ちください。")
                        .font(.subheadline).foregroundColor(Theme.textSecondary).multilineTextAlignment(.center)
                }
                .padding(.horizontal)
            }

            HStack(spacing: 8) {
                ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .orange)).scaleEffect(0.7)
                Text("10秒ごとに自動確認中...").font(.caption).foregroundColor(.orange.opacity(0.8))
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Color.orange.opacity(0.08)).cornerRadius(10)

            Divider().background(Color.white.opacity(0.1))

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("申請先チーム").font(.caption).foregroundColor(.white.opacity(0.5))
                    Text(team.name).font(.headline).fontWeight(.bold).foregroundColor(.white)
                }
                Spacer()
                Text(team.plan.uppercased())
                    .font(.caption).fontWeight(.bold)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(planColor.opacity(0.2))
                    .foregroundColor(planColor)
                    .clipShape(Capsule())
            }
            .padding().background(Color.white.opacity(0.05)).cornerRadius(12)

            Button(role: .destructive, action: {
                Task {
                    let canceled = await viewModel.deleteMember(userID: subManager.myUserRecordId, teamID: team.id)
                    if canceled {
                        stopApprovalPolling()
                    }
                }
            }) {
                HStack {
                    Image(systemName: "xmark.circle.fill")
                    Text("参加リクエストをキャンセル").fontWeight(.semibold)
                }
                .foregroundColor(.red.opacity(0.9))
                .frame(maxWidth: .infinity).padding()
                .background(Color.red.opacity(0.1)).cornerRadius(16)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.red.opacity(0.2), lineWidth: 1))
            }
        }
        .padding(24)
        .glassCardStyle(glowColor: Color.orange, opacity: 0.1, cornerRadius: 24)
    }

    // MARK: - Record Feed

    private var recordFeedSection: some View {
        let recordsToShow = filteredWorkouts

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "list.clipboard.fill").foregroundColor(Theme.accent)
                Text("トレーニング記録")
                    .font(.headline).foregroundColor(.white)

                Button(action: { showFilterSheet = true }) {
                    Image(systemName: workoutFilter.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                        .font(.subheadline)
                        .foregroundColor(workoutFilter.isActive ? Theme.accent : .white.opacity(0.75))
                }
                .accessibilityLabel("絞り込み")

                Spacer()

                if recordsToShow.count > 20 || viewModel.hasMoreTeamWorkouts {
                    NavigationLink(destination:
                        TeamWorkoutRecordListView(
                            workouts: viewModel.teamWorkouts,
                            filter: $workoutFilter
                        )
                        .environmentObject(viewModel)
                    ) {
                        HStack(spacing: 4) {
                            Text("すべて見る")
                                .font(.caption).foregroundColor(Theme.accent)
                            Image(systemName: "chevron.right")
                                .font(.caption2).foregroundColor(Theme.accent)
                        }
                    }
                }
            }

            if workoutFilter.isActive {
                HStack(spacing: 8) {
                    Text("絞り込み中 (\(workoutFilter.activeCount)件) ・ \(recordsToShow.count)件")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.75))
                    Spacer()
                    Button(action: { workoutFilter.reset() }) {
                        Text("解除")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundColor(Theme.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Theme.accent.opacity(0.14))
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.04))
                .cornerRadius(10)
            }

            if viewModel.teamWorkouts.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 36))
                        .foregroundColor(.white.opacity(0.2))
                    Text("まだトレーニング記録がありません")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.5))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else if recordsToShow.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.system(size: 36))
                        .foregroundColor(.white.opacity(0.2))
                    Text("条件に一致するトレーニング記録がありません")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.55))
                    Button(action: { workoutFilter.reset() }) {
                        Text("絞り込みを解除")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(Theme.accent)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Theme.accent.opacity(0.14))
                            .clipShape(Capsule())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
                let recentWorkouts = Array(recordsToShow.prefix(20))
                VStack(spacing: 0) {
                    ForEach(recentWorkouts) { record in
                        NavigationLink(destination: TeamWorkoutRecordDetailView(record: record).environmentObject(viewModel)) {
                            inlineWorkoutRow(record: record)
                        }
                        .buttonStyle(PlainButtonStyle())
                        if record.id != recentWorkouts.last?.id {
                            Divider().background(Color.white.opacity(0.08)).padding(.horizontal, 12)
                        }
                    }
                }
                .background(Color.white.opacity(0.03))
                .cornerRadius(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                )
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 20)
    }

    private func inlineWorkoutRow(record: CloudflareWorkoutRecord) -> some View {
        let isPR = personalRecordIDs.contains(record.id)
        let piece = TeamWorkoutAnalyticsEngine.classifyStandardPiece(record)

        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.12))
                    .frame(width: 38, height: 38)
                Text(String((record.athlete_name ?? "?").prefix(1)))
                    .font(.subheadline).fontWeight(.bold)
                    .foregroundColor(Theme.accent)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(record.athlete_name ?? "不明".localized)
                        .font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                    if isPR {
                        Text("PR")
                            .font(.system(size: 9, weight: .black))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.yellow.opacity(0.24))
                            .foregroundColor(.yellow)
                            .clipShape(Capsule())
                    }
                    if let piece {
                        Text(piece.displayName)
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Theme.accent.opacity(0.18))
                            .foregroundColor(Theme.accent)
                            .clipShape(Capsule())
                    }
                    Spacer()
                    if let date = record.recordedDate {
                        Text(date, style: .date)
                            .font(.caption2).foregroundColor(.white.opacity(0.4))
                    }
                }
                HStack(spacing: 10) {
                    Label(record.formattedDistance, systemImage: "ruler")
                    Label(record.formattedDurationShort, systemImage: "clock")
                    Label(record.formattedSplit, systemImage: "speedometer")
                }
                .font(.caption2)
                .foregroundColor(.white.opacity(0.55))

                let badgesEmpty = record.visibleTags.isEmpty
                    && record.resolvedRPE == nil
                    && (record.review_count ?? 0) == 0
                    && (record.comment_count ?? 0) == 0
                if !badgesEmpty {
                    HStack(spacing: 6) {
                        if let rpe = record.resolvedRPE {
                            Text("RPE \(rpe)")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.2))
                                .foregroundColor(.orange)
                                .clipShape(Capsule())
                        }
                        ForEach(record.visibleTags.prefix(2), id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: 9, weight: .semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.1))
                                .foregroundColor(.white.opacity(0.8))
                                .clipShape(Capsule())
                        }
                        if (record.review_count ?? 0) > 0 {
                            Label("確認済", systemImage: "checkmark.seal.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.green)
                        }
                        if let cc = record.comment_count, cc > 0 {
                            Label("\(cc)", systemImage: "bubble.right.fill")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(Theme.accent)
                        }
                    }
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.white.opacity(0.3))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - Date Helpers

    private func formatISO8601Date(_ isoString: String) -> String? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fallbackFormatter = ISO8601DateFormatter()

        guard let date = formatter.date(from: isoString) ?? fallbackFormatter.date(from: isoString) else {
            return nil
        }

        let outputFormatter = DateFormatter()
        outputFormatter.locale = Locale(identifier: "ja_JP")
        outputFormatter.dateFormat = "yyyy年MM月dd日 HH時mm分"
        return outputFormatter.string(from: date)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "yyyy年MM月dd日 HH時mm分"
        return formatter.string(from: date)
    }
}

#Preview {
    NavigationView {
        CloudflareTeamListView()
            .environmentObject(AppViewModel())
    }
}
