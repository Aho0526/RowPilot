import SwiftUI

struct TeamAdvancedSettingsSheet: View {
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared
    @Environment(\.dismiss) private var dismiss

    enum ActiveSheet: Identifiable {
        case slugEdit(Team)
        case webApprove
        case webCoaches(Team)

        var id: String {
            switch self {
            case .slugEdit(let team): return "slug_\(team.id)"
            case .webApprove: return "webApprove"
            case .webCoaches(let team): return "webCoaches_\(team.id)"
            }
        }
    }

    @State private var activeSheet: ActiveSheet? = nil
    @State private var showRenameAlert = false
    @State private var renameText = ""
    @State private var showResetInviteConfirm = false
    @State private var showDeleteConfirm = false
    @State private var toastMessage: String? = nil
    @State private var showErrorAlert = false

    private var team: Team? { viewModel.myTeam }
    private var isOwner: Bool { viewModel.myRole == "owner" }
    private var isAdminOrOwner: Bool { viewModel.myRole == "owner" || viewModel.myRole == "admin" }
    private var pendingCount: Int { viewModel.members.filter { $0.role == "pending" }.count }
    private var activeCount: Int { viewModel.members.filter { $0.role != "pending" }.count }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                if let team {
                    ScrollView {
                        VStack(spacing: 20) {
                            teamBasicSection(team: team)
                            inviteCodeSection(team: team)
                            membersManagementSection(team: team)
                            liveTrackingSettingsSection(team: team)
                            webDashboardSection(team: team)

                            if isOwner {
                                disbandSection(team: team)
                            }
                        }
                        .padding()
                        .padding(.bottom, 24)
                    }
                }

                if let toast = toastMessage {
                    VStack {
                        Spacer()
                        Text(toast)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.black.opacity(0.85))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.white.opacity(0.15), lineWidth: 1)
                            )
                            .padding(.bottom, 20)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    .zIndex(10)
                }
            }
            .navigationTitle("チーム詳細設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("閉じる") {
                        dismiss()
                    }
                    .foregroundColor(Theme.accent)
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .slugEdit(let t):
                    TeamSlugEditSheet(team: t)
                case .webApprove:
                    WebLoginApproveSheet(initialCode: nil)
                case .webCoaches(let t):
                    WebCoachManagementSheet(team: t)
                }
            }
            .alert("チーム名の変更", isPresented: $showRenameAlert) {
                TextField("新しいチーム名を入力", text: $renameText)
                Button("保存") {
                    guard let team else { return }
                    let newName = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !newName.isEmpty {
                        Task {
                            _ = await viewModel.updateTeamName(teamID: team.id, newName: newName)
                        }
                    }
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("チームの新しい名前を入力してください。")
            }
            .alert("招待コードの再生成", isPresented: $showResetInviteConfirm) {
                Button("再生成する", role: .destructive) {
                    guard let teamID = team?.id else { return }
                    Task {
                        if let newCode = await viewModel.resetInviteCode(teamID: teamID) {
                            copyWithToast(newCode, message: "新しい招待コードをコピーしました")
                        }
                    }
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("現在の招待コードは無効になります。新しい招待コードを発行しますか？")
            }
            .alert("チームの解散", isPresented: $showDeleteConfirm) {
                Button("解散する", role: .destructive) {
                    guard let teamID = team?.id else { return }
                    Task {
                        await viewModel.deleteTeam(teamID: teamID)
                        if viewModel.myTeam == nil && viewModel.errorMessage == nil {
                            dismiss()
                        }
                    }
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                if let team {
                    Text("チーム「\(team.name)」を本当に解散しますか？\nこの操作は取り消せません。")
                }
            }
            .onChange(of: viewModel.errorMessage) { _, error in
                if error != nil {
                    showErrorAlert = true
                }
            }
            .alert("エラー", isPresented: $showErrorAlert) {
                Button("OK", role: .cancel) { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "不明なエラーが発生しました")
            }
        }
    }

    // MARK: - Sections

    private func teamBasicSection(team: Team) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("チーム情報", systemImage: "shield.lefthalf.filled")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("チーム名")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.55))
                    Text(team.name)
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                Spacer()
                if isAdminOrOwner && !team.isSuspended {
                    Button(action: {
                        renameText = team.name
                        showRenameAlert = true
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "pencil")
                            Text("変更")
                        }
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(Theme.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Theme.accent.opacity(0.14))
                        .cornerRadius(8)
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
    }

    private func inviteCodeSection(team: Team) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("招待コード", systemImage: "key.fill")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            HStack(spacing: 10) {
                Text(team.invite_code)
                    .font(.system(.title3, design: .monospaced))
                    .fontWeight(.bold)
                    .foregroundColor(.white)

                Spacer()

                Button(action: {
                    copyWithToast(team.invite_code, message: "招待コードをコピーしました")
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc")
                        Text("コピー")
                    }
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(Theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.accent.opacity(0.14))
                    .cornerRadius(8)
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.04))
            .cornerRadius(12)

            if isAdminOrOwner && !team.isSuspended {
                Button(action: { showResetInviteConfirm = true }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                        Text("招待コードを再生成")
                    }
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.orange)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.orange.opacity(0.12))
                    .cornerRadius(10)
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
    }

    private func membersManagementSection(team: Team) -> some View {
        let currentPlan = TeamDisplayHelper.effectivePlan(for: team, members: viewModel.members)
        let limit = TeamDisplayHelper.memberLimit(for: currentPlan)

        return NavigationLink(destination: TeamMembersManagementView()) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.secondaryAccent.opacity(0.15))
                        .frame(width: 40, height: 40)
                    Image(systemName: "person.2.fill")
                        .foregroundColor(Theme.secondaryAccent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("メンバー管理")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("\(activeCount) / \(limit) 名参加中")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.6))
                }

                Spacer()

                if pendingCount > 0 {
                    Text("承認待ち \(pendingCount)件")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange)
                        .clipShape(Capsule())
                }

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding()
            .glassCardStyle(glowColor: Theme.secondaryAccent, opacity: 0.06, cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func liveTrackingSettingsSection(team: Team) -> some View {
        let effectivePlan = TeamDisplayHelper.effectivePlan(for: team, members: viewModel.members)
        if !team.isSuspended && SubscriptionPlan.parse(effectivePlan).hasLiveTracking {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .foregroundColor(.green)
                    Text("ライブ位置監視の閲覧権限")
                        .font(.headline)
                        .foregroundColor(.white)
                    Spacer()
                    Text("MAX")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.green)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.18))
                        .clipShape(Capsule())
                }

                Text(team.liveTrackingVisibility.descriptionText)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))

                Picker("閲覧範囲", selection: Binding(
                    get: { team.liveTrackingVisibility },
                    set: { newVisibility in
                        guard newVisibility != team.liveTrackingVisibility else { return }
                        Task {
                            let ok = await viewModel.updateLiveTrackingVisibility(teamID: team.id, visibility: newVisibility)
                            if ok {
                                copyWithToast(newVisibility.displayTitle, message: "閲覧権限を更新しました")
                            }
                        }
                    }
                )) {
                    Text("指導者・管理者のみ").tag(LiveTrackingVisibility.staffOnly)
                    Text("チーム全員").tag(LiveTrackingVisibility.allMembers)
                }
                .pickerStyle(.segmented)
                .disabled(!isAdminOrOwner)
            }
            .padding()
            .glassCardStyle(glowColor: .green, opacity: 0.06, cornerRadius: 18)
        }
    }

    private func webDashboardSection(team: Team) -> some View {
        TeamWebDashboardCard(
            team: team,
            isAdminOrOwner: isAdminOrOwner,
            onCopyURL: {
                copyWithToast(team.webDashboardURLString, message: "WebダッシュボードURLをコピーしました")
            },
            onOpenSlugSheet: { activeSheet = .slugEdit(team) },
            onOpenApproveSheet: { activeSheet = .webApprove },
            onOpenCoachesSheet: { activeSheet = .webCoaches(team) }
        )
    }

    private func disbandSection(team: Team) -> some View {
        Button(role: .destructive) {
            showDeleteConfirm = true
        } label: {
            HStack {
                Image(systemName: "trash.fill")
                Text("チームを解散する")
                    .fontWeight(.semibold)
            }
            .foregroundColor(.red)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.red.opacity(0.12))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.red.opacity(0.25), lineWidth: 1)
            )
        }
    }

    // MARK: - Helpers

    private func copyWithToast(_ text: String, message: String) {
        UIPasteboard.general.string = text
        withAnimation {
            toastMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation {
                if toastMessage == message {
                    toastMessage = nil
                }
            }
        }
    }
}
