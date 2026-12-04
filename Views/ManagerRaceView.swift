import SwiftUI
import CoreBluetooth

/// マネージャーモード：横画面レース表示ビュー
/// 単一距離ワークアウト時にデバイスを横向きにすると表示される
/// 1位からのリアルタイム差分と進行度バーでレース状況を可視化
struct ManagerRaceView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    @Environment(\.dismiss) private var dismiss
    @Binding var showRepeatAlert: Bool
    @Binding var showSaveAlert: Bool
    @Binding var showBackAlert: Bool
    @Binding var showModeSettings: Bool
    @Binding var showEditSheet: Bool
    @Binding var showZoomSettings: Bool
    var isLocked: Bool = false
    var onLockedTap: (() -> Void)? = nil
    
    // MARK: - Zoom State
    @AppStorage("raceZoomEnabled") private var zoomEnabled: Bool = false
    @AppStorage("raceZoomDistanceBehind") private var zoomDistanceBehind: Double = 100  // 先頭から後方何mまで表示
    @AppStorage("raceZoomMaxBoats") private var zoomMaxBoats: Int = 10                   // 後方何人まで表示
    
    // MARK: - Lane Lock & Pacemaker State
    @AppStorage("raceLaneLockEnabled") private var laneLockEnabled: Bool = false
    @AppStorage("racePacemakerEnabled") private var pacemakerEnabled: Bool = false
    @AppStorage("racePacemakerPaceString") private var paceString: String = "2:00.0"
    
    @State private var showPaceSettings = false
    @State private var raceStartTime: Date? = nil
    
    /// ソート済みの選手データ（レーン固定時は表示順のみ番号順、順位は常に走行距離順）
    private var rankedDevices: [(peripheral: CBPeripheral, metrics: PM5DeviceMetrics, rank: Int)] {
        let devices = viewModel.connectedDevices.compactMap { device -> (CBPeripheral, PM5DeviceMetrics)? in
            guard let m = viewModel.deviceMetrics[device.identifier] else { return nil }
            return (device, m)
        }
        
        let targetDist = Double(viewModel.workoutDistance ?? 0)
        let distanceSorted = devices.sorted { lhs, rhs in
            let d1 = targetDist > 0 ? min(lhs.1.distance, targetDist) : lhs.1.distance
            let d2 = targetDist > 0 ? min(rhs.1.distance, targetDist) : rhs.1.distance
            if abs(d1 - d2) > 0.05 {
                return d1 > d2
            }
            return lhs.1.elapsedTime < rhs.1.elapsedTime
        }
        let distanceRankByID = Dictionary(
            uniqueKeysWithValues: distanceSorted.enumerated().map { ($1.0.identifier, $0 + 1) }
        )
        
        if laneLockEnabled {
            let laneSorted = devices.sorted {
                (viewModel.deviceNumbers[$0.0.identifier] ?? Int.max) < (viewModel.deviceNumbers[$1.0.identifier] ?? Int.max)
            }
            return laneSorted.map { pair in
                (peripheral: pair.0, metrics: pair.1, rank: distanceRankByID[pair.0.identifier] ?? Int.max)
            }
        } else {
            return distanceSorted.enumerated().map { (index, pair) in
                (peripheral: pair.0, metrics: pair.1, rank: index + 1)
            }
        }
    }
    
    /// ズーム適用後の表示対象デバイス（先頭からzoomDistanceBehindメートル以内、距離上位zoomMaxBoats艇）
    private var visibleDevices: [(peripheral: CBPeripheral, metrics: PM5DeviceMetrics, rank: Int)] {
        let ranked = rankedDevices
        guard zoomEnabled else {
            return ranked
        }
        let leaderDist = leaderDistance
        let limitDist = leaderDist - zoomDistanceBehind
        let topIDs = Set(
            ranked
                .filter { $0.metrics.distance >= limitDist }
                .sorted { $0.rank < $1.rank }
                .prefix(zoomMaxBoats)
                .map { $0.peripheral.identifier }
        )
        return ranked.filter { topIDs.contains($0.peripheral.identifier) }
    }
    
    private func getSmoothPacemakerDistance(at date: Date) -> Double {
        let maxObservedTime = viewModel.deviceMetrics.values.map { $0.elapsedTime }.max() ?? 0
        guard maxObservedTime > 0, let startTime = raceStartTime else { return 0 }
        
        let elapsed = date.timeIntervalSince(startTime)
        let pace = pacemakerPaceSeconds
        guard pace > 0 else { return 0 }
        let distancePerSecond = 500.0 / pace
        return max(elapsed * distancePerSecond, 0)
    }
    
    private var pacemakerPaceSeconds: Double {
        let cleanStr = paceString.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = cleanStr.split(separator: ":")
        let raw: Double
        if parts.count == 2,
           let min = Double(parts[0]),
           let sec = Double(parts[1]) {
            raw = min * 60.0 + sec
        } else if parts.count == 1, let sec = Double(parts[0]) {
            raw = sec
        } else {
            raw = 120.0
        }
        guard raw.isFinite else { return 120.0 }
        return max(raw, 30.0)
    }

    private var leaderMetrics: PM5DeviceMetrics? {
        rankedDevices.first(where: { $0.rank == 1 })?.metrics
    }
    
    private var leaderDistance: Double {
        viewModel.deviceMetrics.values.map { $0.distance }.max() ?? 0
    }
    
    private var targetDistance: Double {
        Double(viewModel.workoutDistance ?? 2000)
    }
    
    /// ズーム時の表示範囲（距離の開始〜終了）
    private var visibleDistanceRange: (start: Double, end: Double) {
        let totalDist = targetDistance
        guard zoomEnabled else {
            return (start: 0, end: totalDist)
        }
        
        let leader = leaderDistance
        // 実際のズーム幅は設定値と目標距離の小さい方
        let actualSpan = min(zoomDistanceBehind, totalDist)
        
        // 先頭の位置から後方 actualSpan 分の範囲を表示
        // 少し先頭の前方にも余裕を持たせる (10%)
        let frontMargin = actualSpan * 0.1
        let rangeEnd = min(leader + frontMargin, totalDist)
        let rangeStart = max(rangeEnd - actualSpan, 0)
        
        // rangeStartが0の場合、rangeEndを調整して常にactualSpan分表示するようにする（距離が短い場合に対応）
        if rangeStart == 0 {
            return (start: 0, end: min(actualSpan, totalDist))
        }
        
        return (start: rangeStart, end: rangeEnd)
    }
    
    var body: some View {
        TimelineView(.animation(paused: !pacemakerEnabled)) { timeline in
            GeometryReader { geo in
                let totalHeight = geo.size.height
                let unit = totalHeight / 67.0
                
                let currentPacemakerDistance = pacemakerEnabled ? getSmoothPacemakerDistance(at: timeline.date) : 0
                
                ZStack {
                // 背景
                Color(hex: "1A1A2E").ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // MARK: - Header (0 to 10/67)
                    HStack(spacing: 0) {
                        // 左: 終了ボタン（ロック中は非表示） + レースズーム概要（有効時のみ）
                        HStack(spacing: 10) {
                            if !isLocked {
                                Button(action: {
                                    if viewModel.isSaved {
                                        viewModel.resetAllDevices()
                                        dismiss()
                                    } else {
                                        showBackAlert = true
                                    }
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "chevron.left")
                                        Text("Back".localized)
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.accent)
                                }
                            }

                            if zoomEnabled {
                                HStack(spacing: 4) {
                                    Image(systemName: "scope")
                                        .font(.system(size: 10, weight: .bold))
                                    Text("\(Int(zoomDistanceBehind))m / \(zoomMaxBoats)艇")
                                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                }
                                .foregroundColor(Color(hex: "4FC3F7"))
                            }
                        }
                        .frame(minWidth: 140, alignment: .leading)
                        .padding(.leading, 12)
                        
                        Spacer()
                        
                        // 中央: レースビュー
                        Text("Race View".localized)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white.opacity(0.9))
                        
                        Spacer()
                        
                        // 右: アクションボタン
                        HStack(spacing: 16) {
                            Button(action: { showSaveAlert = true }) {
                                Image(systemName: viewModel.isSaved ? "checkmark.circle.fill" : "square.and.arrow.down")
                                    .font(.system(size: 17))
                                    .foregroundColor(viewModel.isSaved ? .green : .mint)
                            }
                            .disabled(viewModel.isSaved)

                            Button(action: { showPaceSettings = true }) {
                                Image(systemName: "timer")
                                    .font(.system(size: 18))
                                    .foregroundColor(pacemakerEnabled ? Color(hex: "4FC3F7") : .white.opacity(0.6))
                            }
                            .popover(isPresented: $showPaceSettings) {
                                PacemakerSettingsView()
                            }
                            
                            Button(action: { showZoomSettings = true }) {
                                Image(systemName: "ruler")
                                    .font(.system(size: 18))
                                    .foregroundColor(zoomEnabled ? Color(hex: "4FC3F7") : .white.opacity(0.6))
                            }
                            .popover(isPresented: $showZoomSettings) {
                                ZoomSettingsView()
                            }
                            
                            Button(action: {
                                if isLocked {
                                    onLockedTap?()
                                } else {
                                    showRepeatAlert = true
                                }
                            }) {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(.system(size: 18))
                                    .foregroundColor(.white.opacity(isLocked ? 0.25 : 0.6))
                            }
                            
                            Button(action: { showModeSettings = true }) {
                                Image(systemName: "gearshape.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                            
                            Button(action: { showEditSheet = true }) {
                                Image(systemName: "pencil.and.list.clipboard")
                                    .font(.system(size: 18))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                        }
                        .padding(.trailing, 16)
                    }
                    .frame(height: 8 * unit)
                    .background(Color(white: 0.12)) // シックなグレー
                    
                    // MARK: - Distance Scale Header (10/67 to 16/67)
                    raceScaleHeader(width: geo.size.width)
                        .frame(height: 5 * unit)
                    
                    // MARK: - Separator Area (16/67 to 18/67)
                    ZStack(alignment: .top) {
                        Rectangle()
                            .fill(Color.white.opacity(0.15))
                            .frame(height: 1)
                    }
                    .frame(height: 2 * unit)
                    
                    // MARK: - Race Rows (18/67 onwards)
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            ForEach(Array(visibleDevices.enumerated()), id: \.element.peripheral.identifier) { index, entry in
                                VStack(spacing: 0) {
                                    RaceRowView(
                                        rank: entry.rank,
                                        displayName: viewModel.displayName(for: entry.peripheral),
                                        deviceNumber: viewModel.deviceNumbers[entry.peripheral.identifier] ?? 0,
                                        metrics: entry.metrics,
                                        leaderDistance: leaderDistance,
                                        leaderElapsedTime: leaderMetrics?.elapsedTime ?? 0,
                                        leaderPace500m: leaderMetrics?.pace500m ?? 0,
                                        targetDistance: targetDistance,
                                        trackWidth: geo.size.width,
                                        isDisconnected: viewModel.disconnectedDeviceIDs.contains(entry.peripheral.identifier),
                                        zoomEnabled: zoomEnabled,
                                        visibleRangeStart: visibleDistanceRange.start,
                                        visibleRangeEnd: visibleDistanceRange.end,
                                        laneLockEnabled: laneLockEnabled,
                                        pacemakerEnabled: pacemakerEnabled,
                                        pacemakerDistance: currentPacemakerDistance,
                                        onRetry: { viewModel.retryWorkflow(for: entry.peripheral.identifier) }
                                    )
                                    .zIndex(Double(visibleDevices.count - index))
                                    
                                    if index < visibleDevices.count - 1 {
                                        Rectangle()
                                            .fill(Color.white.opacity(0.06))
                                            .frame(height: 1)
                                    }
                                }
                            }
                        }
                        .animation(.easeInOut(duration: 0.8), value: visibleDevices.map { $0.peripheral.identifier })
                    }
                }
                .onAppear {
                    if raceStartTime == nil {
                        let maxObservedTime = viewModel.deviceMetrics.values.map { $0.elapsedTime }.max() ?? 0
                        if maxObservedTime > 0 {
                            raceStartTime = Date().addingTimeInterval(-maxObservedTime)
                        }
                    }
                }
                .onChange(of: viewModel.deviceMetrics.values.map { $0.elapsedTime }.max() ?? 0) { oldValue, newValue in
                    if newValue > 0 && raceStartTime == nil {
                        // 実走開始時刻を同期（現在時刻 - PM5が報告した経過時間）
                        raceStartTime = Date().addingTimeInterval(-newValue)
                    } else if newValue == 0 && oldValue > 0 {
                        // ワークアウトのリセットを検知してリセット
                        raceStartTime = nil
                    }
                }
                }   // ZStack
            }       // GeometryReader
        }           // TimelineView
    }               // body
    

    
    // MARK: - Zoom Settings Popover View is now a separate struct

    
    // MARK: - Distance Scale Header
    private func raceScaleHeader(width: CGFloat) -> some View {
        let nameColumnWidth: CGFloat = 120
        let rightInfoWidth: CGFloat = 100
        let trackWidth = max(width - nameColumnWidth - rightInfoWidth - 16, 60)
        
        let safeTargetDist = max(targetDistance, 1.0)
        let range = visibleDistanceRange
        let visibleSpan = range.end - range.start
        
        // ズーム時はより細かい目盛りを表示
        let rawStep: Double
        if zoomEnabled {
            // 表示範囲に応じて適切な目盛り間隔を決定
            if visibleSpan <= 30 {
                rawStep = 5
            } else if visibleSpan <= 60 {
                rawStep = 10
            } else if visibleSpan <= 150 {
                rawStep = 25
            } else if visibleSpan <= 300 {
                rawStep = 50
            } else {
                rawStep = 100
            }
        } else {
            rawStep = safeTargetDist / 5.0
        }
        let markerStep = max(rawStep, 1.0)
        
        // 目盛り位置を計算
        let firstMarker = ceil(range.start / markerStep) * markerStep
        var markers: [Double] = []
        var m = firstMarker
        while m <= range.end && m <= safeTargetDist {
            markers.append(m)
            m += markerStep
        }
        
        return HStack(spacing: 0) {
            Color.clear.frame(width: nameColumnWidth)
            
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(height: 2)
                
                ForEach(Array(markers.enumerated()), id: \.offset) { _, dist in
                    let remaining = max(safeTargetDist - dist, 0)
                    let normalizedProgress: CGFloat = zoomEnabled
                        ? ((range.end - range.start) > 0 ? CGFloat((dist - range.start) / (range.end - range.start)) : 0)
                        : CGFloat(dist / safeTargetDist)
                    let xPos = trackWidth * normalizedProgress
                    
                    VStack(spacing: 2) {
                        Text("\(Int(remaining))m")
                            .font(.system(size: zoomEnabled ? 10 : 9, weight: .medium, design: .monospaced))
                            .foregroundColor(Color.white.opacity(0.5))
                        
                        Rectangle()
                            .fill(Color.white.opacity(0.25))
                            .frame(width: 1, height: 6)
                    }
                    .frame(width: 40)
                    .offset(x: xPos - 20)
                }
            }
            .frame(width: trackWidth, height: 28)
            
            Color.clear.frame(width: rightInfoWidth)
        }
        .padding(.horizontal, 8)
    }
}

// MARK: - Race Row View
struct RaceRowView: View {
    let rank: Int
    let displayName: String
    let deviceNumber: Int
    let metrics: PM5DeviceMetrics
    let leaderDistance: Double
    var leaderElapsedTime: Double = 0
    var leaderPace500m: Double = 0
    let targetDistance: Double
    let trackWidth: CGFloat
    let isDisconnected: Bool
    var zoomEnabled: Bool = false
    var visibleRangeStart: Double = 0
    var visibleRangeEnd: Double = 0
    var laneLockEnabled: Bool = false
    var pacemakerEnabled: Bool = false
    var pacemakerDistance: Double = 0
    var onRetry: (() -> Void)? = nil
    
    private let nameColumnWidth: CGFloat = 120
    private let rightInfoWidth: CGFloat = 100
    
    /// 1位との差（メートル）
    private var gapToLeader: Double {
        leaderDistance - metrics.distance
    }
    
    /// レース進行度（0.0 ~ 1.0）
    private var progress: Double {
        guard targetDistance > 0 else { return 0 }
        return min(metrics.distance / targetDistance, 1.0)
    }
    
    /// ズーム時の表示進行度
    private var displayProgress: Double {
        if zoomEnabled {
            let span = visibleRangeEnd - visibleRangeStart
            guard span > 0 else { return 0 }
            return min(max((metrics.distance - visibleRangeStart) / span, 0), 1.0)
        }
        return progress
    }
    
    /// ボートの色（1位は金色、2位は銀色、3位は銅色、4位以下は標準色）
    private var boatColor: Color {
        if laneLockEnabled { return Color(hex: "4FC3F7") }
        switch rank {
        case 1: return Color(hex: "FFD700")   // Gold
        case 2: return Color(hex: "C0C0C0")   // Silver
        case 3: return Color(hex: "CD7F32")   // Bronze
        default: return Color(hex: "4FC3F7")  // Light Blue
        }
    }
    
    /// ランクのバッジ色
    private var rankBadgeColor: Color {
        if laneLockEnabled { return Color.white.opacity(0.3) }
        switch rank {
        case 1: return Color(hex: "FFD700")
        case 2: return Color(hex: "A0A0A0")
        case 3: return Color(hex: "CD7F32")
        default: return Color.white.opacity(0.3)
        }
    }
    
    var body: some View {
        let barTrackWidth = max(trackWidth - nameColumnWidth - rightInfoWidth - 16, 60)
        
        HStack(spacing: 0) {
            // MARK: - Left: Rank + Name
            HStack(spacing: 6) {
                // ランクバッジ
                Text("\(rank)")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor((rank <= 3 && !laneLockEnabled) ? .black : .white)
                    .frame(width: 22, height: 22)
                    .background(rankBadgeColor)
                    .cornerRadius(4)
                
                // 名前
                Text(displayName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(isDisconnected ? .gray : .white)
                    .lineLimit(1)
            }
            .frame(width: nameColumnWidth, alignment: .leading)
            
            // MARK: - Center: Track with Boat
            ZStack(alignment: .leading) {
                // トラック背景
                Rectangle()
                    .fill(Color.white.opacity(0.04))
                    .frame(height: 28)
                
                // ペースメーカー線
                if pacemakerEnabled {
                    let paceProgress = zoomEnabled
                        ? ((visibleRangeEnd - visibleRangeStart) > 0 ? (pacemakerDistance - visibleRangeStart) / (visibleRangeEnd - visibleRangeStart) : 0)
                        : (targetDistance > 0 ? pacemakerDistance / targetDistance : 0)
                    
                    if paceProgress >= 0 && paceProgress <= 1.0 {
                        let paceX = barTrackWidth * CGFloat(paceProgress)
                        Rectangle()
                            .fill(Color.gray)
                            .frame(width: 2, height: 28)
                            .offset(x: paceX)
                            .zIndex(0)
                    } else if paceProgress > 1.0 {
                        let paceX = barTrackWidth
                        Rectangle()
                            .fill(Color.gray)
                            .frame(width: 2, height: 28)
                            .offset(x: paceX)
                            .zIndex(0)
                    }
                }
                
                if metrics.configStatus == .ready {
                    // ボートとテキスト
                    let maxBoatX = barTrackWidth - 22
                    let boatX = max(maxBoatX * CGFloat(displayProgress), 0)
                    let rowHeight: CGFloat = 28
                    
                    ZStack(alignment: .leading) {
                        // ゴールタイム + 1位とのタイム差
                        if progress >= 1.0 {
                            let finishDelta = (rank > 1 && leaderElapsedTime > 0 && metrics.elapsedTime >= leaderElapsedTime)
                                ? String(format: " +%.1fs", metrics.elapsedTime - leaderElapsedTime)
                                : ""
                            Text("\(formatFinishTime(seconds: metrics.elapsedTime))\(finishDelta)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .offset(x: max(boatX - (finishDelta.isEmpty ? 56 : 104), 0), y: (rowHeight - 14) / 2)
                        }
                        
                        // ボート
                        BoatShape()
                            .fill(boatColor)
                            .frame(width: 22, height: 12)
                            .shadow(color: boatColor.opacity(0.4), radius: 2, x: 0, y: 0)
                            .offset(x: boatX, y: (rowHeight - 12) / 2)
                        
                        // 差分（タイム差 + 距離差、ゴール直前は左側に逃がしてSPM列との重なりを防止）
                        if rank > 1 && gapToLeader > 0 && progress < 1.0 {
                            let distText = zoomEnabled ? String(format: "%.1fm", gapToLeader) : "\(Int(gapToLeader))m"
                            let effectivePace = (metrics.pace500m > 0 && metrics.pace500m < 600)
                                ? metrics.pace500m
                                : ((leaderPace500m > 0 && leaderPace500m < 600) ? leaderPace500m : 0)
                            let gapLabel: String = {
                                if effectivePace > 0 {
                                    let timeGap = gapToLeader * (effectivePace / 500.0)
                                    return String(format: "+%.1fs (%@)", timeGap, distText)
                                }
                                return distText
                            }()
                            let labelWidth: CGFloat = effectivePace > 0 ? 88 : 42
                            let fitsOnRight = (boatX + 22 + 8 + labelWidth) <= barTrackWidth
                            let labelX = fitsOnRight ? (boatX + 22 + 6) : max(boatX - labelWidth - 6, 0)
                            Text(gapLabel)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundColor(Color.white.opacity(0.75))
                                .lineLimit(1)
                                .offset(x: labelX, y: (rowHeight - 12) / 2)
                        }
                    }
                    .animation(.easeInOut(duration: 0.5), value: displayProgress)
                } else {
                    // 送信中・エラー・劣化ステータス表示
                    HStack(spacing: 6) {
                        switch metrics.configStatus {
                        case .resetting:
                            ProgressView()
                                .scaleEffect(0.6)
                                .tint(Theme.accent)
                            Text("Resetting...".localized)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(Theme.textSecondary)
                        case .polling:
                            ProgressView()
                                .scaleEffect(0.6)
                                .tint(.yellow)
                            Text("Syncing...".localized)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.yellow)
                        case .configuring, .idle:
                            ProgressView()
                                .scaleEffect(0.6)
                                .tint(.orange)
                            Text("Configuring...".localized)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.orange)
                        case .degraded(let msg):
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.orange)
                            Text(msg)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.orange)
                                .lineLimit(1)
                            if let onRetry = onRetry {
                                Button(action: onRetry) {
                                    Text("Retry".localized)
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.orange)
                                        .cornerRadius(4)
                                }
                            }
                        case .error(let msg):
                            Image(systemName: "xmark.octagon.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.red)
                            Text(msg)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.red)
                                .lineLimit(1)
                            if let onRetry = onRetry {
                                Button(action: onRetry) {
                                    Text("Retry".localized)
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.red)
                                        .cornerRadius(4)
                                }
                            }
                        case .ready:
                            EmptyView()
                        }
                    }
                    .padding(.leading, 10)
                }
            }
            .frame(width: barTrackWidth, height: 28)
            
            // MARK: - Right: SPM + Pace
            HStack(spacing: 8) {
                if metrics.configStatus == .ready {
                    // SPM
                    Text("\(metrics.strokeRate)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(isDisconnected ? .gray : .white)
                        .frame(width: 28, alignment: .trailing)
                    
                    // 500m Pace
                    Text(formatPace(seconds: metrics.pace500m))
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(isDisconnected ? .gray : .white)
                        .frame(width: 44, alignment: .trailing)
                } else {
                    Text("--")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                        .frame(width: 28, alignment: .trailing)
                    Text("-:--")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                        .frame(width: 44, alignment: .trailing)
                }
            }
            .frame(width: rightInfoWidth, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background((rank == 1 && !laneLockEnabled) ? Color(hex: "FFD700").opacity(0.06) : Color.clear)
        .opacity(isDisconnected ? 0.5 : 1.0)
    }
    
    private func formatPace(seconds: Double) -> String {
        guard seconds > 0 && seconds < 600 else { return "-:--" }
        let totalSeconds = Int(seconds)
        let m = totalSeconds / 60
        let s = totalSeconds % 60
        return String(format: "%d:%02d", m, s)
    }
    
    private func formatFinishTime(seconds: Double) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00.0" }
        let totalTenths = Int((seconds * 10.0).rounded())
        let totalSeconds = totalTenths / 10
        let m = totalSeconds / 60
        let s = totalSeconds % 60
        let tenths = totalTenths % 10
        return String(format: "%d:%02d.%d", m, s, tenths)
    }
}

// MARK: - Boat Shape
/// 参考画像に近い、旗/ペナント型のボートシェイプ
/// 先端が右で、後方がV字にくぼんだ形
struct BoatShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        
        // 後方左上
        path.move(to: CGPoint(x: 0, y: 0))
        // 上辺（先端に向かって若干すぼまる）
        path.addLine(to: CGPoint(x: w * 0.85, y: h * 0.1))
        // 先端（シャープなポイント）
        path.addLine(to: CGPoint(x: w, y: h * 0.5))
        // 下辺
        path.addLine(to: CGPoint(x: w * 0.85, y: h * 0.9))
        // 後方左下
        path.addLine(to: CGPoint(x: 0, y: h))
        // 後方のV字くぼみ
        path.addLine(to: CGPoint(x: w * 0.2, y: h * 0.5))
        path.closeSubpath()
        
        return path
    }
}

// MARK: - Zoom Settings View
struct ZoomSettingsView: View {
    @AppStorage("raceZoomEnabled") private var zoomEnabled: Bool = false
    @AppStorage("raceZoomDistanceBehind") private var zoomDistanceBehind: Double = 100
    @AppStorage("raceZoomMaxBoats") private var zoomMaxBoats: Int = 10
    
    @AppStorage("raceLaneLockEnabled") private var laneLockEnabled: Bool = false
    
    var body: some View {
        VStack(spacing: 16) {
            // ヘッダー
            HStack {
                Image(systemName: "ruler")
                    .foregroundColor(Color(hex: "4FC3F7"))
                Text("レースズーム設定".localized)
                    .font(.system(size: 16, weight: .bold))
                Spacer()
            }
            
            // レーン固定 トグル
            Toggle(isOn: $laneLockEnabled) {
                HStack(spacing: 6) {
                    Image(systemName: laneLockEnabled ? "lock.fill" : "lock.open.fill")
                        .foregroundColor(laneLockEnabled ? Color(hex: "4FC3F7") : .secondary)
                    Text("レーン固定".localized)
                        .font(.system(size: 14, weight: .medium))
                }
            }
            .tint(Color(hex: "4FC3F7"))
            
            Divider()
            
            // ON/OFF トグル
            Toggle(isOn: $zoomEnabled) {
                HStack(spacing: 6) {
                    Image(systemName: zoomEnabled ? "scope" : "arrow.left.and.right")
                        .foregroundColor(zoomEnabled ? Color(hex: "4FC3F7") : .secondary)
                    Text(zoomEnabled ? "ズーム有効" : "全体表示")
                        .font(.system(size: 14, weight: .medium))
                }
            }
            .tint(Color(hex: "4FC3F7"))
            
            if zoomEnabled {
                Divider()
                
                // 後方距離
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("表示範囲（先頭からの距離）".localized)
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Text("\(Int(zoomDistanceBehind))m")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "4FC3F7"))
                    }
                    Slider(value: $zoomDistanceBehind, in: 20...500, step: 10)
                        .tint(Color(hex: "4FC3F7"))
                    HStack {
                        Text("20m")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("500m")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
                
                // 最大表示人数
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("最大表示人数".localized)
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Text("\(zoomMaxBoats)艇")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(hex: "4FC3F7"))
                    }
                    Slider(value: Binding(
                        get: { Double(zoomMaxBoats) },
                        set: { zoomMaxBoats = Int($0) }
                    ), in: 2...10, step: 1)
                        .tint(Color(hex: "4FC3F7"))
                    HStack {
                        Text("2艇".localized)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("10艇".localized)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 320)
        .presentationCompactAdaptation(.popover)
    }
}

// MARK: - Pacemaker Settings View
struct PacemakerSettingsView: View {
    @AppStorage("racePacemakerEnabled") private var pacemakerEnabled: Bool = false
    @AppStorage("racePacemakerPaceString") private var paceString: String = "2:00.0"
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "timer")
                    .foregroundColor(Color(hex: "4FC3F7"))
                Text("ペースメーカー設定".localized)
                    .font(.system(size: 16, weight: .bold))
                Spacer()
            }
            
            Toggle(isOn: $pacemakerEnabled) {
                HStack(spacing: 6) {
                    Image(systemName: "timer")
                        .foregroundColor(pacemakerEnabled ? Color(hex: "4FC3F7") : .secondary)
                    Text(pacemakerEnabled ? "有効" : "無効")
                        .font(.system(size: 14, weight: .medium))
                }
            }
            .tint(Color(hex: "4FC3F7"))
            
            if pacemakerEnabled {
                Divider()
                
                VStack(alignment: .leading, spacing: 6) {
                    Text("ペース入力".localized)
                        .font(.system(size: 13, weight: .medium))
                    
                    HStack {
                        TextField("m:ss.ms", text: $paceString)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.numbersAndPunctuation)
                            .frame(width: 80)
                        
                        Text("/500m")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.secondary)
                        
                        Spacer()
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 280)
        .presentationCompactAdaptation(.popover)
    }
}
