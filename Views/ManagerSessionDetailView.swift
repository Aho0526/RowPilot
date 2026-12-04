import SwiftUI

struct ManagerSessionDetailView: View {
    let records: [RowingRecord]

    @EnvironmentObject var appViewModel: AppViewModel
    @ObservedObject private var subManager = SubscriptionManager.shared
    @ObservedObject private var teamViewModel = CloudflareTeamViewModel.shared
    @State private var showMaxPlanAlert = false
    @State private var showSubscriptionView = false
    @State private var showingShareHelp = false
    @State private var showingBulkAssignSheet = false
    @State private var shareFeedbackMessage: String? = nil
    @State private var showShareFeedbackAlert = false

    private var latestRecords: [RowingRecord] {
        records.map { r in
            appViewModel.recordManager.records.first(where: { $0.id == r.id }) ?? r
        }
    }

    private var canProxyUploadToTeam: Bool {
        guard let team = teamViewModel.myTeam, !team.isSuspended else { return false }
        let role = (teamViewModel.myRole ?? "").lowercased()
        return ["owner", "admin", "manager"].contains(role)
    }

    private var assignableMembers: [CloudflareUser] {
        teamViewModel.members.filter { $0.role.lowercased() != "pending" }
    }
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 16) {
                    // Header Card
                    VStack(spacing: 8) {
                        Image(systemName: "person.3.sequence.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(Theme.primaryGradient)
                        
                        Text("Manager Session".localized)
                            .font(Theme.headerFont())
                            .foregroundColor(Theme.textMain)
                        
                        if let firstRecord = latestRecords.first {
                            Text(firstRecord.formattedDate)
                                .font(.subheadline)
                                .foregroundColor(Theme.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(Theme.cardBackground)
                    .cornerRadius(20)
                    
                    // Team Bulk Assign Card
                    if canProxyUploadToTeam && !assignableMembers.isEmpty {
                        Button {
                            showingBulkAssignSheet = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.3.fill")
                                    .font(.title3)
                                    .foregroundColor(Theme.accent)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("セッション全体をチームへ一括共有")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundColor(Theme.textMain)
                                    Text("各PM5に選手を割り当て、同じセッションとして比較可能にします")
                                        .font(.caption)
                                        .foregroundColor(Theme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(Theme.textSecondary)
                            }
                            .padding()
                            .background(Theme.accent.opacity(0.1))
                            .cornerRadius(16)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Theme.accent.opacity(0.35), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // Session Batch CSV Export Button
                    if !latestRecords.isEmpty {
                        Button {
                            if subManager.canUseCSVExport {
                                WorkoutShareManager.shared.presentMultiCSVShareSheet(
                                    for: latestRecords.sorted { ($0.pm5CustomName ?? "") < ($1.pm5CustomName ?? "") },
                                    titlePrefix: "ManagerSession"
                                )
                            } else {
                                showMaxPlanAlert = true
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: subManager.canUseCSVExport ? "tablecells.badge.ellipsis" : "lock.fill")
                                    .foregroundColor(subManager.canUseCSVExport ? .green : .orange)
                                Text("セッション全体を一括CSVエクスポート".localized)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(Theme.textMain)
                                Spacer()
                                Image(systemName: "square.and.arrow.up")
                                    .font(.caption)
                                    .foregroundColor(Theme.textSecondary)
                            }
                            .padding()
                            .background(Theme.cardBackground)
                            .cornerRadius(16)
                        }
                        .buttonStyle(.plain)
                    }

                    // Device Records List
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Connected Devices".localized)
                            .font(Theme.subHeaderFont())
                            .foregroundColor(Theme.textMain)
                            .padding(.horizontal, 4)
                        
                        ForEach(latestRecords.sorted { ($0.pm5CustomName ?? "") < ($1.pm5CustomName ?? "") }) { record in
                            ManagerDeviceCardView(
                                record: record,
                                currentPlan: subManager.canUseCSVExport ? .max : subManager.currentPlan,
                                teamMembers: canProxyUploadToTeam ? assignableMembers : [],
                                onCSVExportLocked: { showMaxPlanAlert = true },
                                onShowShareHelp: { showingShareHelp = true },
                                onAssignTeamMember: { member in
                                    let prepared = WorkoutShareManager.shared.prepareManagerRecord(record)
                                    TeamRecordUploader.shared.uploadManual(record: prepared, targetAthleteId: member.id)
                                }
                            )
                        }
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Manager Session Detail".localized)
        .navigationBarTitleDisplayMode(.inline)
        .alert("RowPilot MAX Exclusive".localized, isPresented: $showMaxPlanAlert) {
            Button("Cancel".localized, role: .cancel) { }
            Button("View Plans".localized) {
                showSubscriptionView = true
            }
        } message: {
            Text("CSV export is a RowPilot MAX exclusive feature. Upgrade to unlock this feature.".localized)
        }
        .sheet(isPresented: $showSubscriptionView) {
            NavigationStack {
                SubscriptionView()
            }
        }
        .sheet(isPresented: $showingShareHelp) {
            ShareHelpView()
        }
        .sheet(isPresented: $showingBulkAssignSheet) {
            ManagerSessionBulkAssignSheet(
                records: latestRecords.sorted { ($0.pm5CustomName ?? "") < ($1.pm5CustomName ?? "") },
                members: assignableMembers
            ) { result in
                if result.failed == 0 {
                    shareFeedbackMessage = "\(result.succeeded)件の記録を同一セッションとしてチームへ共有しました。"
                } else {
                    shareFeedbackMessage = "成功 \(result.succeeded)件 / 失敗 \(result.failed)件" + (result.failureMessage.map { "\n\($0)" } ?? "")
                }
                showShareFeedbackAlert = true
            }
        }
        .alert("チーム共有", isPresented: $showShareFeedbackAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareFeedbackMessage ?? "")
        }
        .task {
            await teamViewModel.fetchMyTeam()
            if let team = teamViewModel.myTeam {
                await teamViewModel.fetchMembers(teamID: team.id)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("TeamWorkoutUploadSuccess"))) { notif in
            shareFeedbackMessage = (notif.userInfo?["message"] as? String) ?? "記録がチームに共有されました。"
            showShareFeedbackAlert = true
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("TeamWorkoutUploadFailed"))) { notif in
            shareFeedbackMessage = (notif.userInfo?["error"] as? String) ?? "記録の共有に失敗しました。"
            showShareFeedbackAlert = true
        }
    }
}

// MARK: - Manager Device Card View
struct ManagerDeviceCardView: View {
    let record: RowingRecord
    let currentPlan: SubscriptionPlan
    var teamMembers: [CloudflareUser] = []
    let onCSVExportLocked: () -> Void
    let onShowShareHelp: () -> Void
    var onAssignTeamMember: ((CloudflareUser) -> Void)? = nil
    
    private var titleText: String {
        if let custom = record.pm5CustomName, !custom.isEmpty {
            return custom
        }
        if let serial = record.pm5SerialNumber, !serial.isEmpty {
            return serial
        }
        return "Unknown PM5"
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titleText)
                        .font(.headline)
                        .foregroundColor(Theme.textMain)
                    if let serial = record.pm5SerialNumber, record.pm5CustomName != nil {
                        Text(serial)
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }
                }
                Spacer()
                
                HStack(spacing: 4) {
                    Menu {
                        Button {
                            let prepared = WorkoutShareManager.shared.prepareManagerRecord(record)
                            WorkoutShareManager.shared.presentShareSheet(for: prepared)
                        } label: {
                            Label("Share RowPilot Data (.rowpilot)".localized, systemImage: "doc.text")
                        }
                        
                        Button {
                            if currentPlan.hasCSVExport {
                                let prepared = WorkoutShareManager.shared.prepareManagerRecord(record)
                                WorkoutShareManager.shared.presentCSVShareSheet(for: prepared)
                            } else {
                                onCSVExportLocked()
                            }
                        } label: {
                            if currentPlan.hasCSVExport {
                                Label("Export CSV (.csv)".localized, systemImage: "tablecells")
                            } else {
                                Label("Export CSV (.csv) 👑".localized, systemImage: "tablecells")
                            }
                        }

                        if !teamMembers.isEmpty, let onAssign = onAssignTeamMember {
                            Menu {
                                ForEach(teamMembers) { member in
                                    Button(member.display_name) {
                                        onAssign(member)
                                    }
                                }
                            } label: {
                                Label("チームメンバーへ代理登録".localized, systemImage: "person.badge.plus")
                            }
                        }
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.title3)
                            .foregroundColor(Theme.accent)
                            .padding(6)
                            .contentShape(Rectangle())
                    }
                    
                    Button {
                        onShowShareHelp()
                    } label: {
                        Image(systemName: "questionmark.circle")
                            .font(.title3)
                            .foregroundColor(Theme.accent)
                            .padding(6)
                            .contentShape(Rectangle())
                    }
                }
            }
            
            Divider()
                .background(Theme.textSecondary.opacity(0.2))
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                DetailMetricRow(icon: "clock.fill", label: "Duration", value: record.formattedDuration)
                DetailMetricRow(icon: "ruler.fill", label: "Distance", value: record.formattedDistance)
                DetailMetricRow(icon: "timer", label: "Pace", value: record.formattedPace)
                DetailMetricRow(icon: "metronome.fill", label: "Avg SPM", value: record.averageSPM > 0 ? "\(record.averageSPM)" : "-")
                if let watt = record.averageWatt {
                    DetailMetricRow(icon: "bolt.fill", label: "Avg Watt", value: "\(watt) W")
                } else {
                    DetailMetricRow(icon: "bolt.fill", label: "Avg Watt", value: "N/A")
                }
            }
            
            // 詳細確認リンク
            NavigationLink {
                RecordDetailView(record: record)
            } label: {
                HStack {
                    Text("View Details".localized)
                        .font(.caption)
                        .fontWeight(.semibold)
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                }
                .foregroundColor(Theme.accent)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 4)
            }
        }
        .padding()
        .background(Theme.cardBackground)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.accent.opacity(0.2), lineWidth: 1)
        )
    }
}

struct DetailMetricRow: View {
    let icon: String
    let label: String
    let value: String
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(Theme.accent)
                .font(.subheadline)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(label.localized)
                    .font(.caption2)
                    .foregroundColor(Theme.textSecondary)
                Text(value)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(Theme.textMain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ManagerSessionBulkAssignSheet: View {
    let records: [RowingRecord]
    let members: [CloudflareUser]
    let onCompleted: (TeamBatchUploadResult) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var athleteByRecordID: [UUID: String] = [:]
    @State private var isUploading = false
    @State private var didInit = false

    private var assignedCount: Int {
        athleteByRecordID.values.filter { !$0.isEmpty }.count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        ForEach(records) { rec in
                            let pmName = rec.pm5CustomName ?? rec.pm5SerialNumber ?? "PM5"
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(pmName)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundColor(Theme.textMain)
                                    Text("\(Int(rec.distance.rounded()))m ・ \(rec.formattedDuration) ・ \(rec.formattedPace)")
                                        .font(.caption)
                                        .foregroundColor(Theme.textSecondary)
                                }
                                Spacer()
                                Picker("選手", selection: Binding(
                                    get: { athleteByRecordID[rec.id] ?? "" },
                                    set: { athleteByRecordID[rec.id] = $0 }
                                )) {
                                    Text("未割当").tag("")
                                    ForEach(members) { m in
                                        Text(m.display_name).tag(m.id)
                                    }
                                }
                                .tint(Theme.accent)
                            }
                            .padding()
                            .background(Theme.cardBackground)
                            .cornerRadius(14)
                        }

                        let selectedIds = athleteByRecordID.values.filter { !$0.isEmpty }
                        let hasDuplicateAthlete = Set(selectedIds).count != selectedIds.count
                        if hasDuplicateAthlete {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("同じ選手が複数のPM5に割り当てられています。意図した割り当てか確認してください。")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.orange.opacity(0.14))
                            .cornerRadius(10)
                        }

                        Button {
                            isUploading = true
                            Task {
                                let res = await TeamRecordUploader.shared.uploadManagerSessionRecords(
                                    records: records,
                                    athleteByRecordID: athleteByRecordID
                                )
                                await MainActor.run {
                                    isUploading = false
                                    dismiss()
                                    onCompleted(res)
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isUploading {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "icloud.and.arrow.up.fill")
                                }
                                Text(isUploading ? "アップロード中..." : "割り当てた \(assignedCount) 件を一括共有")
                                    .fontWeight(.bold)
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(assignedCount > 0 ? AnyShapeStyle(Theme.primaryGradient) : AnyShapeStyle(Color.gray.opacity(0.3)))
                            .cornerRadius(14)
                        }
                        .disabled(isUploading || assignedCount == 0)
                        .padding(.top, 8)
                    }
                    .padding()
                }
            }
            .navigationTitle("セッション一括チーム共有")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("キャンセル") { dismiss() }
                        .foregroundColor(Theme.accent)
                        .disabled(isUploading)
                }
            }
            .onAppear {
                guard !didInit else { return }
                didInit = true
                var usedMemberIds: Set<String> = []
                // 1パス目: 完全一致を優先して重複割当を防ぐ
                for rec in records {
                    let custom = (rec.pm5CustomName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    guard !custom.isEmpty else { continue }
                    if let exact = members.first(where: {
                        !usedMemberIds.contains($0.id) &&
                        $0.display_name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == custom
                    }) {
                        athleteByRecordID[rec.id] = exact.id
                        usedMemberIds.insert(exact.id)
                    }
                }
                // 2パス目: 未割当のPM5に対して部分一致（すでに割当済みの選手は除外）
                for rec in records where athleteByRecordID[rec.id] == nil {
                    let custom = (rec.pm5CustomName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    guard !custom.isEmpty else { continue }
                    if let partial = members.first(where: {
                        let mn = $0.display_name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        return !usedMemberIds.contains($0.id) && mn.count >= 2 && custom.contains(mn)
                    }) {
                        athleteByRecordID[rec.id] = partial.id
                        usedMemberIds.insert(partial.id)
                    }
                }
            }
        }
    }
}
