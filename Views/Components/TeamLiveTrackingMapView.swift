import SwiftUI
import MapKit

/// MAX プラン向け：チーム内で RowMode 計測中の艇をリアルタイム監視するマップ画面
struct TeamLiveTrackingMapView: View {
    let team: Team

    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var viewModel = CloudflareTeamViewModel.shared

    @State private var sessions: [LiveRowSession] = []
    @State private var selectedUserId: String? = nil
    @State private var isLoadingInitial: Bool = true
    @State private var isRefreshing: Bool = false
    @State private var errorMessage: String? = nil
    @State private var lastUpdatedAt: Date? = nil
    @State private var useSatelliteStyle: Bool = true
    @State private var hasAutoFittedCamera: Bool = false
    @State private var pollTimer: Timer? = nil

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 35.6812, longitude: 139.7671),
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        )
    )

    private var selectedSession: LiveRowSession? {
        guard let selectedUserId else { return nil }
        return sessions.first(where: { $0.user_id == selectedUserId })
    }

    private var activeBoatCount: Int {
        sessions.filter { $0.connectionState != .lost }.count
    }

    var body: some View {
        ZStack {
            Map(position: $cameraPosition) {
                ForEach(sessions) { session in
                    Annotation(session.display_name, coordinate: session.coordinate, anchor: .center) {
                        LiveBoatPin(
                            session: session,
                            isSelected: selectedUserId == session.user_id
                        )
                        .onTapGesture {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                selectedUserId = session.user_id
                                focusOnSession(session)
                            }
                        }
                    }
                }
            }
            .mapStyle(useSatelliteStyle ? .hybrid(elevation: .realistic) : .standard(pointsOfInterest: .excludingAll))
            .ignoresSafeArea(edges: .bottom)
            .onTapGesture {
                if selectedUserId != nil {
                    withAnimation(.easeOut(duration: 0.2)) {
                        selectedUserId = nil
                    }
                }
            }

            VStack(spacing: 10) {
                topStatusBar

                if let errorMessage {
                    errorBanner(message: errorMessage)
                }

                Spacer()

                if isLoadingInitial {
                    loadingOverlayCard
                } else if sessions.isEmpty {
                    emptyBoatsCard
                } else if let selected = selectedSession {
                    selectedBoatDetailCard(session: selected)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    boatListStrip
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .navigationTitle("ライブ位置監視")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 12) {
                    Button(action: { useSatelliteStyle.toggle() }) {
                        Image(systemName: useSatelliteStyle ? "map.fill" : "globe.asia.australia.fill")
                            .foregroundColor(Theme.accent)
                    }
                    .accessibilityLabel(useSatelliteStyle ? "標準地図へ切替" : "航空写真へ切替")

                    if !sessions.isEmpty {
                        Button(action: fitAllBoats) {
                            Image(systemName: "scope")
                                .foregroundColor(Theme.accent)
                        }
                        .accessibilityLabel("全艇を表示")
                    }

                    Button(action: {
                        Task { await refreshSessions(manual: true) }
                    }) {
                        if isRefreshing {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .foregroundColor(Theme.accent)
                        }
                    }
                    .accessibilityLabel("手動更新")
                }
            }
        }
        .onAppear {
            startPolling()
        }
        .onDisappear {
            stopPolling()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                startPolling()
            } else {
                stopPolling()
            }
        }
    }

    // MARK: - Overlays

    private var topStatusBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(activeBoatCount > 0 ? Color.green : Color.gray)
                    .frame(width: 8, height: 8)
                Text(activeBoatCount > 0 ? "\(activeBoatCount) 艇 航行中" : "航行中の艇なし")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.white)
            }

            Spacer()

            if let lastUpdatedAt {
                Text("更新 \(formatTime(lastUpdatedAt))")
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.white.opacity(0.75))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
    }

    private func errorBanner(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
            Text(message)
                .font(.caption)
                .foregroundColor(.white)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 12))
    }

    private var loadingOverlayCard: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(.white)
            Text("チーム内の艇を確認しています...")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var emptyBoatsCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "location.slash.circle")
                .font(.system(size: 32))
                .foregroundColor(Theme.accent)
            Text("現在、チーム内の艇は出ていないようです。")
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Text("メンバーが設定でライブ位置共有をオンにして RowMode を開始すると、ここに自動で表示されます。")
                .font(.caption)
                .foregroundColor(.white.opacity(0.75))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .background(Color.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
    }

    private var boatListStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(sessions) { session in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            selectedUserId = session.user_id
                            focusOnSession(session)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(pinColor(for: session))
                                    .frame(width: 8, height: 8)
                                Text(session.display_name)
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                            }
                            HStack(spacing: 10) {
                                Text("SPM \(session.spm ?? 0)")
                                    .font(.caption2.monospacedDigit().weight(.semibold))
                                    .foregroundColor(Theme.accent)
                                Text("\(session.formattedPace)/500m")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundColor(.white.opacity(0.85))
                            }
                            Text("\(session.statusLabel) ・ \(session.formattedAge)")
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.65))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.80), in: RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(pinColor(for: session).opacity(0.5), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func selectedBoatDetailCard(session: LiveRowSession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(pinColor(for: session))
                        .frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.display_name)
                            .font(.headline.weight(.bold))
                            .foregroundColor(.white)
                        Text("\(session.statusLabel) ・ 最終更新 \(session.formattedAge)")
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
                Spacer()
                Button {
                    withAnimation { selectedUserId = nil }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.white.opacity(0.7))
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                metricTile(label: "SPM", value: "\(session.spm ?? 0)", accent: Theme.accent)
                metricTile(label: "ペース /500m", value: session.formattedPace, accent: .cyan)
                metricTile(label: "速度", value: session.formattedSpeed, accent: .white)
                metricTile(label: "距離", value: session.formattedDistance, accent: .white)
                metricTile(label: "経過時間", value: session.formattedElapsed, accent: .white)
                metricTile(
                    label: "心拍数",
                    value: session.heart_rate.map { "\($0) bpm" } ?? "--",
                    accent: session.heart_rate != nil ? .pink : .white.opacity(0.5)
                )
            }

            HStack(spacing: 14) {
                if let battery = session.formattedBattery {
                    Label(battery, systemImage: "battery.75")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.white.opacity(0.8))
                }
                if let acc = session.horizontal_accuracy {
                    Label(String(format: "GPS ±%.0fm", acc), systemImage: "location.fill")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.white.opacity(0.8))
                }
                Spacer()
                Button {
                    focusOnSession(session)
                } label: {
                    Label("中心に表示", systemImage: "scope")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(Theme.accent)
                }
            }
        }
        .padding(16)
        .background(Color.black.opacity(0.86), in: RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
    }

    private func metricTile(label: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundColor(.white.opacity(0.6))
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundColor(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Polling & Camera

    private func startPolling() {
        stopPolling()
        Task { await refreshSessions(manual: false) }
        let timer = Timer(timeInterval: 5.0, repeats: true) { _ in
            Task { @MainActor in
                await refreshSessions(manual: false)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func refreshSessions(manual: Bool) async {
        if manual {
            isRefreshing = true
        }
        defer {
            isLoadingInitial = false
            isRefreshing = false
        }

        let result = await viewModel.fetchLiveSessions(teamID: team.id)
        if let res = result.response {
            withAnimation(.linear(duration: 0.45)) {
                sessions = res.sessions
            }
            errorMessage = nil
            lastUpdatedAt = Date()

            if let selectedUserId, !res.sessions.contains(where: { $0.user_id == selectedUserId }) {
                self.selectedUserId = nil
            }
            if !hasAutoFittedCamera && !res.sessions.isEmpty {
                hasAutoFittedCamera = true
                fitAllBoats()
            }
        } else if let msg = result.errorMessage {
            errorMessage = msg
        }
    }

    private func focusOnSession(_ session: LiveRowSession) {
        withAnimation(.easeInOut(duration: 0.4)) {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: session.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)
                )
            )
        }
    }

    private func fitAllBoats() {
        guard !sessions.isEmpty else { return }
        if sessions.count == 1, let first = sessions.first {
            focusOnSession(first)
            return
        }
        let lats = sessions.map(\.latitude)
        let lons = sessions.map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(),
              let minLon = lons.min(), let maxLon = lons.max() else {
            return
        }
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2.0,
            longitude: (minLon + maxLon) / 2.0
        )
        let latDelta = max((maxLat - minLat) * 1.5, 0.01)
        let lonDelta = max((maxLon - minLon) * 1.5, 0.01)
        withAnimation(.easeInOut(duration: 0.4)) {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: center,
                    span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
                )
            )
        }
    }

    private func pinColor(for session: LiveRowSession) -> Color {
        if session.connectionState == .lost { return .gray }
        if session.isPaused { return .blue }
        if session.connectionState == .stale { return .orange }
        return .green
    }

    private func formatTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
}

private struct LiveBoatPin: View {
    let session: LiveRowSession
    let isSelected: Bool

    private var color: Color {
        if session.connectionState == .lost { return .gray }
        if session.isPaused { return .blue }
        if session.connectionState == .stale { return .orange }
        return .green
    }

    var body: some View {
        VStack(spacing: 3) {
            Text("\(session.display_name)  \(session.spm ?? 0)")
                .font(.caption2.weight(.bold))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.black.opacity(0.82), in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(color, lineWidth: isSelected ? 2 : 1)
                )

            ZStack {
                Circle()
                    .fill(color.opacity(0.28))
                    .frame(width: isSelected ? 36 : 28, height: isSelected ? 36 : 28)
                Circle()
                    .fill(color)
                    .frame(width: isSelected ? 22 : 18, height: isSelected ? 22 : 18)
                    .overlay(
                        Circle().stroke(Color.white, lineWidth: 2)
                    )
                if let course = session.course, course >= 0 {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: isSelected ? 11 : 9, weight: .bold))
                        .foregroundColor(.white)
                        .rotationEffect(.degrees(course))
                }
            }
        }
        .scaleEffect(isSelected ? 1.12 : 1.0)
        .shadow(color: .black.opacity(0.45), radius: 4, x: 0, y: 2)
    }
}
