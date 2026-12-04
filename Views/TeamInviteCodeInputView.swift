import SwiftUI

/// メンバー側：チーム招待コードを入力してチーム参加を申請するView
struct TeamInviteCodeInputView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var settingsManager = SettingsManager.shared
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared
    @ObservedObject private var subManager = SubscriptionManager.shared

    @State private var showingResult = false
    @State private var resultMessage = ""
    @State private var resultSuccess = false
    @State private var isSubmitting = false
    @State private var inviteCode: String = ""
    @FocusState private var isCodeFocused: Bool

    private let teamColor = Color(hex: "10B981")
    private let teamGradient = LinearGradient(colors: [Color(hex: "10B981"), Color(hex: "065F46")], startPoint: .topLeading, endPoint: .bottomTrailing)

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                // チーム特有のグリーンのグラデーション光
                RadialGradient(
                    colors: [teamColor.opacity(0.18), .clear],
                    center: .top,
                    startRadius: 0,
                    endRadius: 400
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 32) {
                        // ヘッダー
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(teamGradient)
                                    .frame(width: 80, height: 80)
                                    .shadow(color: teamColor.opacity(0.5), radius: 16)
                                Image(systemName: "person.3.fill")
                                    .font(.system(size: 32))
                                    .foregroundColor(.white)
                            }
                            .padding(.top, 32)

                            Text("チーム招待コードを入力".localized)
                                .font(.title2)
                                .fontWeight(.black)
                                .foregroundColor(.white)

                            Text("顧問やチームリーダーから発行された\nチーム招待コードを入力してください".localized)
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.6))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }

                        // 共有名の入力・確認
                        VStack(alignment: .leading, spacing: 10) {
                            Text("申請時の表示名".localized)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(.white.opacity(0.5))

                            HStack(spacing: 12) {
                                Image(systemName: "person.fill.checkmark")
                                    .foregroundColor(teamColor)

                                TextField("表示名を入力してください".localized, text: $settingsManager.settings.sharingName)
                                    .textFieldStyle(.plain)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 12)
                                    .background(Color.white.opacity(0.08))
                                    .cornerRadius(8)
                            }

                            if settingsManager.settings.sharingName.isEmpty {
                                Text("⚠️ 申請する前に、上のフィールドに表示名を入力してください。この名前が顧問に表示されます。".localized)
                                    .font(.caption2)
                                    .foregroundColor(.orange)
                            } else {
                                Text("この名前が顧問に表示されます。".localized)
                                    .font(.caption2)
                                    .foregroundColor(.white.opacity(0.4))
                            }
                        }
                        .padding()
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(16)
                        .padding(.horizontal)

                        // コード入力フィールド
                        VStack(spacing: 16) {
                            Text("チーム招待コード".localized)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(.white.opacity(0.5))
                                .frame(maxWidth: .infinity, alignment: .leading)

                            codeTextField(placeholder: "XXXXXXXX")

                            Text("顧問から共有された8文字のチーム招待コード".localized)
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.4))
                        }
                        .padding()
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(16)
                        .padding(.horizontal)

                        // 申請ボタン
                        Button(action: submitRequest) {
                            HStack(spacing: 10) {
                                if isSubmitting || viewModel.isLoading {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    Text("送信中...".localized)
                                        .fontWeight(.bold)
                                } else {
                                    Image(systemName: "paperplane.fill")
                                    Text("チーム参加を申請する".localized)
                                        .fontWeight(.bold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                (isFormValid && !isSubmitting)
                                    ? teamGradient
                                    : LinearGradient(colors: [Color.gray.opacity(0.3)], startPoint: .leading, endPoint: .trailing)
                            )
                            .foregroundColor(.white)
                            .cornerRadius(14)
                            .shadow(color: (isFormValid && !isSubmitting) ? teamColor.opacity(0.4) : .clear, radius: 8)
                        }
                        .disabled(!isFormValid || isSubmitting || viewModel.isLoading)
                        .padding(.horizontal)

                        // 参加の流れ説明
                        VStack(alignment: .leading, spacing: 12) {
                            Label("参加の流れ".localized, systemImage: "info.circle.fill")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundColor(teamColor)

                            VStack(alignment: .leading, spacing: 8) {
                                flowStep(num: "1", text: "顧問からチーム招待コードをもらう".localized)
                                flowStep(num: "2", text: "コードを入力して「チーム参加を申請する」をタップ".localized)
                                flowStep(num: "3", text: "顧問が承認するとチームに追加される".localized)
                                flowStep(num: "4", text: "練習を記録すると顧問の端末に自動配信される".localized)
                            }
                        }
                        .padding()
                        .background(Color.white.opacity(0.04))
                        .cornerRadius(16)
                        .padding(.horizontal)

                        // 仕組みの説明
                        VStack(alignment: .leading, spacing: 8) {
                            Text("ℹ️ チーム参加の仕組み".localized)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(.white.opacity(0.6))
                            Text("あなたの個人データ（練習記録）はあなた自身のiCloudに保存されます。チーム参加により、記録のサマリーと詳細が顧問の端末へ共有されます。個人データの所有権はあなた自身に残ります。")
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.4))
                                .lineSpacing(3)
                        }
                        .padding()
                        .background(Color.white.opacity(0.03))
                        .cornerRadius(12)
                        .padding(.horizontal)
                        .padding(.bottom, 40)
                    }
                }
            }
            .navigationTitle("チーム参加申請".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("閉じる".localized) { dismiss() }
                        .foregroundColor(teamColor)
                }
            }
            .alert(resultSuccess ? "申請完了".localized : "エラー".localized, isPresented: $showingResult) {
                Button("OK".localized) {
                    if resultSuccess { dismiss() }
                }
            } message: {
                Text(resultMessage)
            }
        }
    }

    // MARK: - Subviews

    private func codeTextField(placeholder: String) -> some View {
        TextField(placeholder, text: $inviteCode)
            .textFieldStyle(.plain)
            .font(.system(.title2, design: .monospaced))
            .fontWeight(.bold)
            .multilineTextAlignment(.center)
            .foregroundColor(.white)
            .tracking(4)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.characters)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.white.opacity(0.08))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isCodeFocused ? teamColor.opacity(0.6) : Color.white.opacity(0.1), lineWidth: 1)
            )
            .focused($isCodeFocused)
            .onChange(of: inviteCode) { _, newValue in
                let filtered = String(newValue.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(8))
                if inviteCode != filtered {
                    inviteCode = filtered
                }
            }
    }

    private func flowStep(num: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(teamColor.opacity(0.2))
                    .frame(width: 24, height: 24)
                Text(num)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(teamColor)
            }
            Text(text)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Logic

    private var isFormValid: Bool {
        inviteCode.count == 8
            && !settingsManager.settings.sharingName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func submitRequest() {
        guard !isSubmitting else { return }
        guard !subManager.myUserRecordId.isEmpty else {
            resultSuccess = false
            resultMessage = "ユーザーIDが取得できません。iCloudにサインインしてから再度お試しください。"
            showingResult = true
            return
        }
        
        isSubmitting = true
        Task {
            defer {
                Task { @MainActor in
                    isSubmitting = false
                }
            }
            let displayName = settingsManager.settings.sharingName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !displayName.isEmpty {
                let userRegistered = await viewModel.createUser(
                    userID: subManager.myUserRecordId,
                    displayName: displayName,
                    email: nil,
                    isGhost: 0,
                    entitlement: subManager.ownPlan.rawValue
                )
                if !userRegistered {
                    await MainActor.run {
                        resultSuccess = false
                        resultMessage = viewModel.errorMessage ?? "ユーザー登録に失敗しました。通信状況を確認して再度お試しください。"
                        showingResult = true
                    }
                    return
                }
            }
            let success = await viewModel.joinTeam(
                inviteCode: inviteCode,
                userID: subManager.myUserRecordId
            )
            
            await MainActor.run {
                if success {
                    resultSuccess = true
                    let teamName = viewModel.myTeam?.name ?? "チーム"
                    resultMessage = "「\(teamName)」への参加申請を送信しました。管理者の承認をお待ちください。"
                    // チーム参加状態の変更を通知
                    NotificationCenter.default.post(name: NSNotification.Name("TeamJoinStatusChanged"), object: nil)
                } else {
                    resultSuccess = false
                    resultMessage = viewModel.errorMessage ?? "参加に失敗しました"
                }
                showingResult = true
            }
        }
    }
}

#Preview {
    TeamInviteCodeInputView()
}
