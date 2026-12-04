import SwiftUI
import Charts

struct TeamSessionComparisonView: View {
    @ObservedObject private var teamViewModel = CloudflareTeamViewModel.shared
    var initialSessionId: String? = nil

    @State private var selectedSessionId: String? = nil
    @State private var showWeightAdjusted = false

    private var sessions: [TeamManagerSessionGroup] {
        TeamWorkoutAnalyticsEngine.groupManagerSessions(
            workouts: teamViewModel.teamWorkouts,
            members: teamViewModel.members
        )
    }

    private var activeSession: TeamManagerSessionGroup? {
        if let targetId = selectedSessionId ?? initialSessionId,
           let matched = sessions.first(where: { $0.sessionId == targetId }) {
            return matched
        }
        return sessions.first
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if sessions.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "person.3.sequence.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.white.opacity(0.22))
                    Text("マネージャーセッションの記録がありません")
                        .font(.headline)
                        .foregroundColor(.white.opacity(0.75))
                    Text("マネージャーモードで同時に計測し、チームメンバーへ共有した記録がここに自動集約されます。")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.5))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        sessionPickerCard

                        if let session = activeSession {
                            sessionRankingCard(session)
                            sessionSplitChartCard(session)
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("セッション比較")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if selectedSessionId == nil {
                selectedSessionId = initialSessionId ?? sessions.first?.sessionId
            }
        }
    }

    private var sessionPickerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("計測セッション選択", systemImage: "rectangle.stack.fill")
                    .font(.caption.weight(.bold))
                    .foregroundColor(Theme.accent)
                Spacer()
                Toggle("体重補正", isOn: $showWeightAdjusted)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.85))
                    .tint(Theme.accent)
                    .fixedSize()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(sessions) { group in
                        let isSelected = activeSession?.sessionId == group.sessionId
                        Button {
                            selectedSessionId = group.sessionId
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(sessionDateText(group))
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(isSelected ? .white : .white.opacity(0.85))
                                Text("\(group.entries.count)台 ・ \(group.format.uppercased())")
                                    .font(.caption2)
                                    .foregroundColor(isSelected ? Theme.accent : .white.opacity(0.55))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(isSelected ? Theme.accent.opacity(0.24) : Color.white.opacity(0.06))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isSelected ? Theme.accent : Color.white.opacity(0.1), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
    }

    private func sessionRankingCard(_ session: TeamManagerSessionGroup) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("着順・ペース差")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Spacer()
                Text(sessionDateText(session))
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.55))
            }

            ForEach(session.entries) { entry in
                NavigationLink {
                    TeamWorkoutRecordDetailView(record: entry.workout)
                        .environmentObject(teamViewModel)
                } label: {
                    sessionEntryRow(entry)
                }
                .buttonStyle(.plain)

                if entry.id != session.entries.last?.id {
                    Divider().background(Color.white.opacity(0.08))
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 18)
    }

    private func sessionEntryRow(_ entry: TeamSessionParticipantEntry) -> some View {
        let w = entry.workout
        let displaySplit: String = {
            if showWeightAdjusted, let adj = entry.adjustedSplitSec {
                return TeamWorkoutAnalyticsEngine.formatSplit(adj)
            }
            return w.formattedSplitShort
        }()

        return HStack(spacing: 10) {
            Text("#\(entry.rank)")
                .font(.system(.subheadline, design: .rounded).weight(.black))
                .foregroundColor(entry.rank == 1 ? Theme.accent : .white.opacity(0.8))
                .frame(width: 28, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(w.athlete_name ?? "不明")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                    if showWeightAdjusted && entry.adjustedSplitSec != nil {
                        Text("補正")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.2))
                            .foregroundColor(.green)
                            .clipShape(Capsule())
                    }
                }
                HStack(spacing: 8) {
                    Text(w.formattedDistance)
                    Text(w.formattedDurationShort)
                    if let spm = w.stroke_rate, spm > 0 {
                        Text("\(Int(spm.rounded())) spm")
                    }
                    if let watt = w.average_watt, watt > 0 {
                        Text("\(Int(watt.rounded())) W")
                    }
                    if let wkg = entry.wattsPerKg {
                        Text(String(format: "%.2f W/kg", wkg))
                    }
                }
                .font(.caption2)
                .foregroundColor(.white.opacity(0.6))
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(displaySplit)
                    .font(.system(.subheadline, design: .monospaced).weight(.bold))
                    .foregroundColor(.white)
                if entry.rank == 1 {
                    Text("TOP")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(Theme.accent)
                } else if let deltaSplit = entry.deltaSplitSec {
                    Text(String(format: "+%.1fs /500", deltaSplit))
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.orange)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private struct SeriesPlotItem: Identifiable {
        let id: String
        let athlete: String
        let timeSec: Double
        let paceSec: Double
    }

    private func sessionSplitChartCard(_ session: TeamManagerSessionGroup) -> some View {
        let plotItems: [SeriesPlotItem] = session.entries.flatMap { entry -> [SeriesPlotItem] in
            let name = entry.workout.athlete_name ?? "選手\(entry.rank)"
            let series = entry.workout.decodedSummary?.series ?? []
            return series.compactMap { pt in
                guard let pace = pt.p, pace > 40, pace < 420 else { return nil }
                return SeriesPlotItem(id: "\(entry.id)_\(pt.t)", athlete: name, timeSec: pt.t, paceSec: pace)
            }
        }

        return Group {
            if !plotItems.isEmpty {
                let paces = plotItems.map(\.paceSec)
                let minP = (paces.min() ?? 90) - 4
                let maxP = (paces.max() ?? 160) + 4

                VStack(alignment: .leading, spacing: 10) {
                    Text("ペース推移比較")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)

                    Chart(plotItems) { item in
                        LineMark(
                            x: .value("時間", item.timeSec),
                            y: .value("ペース", -item.paceSec)
                        )
                        .foregroundStyle(by: .value("選手", item.athlete))
                        .interpolationMethod(.catmullRom)
                    }
                    .chartYScale(domain: -maxP ... -minP)
                    .chartYAxis {
                        AxisMarks { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let v = value.as(Double.self) {
                                    Text(TeamWorkoutAnalyticsEngine.formatSplit(-v))
                                        .font(.caption2)
                                }
                            }
                        }
                    }
                    .chartXAxis {
                        AxisMarks { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let t = value.as(Double.self) {
                                    Text(TeamWorkoutAnalyticsEngine.formatDuration(t))
                                        .font(.caption2)
                                }
                            }
                        }
                    }
                    .frame(height: 220)
                }
                .padding()
                .glassCardStyle(glowColor: Theme.secondaryAccent, opacity: 0.06, cornerRadius: 18)
            }
        }
    }

    private func sessionDateText(_ group: TeamManagerSessionGroup) -> String {
        guard let date = group.date else { return String(group.recordedOn.prefix(16)) }
        let df = DateFormatter()
        df.locale = Locale(identifier: "ja_JP")
        df.dateFormat = "MM/dd HH:mm"
        return df.string(from: date)
    }
}
