import SwiftUI

struct TeamBatchUploadSheet: View {
    let team: Team
    @EnvironmentObject var app: AppViewModel
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared
    @Environment(\.dismiss) private var dismiss

    @State private var selectedIDs: Set<UUID> = []
    @State private var isUploading = false
    @State private var progressState: TeamBatchUploadProgress? = nil
    @State private var uploadResult: TeamBatchUploadResult? = nil
    @State private var didInitializeSelection = false

    private var candidateRecords: [RowingRecord] {
        app.recordManager.records
            .filter { $0.managerSessionId == nil && !app.recordManager.isExternalImport(recordID: $0.id) }
            .sorted { $0.date > $1.date }
    }

    private var uploadedRecordIDs: Set<String> {
        Set(viewModel.teamWorkouts.map { $0.id })
    }

    private func isUploaded(_ record: RowingRecord) -> Bool {
        if TeamRecordUploader.shared.isUploaded(recordID: record.id, teamID: team.id) {
            return true
        }
        let rawId = record.id.uuidString
        if uploadedRecordIDs.contains(rawId) {
            return true
        }
        let myId = SubscriptionManager.shared.myUserRecordId
        if !myId.isEmpty && uploadedRecordIDs.contains("\(rawId)_\(myId)") {
            return true
        }
        return false
    }

    private var unuploadedRecords: [RowingRecord] {
        candidateRecords.filter { !isUploaded($0) }
    }

    private var selectedUploadableCount: Int {
        unuploadedRecords.filter { selectedIDs.contains($0.id) }.count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                if team.isSuspended {
                    suspendedStateView
                } else if let result = uploadResult {
                    resultSummaryView(result: result)
                } else if candidateRecords.isEmpty {
                    emptyRecordsView
                } else {
                    selectionContentView
                }
            }
            .navigationTitle("記録を一括アップロード")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("閉じる") {
                        dismiss()
                    }
                    .foregroundColor(Theme.accent)
                    .disabled(isUploading)
                }
            }
            .onAppear {
                if !didInitializeSelection {
                    didInitializeSelection = true
                    selectedIDs = Set(unuploadedRecords.map { $0.id })
                }
            }
        }
    }

    private var suspendedStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 46))
                .foregroundColor(.orange)
            Text("チームがアーカイブ中です")
                .font(.headline)
                .foregroundColor(.white)
            Text("アーカイブ中はチームへの新規アップロードはできません。")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .glassCardStyle(glowColor: .orange, opacity: 0.08, cornerRadius: 20)
        .padding()
    }

    private var emptyRecordsView: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.25))
            Text("アップロードできる記録がありません")
                .font(.headline)
                .foregroundColor(.white)
            Text("端末内に個人のトレーニング記録が保存されると、ここからまとめてチームへ共有できます。")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.65))
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 20)
        .padding()
    }

    private var selectionContentView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    headerInfoCard
                    quickSelectionBar
                    recordsListCard
                }
                .padding()
            }

            bottomActionBar
        }
    }

    private var headerInfoCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "icloud.and.arrow.up.fill")
                .font(.title3)
                .foregroundColor(Theme.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text("過去の練習記録をチームにまとめて共有")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                Text("未送信の記録を自動で選択しています。送信済みの記録は重複アップロードを防ぐため選択できません。")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)
    }

    private var quickSelectionBar: some View {
        HStack(spacing: 8) {
            Button(action: {
                selectedIDs = Set(unuploadedRecords.map { $0.id })
            }) {
                Text("未送信をすべて選択 (\(unuploadedRecords.count))")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(unuploadedRecords.isEmpty ? .white.opacity(0.35) : Theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(unuploadedRecords.isEmpty ? Color.white.opacity(0.05) : Theme.accent.opacity(0.14))
                    .clipShape(Capsule())
            }
            .disabled(isUploading || unuploadedRecords.isEmpty)

            Button(action: {
                selectedIDs.removeAll()
            }) {
                Text("解除")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(selectedIDs.isEmpty ? .white.opacity(0.35) : .white.opacity(0.75))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Capsule())
            }
            .disabled(isUploading || selectedIDs.isEmpty)

            Spacer()
        }
    }

    private var recordsListCard: some View {
        VStack(spacing: 0) {
            ForEach(candidateRecords) { record in
                recordRow(record)
                if record.id != candidateRecords.last?.id {
                    Divider()
                        .background(Color.white.opacity(0.08))
                        .padding(.horizontal, 12)
                }
            }
        }
        .background(Color.white.opacity(0.03))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func recordRow(_ record: RowingRecord) -> some View {
        let uploaded = isUploaded(record)
        let isSelected = !uploaded && selectedIDs.contains(record.id)
        let isIndoor = (record.tags?.contains("Indoor") == true) || record.isManagerMode || (record.pm5SerialNumber != nil)

        return Button(action: {
            guard !isUploading && !uploaded else { return }
            if isSelected {
                selectedIDs.remove(record.id)
            } else {
                selectedIDs.insert(record.id)
            }
        }) {
            HStack(spacing: 12) {
                if uploaded {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.white.opacity(0.25))
                } else {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundColor(isSelected ? Theme.accent : .white.opacity(0.3))
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(record.formattedDate)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)

                        Text(isIndoor ? "エルゴ" : "水上")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background((isIndoor ? Color.purple : Theme.accent).opacity(0.2))
                            .foregroundColor(isIndoor ? .purple : Theme.accent)
                            .cornerRadius(4)

                        Spacer()

                        Text(uploaded ? "送信済み" : "未送信")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background((uploaded ? Color.gray : Color.orange).opacity(0.18))
                            .foregroundColor(uploaded ? .white.opacity(0.6) : .orange)
                            .clipShape(Capsule())
                    }

                    HStack(spacing: 10) {
                        Label(record.formattedDistance, systemImage: "ruler")
                        Label(record.formattedDuration, systemImage: "clock")
                        Label(record.formattedPace, systemImage: "speedometer")
                    }
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.6))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(uploaded ? Color.black.opacity(0.22) : Color.clear)
            .opacity(uploaded ? 0.45 : 1.0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isUploading || uploaded)
    }

    private var bottomActionBar: some View {
        VStack(spacing: 10) {
            if isUploading, let progress = progressState {
                VStack(spacing: 6) {
                    ProgressView(
                        value: Double(progress.completed),
                        total: Double(max(progress.total, 1))
                    )
                    .tint(Theme.accent)

                    Text("アップロード中... \(progress.completed) / \(progress.total) 件")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.75))
                }
            }

            Button(action: startBatchUpload) {
                HStack(spacing: 8) {
                    if isUploading {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                    }
                    Text(isUploading ? "アップロード中..." : "選択した \(selectedUploadableCount) 件をアップロード")
                        .fontWeight(.bold)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(
                    (selectedUploadableCount == 0 || isUploading)
                    ? AnyShapeStyle(Color.gray.opacity(0.4))
                    : AnyShapeStyle(Theme.primaryGradient)
                )
                .cornerRadius(14)
            }
            .disabled(selectedUploadableCount == 0 || isUploading)
        }
        .padding()
        .background(.ultraThinMaterial)
        .overlay(
            Divider().background(Color.white.opacity(0.1)),
            alignment: .top
        )
    }

    private func resultSummaryView(result: TeamBatchUploadResult) -> some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill((result.failed == 0 ? Color.green : Color.orange).opacity(0.18))
                    .frame(width: 84, height: 84)
                Image(systemName: result.failed == 0 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 42))
                    .foregroundColor(result.failed == 0 ? .green : .orange)
            }

            Text(result.failed == 0 ? "一括アップロードが完了しました" : "一部の記録をアップロードできませんでした")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)

            VStack(spacing: 8) {
                Text("成功: \(result.succeeded) 件  /  失敗: \(result.failed) 件")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white.opacity(0.85))

                if let msg = result.failureMessage, result.failed > 0 {
                    Text(msg)
                        .font(.caption)
                        .foregroundColor(.red.opacity(0.9))
                        .multilineTextAlignment(.center)
                }
            }

            Button(action: { dismiss() }) {
                Text("完了")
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
        .glassCardStyle(
            glowColor: result.failed == 0 ? .green : .orange,
            opacity: 0.08,
            cornerRadius: 24
        )
        .padding()
    }

    private func startBatchUpload() {
        let targets = candidateRecords
            .filter { !isUploaded($0) && selectedIDs.contains($0.id) }
            .map { app.recordManager.resolvedRecord($0) }
        guard !targets.isEmpty else { return }

        isUploading = true
        progressState = TeamBatchUploadProgress(total: targets.count, completed: 0, succeeded: 0, failed: 0)

        Task {
            let result = await TeamRecordUploader.shared.uploadRecordsBatch(records: targets) { progress in
                progressState = progress
            }
            await viewModel.fetchTeamWorkouts(teamID: team.id)
            isUploading = false
            uploadResult = result
        }
    }
}
