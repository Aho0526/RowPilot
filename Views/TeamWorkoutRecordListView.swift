import SwiftUI

struct TeamWorkoutRecordListView: View {
    let workouts: [CloudflareWorkoutRecord]
    @Binding var filter: TeamWorkoutFilterState

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var teamViewModel: CloudflareTeamViewModel
    @ObservedObject private var subManager = SubscriptionManager.shared
    @State private var showFilterSheet = false

    init(
        workouts: [CloudflareWorkoutRecord],
        filter: Binding<TeamWorkoutFilterState> = .constant(TeamWorkoutFilterState())
    ) {
        self.workouts = workouts
        self._filter = filter
    }

    /// ページネーション追加読み込みにリアルタイム追従するデータソース
    private var liveWorkouts: [CloudflareWorkoutRecord] {
        teamViewModel.teamWorkouts.isEmpty ? workouts : teamViewModel.teamWorkouts
    }

    private var filteredWorkouts: [CloudflareWorkoutRecord] {
        filter.apply(to: liveWorkouts)
    }

    private var personalRecordIDs: Set<String> {
        TeamWorkoutAnalyticsEngine.personalRecordIds(in: liveWorkouts)
    }

    private var athleteOptions: [TeamWorkoutAthleteOption] {
        TeamWorkoutFilterState.athleteOptions(
            members: teamViewModel.members,
            workouts: liveWorkouts
        )
    }

    private let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()

    private let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M/d"
        return f
    }()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if liveWorkouts.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 48))
                        .foregroundColor(.white.opacity(0.2))
                    Text("まだトレーニング記録がありません".localized)
                        .font(.headline)
                        .foregroundColor(.white.opacity(0.5))
                }
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        if filter.isActive {
                            activeFilterBanner
                        }

                        if filteredWorkouts.isEmpty {
                            VStack(spacing: 14) {
                                Image(systemName: "line.3.horizontal.decrease.circle")
                                    .font(.system(size: 42))
                                    .foregroundColor(.white.opacity(0.25))
                                Text("条件に一致するトレーニング記録がありません".localized)
                                    .font(.subheadline)
                                    .foregroundColor(.white.opacity(0.6))
                                Button(action: { filter.reset() }) {
                                    Text("絞り込みを解除".localized)
                                        .font(.caption)
                                        .fontWeight(.bold)
                                        .foregroundColor(Theme.accent)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(Theme.accent.opacity(0.14))
                                        .clipShape(Capsule())
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                        } else {
                            VStack(spacing: 16) {
                                ForEach(filteredWorkouts) { record in
                                    workoutListRow(record: record)
                                    if record.id != filteredWorkouts.last?.id {
                                        Divider().background(Color.white.opacity(0.08))
                                    }
                                }
                            }
                            .padding()
                            .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 20)

                            if teamViewModel.hasMoreTeamWorkouts, let teamId = teamViewModel.myTeam?.id {
                                Button(action: {
                                    Task { await teamViewModel.fetchMoreTeamWorkouts(teamID: teamId) }
                                }) {
                                    HStack(spacing: 8) {
                                        if teamViewModel.isLoadingMoreWorkouts {
                                            ProgressView().tint(Theme.accent)
                                        } else {
                                            Image(systemName: "arrow.down.circle")
                                        }
                                        Text(teamViewModel.isLoadingMoreWorkouts ? "読み込み中...".localized : "さらに読み込む".localized)
                                            .fontWeight(.semibold)
                                    }
                                    .font(.subheadline)
                                    .foregroundColor(Theme.accent)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Theme.accent.opacity(0.12))
                                    .cornerRadius(14)
                                }
                                .disabled(teamViewModel.isLoadingMoreWorkouts)
                            }
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("トレーニング記録".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 14) {
                    if subManager.canUseCSVExport && !filteredWorkouts.isEmpty {
                        Button(action: {
                            WorkoutShareManager.shared.presentTeamWorkoutsCSVShareSheet(
                                for: filteredWorkouts,
                                teamName: teamViewModel.myTeam?.name ?? "Team"
                            )
                        }) {
                            Image(systemName: "square.and.arrow.up")
                                .foregroundColor(Theme.accent)
                        }
                        .accessibilityLabel("CSVエクスポート")
                    }

                    Button(action: { showFilterSheet = true }) {
                        Image(systemName: filter.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                            .foregroundColor(Theme.accent)
                    }
                    .accessibilityLabel("絞り込み")

                    Button("閉じる".localized) {
                        dismiss()
                    }
                    .foregroundColor(Theme.accent)
                }
            }
        }
        .sheet(isPresented: $showFilterSheet) {
            TeamWorkoutFilterSheet(
                filter: $filter,
                athleteOptions: athleteOptions,
                allWorkouts: liveWorkouts
            )
        }
    }

    private var activeFilterBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal.decrease.circle.fill")
                .font(.caption)
                .foregroundColor(Theme.accent)
            Text("絞り込み中 (\(filter.activeCount)件の条件) ・ \(filteredWorkouts.count)件表示")
                .font(.caption)
                .foregroundColor(.white.opacity(0.8))
            Spacer()
            Button(action: { filter.reset() }) {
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
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
    }

    private func workoutListRow(record: CloudflareWorkoutRecord) -> some View {
        let isPR = personalRecordIDs.contains(record.id)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    if let date = record.recordedDate {
                        Text("\(dayFormatter.string(from: date))日")
                            .font(.system(.subheadline, design: .default))
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        Text(monthFormatter.string(from: date))
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.5))
                    } else {
                        Text("--")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
                .frame(width: 44, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text(record.athlete_name ?? "不明".localized)
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundColor(.white.opacity(0.5))
                        if isPR {
                            Text("PR")
                                .font(.system(size: 8, weight: .black))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.yellow.opacity(0.24))
                                .foregroundColor(.yellow)
                                .clipShape(Capsule())
                        }
                    }
                    Text(record.workoutSummary)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(Theme.accent)
                }

                Spacer()

                Text(record.recordSummaryText)
                    .font(.system(.subheadline, design: .monospaced))
                    .foregroundColor(.white)

                NavigationLink(destination: TeamWorkoutRecordDetailView(record: record).environmentObject(teamViewModel)) {
                    HStack(spacing: 2) {
                        Text("詳細".localized)
                            .font(.caption)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                    }
                    .foregroundColor(Theme.accent)
                }
            }

            let hasBadges = !record.visibleTags.isEmpty
                || record.resolvedRPE != nil
                || (record.review_count ?? 0) > 0
                || (record.comment_count ?? 0) > 0
                || record.resolvedManagerSessionId != nil
            if hasBadges {
                HStack(spacing: 6) {
                    if record.resolvedManagerSessionId != nil {
                        Text("Session")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.purple.opacity(0.24))
                            .foregroundColor(.purple)
                            .clipShape(Capsule())
                    }
                    if let rpe = record.resolvedRPE {
                        Text("RPE \(rpe)")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.2))
                            .foregroundColor(.orange)
                            .clipShape(Capsule())
                    }
                    ForEach(record.visibleTags.prefix(3), id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 9, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.1))
                            .foregroundColor(.white.opacity(0.8))
                            .clipShape(Capsule())
                    }
                    Spacer()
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
                .padding(.leading, 58)
            }
        }
        .padding(.vertical, 8)
    }
}
