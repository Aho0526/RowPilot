import SwiftUI
import Charts
import MapKit

struct TeamWorkoutRecordDetailView: View {
    let record: CloudflareWorkoutRecord
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var teamViewModel = CloudflareTeamViewModel.shared

    @State private var showingDeleteConfirmation = false
    @State private var showingErrorAlert = false
    @State private var showingMetaEditSheet = false
    @State private var showingExpandedMap = false

    @State private var feedbackItems: [WorkoutFeedbackItem] = []
    @State private var isLoadingFeedback = false
    @State private var isPostingFeedback = false
    @State private var newCommentText = ""
    @State private var selectedChartMetric: ChartMetric = .pace

    enum ChartMetric: String, CaseIterable, Identifiable {
        case pace = "ペース"
        case spm = "SPM"
        case watt = "Watt"
        case hr = "心拍"
        var id: String { rawValue }
    }

    private var liveRecord: CloudflareWorkoutRecord {
        teamViewModel.teamWorkouts.first(where: { $0.id == record.id }) ?? record
    }

    private var summaryPayload: TeamWorkoutSummaryPayload? {
        liveRecord.decodedSummary
    }

    private var decodedCrewInfo: CrewInfo? {
        liveRecord.decodedCrewInfo
    }

    private var myID: String {
        SubscriptionManager.shared.myUserRecordId
    }

    private var myRole: String {
        (teamViewModel.myRole ?? "").lowercased()
    }

    private var isCoachOrManager: Bool {
        ["owner", "admin", "manager"].contains(myRole) && !(teamViewModel.myTeam?.isSuspended ?? false)
    }

    private var canEditMeta: Bool {
        guard !(teamViewModel.myTeam?.isSuspended ?? false) else { return false }
        if !myID.isEmpty && (liveRecord.athlete_id == myID || liveRecord.recorded_by_id == myID) {
            return true
        }
        return isCoachOrManager
    }

    private var canDeleteRecord: Bool {
        if !myID.isEmpty && (liveRecord.athlete_id == myID || liveRecord.recorded_by_id == myID) {
            return true
        }
        return ["owner", "admin", "manager"].contains(myRole)
    }

    private var isPersonalRecord: Bool {
        TeamWorkoutAnalyticsEngine.personalRecordIds(in: teamViewModel.teamWorkouts).contains(liveRecord.id)
    }

    private var standardPiece: StandardRowingPiece? {
        TeamWorkoutAnalyticsEngine.classifyStandardPiece(liveRecord)
    }

    private var effectiveWeightKg: Double? {
        TeamWorkoutAnalyticsEngine.effectiveWeightKg(for: liveRecord, members: teamViewModel.members)
    }

    private var isErg: Bool {
        TeamWorkoutAnalyticsEngine.isErgType(liveRecord.type)
    }

    private var convertedRoutePoints: [LocationData] {
        guard let route = summaryPayload?.route, !route.isEmpty else { return [] }
        return route.map { LocationData(latitude: $0.lat, longitude: $0.lon, isPostGap: $0.gap) }
    }

    private var seriesPoints: [TeamWorkoutSeriesPoint] {
        summaryPayload?.series ?? []
    }

    private var splitItems: [TeamWorkoutSplitItem] {
        summaryPayload?.splits ?? []
    }

    private var activeStampsByType: [String: [WorkoutFeedbackItem]] {
        var dict: [String: [WorkoutFeedbackItem]] = [:]
        for item in feedbackItems {
            guard let st = item.stamp_type, !st.isEmpty else { continue }
            dict[st, default: []].append(item)
        }
        return dict
    }

    private var commentItems: [WorkoutFeedbackItem] {
        feedbackItems.filter { ($0.comment ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    headerCard
                    coachStampBarCard
                    statsGridCard
                    physiologicalAndWeightCard
                    if summaryPayload?.weather != nil || summaryPayload?.tide != nil {
                        conditionsCard
                    }
                    if !convertedRoutePoints.isEmpty {
                        routeMapCard
                    }
                    if !splitItems.isEmpty {
                        splitsTableCard
                    }
                    if !seriesPoints.isEmpty {
                        timeSeriesChartCard
                    }
                    if let sid = liveRecord.resolvedManagerSessionId {
                        sessionCompareLinkCard(sessionId: sid)
                    }
                    tagsAndNotesCard
                    if let crewInfo = decodedCrewInfo {
                        crewCard(crewInfo)
                    }
                    metadataCard
                    commentsSectionCard

                    if canDeleteRecord {
                        Divider().padding(.vertical, 8)
                        deleteButton
                    }
                }
                .padding()
            }
        }
        .navigationTitle("トレーニング記録詳細".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: { dismiss() }) {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("戻る")
                    }
                    .foregroundColor(Theme.accent)
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 14) {
                    if SubscriptionManager.shared.canUseCSVExport {
                        Button(action: {
                            WorkoutShareManager.shared.presentTeamWorkoutsCSVShareSheet(
                                for: [liveRecord],
                                teamName: teamViewModel.myTeam?.name ?? "Team"
                            )
                        }) {
                            Image(systemName: "square.and.arrow.up")
                                .foregroundColor(Theme.accent)
                        }
                        .accessibilityLabel("CSVエクスポート")
                    }
                    if canEditMeta {
                        Button("編集") {
                            showingMetaEditSheet = true
                        }
                        .foregroundColor(Theme.accent)
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .task {
            await loadFeedback()
        }
        .sheet(isPresented: $showingMetaEditSheet) {
            TeamWorkoutMetaEditSheet(record: liveRecord)
        }
        .sheet(isPresented: $showingExpandedMap) {
            NavigationStack {
                ZStack {
                    Theme.background.ignoresSafeArea()
                    RecordMapView(
                        startLocation: convertedRoutePoints.first,
                        endLocation: convertedRoutePoints.last,
                        routePoints: convertedRoutePoints
                    )
                    .ignoresSafeArea(edges: [.bottom, .horizontal])
                }
                .navigationTitle("水上ルート")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("閉じる") { showingExpandedMap = false }
                            .foregroundColor(Theme.accent)
                    }
                }
            }
        }
        .alert("記録の削除".localized, isPresented: $showingDeleteConfirmation) {
            Button("削除".localized, role: .destructive) {
                Task {
                    let success = await teamViewModel.deleteWorkout(recordID: liveRecord.id, teamID: liveRecord.team_id)
                    if success {
                        dismiss()
                    } else {
                        showingErrorAlert = true
                    }
                }
            }
            Button("キャンセル".localized, role: .cancel) {}
        } message: {
            Text("この記録をチームの共有記録から削除しますか？本人のローカルの記録は削除されません。".localized)
        }
        .alert("エラー".localized, isPresented: $showingErrorAlert) {
            Button("OK", role: .cancel) { teamViewModel.errorMessage = nil }
        } message: {
            Text(teamViewModel.errorMessage ?? "操作に失敗しました。")
        }
    }

    // MARK: - Header Card

    private var headerCard: some View {
        VStack(spacing: 10) {
            Image(systemName: isErg ? "figure.indoor.rowing" : "figure.outdoor.rowing")
                .font(.system(size: 44))
                .foregroundColor(Theme.accent)
                .padding(.top, 10)

            Text(liveRecord.athlete_name ?? "不明な選手".localized)
                .font(.title2.weight(.bold))
                .foregroundColor(.white)

            HStack(spacing: 6) {
                if isPersonalRecord {
                    badgePill("PR", color: .yellow)
                }
                if let piece = standardPiece {
                    badgePill(piece.displayName, color: Theme.accent)
                }
                if liveRecord.isManagerModeRecord {
                    badgePill("Manager Mode", color: .purple)
                }
                if let rpe = liveRecord.resolvedRPE {
                    badgePill("RPE \(rpe)", color: .orange)
                }
            }

            if let date = liveRecord.recordedDate {
                Text(date, style: .date)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.65))
                Text(date, style: .time)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.45))
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.1, cornerRadius: 20)
    }

    // MARK: - Coach Stamp Bar Card

    private var coachStampBarCard: some View {
        let stampDefs: [(key: String, label: String, icon: String, color: Color)] = [
            ("reviewed", "確認済", "checkmark.seal.fill", .green),
            ("good", "ナイス", "hand.thumbsup.fill", Theme.accent),
            ("nice_fight", "ファイト", "flame.fill", .orange)
        ]

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("コーチ評価・確認スタンプ", systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                if isLoadingFeedback {
                    ProgressView().scaleEffect(0.75).tint(Theme.accent)
                } else {
                    Text("\(liveRecord.review_count ?? activeStampsByType.values.reduce(0) { $0 + $1.count }) 件")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.55))
                }
            }

            HStack(spacing: 8) {
                ForEach(stampDefs, id: \.key) { st in
                    let items = activeStampsByType[st.key] ?? []
                    let isMine = items.contains(where: { $0.author_kind == "app_user" && $0.author_id == myID })
                    Button {
                        toggleStamp(st.key)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: st.icon)
                                .font(.caption)
                            Text(st.label)
                                .font(.caption.weight(.bold))
                            if !items.isEmpty {
                                Text("\(items.count)")
                                    .font(.caption2.weight(.black))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(isMine ? st.color.opacity(0.28) : Color.white.opacity(0.06))
                        .foregroundColor(isMine ? st.color : .white.opacity(0.8))
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(isMine ? st.color : Color.white.opacity(0.1), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!isCoachOrManager || isPostingFeedback)
                }
            }

            if !activeStampsByType.isEmpty {
                let names = feedbackItems
                    .filter { ($0.stamp_type ?? "").isEmpty == false }
                    .map(\.author_name)
                let uniqueNames = Array(NSOrderedSet(array: names)).compactMap { $0 as? String }
                if !uniqueNames.isEmpty {
                    Text("確認者: \(uniqueNames.joined(separator: ", "))")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.55))
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: .green, opacity: 0.06, cornerRadius: 16)
    }

    // MARK: - Stats Grid

    private var statsGridCard: some View {
        VStack(spacing: 14) {
            Text("ワークアウト結果".localized)
                .font(.headline)
                .foregroundColor(.white.opacity(0.85))
                .frame(maxWidth: .infinity, alignment: .leading)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                statCard(title: "距離".localized, value: liveRecord.formattedDistance, icon: "ruler", color: Theme.accent)
                statCard(title: "時間".localized, value: liveRecord.formattedDurationShort, icon: "timer", color: .blue)
                statCard(title: "500m ペース".localized, value: liveRecord.formattedSplit, icon: "speedometer", color: .purple)
                statCard(title: "ストロークレート".localized, value: liveRecord.stroke_rate.map { "\(Int($0.rounded())) spm" } ?? "- spm", icon: "waveform.path", color: .orange)
                if let watt = liveRecord.average_watt {
                    statCard(title: "平均パワー".localized, value: "\(Int(watt.rounded())) W", icon: "bolt.fill", color: .yellow)
                }
                if let cal = liveRecord.calories, cal > 0 {
                    statCard(title: "消費カロリー".localized, value: "\(Int(cal.rounded())) kcal", icon: "flame.fill", color: .red)
                }
                if let avgHR = liveRecord.avg_heart_rate, avgHR > 0 {
                    statCard(title: "平均心拍".localized, value: "\(Int(avgHR.rounded())) bpm", icon: "heart.fill", color: .pink)
                }
                if let maxHR = liveRecord.max_heart_rate, maxHR > 0 {
                    statCard(title: "最大心拍".localized, value: "\(Int(maxHR.rounded())) bpm", icon: "bolt.heart.fill", color: .red)
                }
            }
        }
    }

    // MARK: - Weight-Adjusted & Efficiency Card

    @ViewBuilder
    private var physiologicalAndWeightCard: some View {
        let wKg = effectiveWeightKg
        let adjSplit = isErg ? (liveRecord.split_500m_sec.flatMap { sp in wKg.flatMap { TeamWorkoutAnalyticsEngine.adjustedSplitSec(rawSplitSec: sp, weightKg: $0) } }) : nil
        let adjDur = isErg ? (liveRecord.duration_sec.flatMap { dur in wKg.flatMap { TeamWorkoutAnalyticsEngine.adjustedDurationSec(rawDurationSec: dur, weightKg: $0) } }) : nil
        let wkg = liveRecord.average_watt.flatMap { watt in wKg.flatMap { TeamWorkoutAnalyticsEngine.wattsPerKg(watt: watt, weightKg: $0) } }
        let wbpm = liveRecord.average_watt.flatMap { watt in liveRecord.avg_heart_rate.flatMap { TeamWorkoutAnalyticsEngine.wattsPerBpm(watt: watt, heartRate: $0) } }

        if wKg != nil || wbpm != nil {
            VStack(alignment: .leading, spacing: 12) {
                Label("体重補正・生理効率指標", systemImage: "scalemass.fill")
                    .font(.headline)
                    .foregroundColor(.white.opacity(0.85))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    if let wKg {
                        statCard(title: "登録体重", value: String(format: "%.1f kg", wKg), icon: "scalemass", color: .teal)
                    }
                    if let adjSplit {
                        statCard(title: "補正 500mペース", value: "\(TeamWorkoutAnalyticsEngine.formatSplit(adjSplit)) /500m", icon: "stopwatch.fill", color: .green)
                    }
                    if let adjDur {
                        statCard(title: "補正タイム", value: TeamWorkoutAnalyticsEngine.formatDuration(adjDur), icon: "clock.badge.checkmark", color: .mint)
                    }
                    if let wkg {
                        statCard(title: "体重比パワー", value: String(format: "%.2f W/kg", wkg), icon: "bolt.circle.fill", color: .yellow)
                    }
                    if let wbpm {
                        statCard(title: "有酸素効率", value: String(format: "%.2f W/bpm", wbpm), icon: "heart.text.square.fill", color: .pink)
                    }
                }
            }
            .padding()
            .glassCardStyle(glowColor: .green, opacity: 0.06, cornerRadius: 18)
        }
    }

    // MARK: - Weather & Tide Card

    private var conditionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("環境コンディション", systemImage: "cloud.sun.fill")
                .font(.headline)
                .foregroundColor(.white.opacity(0.85))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                if let weather = summaryPayload?.weather {
                    let tempStr = weather.temperatureC.map { String(format: "%.1f℃", $0) } ?? "--℃"
                    let rainStr = weather.precipitationProb.map { "降水 \($0)%" } ?? ""
                    statCard(
                        title: "天気・気温",
                        value: rainStr.isEmpty ? "\(weather.label) \(tempStr)" : "\(tempStr) / \(rainStr)",
                        icon: WeatherManager.symbolAndLabel(for: weather.weatherCode).symbol,
                        color: .cyan
                    )
                }
                if let tide = summaryPayload?.tide {
                    let levelStr = tide.tideLevelCm.map { "\($0)cm" } ?? ""
                    let phaseLabel: String = {
                        switch tide.phase {
                        case "rising": return "上げ潮"
                        case "falling": return "下げ潮"
                        case "slack": return "潮止まり"
                        default: return ""
                        }
                    }()
                    let txt = [tide.tideType, levelStr, phaseLabel].filter { !$0.isEmpty }.joined(separator: " ")
                    statCard(
                        title: "潮汐・\(tide.stationName)",
                        value: txt.isEmpty ? "-" : txt,
                        icon: "water.waves",
                        color: .blue
                    )
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: .cyan, opacity: 0.06, cornerRadius: 18)
    }

    // MARK: - Route Map Card

    private var routeMapCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("水上GPSルート", systemImage: "map.fill")
                    .font(.headline)
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                Text("\(convertedRoutePoints.count) 点")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.55))
            }

            RecordMapView(
                startLocation: convertedRoutePoints.first,
                endLocation: convertedRoutePoints.last,
                routePoints: convertedRoutePoints
            )
            .frame(height: 190)
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Theme.accent.opacity(0.25), lineWidth: 1)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                showingExpandedMap = true
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
    }

    // MARK: - Splits Table Card

    private var splitsTableCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("スプリット・インターバル内訳", systemImage: "list.number")
                .font(.headline)
                .foregroundColor(.white.opacity(0.85))

            VStack(spacing: 6) {
                HStack {
                    Text("#").frame(width: 48, alignment: .leading)
                    Text("距離").frame(maxWidth: .infinity, alignment: .trailing)
                    Text("時間").frame(maxWidth: .infinity, alignment: .trailing)
                    Text("/500m").frame(maxWidth: .infinity, alignment: .trailing)
                    Text("SPM").frame(width: 36, alignment: .trailing)
                }
                .font(.caption2.weight(.bold))
                .foregroundColor(.white.opacity(0.55))

                Divider().background(Color.white.opacity(0.1))

                ForEach(splitItems) { sp in
                    HStack {
                        Text(sp.label ?? "\(sp.index)")
                            .lineLimit(1)
                            .frame(width: 56, alignment: .leading)
                        Text("\(Int(sp.distanceM.rounded()))m")
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        Text(TeamWorkoutAnalyticsEngine.formatDuration(sp.durationSec))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        Text(TeamWorkoutAnalyticsEngine.formatSplit(sp.paceSec))
                            .foregroundColor(Theme.accent)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        Text(sp.spm.map { "\($0)" } ?? "-")
                            .frame(width: 36, alignment: .trailing)
                    }
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.white)
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 18)
    }

    // MARK: - Time Series Chart Card

    private var availableChartMetrics: [ChartMetric] {
        var list: [ChartMetric] = []
        if seriesPoints.contains(where: { ($0.p ?? 0) > 0 }) { list.append(.pace) }
        if seriesPoints.contains(where: { ($0.s ?? 0) > 0 }) { list.append(.spm) }
        if seriesPoints.contains(where: { ($0.w ?? 0) > 0 }) { list.append(.watt) }
        if seriesPoints.contains(where: { ($0.hr ?? 0) > 0 }) { list.append(.hr) }
        return list.isEmpty ? [.pace] : list
    }

    private func metricValue(for pt: TeamWorkoutSeriesPoint, metric: ChartMetric) -> Double? {
        switch metric {
        case .pace:
            guard let p = pt.p, p > 40, p < 480 else { return nil }
            return p
        case .spm:
            guard let s = pt.s, s > 0 else { return nil }
            return Double(s)
        case .watt:
            guard let w = pt.w, w > 0 else { return nil }
            return Double(w)
        case .hr:
            guard let hr = pt.hr, hr > 20 else { return nil }
            return Double(hr)
        }
    }

    private var timeSeriesChartCard: some View {
        let activeMetric = availableChartMetrics.contains(selectedChartMetric)
            ? selectedChartMetric
            : (availableChartMetrics.first ?? .pace)
        let validPts = seriesPoints.compactMap { pt -> (t: Double, val: Double)? in
            guard let v = metricValue(for: pt, metric: activeMetric) else { return nil }
            return (pt.t, v)
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("時系列グラフ", systemImage: "chart.xyaxis.line")
                    .font(.headline)
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
            }

            if availableChartMetrics.count > 1 {
                Picker("指標", selection: $selectedChartMetric) {
                    ForEach(availableChartMetrics) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
            }

            if validPts.isEmpty {
                Text("表示可能なデータポイントがありません。")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.5))
                    .padding(.vertical, 10)
            } else if activeMetric == .pace {
                let vals = validPts.map(\.val)
                let minV = (vals.min() ?? 90) - 4
                let maxV = (vals.max() ?? 160) + 4
                Chart(Array(validPts.enumerated()), id: \.offset) { _, pt in
                    LineMark(
                        x: .value("経過秒", pt.t),
                        y: .value("ペース", -pt.val)
                    )
                    .foregroundStyle(Theme.accent)
                    .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: -maxV ... -minV)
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
                .chartXAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let t = value.as(Double.self) {
                                Text(TeamWorkoutAnalyticsEngine.formatDuration(t)).font(.caption2)
                            }
                        }
                    }
                }
                .frame(height: 200)
            } else {
                let vals = validPts.map(\.val)
                let minV = max(0, (vals.min() ?? 0) - 10)
                let maxV = (vals.max() ?? 100) + 10
                Chart(Array(validPts.enumerated()), id: \.offset) { _, pt in
                    LineMark(
                        x: .value("経過秒", pt.t),
                        y: .value(activeMetric.rawValue, pt.val)
                    )
                    .foregroundStyle(activeMetric == .hr ? .pink : (activeMetric == .watt ? .orange : Theme.secondaryAccent))
                    .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: minV ... maxV)
                .chartXAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let t = value.as(Double.self) {
                                Text(TeamWorkoutAnalyticsEngine.formatDuration(t)).font(.caption2)
                            }
                        }
                    }
                }
                .frame(height: 200)
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.secondaryAccent, opacity: 0.06, cornerRadius: 18)
    }

    // MARK: - Session Link

    private func sessionCompareLinkCard(sessionId: String) -> some View {
        NavigationLink(destination: TeamSessionComparisonView(initialSessionId: sessionId)) {
            HStack(spacing: 12) {
                Image(systemName: "person.3.sequence.fill")
                    .font(.title3)
                    .foregroundColor(.purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text("同一マネージャーセッションを比較")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                    Text("同時計測した他選手の順位とペース差を表示")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.6))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.45))
            }
            .padding()
            .glassCardStyle(glowColor: .purple, opacity: 0.08, cornerRadius: 16)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tags & Notes Card

    @ViewBuilder
    private var tagsAndNotesCard: some View {
        let tags = liveRecord.visibleTags
        let notesText = liveRecord.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !tags.isEmpty || !notesText.isEmpty || canEditMeta {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("タグ・メモ", systemImage: "tag.fill")
                        .font(.headline)
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                    if canEditMeta {
                        Button("編集") {
                            showingMetaEditSheet = true
                        }
                        .font(.caption.weight(.bold))
                        .foregroundColor(Theme.accent)
                    }
                }

                if !tags.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(tags, id: \.self) { t in
                            Text(t)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Theme.accent.opacity(0.18))
                                .foregroundColor(Theme.accent)
                                .clipShape(Capsule())
                        }
                    }
                }

                if !notesText.isEmpty {
                    Text(notesText)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.85))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Color.white.opacity(0.04))
                        .cornerRadius(12)
                } else if tags.isEmpty {
                    Text("タグやメモはありません。")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.45))
                }
            }
            .padding()
            .glassCardStyle(glowColor: .white, opacity: 0.05, cornerRadius: 16)
        }
    }

    // MARK: - Crew Card

    private func crewCard(_ crewInfo: CrewInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("クルー編成".localized)
                .font(.headline)
                .foregroundColor(.white.opacity(0.85))

            BoatDiagramView(crewInfo: crewInfo)
                .frame(height: 180)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.02))
                .cornerRadius(12)

            HStack {
                if !crewInfo.linkedAthleteIds.isEmpty {
                    Label("\(crewInfo.linkedAthleteIds.count)名チーム連携", systemImage: "link.circle.fill")
                        .font(.caption)
                        .foregroundColor(.green)
                }
                Spacer()
                Text("\(crewInfo.filledCount)/\(crewInfo.members.count) 名登録済み")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)
    }

    // MARK: - Metadata Card

    private var metadataCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("詳細情報".localized)
                .font(.headline)
                .foregroundColor(.white.opacity(0.85))

            VStack(spacing: 10) {
                detailRow(label: "ボートタイプ".localized, value: liveRecord.boat_type ?? "指定なし".localized)
                Divider().background(Color.white.opacity(0.1))
                detailRow(label: "ワークアウト種別".localized, value: liveRecord.workoutSummary)
                Divider().background(Color.white.opacity(0.1))
                detailRow(label: "レコードID".localized, value: liveRecord.id)
            }
            .padding()
            .background(Color.white.opacity(0.04))
            .cornerRadius(12)
        }
        .padding()
        .glassCardStyle(glowColor: .white, opacity: 0.05, cornerRadius: 16)
    }

    // MARK: - Comments Thread Card

    private var commentsSectionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("コメント (\(commentItems.count))", systemImage: "bubble.left.and.bubble.right.fill")
                .font(.headline)
                .foregroundColor(.white.opacity(0.85))

            if commentItems.isEmpty {
                Text("まだコメントはありません。")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.45))
            } else {
                VStack(spacing: 10) {
                    ForEach(commentItems) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(item.author_name)
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(.white)
                                Text(item.author_role.uppercased())
                                    .font(.system(size: 8, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Theme.accent.opacity(0.18))
                                    .foregroundColor(Theme.accent)
                                    .clipShape(Capsule())
                                Spacer()
                                if (item.author_kind == "app_user" && item.author_id == myID) || ["owner", "admin"].contains(myRole) {
                                    Button(role: .destructive) {
                                        deleteComment(item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.caption2)
                                            .foregroundColor(.red.opacity(0.8))
                                    }
                                }
                            }
                            if let bodyText = item.comment {
                                Text(bodyText)
                                    .font(.subheadline)
                                    .foregroundColor(.white.opacity(0.9))
                            }
                        }
                        .padding(10)
                        .background(Color.white.opacity(0.04))
                        .cornerRadius(10)
                    }
                }
            }

            if !(teamViewModel.myTeam?.isSuspended ?? false) {
                HStack(spacing: 8) {
                    TextField("フィードバック・コメントを入力...", text: $newCommentText)
                        .padding(10)
                        .background(Color.white.opacity(0.07))
                        .cornerRadius(10)
                        .foregroundColor(.white)

                    Button {
                        submitComment()
                    } label: {
                        if isPostingFeedback {
                            ProgressView().tint(.white).frame(width: 40, height: 40)
                        } else {
                            Image(systemName: "paperplane.fill")
                                .foregroundColor(.white)
                                .frame(width: 40, height: 40)
                                .background(newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray.opacity(0.3) : Theme.accent)
                                .cornerRadius(10)
                        }
                    }
                    .disabled(isPostingFeedback || newCommentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showingDeleteConfirmation = true
        } label: {
            HStack {
                Image(systemName: "trash")
                Text("チームの共有記録から削除".localized)
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.red.opacity(0.15))
            .foregroundColor(.red)
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.red.opacity(0.3), lineWidth: 1)
            )
        }
    }

    // MARK: - Actions

    private func loadFeedback() async {
        isLoadingFeedback = true
        feedbackItems = await teamViewModel.fetchWorkoutFeedback(workoutID: liveRecord.id)
        isLoadingFeedback = false
    }

    private func toggleStamp(_ stampType: String) {
        guard !isPostingFeedback else { return }
        isPostingFeedback = true
        Task {
            let ok = await teamViewModel.postWorkoutFeedback(
                workoutID: liveRecord.id,
                teamID: liveRecord.team_id,
                stampType: stampType,
                comment: nil
            )
            if ok {
                feedbackItems = await teamViewModel.fetchWorkoutFeedback(workoutID: liveRecord.id)
            } else {
                showingErrorAlert = true
            }
            isPostingFeedback = false
        }
    }

    private func submitComment() {
        let trimmed = newCommentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isPostingFeedback else { return }
        isPostingFeedback = true
        Task {
            let ok = await teamViewModel.postWorkoutFeedback(
                workoutID: liveRecord.id,
                teamID: liveRecord.team_id,
                stampType: nil,
                comment: trimmed
            )
            if ok {
                newCommentText = ""
                feedbackItems = await teamViewModel.fetchWorkoutFeedback(workoutID: liveRecord.id)
            } else {
                showingErrorAlert = true
            }
            isPostingFeedback = false
        }
    }

    private func deleteComment(_ feedbackID: String) {
        Task {
            let ok = await teamViewModel.deleteWorkoutFeedback(
                workoutID: liveRecord.id,
                teamID: liveRecord.team_id,
                feedbackID: feedbackID
            )
            if ok {
                feedbackItems = await teamViewModel.fetchWorkoutFeedback(workoutID: liveRecord.id)
            } else {
                showingErrorAlert = true
            }
        }
    }

    // MARK: - UI Helpers

    private func badgePill(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.22))
            .foregroundColor(color)
            .clipShape(Capsule())
    }

    private func statCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                Text(title)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.55))
            }
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundColor(.white)
                .minimumScaleFactor(0.75)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(color.opacity(0.06))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(color.opacity(0.15), lineWidth: 1)
        )
    }

    private func detailRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundColor(.white.opacity(0.6))
                .font(.subheadline)
            Spacer()
            Text(value)
                .foregroundColor(.white)
                .fontWeight(.semibold)
                .font(.subheadline)
                .multilineTextAlignment(.trailing)
        }
    }
}

struct TeamWorkoutMetaEditSheet: View {
    let record: CloudflareWorkoutRecord
    @ObservedObject private var teamViewModel = CloudflareTeamViewModel.shared
    @Environment(\.dismiss) private var dismiss

    @State private var notes: String
    @State private var selectedRPE: Int?
    @State private var visibleTags: [String]
    @State private var newTagText: String = ""
    @State private var weightText: String
    @State private var isSaving = false

    init(record: CloudflareWorkoutRecord) {
        self.record = record
        _notes = State(initialValue: record.notes ?? "")
        _selectedRPE = State(initialValue: record.resolvedRPE)
        _visibleTags = State(initialValue: record.visibleTags)
        _weightText = State(initialValue: record.weight_kg.map { String(format: "%.1f", $0) } ?? "")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("RPE (1〜10)")
                                .font(.caption.weight(.bold))
                                .foregroundColor(Theme.accent)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    Button("未設定") { selectedRPE = nil }
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(selectedRPE == nil ? Theme.accent : Color.white.opacity(0.08))
                                        .foregroundColor(selectedRPE == nil ? .white : .white.opacity(0.7))
                                        .cornerRadius(8)
                                    ForEach(1...10, id: \.self) { level in
                                        Button("\(level)") { selectedRPE = level }
                                            .font(.caption.weight(.bold))
                                            .frame(width: 32, height: 30)
                                            .background(selectedRPE == level ? Theme.accent : Color.white.opacity(0.08))
                                            .foregroundColor(selectedRPE == level ? .white : .white.opacity(0.8))
                                            .cornerRadius(8)
                                    }
                                }
                            }
                        }
                        .padding()
                        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("タグ")
                                .font(.caption.weight(.bold))
                                .foregroundColor(Theme.accent)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(RowingTagPreset.allPresets, id: \.self) { preset in
                                        let selected = visibleTags.contains(preset)
                                        Button {
                                            if selected {
                                                visibleTags.removeAll { $0 == preset }
                                            } else {
                                                visibleTags.append(preset)
                                            }
                                        } label: {
                                            Text(preset)
                                                .font(.caption.weight(.semibold))
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background(selected ? Theme.accent : Theme.accent.opacity(0.14))
                                                .foregroundColor(selected ? .white : Theme.accent)
                                                .cornerRadius(10)
                                        }
                                    }
                                }
                            }
                            HStack {
                                TextField("カスタムタグ", text: $newTagText)
                                    .padding(10)
                                    .background(Color.white.opacity(0.08))
                                    .cornerRadius(8)
                                    .foregroundColor(.white)
                                Button {
                                    let t = newTagText.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if !t.isEmpty && !visibleTags.contains(t) {
                                        visibleTags.append(t)
                                        newTagText = ""
                                    }
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.title2)
                                        .foregroundColor(Theme.accent)
                                }
                            }
                            if !visibleTags.isEmpty {
                                FlowLayout(spacing: 6) {
                                    ForEach(visibleTags, id: \.self) { t in
                                        TagChip(tag: t, isEditing: true) {
                                            visibleTags.removeAll { $0 == t }
                                        }
                                    }
                                }
                            }
                        }
                        .padding()
                        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("体重スナップショット (kg)")
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(Theme.accent)
                                Spacer()
                                TextField("例: 68.5", text: $weightText)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 90)
                                    .padding(8)
                                    .background(Color.white.opacity(0.08))
                                    .cornerRadius(8)
                                    .foregroundColor(.white)
                            }
                            Text("メモ")
                                .font(.caption.weight(.bold))
                                .foregroundColor(Theme.accent)
                            TextEditor(text: $notes)
                                .frame(minHeight: 100)
                                .scrollContentBackground(.hidden)
                                .padding(8)
                                .background(Color.white.opacity(0.08))
                                .cornerRadius(10)
                                .foregroundColor(.white)
                        }
                        .padding()
                        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)
                    }
                    .padding()
                }
            }
            .navigationTitle("チーム記録を編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("キャンセル") { dismiss() }
                        .foregroundColor(Theme.accent)
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isSaving ? "保存中..." : "保存") {
                        save()
                    }
                    .fontWeight(.bold)
                    .foregroundColor(Theme.accent)
                    .disabled(isSaving)
                }
            }
        }
    }

    private func save() {
        let mergedTags = RowingTagPreset.mergePreservingSystemTags(existing: record.allTags, editedVisibleTags: visibleTags)
        let normWeight = weightText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedWeight: Double? = {
            if let v = Double(normWeight), (20.0...250.0).contains(v) {
                return (v * 10.0).rounded() / 10.0
            }
            return nil
        }()
        isSaving = true
        Task {
            let ok = await teamViewModel.updateWorkoutMeta(
                workoutID: record.id,
                teamID: record.team_id,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                rpe: selectedRPE,
                tags: mergedTags,
                weightKg: parsedWeight
            )
            await MainActor.run {
                isSaving = false
                if ok { dismiss() }
            }
        }
    }
}
