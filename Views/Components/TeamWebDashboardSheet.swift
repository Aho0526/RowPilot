import SwiftUI

// MARK: - チーム管理画面内の Web ダッシュボードカード

struct TeamWebDashboardCard: View {
    let team: Team
    let isAdminOrOwner: Bool
    let onCopyURL: () -> Void
    let onOpenSlugSheet: () -> Void
    let onOpenApproveSheet: () -> Void
    let onOpenCoachesSheet: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .foregroundColor(Theme.accent)
                    Text("Webダッシュボード")
                        .font(.headline)
                        .foregroundColor(.white)
                }
                Spacer()
                Text("PC・ブラウザ対応")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.accent.opacity(0.16))
                    .foregroundColor(Theme.accent)
                    .clipShape(Capsule())
            }

            if team.isSuspended {
                Text("チームがアーカイブ中のため、Webダッシュボードの閲覧は停止されています。")
                    .font(.caption)
                    .foregroundColor(.orange)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("チーム専用URL")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white.opacity(0.55))

                    HStack(spacing: 8) {
                        Text(team.webDashboardURLString)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(team.hasCustomSlug ? .white : .white.opacity(0.75))
                            .lineLimit(1)
                            .truncationMode(.middle)

                        Spacer()

                        Button(action: onCopyURL) {
                            Image(systemName: "doc.on.doc")
                                .font(.caption)
                                .foregroundColor(Theme.accent)
                                .padding(7)
                                .background(Theme.accent.opacity(0.14))
                                .cornerRadius(8)
                        }

                        if let shareURL = URL(string: team.webDashboardURLString) {
                            ShareLink(item: shareURL) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.85))
                                    .padding(7)
                                    .background(Color.white.opacity(0.08))
                                    .cornerRadius(8)
                            }
                        }

                        if isAdminOrOwner {
                            Button(action: onOpenSlugSheet) {
                                Image(systemName: "pencil")
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.85))
                                    .padding(7)
                                    .background(Color.white.opacity(0.08))
                                    .cornerRadius(8)
                            }
                        }
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.04))
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )

                    if isAdminOrOwner && !team.hasCustomSlug {
                        Button(action: onOpenSlugSheet) {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                Text("覚えやすいチームURLを設定する")
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(Theme.accent)
                            .padding(.vertical, 4)
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button(action: onOpenApproveSheet) {
                        HStack(spacing: 6) {
                            Image(systemName: "qrcode.viewfinder")
                            Text("Webログイン承認")
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Theme.primaryGradient)
                        .cornerRadius(12)
                    }

                    if isAdminOrOwner {
                        Button(action: onOpenCoachesSheet) {
                            HStack(spacing: 6) {
                                Image(systemName: "person.badge.key.fill")
                                Text("Webコーチ管理")
                            }
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color.white.opacity(0.09))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
                            )
                        }
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 20)
    }
}

// MARK: - チーム専用URL（スラッグ）設定シート

struct TeamSlugEditSheet: View {
    let team: Team
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared
    @Environment(\.dismiss) private var dismiss

    @State private var slugInput: String = ""
    @State private var isSaving = false
    @State private var localError: String? = nil

    private var normalizedSlug: String {
        slugInput.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var validationError: String? {
        if normalizedSlug.isEmpty { return nil }
        if normalizedSlug.count < 3 || normalizedSlug.count > 32 {
            return "3文字以上32文字以下で入力してください"
        }
        let pattern = "^[a-z0-9][a-z0-9-]*[a-z0-9]$"
        if normalizedSlug.range(of: pattern, options: .regularExpression) == nil || normalizedSlug.contains("--") {
            return "半角の小文字英数字とハイフンのみ使用できます（先頭・末尾のハイフン不可）"
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("覚えやすいURLを設定すると、監督やコーチがブラウザからすぐにアクセスできます。")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.75))
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("希望するURL名")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(Theme.accent)

                            TextField("例: your-team", text: $slugInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.asciiCapable)
                                .font(.system(.body, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(14)
                                .background(Color.white.opacity(0.06))
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(validationError != nil ? Color.red.opacity(0.7) : Theme.accent.opacity(0.35), lineWidth: 1)
                                )
                                .onChange(of: slugInput) { _, newValue in
                                    let lowered = newValue.lowercased().replacingOccurrences(of: " ", with: "-")
                                    if lowered != newValue {
                                        slugInput = lowered
                                    }
                                    localError = nil
                                }

                            if let err = validationError ?? localError {
                                Text(err)
                                    .font(.caption)
                                    .foregroundColor(.red)
                            } else {
                                Text("半角の小文字英数字とハイフンで3〜32文字")
                                    .font(.caption2)
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("設定後のURLプレビュー")
                                .font(.caption2)
                                .fontWeight(.semibold)
                                .foregroundColor(.white.opacity(0.55))
                            Text("https://rowpilot.jp/teams/\(normalizedSlug.isEmpty ? "your-team" : normalizedSlug)/")
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(Theme.accent)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Theme.accent.opacity(0.08))
                                .cornerRadius(10)
                        }

                        Button(action: saveSlug) {
                            HStack {
                                if isSaving {
                                    ProgressView().tint(.white)
                                } else {
                                    Text("このURLを保存する")
                                        .fontWeight(.bold)
                                }
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background((normalizedSlug.isEmpty || validationError != nil || isSaving) ? Color.gray.opacity(0.4) : Theme.accent)
                            .cornerRadius(14)
                        }
                        .disabled(normalizedSlug.isEmpty || validationError != nil || isSaving)
                    }
                    .padding()
                }
            }
            .navigationTitle("チームURL設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("キャンセル") { dismiss() }
                }
            }
            .onAppear {
                slugInput = team.slug ?? ""
            }
        }
    }

    private func saveSlug() {
        isSaving = true
        localError = nil
        Task {
            let ok = await viewModel.updateTeamSlug(teamID: team.id, slug: normalizedSlug)
            isSaving = false
            if ok {
                dismiss()
            } else {
                localError = viewModel.errorMessage ?? "更新に失敗しました"
                viewModel.errorMessage = nil
            }
        }
    }
}

// MARK: - Web ログイン承認シート（6桁コード / ディープリンク）

struct WebLoginApproveSheet: View {
    let initialCode: String?
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared
    @Environment(\.dismiss) private var dismiss

    @State private var codeInput: String = ""
    @State private var isSubmitting = false
    @State private var localError: String? = nil
    @State private var approvalResult: WebAppApprovalResult? = nil

    private var sanitizedCode: String {
        String(codeInput.filter { $0.isNumber }.prefix(6))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                VStack(spacing: 24) {
                    if let result = approvalResult {
                        VStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .fill(Color.green.opacity(0.18))
                                    .frame(width: 84, height: 84)
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.system(size: 42))
                                    .foregroundColor(.green)
                            }

                            Text("Webログインを許可しました")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.white)

                            Text("「\(result.team_name)」のWebダッシュボードへのログインを承認しました。\nブラウザの画面に戻ると自動的に切り替わります。")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.75))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)

                            Button(action: { dismiss() }) {
                                Text("閉じる")
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Theme.primaryGradient)
                                    .cornerRadius(14)
                            }
                            .padding(.top, 8)
                        }
                        .padding(24)
                        .glassCardStyle(glowColor: .green, opacity: 0.08, cornerRadius: 24)
                    } else {
                        VStack(spacing: 16) {
                            Image(systemName: "desktopcomputer.and.iphone")
                                .font(.system(size: 46))
                                .foregroundStyle(Theme.primaryGradient)
                                .padding(.top, 8)

                            Text("Webログインの承認")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.white)

                            if let team = viewModel.myTeam, viewModel.myRole != "pending" {
                                HStack(spacing: 6) {
                                    Image(systemName: "person.3.fill")
                                        .font(.caption)
                                    Text("対象チーム: \(team.name)")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                }
                                .foregroundColor(Theme.accent)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Theme.accent.opacity(0.14))
                                .clipShape(Capsule())
                            }

                            Text("ブラウザに表示されている6桁の認証コードを確認して、下の欄に入力し「ログインを許可」を押してください。")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.7))
                                .multilineTextAlignment(.center)

                            TextField("000000", text: $codeInput)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.center)
                                .font(.system(size: 32, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.vertical, 14)
                                .background(Color.white.opacity(0.06))
                                .cornerRadius(14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(Theme.accent.opacity(0.45), lineWidth: 1.5)
                                )
                                .onChange(of: codeInput) { _, newValue in
                                    let digits = String(newValue.filter { $0.isNumber }.prefix(6))
                                    if digits != newValue {
                                        codeInput = digits
                                    }
                                    localError = nil
                                }

                            if let err = localError {
                                Text(err)
                                    .font(.caption)
                                    .foregroundColor(.red)
                                    .multilineTextAlignment(.center)
                            }

                            Button(action: approve) {
                                HStack {
                                    if isSubmitting {
                                        ProgressView().tint(.white)
                                    } else {
                                        Image(systemName: "checkmark.circle.fill")
                                        Text("ログインを許可する")
                                            .fontWeight(.bold)
                                    }
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background((sanitizedCode.count == 6 && !isSubmitting) ? Theme.accent : Color.gray.opacity(0.4))
                                .cornerRadius(14)
                            }
                            .disabled(sanitizedCode.count != 6 || isSubmitting)
                        }
                        .padding(24)
                        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 24)
                    }

                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Webログイン承認")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("閉じる") { dismiss() }
                }
            }
            .onAppear {
                if let initialCode {
                    codeInput = String(initialCode.filter { $0.isNumber }.prefix(6))
                }
            }
        }
    }

    private func approve() {
        isSubmitting = true
        localError = nil
        Task {
            let res = await viewModel.approveWebSession(code: sanitizedCode)
            isSubmitting = false
            if let res {
                approvalResult = res
            } else {
                localError = viewModel.errorMessage ?? "承認に失敗しました"
                viewModel.errorMessage = nil
            }
        }
    }
}

// MARK: - Web専用コーチ管理シート

struct WebCoachManagementSheet: View {
    let team: Team
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared
    @Environment(\.dismiss) private var dismiss

    @State private var displayNameInput = ""
    @State private var emailInput = ""
    @State private var selectedRole = "coach"
    @State private var isInviting = false
    @State private var localError: String? = nil

    @State private var latestInviteResult: WebCoachInviteResult? = nil
    @State private var showInviteSuccessAlert = false
    @State private var coachToDelete: WebCoachAccount? = nil
    @State private var showDeleteConfirm = false
    @State private var copiedToast = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        infoBanner
                        inviteFormCard
                        coachesListCard
                    }
                    .padding()
                }

                if copiedToast {
                    VStack {
                        Spacer()
                        Text("招待リンクをコピーしました")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.black.opacity(0.85))
                            .cornerRadius(12)
                            .padding(.bottom, 20)
                    }
                }
            }
            .navigationTitle("Web専用コーチ管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("閉じる") { dismiss() }
                }
            }
            .task {
                await viewModel.fetchWebCoaches(teamID: team.id)
            }
            .alert("コーチを登録しました", isPresented: $showInviteSuccessAlert) {
                if let url = latestInviteResult?.invite_url {
                    Button("招待リンクをコピー") {
                        copyText(url)
                    }
                }
                Button("OK", role: .cancel) {}
            } message: {
                if latestInviteResult?.email_sent == true {
                    Text("招待メールを送信しました。メールが届かない場合は「招待リンクをコピー」からLINE等で直接共有できます。")
                } else {
                    Text("招待リンクを発行しました。「招待リンクをコピー」を押して、LINE等で監督やコーチにお送りください。")
                }
            }
            .alert("Webコーチを削除", isPresented: $showDeleteConfirm, presenting: coachToDelete) { coach in
                Button("削除する", role: .destructive) {
                    Task {
                        _ = await viewModel.deleteWebCoach(teamID: team.id, coachID: coach.id)
                    }
                }
                Button("キャンセル", role: .cancel) {}
            } message: { coach in
                Text("「\(coach.display_name)」のWebアクセス権限を削除しますか？実行すると即座に閲覧できなくなります。")
            }
        }
    }

    private var infoBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundColor(Theme.accent)
                .font(.title3)
            VStack(alignment: .leading, spacing: 4) {
                Text("Android や PC のみを使う監督・顧問向け")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                Text("RowPilot アプリを持っていない指導者でも、メールアドレスとパスワードでチーム記録をブラウザから閲覧できます。なりすましや誤送信を防ぐため、部の代表アドレスではなく指導者個人のメールアドレスを推奨します。")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.75))
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.accent.opacity(0.1))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.accent.opacity(0.25), lineWidth: 1)
        )
    }

    private var inviteFormCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("新しいWebコーチを招待")
                .font(.headline)
                .foregroundColor(.white)

            VStack(spacing: 10) {
                TextField("表示名（例: 山田監督）", text: $displayNameInput)
                    .foregroundColor(.white)
                    .padding(12)
                    .background(Color.white.opacity(0.06))
                    .cornerRadius(10)

                TextField("メールアドレス", text: $emailInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
                    .foregroundColor(.white)
                    .padding(12)
                    .background(Color.white.opacity(0.06))
                    .cornerRadius(10)

                Picker("権限", selection: $selectedRole) {
                    Text("コーチ（閲覧・分析）").tag("coach")
                    Text("閲覧のみ").tag("viewer")
                }
                .pickerStyle(.segmented)
            }

            if let err = localError {
                Text(err)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            Button(action: inviteCoach) {
                HStack {
                    if isInviting {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "envelope.badge.fill")
                        Text("招待リンクを発行する")
                            .fontWeight(.bold)
                    }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background((canSubmitInvite && !isInviting) ? Theme.accent : Color.gray.opacity(0.4))
                .cornerRadius(12)
            }
            .disabled(!canSubmitInvite || isInviting)
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
    }

    private var coachesListCard: some View {
        let currentPlan = TeamDisplayHelper.effectivePlan(for: team, members: viewModel.members)
        let coachLimit = TeamDisplayHelper.webCoachLimit(for: currentPlan)
        let activeCoachCount = viewModel.webCoaches.filter { $0.status != "suspended" }.count

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("登録済みのWebコーチ")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                Text(coachLimit > 0 ? "\(activeCoachCount) / \(coachLimit)名" : "\(viewModel.webCoaches.count)名")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
            }

            if viewModel.webCoaches.isEmpty {
                Text("まだWeb専用コーチは登録されていません。")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 10) {
                    ForEach(viewModel.webCoaches) { coach in
                        coachRow(coach)
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: .white, opacity: 0.04, cornerRadius: 18)
    }

    private func coachRow(_ coach: WebCoachAccount) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(coach.display_name)
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    statusBadge(for: coach)
                }
                Text(coach.email)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
            }
            Spacer()
            Menu {
                Button("招待リンクを再発行してコピー", systemImage: "link") {
                    Task {
                        if let res = await viewModel.reinviteWebCoach(teamID: team.id, coachID: coach.id),
                           let url = res.invite_url {
                            copyText(url)
                        }
                    }
                }
                Button("アクセスを削除", systemImage: "trash", role: .destructive) {
                    coachToDelete = coach
                    showDeleteConfirm = true
                }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundColor(.white.opacity(0.6))
                    .padding(10)
                    .background(Color.white.opacity(0.06))
                    .cornerRadius(8)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .cornerRadius(12)
    }

    private func statusBadge(for coach: WebCoachAccount) -> some View {
        let label: String
        let color: Color
        if coach.isLocked {
            label = "ロック中"
            color = .red
        } else if coach.status == "suspended" {
            label = "停止中"
            color = .red
        } else if coach.status == "active" {
            label = "有効"
            color = .green
        } else {
            label = "設定待ち"
            color = .orange
        }
        return Text(label)
            .font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.2))
            .foregroundColor(color)
            .cornerRadius(4)
    }

    private var canSubmitInvite: Bool {
        !displayNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        emailInput.trimmingCharacters(in: .whitespacesAndNewlines).contains("@")
    }

    private func inviteCoach() {
        isInviting = true
        localError = nil
        let name = displayNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let email = emailInput.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        Task {
            let res = await viewModel.inviteWebCoach(teamID: team.id, displayName: name, email: email, role: selectedRole)
            isInviting = false
            if let res {
                displayNameInput = ""
                emailInput = ""
                latestInviteResult = res
                showInviteSuccessAlert = true
            } else {
                localError = viewModel.errorMessage ?? "招待に失敗しました"
                viewModel.errorMessage = nil
            }
        }
    }

    private func copyText(_ text: String) {
        UIPasteboard.general.string = text
        withAnimation { copiedToast = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation { copiedToast = false }
        }
    }
}
