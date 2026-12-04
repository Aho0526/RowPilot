import SwiftUI

struct TeamMembersManagementView: View {
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared
    @ObservedObject private var subManager = SubscriptionManager.shared

    @State private var selectedMember: CloudflareUser?
    @State private var showMemberOptions = false
    @State private var memberToApprove: CloudflareUser?
    @State private var showApproveConfirm = false
    @State private var memberToReject: CloudflareUser?
    @State private var showRejectConfirm = false
    @State private var memberToKick: CloudflareUser?
    @State private var showKickConfirm = false
    @State private var memberToTransferOwnership: CloudflareUser?
    @State private var showTransferOwnershipConfirm = false
    @State private var memberToResetAuth: CloudflareUser?
    @State private var showResetAuthConfirm = false
    @State private var showAuthResetDoneAlert = false
    @State private var showErrorAlert = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                if let team = viewModel.myTeam {
                    VStack(spacing: 20) {
                        if viewModel.myRole == "owner" || viewModel.myRole == "admin" {
                            pendingSection(team: team)
                        }
                        activeMembersList(team: team)
                    }
                    .padding()
                }
            }
            .refreshable {
                if let teamID = viewModel.myTeam?.id {
                    await viewModel.fetchMembers(teamID: teamID)
                }
            }
        }
        .navigationTitle("メンバー管理")
        .navigationBarTitleDisplayMode(.inline)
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
        .alert("参加を承認", isPresented: $showApproveConfirm, presenting: memberToApprove) { member in
            Button("承認する") { approveRequest(member: member) }
            Button("キャンセル", role: .cancel) {}
        } message: { member in
            Text("「\(member.display_name)」のチーム参加を承認しますか？")
        }
        .alert("参加を拒否", isPresented: $showRejectConfirm, presenting: memberToReject) { member in
            Button("拒否する", role: .destructive) { rejectRequest(member: member) }
            Button("キャンセル", role: .cancel) {}
        } message: { member in
            Text("「\(member.display_name)」の参加申請を拒否しますか？")
        }
        .alert("メンバーの追放", isPresented: $showKickConfirm, presenting: memberToKick) { member in
            Button("記録を残して追放", role: .destructive) { kickMember(member: member, deleteRecords: false) }
            Button("過去の記録も削除して追放", role: .destructive) { kickMember(member: member, deleteRecords: true) }
            Button("キャンセル", role: .cancel) {}
        } message: { member in
            Text("「\(member.display_name)」をチームから追放しますか？\n過去に共有されたトレーニング記録の扱いを選択してください。")
        }
        .confirmationDialog("メンバー設定", isPresented: $showMemberOptions, titleVisibility: .visible, presenting: selectedMember) { member in
            memberMenuContent(member: member)
        } message: { member in
            Text("\(member.display_name) の設定を変更します。")
        }
        .alert("オーナー権限の移譲", isPresented: $showTransferOwnershipConfirm, presenting: memberToTransferOwnership) { member in
            Button("移譲する", role: .destructive) {
                if let teamID = viewModel.myTeam?.id {
                    Task {
                        _ = await viewModel.transferOwnership(teamID: teamID, targetUserID: member.id)
                    }
                }
            }
            Button("キャンセル", role: .cancel) {}
        } message: { member in
            let targetPlan = SubscriptionPlan.parse(member.entitlement)
            let adminLimit = TeamDisplayHelper.adminLimit(for: targetPlan.rawValue)
            let otherAdminCount = viewModel.members.filter { $0.role == "admin" && $0.id != member.id }.count
            let willBecomeAdmin = adminLimit > 0 && otherAdminCount < adminLimit
            let roleNote = willBecomeAdmin
                ? "現在のオーナーは管理者へと変更されます。"
                : "移行先プランの管理者枠に空きがないため、現在のオーナーは選手へと変更されます。"
            Text("\(member.display_name) にチームオーナー権限を移譲しますか？\n\(roleNote)")
        }
        .alert("端末認証ロックの解除", isPresented: $showResetAuthConfirm, presenting: memberToResetAuth) { member in
            Button("解除する", role: .destructive) {
                if let teamID = viewModel.myTeam?.id {
                    Task {
                        let ok = await viewModel.resetMemberAuth(teamID: teamID, userID: member.id)
                        if ok {
                            showAuthResetDoneAlert = true
                        }
                    }
                }
            }
            Button("キャンセル", role: .cancel) {}
        } message: { member in
            Text("\(member.display_name) が新しい端末から再認証できるようにロックを解除しますか？")
        }
        .alert("端末認証を解除しました", isPresented: $showAuthResetDoneAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("対象メンバーは次回アプリ起動または更新時にこのアカウントへ再ログインできるようになります。")
        }
    }

    // MARK: - Pending Section

    @ViewBuilder
    private func pendingSection(team: Team) -> some View {
        let pendingMembers = viewModel.members.filter { $0.role == "pending" }
        if !pendingMembers.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.badge.fill").foregroundColor(.orange)
                        Text("参加承認待ち")
                            .font(.headline).fontWeight(.bold).foregroundColor(.white)
                    }
                    Spacer()
                    Text("\(pendingMembers.count)件")
                        .font(.caption).fontWeight(.bold)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.orange.opacity(0.25))
                        .foregroundColor(.orange)
                        .clipShape(Capsule())
                }

                VStack(spacing: 10) {
                    ForEach(pendingMembers, id: \.id) { member in
                        pendingMemberRow(member: member, team: team)
                    }
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.orange.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.orange.opacity(0.25), lineWidth: 1)
                    )
            )
        }
    }

    private func pendingMemberRow(member: CloudflareUser, team: Team) -> some View {
        let currentPlan = TeamDisplayHelper.effectivePlan(for: team, members: viewModel.members)
        let memberLimit = TeamDisplayHelper.memberLimit(for: currentPlan)
        let activeCount = TeamDisplayHelper.activeMemberCount(members: viewModel.members)
        let isAtCapacity = activeCount >= memberLimit

        return HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.orange.opacity(0.15)).frame(width: 44, height: 44)
                Text(String(member.display_name.prefix(1)))
                    .font(.headline).fontWeight(.bold).foregroundColor(.orange)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(member.display_name)
                    .font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                Text(isAtCapacity ? "メンバー上限（\(memberLimit)名）に達しています" : "チームへの参加を申請しています")
                    .font(.caption2).foregroundColor(isAtCapacity ? .red : .white.opacity(0.5))
            }
            Spacer()
            if !team.isSuspended {
                HStack(spacing: 8) {
                    Button(action: { memberToReject = member; showRejectConfirm = true }) {
                        Image(systemName: "xmark").font(.caption).fontWeight(.bold)
                            .foregroundColor(.red).padding(8)
                            .background(Color.red.opacity(0.15)).clipShape(Circle())
                    }
                    Button(action: { memberToApprove = member; showApproveConfirm = true }) {
                        Image(systemName: "checkmark").font(.caption).fontWeight(.bold)
                            .foregroundColor(isAtCapacity ? .gray : .green).padding(8)
                            .background(isAtCapacity ? Color.gray.opacity(0.15) : Color.green.opacity(0.2)).clipShape(Circle())
                    }
                    .disabled(isAtCapacity)
                }
            } else {
                Text("停止中").font(.caption2).foregroundColor(.white.opacity(0.4))
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .cornerRadius(14)
    }

    // MARK: - Active Members List

    private func activeMembersList(team: Team) -> some View {
        let activeMembers = viewModel.members.filter { $0.role != "pending" }
        let excessIds = TeamDisplayHelper.excessMemberIds(team: team, members: viewModel.members)

        return VStack(alignment: .leading, spacing: 16) {
            if activeMembers.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "person.badge.plus")
                        .font(.system(size: 32)).foregroundColor(.white.opacity(0.2))
                    Text("まだメンバーがいません")
                        .font(.subheadline).foregroundColor(.white.opacity(0.5))
                    Text("招待コードをメンバーに共有して\n申請を承認するとここに表示されます")
                        .font(.caption).foregroundColor(.white.opacity(0.35))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 24)
            } else {
                VStack(spacing: 0) {
                    ForEach(activeMembers, id: \.id) { member in
                        memberRow(member: member, isExcess: excessIds.contains(member.id))
                        if member.id != activeMembers.last?.id {
                            Divider().background(Color.white.opacity(0.08))
                        }
                    }
                }
                .background(Color.white.opacity(0.03))
                .cornerRadius(16)
            }
        }
    }

    private func memberRow(member: CloudflareUser, isExcess: Bool) -> some View {
        let roleColor = TeamDisplayHelper.roleColor(for: member.role)
        let hasPersonalMgr = TeamDisplayHelper.hasPersonalManagerPlan(entitlement: member.entitlement)

        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(isExcess ? Color.red.opacity(0.15) : roleColor.opacity(0.15))
                    .frame(width: 40, height: 40)
                Text(String(member.display_name.prefix(1)))
                    .font(.headline).fontWeight(.bold)
                    .foregroundColor(isExcess ? .red : roleColor)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(member.display_name)
                        .font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                    if hasPersonalMgr {
                        Image(systemName: "star.fill").font(.caption2).foregroundColor(.yellow)
                    }
                    if isExcess {
                        Text("削除予定")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red)
                            .cornerRadius(4)
                    }
                }
                HStack(spacing: 6) {
                    Text(TeamDisplayHelper.displayRole(for: member.role))
                        .font(.caption2).fontWeight(.bold)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(isExcess ? Color.red.opacity(0.2) : roleColor.opacity(0.2))
                        .foregroundColor(isExcess ? .red : roleColor)
                        .cornerRadius(5)
                    if member.role == "admin" && member.hasManagerShareBenefit {
                        Text("+ Manager共有")
                            .font(.caption2).fontWeight(.bold)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Color.blue.opacity(0.2))
                            .foregroundColor(.blue)
                            .cornerRadius(5)
                    }
                    if !member.hasManagerShareBenefit && hasPersonalMgr {
                        Text("Personal Manager").font(.caption2).foregroundColor(.white.opacity(0.4))
                    }
                }
            }
            Spacer()
            if member.id != subManager.myUserRecordId {
                let isCurrentUserEditable = (viewModel.myRole == "owner" || viewModel.myRole == "admin") && !(viewModel.myTeam?.isSuspended ?? false)
                if isCurrentUserEditable {
                    Button(action: { selectedMember = member; showMemberOptions = true }) {
                        Image(systemName: "ellipsis")
                            .foregroundColor(.white.opacity(0.4))
                            .padding(10)
                            .background(Color.white.opacity(0.06))
                            .cornerRadius(8)
                    }
                }
            } else {
                Text("自分").font(.caption2).foregroundColor(.white.opacity(0.35))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.white.opacity(0.06)).cornerRadius(6)
            }
        }
        .padding(.vertical, 12).padding(.horizontal)
    }

    // MARK: - Confirmation Dialog Content

    @ViewBuilder
    private func memberMenuContent(member: CloudflareUser) -> some View {
        if let teamID = viewModel.myTeam?.id {
            if member.role == "pending" {
                Button("参加を承認する") {
                    memberToApprove = member
                    showApproveConfirm = true
                }
                Button("参加を拒否する", role: .destructive) {
                    memberToReject = member
                    showRejectConfirm = true
                }
            } else if member.role != "owner" {
                memberNonOwnerMenuContent(member: member, teamID: teamID)
            }
        }
        Button("キャンセル", role: .cancel) {}
    }

    @ViewBuilder
    private func memberNonOwnerMenuContent(member: CloudflareUser, teamID: String) -> some View {
        let myRoleLevel = TeamDisplayHelper.roleLevel(viewModel.myRole ?? "")
        let targetRoleLevel = TeamDisplayHelper.roleLevel(member.role)

        let canManage = viewModel.myRole == "owner" || (viewModel.myRole == "admin" && targetRoleLevel < myRoleLevel)

        if canManage {
            let currentTeamPlan = TeamDisplayHelper.effectivePlan(for: viewModel.myTeam, members: viewModel.members)
            let usedMgr = TeamDisplayHelper.usedManagerSlots(members: viewModel.members)
            let mgrLimit = TeamDisplayHelper.managerLimit(for: currentTeamPlan)
            let canGrantManager = TeamDisplayHelper.hasPersonalManagerPlan(entitlement: member.entitlement) || usedMgr < mgrLimit

            // Manager共有枠の付与・解除（adminの場合は管理者権限を維持したまま兼任トグル）
            if member.role == "admin" {
                if member.hasManagerShareBenefit {
                    Button("Manager共有を解除（管理者権限は維持）") {
                        Task { _ = await viewModel.updateMemberRole(userID: member.id, role: "admin", hasManagerShare: false, teamID: teamID) }
                    }
                } else if canGrantManager {
                    Button("Manager共有を付与（管理者兼任）") {
                        Task { _ = await viewModel.updateMemberRole(userID: member.id, role: "admin", hasManagerShare: true, teamID: teamID) }
                    }
                } else {
                    Button("Manager共有枠が上限に達しています (\(usedMgr)/\(mgrLimit))") {}
                        .disabled(true)
                }
            } else if member.role == "manager" {
                Button("Manager権限を解除") {
                    Task { _ = await viewModel.updateMemberRole(userID: member.id, role: "athlete", hasManagerShare: false, teamID: teamID) }
                }
            } else {
                if canGrantManager {
                    Button("Manager権限を付与") {
                        Task { _ = await viewModel.updateMemberRole(userID: member.id, role: "manager", hasManagerShare: true, teamID: teamID) }
                    }
                } else {
                    Button("Manager共有枠が上限に達しています (\(usedMgr)/\(mgrLimit))") {}
                        .disabled(true)
                }
            }

            // 管理者権限の任命・解除（オーナーのみ）
            if viewModel.myRole == "owner" {
                let adminQuota = TeamDisplayHelper.adminLimit(for: currentTeamPlan)
                let currentAdminCount = TeamDisplayHelper.usedAdminSlots(members: viewModel.members)

                if member.role != "admin" {
                    if adminQuota > 0 {
                        if currentAdminCount < adminQuota {
                            let label = member.role == "manager"
                                ? "管理者に任命（Manager共有は維持）"
                                : "管理者に任命"
                            Button(label) {
                                Task {
                                    _ = await viewModel.updateMemberRole(
                                        userID: member.id,
                                        role: "admin",
                                        hasManagerShare: member.hasManagerShareBenefit,
                                        teamID: teamID
                                    )
                                }
                            }
                        } else {
                            Button("管理者枠が上限に達しています (\(currentAdminCount)/\(adminQuota))") {}
                                .disabled(true)
                        }
                    }
                } else {
                    if member.hasManagerShareBenefit {
                        Button("管理者権限を解除（Manager共有は維持）") {
                            Task { _ = await viewModel.updateMemberRole(userID: member.id, role: "manager", hasManagerShare: true, teamID: teamID) }
                        }
                    } else {
                        Button("管理者権限を解除") {
                            Task { _ = await viewModel.updateMemberRole(userID: member.id, role: "athlete", hasManagerShare: false, teamID: teamID) }
                        }
                    }
                }

                let memberPlan = SubscriptionPlan.parse(member.entitlement)
                if memberPlan.hasTeamFeature && member.role != "pending" {
                    Button("オーナー権限を移譲") {
                        memberToTransferOwnership = member
                        showTransferOwnershipConfirm = true
                    }
                }
            }

            Button("端末認証ロックを解除") {
                memberToResetAuth = member
                showResetAuthConfirm = true
            }

            Button("チームから追放する", role: .destructive) {
                memberToKick = member
                showKickConfirm = true
            }
        } else {
            Text("権限がありません").font(.caption).foregroundColor(.white.opacity(0.4))
        }
    }

    // MARK: - Actions

    private func approveRequest(member: CloudflareUser) {
        guard let teamID = viewModel.myTeam?.id else { return }
        Task {
            _ = await viewModel.updateMemberRole(userID: member.id, role: "athlete", teamID: teamID)
            await viewModel.fetchMembers(teamID: teamID)
        }
    }

    private func rejectRequest(member: CloudflareUser) {
        guard let teamID = viewModel.myTeam?.id else { return }
        Task {
            _ = await viewModel.deleteMember(userID: member.id, teamID: teamID)
        }
    }

    private func kickMember(member: CloudflareUser, deleteRecords: Bool) {
        guard let teamID = viewModel.myTeam?.id else { return }
        Task {
            _ = await viewModel.deleteMember(userID: member.id, teamID: teamID, deleteRecords: deleteRecords)
        }
    }
}
