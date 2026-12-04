import SwiftUI
import Charts

struct TeamAnalyticsHubView: View {
    @ObservedObject private var teamViewModel = CloudflareTeamViewModel.shared

    enum HubTab: String, CaseIterable, Identifiable {
        case leaderboards = "ランキング"
        case trends = "推移・効率"
        case compare = "選手比較"
        var id: String { rawValue }
    }

    @State private var selectedTab: HubTab = .leaderboards
    @State private var selectedPiece: StandardRowingPiece = .m2000
    @State private var leaderboardModeFilter: TeamWorkoutTypeFilter = .erg
    @State private var sortMode: LeaderboardSortMode = .rawPace

    @State private var selectedAthleteId: String = ""
    @State private var trendPieceFilter: StandardRowingPiece = .m2000
    @State private var comparedAthleteIds: [String] = []

    private var activeMembers: [CloudflareUser] {
        teamViewModel.members.filter { $0.role.lowercased() != "pending" }
    }

    private var leaderboardEntries: [TeamLeaderboardEntry] {
        TeamWorkoutAnalyticsEngine.leaderboard(
            for: selectedPiece,
            typeFilter: leaderboardModeFilter,
            sortMode: sortMode,
            workouts: teamViewModel.teamWorkouts,
            members: teamViewModel.members
        )
    }

    private var athleteSummaries: [TeamAthleteSummary] {
        TeamWorkoutAnalyticsEngine.athleteSummaries(
            workouts: teamViewModel.teamWorkouts,
            members: teamViewModel.members
        )
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    Picker("分析メニュー", selection: $selectedTab) {
                        ForEach(HubTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch selectedTab {
                    case .leaderboards:
                        leaderboardsContent
                    case .trends:
                        trendsContent
                    case .compare:
                        compareContent
                    }
                }
                .padding()
            }
        }
        .navigationTitle("チーム分析・ランキング")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if selectedAthleteId.isEmpty {
                selectedAthleteId = activeMembers.first?.id ?? teamViewModel.teamWorkouts.first?.athlete_id ?? ""
            }
            if comparedAthleteIds.isEmpty {
                comparedAthleteIds = Array(activeMembers.prefix(2).map(\.id))
            }
        }
    }

    // MARK: - 1. Leaderboards & PR

    private var leaderboardsContent: some View {
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(StandardRowingPiece.allCases) { piece in
                            let selected = selectedPiece == piece
                            Button {
                                selectedPiece = piece
                            } label: {
                                Text(piece.displayName)
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selected ? Theme.accent : Color.white.opacity(0.08))
                                    .foregroundColor(selected ? .white : .white.opacity(0.75))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack {
                    Picker("種目", selection: $leaderboardModeFilter) {
                        ForEach(TeamWorkoutTypeFilter.allCases) { t in
                            Text(t.displayName).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Picker("並び順", selection: $sortMode) {
                    ForEach(LeaderboardSortMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding()
            .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)

            if leaderboardEntries.isEmpty {
                emptyStateCard(
                    icon: "trophy",
                    title: "\(selectedPiece.displayName) の対象記録がありません",
                    subtitle: sortMode == .rawPace
                        ? "標準メニューに該当する記録が登録されると順位表が表示されます。"
                        : "体重またはパワーが登録された記録が不足しています。"
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(leaderboardEntries) { entry in
                        NavigationLink {
                            TeamWorkoutRecordDetailView(record: entry.workout)
                                .environmentObject(teamViewModel)
                        } label: {
                            leaderboardRow(entry)
                        }
                        .buttonStyle(.plain)

                        if entry.id != leaderboardEntries.last?.id {
                            Divider().background(Color.white.opacity(0.08)).padding(.horizontal, 12)
                        }
                    }
                }
                .padding(.vertical, 6)
                .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 18)
            }
        }
    }

    private func leaderboardRow(_ entry: TeamLeaderboardEntry) -> some View {
        HStack(spacing: 12) {
            Text("\(entry.rank)")
                .font(.system(.headline, design: .rounded).weight(.black))
                .foregroundColor(entry.rank <= 3 ? Theme.accent : .white.opacity(0.65))
                .frame(width: 28, alignment: .center)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.athleteName)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                    Text(entry.isErg ? "ERG" : "WATER")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(entry.isErg ? Theme.accent.opacity(0.18) : Color.blue.opacity(0.22))
                        .foregroundColor(entry.isErg ? Theme.accent : .cyan)
                        .clipShape(Capsule())
                }

                HStack(spacing: 8) {
                    if entry.piece.isTimeBased {
                        Text(entry.workout.formattedDistance)
                    } else {
                        Text(entry.workout.formattedDurationShort)
                    }
                    if let adj = entry.adjustedSplitSec {
                        Text("補正 \(TeamWorkoutAnalyticsEngine.formatSplit(adj))")
                    }
                    if let wkg = entry.wattsPerKg {
                        Text(String(format: "%.2f W/kg", wkg))
                    }
                }
                .font(.caption2)
                .foregroundColor(.white.opacity(0.62))
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(TeamWorkoutAnalyticsEngine.formatSplit(entry.rawSplitSec))
                    .font(.system(.subheadline, design: .monospaced).weight(.bold))
                    .foregroundColor(.white)
                if let date = entry.workout.recordedDate {
                    Text(date, format: .dateTime.month().day())
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.45))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - 2. Athlete Trends & Physiological Efficiency

    private struct TrendPoint: Identifiable {
        let id: String
        let date: Date
        let splitSec: Double?
        let watt: Double?
        let efficiency: Double?
    }

    private var trendsContent: some View {
        let athleteWorkouts = teamViewModel.teamWorkouts
            .filter { TeamWorkoutAnalyticsEngine.athleteParticipates($0, athleteId: selectedAthleteId) }
            .sorted { ($0.recordedDate ?? .distantPast) < ($1.recordedDate ?? .distantPast) }

        let piecePoints: [TrendPoint] = athleteWorkouts.compactMap { w in
            guard TeamWorkoutAnalyticsEngine.classifyStandardPiece(w) == trendPieceFilter,
                  let d = w.recordedDate,
                  let sp = w.split_500m_sec, sp > 0 else { return nil }
            let eff = w.average_watt.flatMap { watt in w.avg_heart_rate.flatMap { TeamWorkoutAnalyticsEngine.wattsPerBpm(watt: watt, heartRate: $0) } }
            return TrendPoint(id: w.id, date: d, splitSec: sp, watt: w.average_watt, efficiency: eff)
        }

        let efficiencyPoints: [TrendPoint] = athleteWorkouts.compactMap { w in
            guard let d = w.recordedDate,
                  let watt = w.average_watt,
                  let hr = w.avg_heart_rate,
                  let eff = TeamWorkoutAnalyticsEngine.wattsPerBpm(watt: watt, heartRate: hr) else { return nil }
            return TrendPoint(id: w.id, date: d, splitSec: w.split_500m_sec, watt: watt, efficiency: eff)
        }

        return VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("対象選手")
                        .font(.subheadline)
                        .foregroundColor(.white)
                    Spacer()
                    Picker("選手", selection: $selectedAthleteId) {
                        ForEach(activeMembers) { m in
                            Text(m.display_name).tag(m.id)
                        }
                    }
                    .tint(Theme.accent)
                }

                HStack {
                    Text("メニュー推移")
                        .font(.subheadline)
                        .foregroundColor(.white)
                    Spacer()
                    Picker("メニュー", selection: $trendPieceFilter) {
                        ForEach(StandardRowingPiece.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .tint(Theme.accent)
                }
            }
            .padding()
            .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)

            // 標準メニュー スプリット推移
            VStack(alignment: .leading, spacing: 10) {
                Text("\(trendPieceFilter.displayName) ペース推移")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)

                if piecePoints.isEmpty {
                    Text("該当メニューの推移データがまだありません。")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.5))
                        .padding(.vertical, 12)
                } else {
                    let splits = piecePoints.compactMap(\.splitSec)
                    let minS = (splits.min() ?? 90) - 3
                    let maxS = (splits.max() ?? 150) + 3
                    Chart(piecePoints) { pt in
                        if let sp = pt.splitSec {
                            LineMark(
                                x: .value("日付", pt.date),
                                y: .value("ペース", -sp)
                            )
                            .foregroundStyle(Theme.accent)
                            PointMark(
                                x: .value("日付", pt.date),
                                y: .value("ペース", -sp)
                            )
                            .foregroundStyle(.white)
                        }
                    }
                    .chartYScale(domain: -maxS ... -minS)
                    .chartYAxis {
                        AxisMarks { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let v = value.as(Double.self) {
                                    Text(TeamWorkoutAnalyticsEngine.formatSplit(-v)).font(.caption2)
                                }
                            }
                        }
                    }
                    .frame(height: 190)
                }
            }
            .padding()
            .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)

            // 有酸素効率 (Watt / BPM) 推移
            VStack(alignment: .leading, spacing: 10) {
                Text("有酸素効率推移 (Watt / BPM)")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)

                if efficiencyPoints.isEmpty {
                    Text("パワーと心拍数の両方が記録されたワークアウトがまだありません。")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.5))
                        .padding(.vertical, 12)
                } else {
                    Chart(efficiencyPoints) { pt in
                        if let eff = pt.efficiency {
                            LineMark(
                                x: .value("日付", pt.date),
                                y: .value("Watt/BPM", eff)
                            )
                            .foregroundStyle(.green)
                            PointMark(
                                x: .value("日付", pt.date),
                                y: .value("Watt/BPM", eff)
                            )
                            .foregroundStyle(.white)
                        }
                    }
                    .frame(height: 180)
                }
            }
            .padding()
            .glassCardStyle(glowColor: .green, opacity: 0.06, cornerRadius: 18)

            // クルー連動集計を含む選手別サマリー一覧
            VStack(alignment: .leading, spacing: 10) {
                Text("選手別サマリー (クルー同乗距離含む)")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)

                ForEach(athleteSummaries) { summary in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(summary.displayName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.white)
                            HStack(spacing: 8) {
                                Text("\(summary.workoutCount)回")
                                if summary.crewLinkedCount > 0 {
                                    Text("クルー+\(summary.crewLinkedCount)")
                                        .foregroundColor(Theme.accent)
                                }
                                if let avgSplit = summary.avgSplitSec {
                                    Text("平均 \(TeamWorkoutAnalyticsEngine.formatSplit(avgSplit))")
                                }
                                if let wkg = summary.avgWattsPerKg {
                                    Text(String(format: "%.2f W/kg", wkg))
                                }
                            }
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.6))
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(String(format: "%.1f km", summary.totalDistanceM / 1000.0))
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(.white)
                            if let eff = summary.avgWattPerBpm {
                                Text(String(format: "%.2f W/bpm", eff))
                                    .font(.caption2)
                                    .foregroundColor(.green)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    if summary.id != athleteSummaries.last?.id {
                        Divider().background(Color.white.opacity(0.08))
                    }
                }
            }
            .padding()
            .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
        }
    }

    // MARK: - 3. Multi-Athlete Overlay Comparison (2-4 athletes)

    private struct OverlayPoint: Identifiable {
        let id: String
        let athlete: String
        let splitNumber: Int
        let paceSec: Double
    }

    private var compareContent: some View {
        let selectedWorkouts: [(member: CloudflareUser, workout: CloudflareWorkoutRecord)] = comparedAthleteIds.compactMap { aid in
            guard let member = activeMembers.first(where: { $0.id == aid }) else { return nil }
            let matching = teamViewModel.teamWorkouts.filter {
                $0.athlete_id == aid &&
                TeamWorkoutAnalyticsEngine.classifyStandardPiece($0) == trendPieceFilter &&
                ($0.decodedSummary?.splits?.isEmpty == false || $0.decodedSummary?.series?.isEmpty == false)
            }
            guard let latestOrBest = matching.min(by: { ($0.split_500m_sec ?? 9999) < ($1.split_500m_sec ?? 9999) }) else {
                return nil
            }
            return (member, latestOrBest)
        }

        let overlayData: [OverlayPoint] = selectedWorkouts.flatMap { pair -> [OverlayPoint] in
            let splits = pair.workout.decodedSummary?.splits ?? []
            if !splits.isEmpty {
                return splits.compactMap { sp in
                    guard sp.paceSec > 40, sp.paceSec < 420 else { return nil }
                    return OverlayPoint(id: "\(pair.member.id)_\(sp.index)", athlete: pair.member.display_name, splitNumber: sp.index, paceSec: sp.paceSec)
                }
            }
            return []
        }

        return VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("比較する選手を選択 (最大4名)")
                    .font(.caption.weight(.bold))
                    .foregroundColor(Theme.accent)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(activeMembers) { m in
                            let selected = comparedAthleteIds.contains(m.id)
                            Button {
                                if selected {
                                    comparedAthleteIds.removeAll { $0 == m.id }
                                } else if comparedAthleteIds.count < 4 {
                                    comparedAthleteIds.append(m.id)
                                }
                            } label: {
                                Text(m.display_name)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selected ? Theme.accent : Color.white.opacity(0.08))
                                    .foregroundColor(selected ? .white : .white.opacity(0.75))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack {
                    Text("比較対象メニュー")
                        .font(.subheadline)
                        .foregroundColor(.white)
                    Spacer()
                    Picker("メニュー", selection: $trendPieceFilter) {
                        ForEach(StandardRowingPiece.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .tint(Theme.accent)
                }
            }
            .padding()
            .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)

            if overlayData.isEmpty {
                emptyStateCard(
                    icon: "chart.xyaxis.line",
                    title: "重ね合わせ可能なスプリットデータがありません",
                    subtitle: "選択した選手の \(trendPieceFilter.displayName) にスプリット明細付き記録があると、ラップペースを重ねて比較できます。"
                )
            } else {
                let paces = overlayData.map(\.paceSec)
                let minP = (paces.min() ?? 90) - 3
                let maxP = (paces.max() ?? 150) + 3
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(trendPieceFilter.displayName) スプリット重ね合わせ")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)

                    Chart(overlayData) { pt in
                        LineMark(
                            x: .value("スプリット", pt.splitNumber),
                            y: .value("ペース", -pt.paceSec)
                        )
                        .foregroundStyle(by: .value("選手", pt.athlete))
                        PointMark(
                            x: .value("スプリット", pt.splitNumber),
                            y: .value("ペース", -pt.paceSec)
                        )
                        .foregroundStyle(by: .value("選手", pt.athlete))
                    }
                    .chartYScale(domain: -maxP ... -minP)
                    .chartYAxis {
                        AxisMarks { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let v = value.as(Double.self) {
                                    Text(TeamWorkoutAnalyticsEngine.formatSplit(-v)).font(.caption2)
                                }
                            }
                        }
                    }
                    .frame(height: 230)
                }
                .padding()
                .glassCardStyle(glowColor: Theme.secondaryAccent, opacity: 0.08, cornerRadius: 18)
            }

            // 選択選手のベスト一覧比較テーブル
            let comparedSummaries = athleteSummaries.filter { comparedAthleteIds.contains($0.athleteId) }
            if !comparedSummaries.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("選択選手スタッツ比較")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)

                    ForEach(comparedSummaries) { s in
                        HStack {
                            Text(s.displayName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.white)
                            Spacer()
                            HStack(spacing: 10) {
                                Text(String(format: "%.1f km", s.totalDistanceM / 1000.0))
                                if let b2k = s.best2000mErgSplitSec {
                                    Text("2k \(TeamWorkoutAnalyticsEngine.formatSplit(b2k))")
                                        .foregroundColor(Theme.accent)
                                }
                                if let wkg = s.avgWattsPerKg {
                                    Text(String(format: "%.2fW/kg", wkg))
                                        .foregroundColor(.green)
                                }
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.white.opacity(0.8))
                        }
                        .padding(.vertical, 4)
                    }
                }
                .padding()
                .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
            }
        }
    }

    private func emptyStateCard(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 36))
                .foregroundColor(.white.opacity(0.22))
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white.opacity(0.8))
            Text(subtitle)
                .font(.caption)
                .foregroundColor(.white.opacity(0.55))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal)
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
    }
}
