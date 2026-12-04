import SwiftUI

/// マネージャーモード：ワークアウト実行中ダッシュボード
/// 各PM5のリアルタイムメトリクスをカード形式で表示
struct ManagerWorkoutDashboardView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    @EnvironmentObject var appViewModel: AppViewModel
    @Environment(\.dismiss) var dismiss
    @Environment(\.horizontalSizeClass) var sizeClass
    @State private var showWorkoutSetup: Bool = false
    
    private var isPad: Bool {
        sizeClass == .regular
    }
    
    @State private var showSaveAlert = false
    @State private var showRepeatAlert = false
    @State private var showBackAlert = false
    @State private var showModeSettings = false
    @State private var showEditSheet = false
    @State private var showZoomSettings = false
    
    @AppStorage("pm5GridColumns") private var pm5GridColumns: Int = 2
    @State private var isLandscapeMode: Bool = false
    @ObservedObject private var subManager = SubscriptionManager.shared
    @ObservedObject private var settingsManager = SettingsManager.shared
    @State private var showingSubscription: Bool = false
    @State private var isLocked = false
    @State private var lockWarningMessage: String? = nil
    @State private var showHelpSheet = false
    @State private var vibrationTask: Task<Void, Never>? = nil

    private var isDistanceWorkout: Bool {
        viewModel.workoutDistance != nil && viewModel.workoutRestTime == nil
    }

    private var isShowingRaceCanvas: Bool {
        isLandscapeMode && isDistanceWorkout && subManager.canUseRaceView
    }
    
    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let distanceWorkout = isDistanceWorkout
            
            ZStack {
                Theme.background.ignoresSafeArea()
                
                if isLandscape && distanceWorkout {
                    if subManager.canUseRaceView {
                        // MARK: - Landscape Race View (単一距離のみ)
                        ManagerRaceView(
                            viewModel: viewModel,
                            showRepeatAlert: $showRepeatAlert,
                            showSaveAlert: $showSaveAlert,
                            showBackAlert: $showBackAlert,
                            showModeSettings: $showModeSettings,
                            showEditSheet: $showEditSheet,
                            showZoomSettings: $showZoomSettings,
                            isLocked: isLocked,
                            onLockedTap: { showLockWarning() }
                        )
                    } else {
                        // MARK: - Locked Landscape Race View
                        lockedLandscapeView
                    }
                } else {
                    // MARK: - Portrait Card Dashboard
                    VStack(spacing: 0) {
                        // MARK: - Header
                        dashboardHeader
                            .padding(.horizontal)
                            .padding(.top, 8)
                        
                        if viewModel.isSaved {
                            HStack {
                                Image(systemName: "checkmark.seal.fill")
                                Text("Results Saved".localized)
                            }
                            .font(.caption)
                            .foregroundColor(.green)
                            .padding(.top, 4)
                        }
                        
                        // MARK: - PM5 Cards
                        ScrollView {
                            let minCount = isPad ? max(pm5GridColumns, 1) : max(pm5GridColumns, 1)
                            let columns = Array(repeating: GridItem(.flexible()), count: minCount)
                            
                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(viewModel.sortedConnectedDevices, id: \.identifier) { device in
                                    let number = viewModel.deviceNumbers[device.identifier] ?? 0
                                    let isInterval = viewModel.workoutRestTime != nil || viewModel.workoutVariableIntervals != nil
                                    if let metrics = viewModel.deviceMetrics[device.identifier] {
                                        PM5MetricsCardView(
                                            metrics: metrics,
                                            deviceNumber: number,
                                            displayName: viewModel.displayName(for: device),
                                            targetDistance: viewModel.workoutDistance,
                                            targetTime: viewModel.workoutTime,
                                            targetCalories: viewModel.workoutCalories,
                                            isIntervalWorkout: isInterval,
                                            variableIntervals: viewModel.workoutVariableIntervals,
                                            isDisconnected: viewModel.disconnectedDeviceIDs.contains(device.identifier),
                                            onRetry: { viewModel.retryWorkflow(for: device.identifier) }
                                        )
                                    } else {
                                        PM5MetricsCardView(
                                            metrics: PM5DeviceMetrics(id: device.identifier, name: device.name ?? "Unknown PM5"),
                                            deviceNumber: number,
                                            displayName: viewModel.displayName(for: device),
                                            targetDistance: viewModel.workoutDistance,
                                            targetTime: viewModel.workoutTime,
                                            targetCalories: viewModel.workoutCalories,
                                            isIntervalWorkout: isInterval,
                                            variableIntervals: viewModel.workoutVariableIntervals,
                                            isDisconnected: viewModel.disconnectedDeviceIDs.contains(device.identifier),
                                            onRetry: { viewModel.retryWorkflow(for: device.identifier) }
                                        )
                                    }
                                }
                            }
                            .padding(.horizontal)
                            .padding(.top, 8)
                            .padding(.bottom, 16)
                        }
                    }
                }
                
                lockWarningToast
            }
            .onAppear {
                setOrientation(.allButUpsideDown)
                isLandscapeMode = geo.size.width > geo.size.height
                UIApplication.shared.isIdleTimerDisabled = settingsManager.settings.preventScreenDimming
            }
            .onChange(of: geo.size) { _, newSize in isLandscapeMode = newSize.width > newSize.height }
            .onChange(of: settingsManager.settings.preventScreenDimming) { _, newValue in
                UIApplication.shared.isIdleTimerDisabled = newValue
            }
            .onDisappear {
                UIApplication.shared.isIdleTimerDisabled = false
                setOrientation(.portrait)
            }
        }
        .navigationTitle(isShowingRaceCanvas ? "Race View".localized : "Dashboard".localized)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            // ナビゲーションバー表示時はロック中でない限り常に戻るボタンを表示
            if !isShowingRaceCanvas && !isLocked {
                ToolbarItem(placement: .navigationBarLeading) {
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
                        .foregroundColor(Theme.accent)
                    }
                }
            }

            if isLandscapeMode && !isShowingRaceCanvas {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        if isDistanceWorkout && subManager.canUseRaceView {
                            Button(action: { showZoomSettings = true }) {
                                Label("レースズーム".localized, systemImage: "ruler")
                            }
                        }
                        Button(action: {
                            if isLocked {
                                showLockWarning()
                            } else {
                                showRepeatAlert = true
                            }
                        }) {
                            if isLocked {
                                Label("もう一度 (ロック中)".localized, systemImage: "arrow.counterclockwise")
                            } else {
                                Label("もう一度".localized, systemImage: "arrow.counterclockwise")
                            }
                        }
                        Button(action: {
                            withAnimation {
                                isLocked.toggle()
                            }
                        }) {
                            Label(isLocked ? "ロック解除".localized : "Reset Lock".localized, systemImage: isLocked ? "lock.fill" : "lock.open.fill")
                        }
                        Button(action: { showModeSettings = true }) {
                            Label("Settings".localized, systemImage: "gearshape.fill")
                        }
                        Button(action: { showEditSheet = true }) {
                            Label("PM5編集".localized, systemImage: "pencil.and.list.clipboard")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(Theme.accent)
                    }
                }
            } else if !isLandscapeMode {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        showHelpSheet = true
                    }) {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(Theme.accent)
                    }
                }
            }
        }
        .toolbar(isShowingRaceCanvas ? .hidden : .visible, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar(isShowingRaceCanvas ? .hidden : .visible, for: .tabBar)
        .navigationDestination(isPresented: $showWorkoutSetup) {
            ManagerWorkoutSetupView(viewModel: viewModel)
        }
        .onChange(of: showWorkoutSetup) { _, isPresented in
            if !isPresented {
                viewModel.isFromDashboard = false
            }
        }
        .onChange(of: viewModel.shouldPopToDashboard) { _, newValue in
            if newValue {
                viewModel.shouldPopToDashboard = false
                viewModel.isFromDashboard = false
                showWorkoutSetup = false
            }
        }
        .alert("Save Results".localized, isPresented: $showSaveAlert) {
            Button("Save".localized) {
                viewModel.saveAllRecords(recordManager: appViewModel.recordManager)
                triggerShareFlowIfEnabled {
                    // 保存のみの場合は何もしない（画面に残る）
                }
            }
            Button("Cancel".localized, role: .cancel) {}
        } message: {
            Text("Would you like to save all connected erg records?".localized)
        }
        .alert("Repeat Workout".localized, isPresented: $showRepeatAlert) {
            if viewModel.isSaved {
                Button("Repeat".localized) {
                    restartCurrentWorkout()
                }
            } else {
                Button("Save and Repeat".localized) {
                    viewModel.saveAllRecords(recordManager: appViewModel.recordManager)
                    triggerShareFlowIfEnabled {
                        restartCurrentWorkout()
                    }
                }
                Button("Discard and Repeat".localized, role: .destructive) {
                    restartCurrentWorkout()
                }
            }
            Button("Cancel".localized, role: .cancel) {}
        } message: {
            Text(viewModel.isSaved
                 ? "結果を保存済みです。同じメニューをもう一度開始しますか？".localized
                 : "Would you like to save current results before repeating?".localized)
        }
        .alert("Finish Workout".localized, isPresented: $showBackAlert) {
            Button("Finish without saving".localized, role: .destructive) {
                viewModel.resetAllDevices()
                dismiss()
            }
            Button("Save and Finish".localized) {
                viewModel.saveAllRecords(recordManager: appViewModel.recordManager)
                triggerShareFlowIfEnabled {
                    viewModel.resetAllDevices()
                    dismiss()
                }
            }
            Button("Cancel".localized, role: .cancel) {}
        } message: {
            Text("Are you sure you want to finish without saving?".localized)
        }
        .sheet(isPresented: $showModeSettings) {
            ManagerModeSettingsView(viewModel: viewModel, showWorkoutSetup: $showWorkoutSetup, showModeSettings: $showModeSettings, isLocked: isLocked)
        }
        .sheet(isPresented: $showEditSheet) {
            PM5EditView(viewModel: viewModel, isPresented: $showEditSheet)
        }
        .sheet(isPresented: $showHelpSheet) {
            ManagerWorkoutHelpView()
        }
    }
    
    // MARK: - Share Flow
    
    /// 設定に応じてマネージャーモードの共有フローを開始し、完了後にコールバックを実行
    private func triggerShareFlowIfEnabled(completion: @escaping () -> Void) {
        // Proプランでは共有機能はスキップ（Managerプラン以上で有効）
        guard SubscriptionManager.shared.currentPlan.hasManagerMode else {
            completion()
            return
        }
        guard SettingsManager.shared.settings.autoShareAfterManagerSave else {
            completion()
            return
        }
        let records = viewModel.lastSavedRecords
        guard !records.isEmpty else {
            completion()
            return
        }
        
        // 少し遅延してUIが落ち着いてから共有フローを開始
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            WorkoutShareManager.shared.startManagerShareFlow(records: records) {
                print("PM5 Manager: Share flow completed")
                completion()
            }
        }
    }

    private func restartCurrentWorkout() {
        if let intervals = viewModel.workoutVariableIntervals, !intervals.isEmpty {
            viewModel.resetAndStartVariableIntervalWorkout(intervals: intervals)
        } else if let rest = viewModel.workoutRestTime {
            viewModel.resetAndStartIntervalWorkout(
                distance: viewModel.workoutDistance,
                time: viewModel.workoutTime,
                calories: viewModel.workoutCalories,
                rest: rest
            )
        } else {
            viewModel.resetAndStartWorkout(
                distance: viewModel.workoutDistance,
                time: viewModel.workoutTime,
                calories: viewModel.workoutCalories,
                split: viewModel.workoutDistance != nil ? viewModel.workoutSplitDistance : (viewModel.workoutTime != nil ? viewModel.workoutSplitTime : viewModel.workoutSplitCalories)
            )
        }
    }

    private func setOrientation(_ orientation: UIInterfaceOrientationMask) {
        AppDelegate.orientationLock = orientation
        #if os(iOS)
        if #available(iOS 16.0, *) {
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: orientation)) { error in
                    print("ManagerWorkoutDashboardView: Orientation update error -> \(error)")
                }
                for window in windowScene.windows {
                    window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                }
            }
        } else {
            UIDevice.current.setValue(orientation.rawValue, forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        }
        #endif
    }
    
    // MARK: - Dashboard Header
    private var dashboardHeader: some View {
        VStack(spacing: 6) {
            HStack {
                // 目標距離 or 目標時間
                VStack(alignment: .leading, spacing: 2) {
                    if let dist = viewModel.workoutDistance {
                        Text("\(dist)m")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.accent)
                        Text("Target Distance".localized)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textSecondary)
                    } else if let time = viewModel.workoutTime {
                        Text(formatTime(seconds: time))
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.accent)
                        Text("Target Time".localized)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textSecondary)
                    } else if let calories = viewModel.workoutCalories {
                        Text("\(calories)Cal")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.accent)
                        Text("Target Calories".localized)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textSecondary)
                    } else if let varIntervals = viewModel.workoutVariableIntervals, !varIntervals.isEmpty {
                        Text("\(varIntervals.count) Intervals")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.accent)
                        Text("Variable Interval".localized)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textSecondary)
                    }
                    
                    if let rest = viewModel.workoutRestTime {
                        HStack(spacing: 4) {
                            Image(systemName: "pause.circle.fill")
                                .font(.caption2)
                            Text("Rest: ".localized + formatTime(seconds: rest))
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(.orange)
                        .padding(.top, 2)
                    }
                }
                
                Spacer()
                
                // ロックボタン
                VStack(spacing: 4) {
                    Image(systemName: isLocked ? "lock.fill" : "lock.open.fill")
                        .font(.system(size: 18))
                        .foregroundColor(isLocked ? .red : .green)
                    Text("Reset Lock".localized)
                        .font(.system(size: 9))
                        .foregroundColor(Theme.textSecondary)
                }
                .frame(width: 42)
                .contentShape(Rectangle())
                .onTapGesture {
                    if isLocked {
                        showLockWarning()
                    } else {
                        withAnimation {
                            isLocked = true
                        }
                    }
                }
                .onLongPressGesture(minimumDuration: 1.5, pressing: { isPressing in
                    if isPressing && isLocked {
                        startVibrationTimer()
                    } else {
                        stopVibrationTimer()
                    }
                }, perform: {
                    if isLocked {
                        withAnimation {
                            isLocked = false
                            let generator = UINotificationFeedbackGenerator()
                            generator.notificationOccurred(.success)
                        }
                    }
                })
                
                // もう一度ボタン
                Button(action: {
                    if isLocked {
                        showLockWarning()
                    } else {
                        showRepeatAlert = true
                    }
                }) {
                    VStack(spacing: 4) {
                        Image(systemName: "arrow.counterclockwise.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(isLocked ? Color.gray : Theme.accent)
                        Text("Repeat".localized)
                            .font(.system(size: 10))
                            .foregroundColor(isLocked ? Color.gray : Theme.textSecondary)
                    }
                    .frame(width: 52)
                }

                // 保存ボタン
                Button(action: {
                    showSaveAlert = true
                }) {
                    VStack(spacing: 4) {
                        Image(systemName: viewModel.isSaved ? "checkmark.circle.fill" : "square.and.arrow.down.fill")
                            .font(.system(size: 22))
                            .foregroundColor(viewModel.isSaved ? .green : .mint)
                        Text(viewModel.isSaved ? "Saved".localized : "Save".localized)
                            .font(.system(size: 10))
                            .foregroundColor(viewModel.isSaved ? .green : Theme.textSecondary)
                    }
                    .frame(width: 44)
                }
                .disabled(viewModel.isSaved)
                
                // モード設定ボタン
                Button(action: {
                    showModeSettings = true
                }) {
                    VStack(spacing: 4) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.orange)
                        Text("Settings".localized)
                            .font(.system(size: 10))
                            .foregroundColor(Theme.textSecondary)
                    }
                    .frame(width: 52)
                }
                
                // PM5編集ボタン
                Button(action: {
                    showEditSheet = true
                }) {
                    VStack(spacing: 4) {
                        Image(systemName: "pencil.and.list.clipboard")
                            .font(.system(size: 24))
                            .foregroundColor(.cyan)
                        Text("編集".localized)
                            .font(.system(size: 10))
                            .foregroundColor(Theme.textSecondary)
                    }
                    .frame(width: 52)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
            .cornerRadius(14)
            
            // 接続台数サマリー
            let activeCount = viewModel.connectedDevices.count - viewModel.disconnectedDeviceIDs.count
            let totalCount = viewModel.connectedDevices.count
            HStack(spacing: 4) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.caption2)
                    .foregroundColor(activeCount == totalCount ? .green : .orange)
                Text("\(activeCount)/\(totalCount) PM5 \("Active")")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)
            }
        }
    }
    
    private func showLockWarning() {
        withAnimation(.spring()) {
            lockWarningMessage = "Locked. Please press and hold the lock button for 1.5 seconds.".localized
        }
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            withAnimation(.easeOut) {
                if lockWarningMessage == "Locked. Please press and hold the lock button for 1.5 seconds.".localized {
                    lockWarningMessage = nil
                }
            }
        }
    }
    
    private func startVibrationTimer() {
        vibrationTask?.cancel()
        vibrationTask = Task {
            let feedback = UIImpactFeedbackGenerator(style: .medium)
            feedback.impactOccurred()
            
            for _ in 1...3 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                if Task.isCancelled { break }
                let feedback = UIImpactFeedbackGenerator(style: .medium)
                feedback.impactOccurred()
            }
        }
    }
    
    private func stopVibrationTimer() {
        vibrationTask?.cancel()
        vibrationTask = nil
    }
    
    @ViewBuilder
    private var lockWarningToast: some View {
        if let message = lockWarningMessage {
            VStack {
                Text(message)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.red.opacity(0.9))
                    .cornerRadius(20)
                    .shadow(radius: 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
                Spacer()
            }
            .padding(.top, 20)
            .zIndex(100)
        }
    }
    
    // MARK: - Time Formatting
    private func formatTime(seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
    
    // MARK: - Subviews
    
    private var lockedLandscapeView: some View {
        ZStack {
            // Blurred mock race visualization
            VStack {
                Spacer()
                // A simulated water track with a few blurred boat icons
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.blue.opacity(0.15))
                        .frame(height: 40)
                    
                    HStack {
                        Image(systemName: "rower")
                            .font(.system(size: 24))
                            .foregroundColor(Theme.accent.opacity(0.4))
                            .offset(x: 100)
                        
                        Image(systemName: "rower")
                            .font(.system(size: 24))
                            .foregroundColor(Theme.secondaryAccent.opacity(0.4))
                            .offset(x: 200)
                    }
                }
                .padding(.horizontal, 40)
                .blur(radius: 6)
                
                Spacer()
            }
            .background(Theme.background)
            
            // Ultra thin glassmorphism lock card
            VStack(spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 32))
                    .foregroundColor(Theme.accent)
                    .padding(14)
                    .background(Theme.accent.opacity(0.15))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Theme.accent.opacity(0.3), lineWidth: 1))
                
                VStack(spacing: 6) {
                    Text("Race View is Locked".localized)
                        .font(.title2)
                        .fontWeight(.black)
                        .foregroundColor(.white)
                    
                    Text("Upgrade to RowPilot MAX to visualize real-time racing, competitive leaderboards, and detailed gap tracking.".localized)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
                
                Button(action: {
                    showingSubscription = true
                }) {
                    Text("Unlock Race View (MAX)".localized)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.mainBackground)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Theme.accent)
                        .cornerRadius(24)
                        .shadow(color: Theme.accent.opacity(0.3), radius: 10, x: 0, y: 5)
                }
                .padding(.top, 8)
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.black.opacity(0.5))
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.1), lineWidth: 1))
            )
            .padding(.horizontal, 60)
        }
        .sheet(isPresented: $showingSubscription) {
            SubscriptionView()
        }
    }
}

// MARK: - PM5 Metrics Card (Compact)
struct PM5MetricsCardView: View {
    @ObservedObject var metrics: PM5DeviceMetrics
    let deviceNumber: Int
    let displayName: String
    let targetDistance: Int?
    let targetTime: Int?
    let targetCalories: Int?
    var isIntervalWorkout: Bool = false
    var variableIntervals: [VariableIntervalEntry]? = nil
    let isDisconnected: Bool
    var onRetry: (() -> Void)? = nil
    
    @AppStorage("pm5DisplayMode") private var pm5DisplayMode: Int = 1
    @AppStorage("pm5ShowSPM") private var pm5ShowSPM: Bool = true
    @AppStorage("pm5ShowWatts") private var pm5ShowWatts: Bool = true
    @AppStorage("pm5ShowPredicted") private var pm5ShowPredicted: Bool = true
    @AppStorage("pm5ShowHR") private var pm5ShowHR: Bool = true
    
    private var baseFontSize: CGFloat {
        switch pm5DisplayMode {
        case 0: return 11
        case 2: return 17
        default: return 14
        }
    }
    
    private var valueFontSize: CGFloat {
        switch pm5DisplayMode {
        case 0: return 13
        case 2: return 20
        default: return 15
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Device header
            HStack(spacing: 6) {
                Text("#\(deviceNumber)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 18)
                    .background(isDisconnected ? Color.gray : Theme.accent)
                    .cornerRadius(4)
                
                Circle()
                    .fill(isDisconnected ? Color.gray : Color.green)
                    .frame(width: 7, height: 7)
                
                Text(displayName)
                    .font(.system(size: baseFontSize, weight: .semibold, design: .rounded))
                    .foregroundColor(isDisconnected ? .gray : Theme.textMain)
                    .lineLimit(1)
                
                Spacer()
                
                if isDisconnected {
                    HStack(spacing: 3) {
                        ProgressView()
                            .scaleEffect(0.5)
                            .tint(.gray)
                        Text("Reconnecting".localized)
                            .font(.system(size: 9))
                            .foregroundColor(.gray)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isDisconnected ? Color.gray.opacity(0.12) : Color.green.opacity(0.08))
            
            // Metrics grid
            ZStack {
                VStack(spacing: 4) {
                    // 常時表示行1: 残り + 経過時間
                    let activeSegment: VariableIntervalEntry? = {
                        guard let intervals = variableIntervals, !intervals.isEmpty else { return nil }
                        let idx = min(metrics.completedIntervalCount, intervals.count - 1)
                        return intervals[idx]
                    }()
                    let effectiveTargetDistance = targetDistance ?? activeSegment?.distanceMeters
                    let effectiveTargetTime = targetTime ?? activeSegment?.timeSeconds
                    let effectiveTargetCalories = targetCalories ?? activeSegment?.calories
                    let progressDistance = isIntervalWorkout ? metrics.currentIntervalWorkDistance : metrics.distance
                    let progressTime = isIntervalWorkout ? metrics.currentIntervalWorkTime : metrics.elapsedTime

                    HStack(spacing: 6) {
                        // 残り距離 or 残り時間 or 残りカロリー
                        if let targetDist = effectiveTargetDistance {
                            let remaining = max(Double(targetDist) - progressDistance, 0)
                            CompactMetricView(
                                label: "Remaining".localized,
                                value: String(format: "%.0fm", remaining),
                                icon: "flag.fill",
                                color: remaining > 0 ? Theme.accent : .green,
                                isDisconnected: isDisconnected,
                                labelFontSize: baseFontSize - 4,
                                valueFontSize: valueFontSize
                            )
                        } else if let targetSec = effectiveTargetTime {
                            let remaining = max(Double(targetSec) - progressTime, 0)
                            CompactMetricView(
                                label: "Remaining".localized,
                                value: formatCompactTime(seconds: Int(remaining)),
                                icon: "clock",
                                color: remaining > 0 ? Theme.accent : .green,
                                isDisconnected: isDisconnected,
                                labelFontSize: baseFontSize - 4,
                                valueFontSize: valueFontSize
                            )
                        } else if let targetCals = effectiveTargetCalories {
                            let intervalCals = isIntervalWorkout ? max(metrics.calories - metrics.intervalStartCalories, 0) : metrics.calories
                            let remaining = max(Double(targetCals) - intervalCals, 0)
                            CompactMetricView(
                                label: "Remaining".localized,
                                value: String(format: "%.0fCal", remaining),
                                icon: "flame.fill",
                                color: remaining > 0 ? Theme.accent : .green,
                                isDisconnected: isDisconnected,
                                labelFontSize: baseFontSize - 4,
                                valueFontSize: valueFontSize
                            )
                        }
                        
                        // 経過時間 or 距離
                        if effectiveTargetTime != nil || isIntervalWorkout {
                            CompactMetricView(
                                label: "Distance".localized,
                                value: String(format: "%.0fm", metrics.distance),
                                icon: "figure.outdoor.rowing",
                                color: .white,
                                isDisconnected: isDisconnected,
                                labelFontSize: baseFontSize - 4,
                                valueFontSize: valueFontSize
                            )
                        } else {
                            CompactMetricView(
                                label: "Duration".localized,
                                value: formatElapsedWithMs(seconds: metrics.elapsedTime),
                                icon: "timer",
                                color: .white,
                                isDisconnected: isDisconnected,
                                labelFontSize: baseFontSize - 4,
                                valueFontSize: valueFontSize
                            )
                        }
                    }

                    // インターバル時は累積経過時間も確認できるように表示
                    if effectiveTargetTime != nil || isIntervalWorkout {
                        HStack(spacing: 6) {
                            CompactMetricView(
                                label: "Duration".localized,
                                value: formatElapsedWithMs(seconds: metrics.elapsedTime),
                                icon: "timer",
                                color: .white.opacity(0.9),
                                isDisconnected: isDisconnected,
                                labelFontSize: baseFontSize - 4,
                                valueFontSize: valueFontSize
                            )
                            if let intervals = variableIntervals, !intervals.isEmpty {
                                let currentIndex = min(metrics.completedIntervalCount + 1, intervals.count)
                                CompactMetricView(
                                    label: "Interval".localized,
                                    value: "\(currentIndex)/\(intervals.count)",
                                    icon: "repeat",
                                    color: .orange,
                                    isDisconnected: isDisconnected,
                                    labelFontSize: baseFontSize - 4,
                                    valueFontSize: valueFontSize
                                )
                            } else {
                                Spacer()
                            }
                        }
                    }
                    
                    // 常時表示行2: 500mペース ＆ SPM（ストロークレート）
                    HStack(spacing: 6) {
                        CompactMetricView(
                            label: "Pace".localized,
                            value: formatPace(seconds: metrics.pace500m),
                            icon: "speedometer",
                            color: .orange,
                            isDisconnected: isDisconnected,
                            labelFontSize: baseFontSize - 4,
                            valueFontSize: valueFontSize
                        )
                        
                        if pm5ShowSPM {
                            CompactMetricView(
                                label: "SPM",
                                value: metrics.strokeRate > 0 ? "\(metrics.strokeRate)" : "-",
                                icon: "metronome.fill",
                                color: Color(hex: "00D2FF"),
                                isDisconnected: isDisconnected,
                                labelFontSize: baseFontSize - 4,
                                valueFontSize: valueFontSize
                            )
                        } else if pm5ShowWatts {
                            CompactMetricView(
                                label: "Watts",
                                value: "\(metrics.power)W",
                                icon: "bolt.fill",
                                color: .yellow,
                                isDisconnected: isDisconnected,
                                labelFontSize: baseFontSize - 4,
                                valueFontSize: valueFontSize
                            )
                        } else {
                            Spacer()
                        }
                    }
                    
                    // 選択式行: Watts（SPM表示時） / 予測完了時間 / HR
                    let showWattsInRow3 = pm5ShowSPM && pm5ShowWatts
                    let showHR = pm5ShowHR && metrics.heartRate > 0
                    let showPredicted = pm5ShowPredicted && targetDistance != nil && metrics.predictedFinishTime > 0
                    
                    if showWattsInRow3 || showHR || showPredicted {
                        HStack(spacing: 6) {
                            if showWattsInRow3 {
                                CompactMetricView(
                                    label: "Watts",
                                    value: "\(metrics.power)W",
                                    icon: "bolt.fill",
                                    color: .yellow,
                                    isDisconnected: isDisconnected,
                                    labelFontSize: baseFontSize - 4,
                                    valueFontSize: valueFontSize
                                )
                            } else if showPredicted {
                                CompactMetricView(
                                    label: LocalizationManager.shared.language == .japanese ? "予測時間" : "Predicted",
                                    value: formatCompactTime(seconds: Int(metrics.predictedFinishTime)),
                                    icon: "hourglass",
                                    color: .purple,
                                    isDisconnected: isDisconnected,
                                    labelFontSize: baseFontSize - 4,
                                    valueFontSize: valueFontSize
                                )
                            } else {
                                Spacer()
                            }
                            
                            if showHR {
                                CompactMetricView(
                                    label: "HR",
                                    value: "\(metrics.heartRate)bpm",
                                    icon: "heart.fill",
                                    color: .red,
                                    isDisconnected: isDisconnected,
                                    labelFontSize: baseFontSize - 4,
                                    valueFontSize: valueFontSize
                                )
                            } else if showWattsInRow3 && showPredicted {
                                CompactMetricView(
                                    label: LocalizationManager.shared.language == .japanese ? "予測時間" : "Predicted",
                                    value: formatCompactTime(seconds: Int(metrics.predictedFinishTime)),
                                    icon: "hourglass",
                                    color: .purple,
                                    isDisconnected: isDisconnected,
                                    labelFontSize: baseFontSize - 4,
                                    valueFontSize: valueFontSize
                                )
                            } else {
                                Spacer()
                            }
                        }
                        
                        // Watts, HR, 予測時間がすべて有効な場合、予測時間を2行目に表示
                        if showWattsInRow3 && showHR && showPredicted {
                            HStack(spacing: 6) {
                                CompactMetricView(
                                    label: LocalizationManager.shared.language == .japanese ? "予測時間" : "Predicted",
                                    value: formatCompactTime(seconds: Int(metrics.predictedFinishTime)),
                                    icon: "hourglass",
                                    color: .purple,
                                    isDisconnected: isDisconnected,
                                    labelFontSize: baseFontSize - 4,
                                    valueFontSize: valueFontSize
                                )
                                Spacer()
                            }
                        }
                    }
                }
                .opacity(metrics.configStatus == .ready ? 1.0 : 0.2)
                .blur(radius: metrics.configStatus == .ready ? 0 : 3)
                
                // 送信中オーバーレイ
                if metrics.configStatus != .ready {
                    VStack(spacing: 8) {
                        switch metrics.configStatus {
                        case .resetting:
                            ProgressView()
                                .tint(Theme.accent)
                            Text("Resetting...".localized)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(Theme.textSecondary)
                        case .polling:
                            ProgressView()
                                .tint(.yellow)
                            Text("Syncing...".localized)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.yellow)
                        case .configuring, .idle:
                            ProgressView()
                                .tint(.orange)
                            Text("Configuring...".localized)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.orange)
                        case .degraded(let msg):
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text(msg)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.orange)
                                .multilineTextAlignment(.center)
                            if let onRetry = onRetry {
                                Button(action: onRetry) {
                                    Text("Retry".localized)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Color.orange)
                                        .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                            }
                        case .error(let msg):
                            Image(systemName: "xmark.octagon.fill")
                                .foregroundColor(.red)
                            Text(msg)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.red)
                                .multilineTextAlignment(.center)
                            if let onRetry = onRetry {
                                Button(action: onRetry) {
                                    Text("Retry".localized)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Color.red)
                                        .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                            }
                        case .ready:
                            EmptyView()
                        }
                    }
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(isDisconnected ? 0.03 : 0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    isDisconnected
                        ? Color.gray.opacity(0.25)
                        : Color.white.opacity(0.08),
                    lineWidth: 1
                )
        )
        .cornerRadius(12)
        .opacity(isDisconnected ? 0.7 : 1.0)
    }
    
    private func formatElapsedWithMs(seconds: Double) -> String {
        let totalSeconds = Int(seconds)
        let fraction = Int((seconds - Double(totalSeconds)) * 10)
        let h = totalSeconds / 3600
        let m = (totalSeconds % 3600) / 60
        let s = totalSeconds % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d.%d", h, m, s, fraction)
        }
        return String(format: "%d:%02d.%d", m, s, fraction)
    }
    
    private func formatCompactTime(seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
    
    private func formatPace(seconds: Double) -> String {
        guard seconds > 0 && seconds < 600 else { return "-:--" }
        let totalSeconds = Int(seconds)
        let m = totalSeconds / 60
        let s = totalSeconds % 60
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Compact Metric View
struct CompactMetricView: View {
    let label: String
    let value: String
    let icon: String
    let color: Color
    let isDisconnected: Bool
    var labelFontSize: CGFloat = 9
    var valueFontSize: CGFloat = 15
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: labelFontSize + 1))
                .foregroundColor(isDisconnected ? .gray : color)
                .frame(width: 14)
            
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: labelFontSize, weight: .medium))
                    .foregroundColor(isDisconnected ? .gray.opacity(0.7) : Theme.textSecondary)
                Text(value)
                    .font(.system(size: valueFontSize, weight: .bold, design: .monospaced))
                    .foregroundColor(isDisconnected ? .gray : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color.white.opacity(isDisconnected ? 0.02 : 0.04))
        .cornerRadius(8)
    }
}

// MARK: - Manager Mode Settings View
struct ManagerModeSettingsView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    @Binding var showWorkoutSetup: Bool
    @Binding var showModeSettings: Bool
    let isLocked: Bool

    @ObservedObject private var settingsManager = SettingsManager.shared
    @State private var lockWarningMessage: String? = nil
    @State private var showUnsavedChangeConfirm: Bool = false

    private var hasUnsavedProgress: Bool {
        !viewModel.isSaved && viewModel.deviceMetrics.values.contains { $0.distance > 0 || $0.elapsedTime > 0 }
    }
    
    @AppStorage("pm5DisplayMode") private var pm5DisplayMode: Int = 1
    @AppStorage("pm5GridColumns") private var pm5GridColumns: Int = 2
    @AppStorage("pm5ShowSPM") private var pm5ShowSPM: Bool = true
    @AppStorage("pm5ShowWatts") private var pm5ShowWatts: Bool = true
    @AppStorage("pm5ShowPredicted") private var pm5ShowPredicted: Bool = true
    @AppStorage("pm5ShowHR") private var pm5ShowHR: Bool = true
    
    private func showLockWarning() {
        withAnimation(.spring()) {
            lockWarningMessage = "Locked. Please press and hold the lock button for 1.5 seconds.".localized
        }
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            withAnimation(.easeOut) {
                if lockWarningMessage == "Locked. Please press and hold the lock button for 1.5 seconds.".localized {
                    lockWarningMessage = nil
                }
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Form {
                    Section(header: Text("ワークアウト変更".localized)) {
                        Button(action: {
                            if isLocked {
                                showLockWarning()
                            } else if hasUnsavedProgress {
                                showUnsavedChangeConfirm = true
                            } else {
                                viewModel.isFromDashboard = true
                                showModeSettings = false
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                    showWorkoutSetup = true
                                }
                            }
                        }) {
                            HStack {
                                Image(systemName: "slider.horizontal.3")
                                Text("ワークアウトの内容を変更".localized)
                            }
                            .foregroundColor(isLocked ? .gray : .accentColor)
                        }
                    }

                    Section(header: Text("Display".localized)) {
                        Toggle("Prevent Screen Dimming".localized, isOn: $settingsManager.settings.preventScreenDimming)
                        Text("Screen Dimming Warning Hint".localized)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                
                Section(header: Text("カードの表示サイズ".localized)) {
                    Picker("サイズ", selection: $pm5DisplayMode) {
                        Text("小".localized).tag(0)
                        Text("中".localized).tag(1)
                        Text("大".localized).tag(2)
                    }
                    .pickerStyle(.segmented)
                }
                
                Section(header: Text("表示個数 (列数)".localized)) {
                    Picker("列数", selection: $pm5GridColumns) {
                        Text("1列 (リスト表示)".localized).tag(1)
                        Text("2列 (グリッド)".localized).tag(2)
                        Text("3列 (グリッド)".localized).tag(3)
                    }
                    .pickerStyle(.segmented)
                }
                
                Section(header: Text("表示内容のカスタマイズ".localized)) {
                    Toggle(LocalizationManager.shared.language == .japanese ? "SPM（ストロークレート）を表示" : "Show SPM", isOn: $pm5ShowSPM)
                    Toggle("ワットを表示", isOn: $pm5ShowWatts)
                    Toggle("予測時間を表示", isOn: $pm5ShowPredicted)
                    Toggle("HR（心拍数）を表示", isOn: $pm5ShowHR)
                    Text("ワット・予測時間・HRはデータが利用可能な場合のみ表示されます".localized)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Section(header: Text("データ取得スピード (Hz)".localized)) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("取得頻度:".localized)
                            Spacer()
                            Text("\(viewModel.retrievalSpeedHz) Hz")
                                .fontWeight(.bold)
                                .foregroundColor(.orange)
                        }
                        Picker("データ取得スピード (Hz)".localized, selection: Binding(
                            get: { viewModel.retrievalSpeedHz },
                            set: { viewModel.updateRetrievalSpeed($0) }
                        )) {
                            Text("1 Hz").tag(1)
                            Text("2 Hz").tag(2)
                            Text("4 Hz").tag(4)
                        }
                        .pickerStyle(.segmented)
                    }
                }
            }
                
            if let message = lockWarningMessage {
                    VStack {
                        Text(message)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.red.opacity(0.9))
                            .cornerRadius(20)
                            .shadow(radius: 10)
                            .transition(.move(edge: .top).combined(with: .opacity))
                        Spacer()
                    }
                    .padding(.top, 20)
                    .zIndex(100)
                }
            }
            .navigationTitle("Settings".localized)
            .navigationBarItems(trailing: Button("完了".localized) {
                showModeSettings = false
            })
            .alert("未保存のデータがあります".localized, isPresented: $showUnsavedChangeConfirm) {
                Button("破棄してメニューを変更".localized, role: .destructive) {
                    viewModel.isFromDashboard = true
                    showModeSettings = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        showWorkoutSetup = true
                    }
                }
                Button("Cancel".localized, role: .cancel) {}
            } message: {
                Text("現在のワークアウト結果はまだ保存されていません。メニューを変更すると現在の計測データがリセットされます。".localized)
            }
        }
    }

}

/// マネージャーモード：ダッシュボード機能ヘルプビュー
struct ManagerWorkoutHelpView: View {
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        
                        // ヘッダー情報
                        VStack(spacing: 8) {
                            Image(systemName: "questionmark.circle.fill")
                                .font(.system(size: 56))
                                .foregroundStyle(Theme.primaryGradient)
                                .padding(.top, 20)
                            
                            Text("Manager Dashboard Help".localized)
                                .font(.title3)
                                .fontWeight(.black)
                                .foregroundColor(.white)
                            
                            Text("Explanation of actions available on this screen.".localized)
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.6))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 8)
                        
                        // 各項目の説明
                        VStack(spacing: 16) {
                            HelpFeatureRow(
                                title: "Reset Lock".localized,
                                icon: "lock.fill",
                                iconColor: .red,
                                description: "誤操作によって測定中のPM5がリセットされるのを防ぐための機能です。ロックを有効にすると、「もう一度」ボタンや設定画面内の「ワークアウト内容を変更」ボタンが無効化されます。鍵ボタンを1.5秒間長押しすることで解除できます。解除中はデバイスが振動します。"
                            )
                            
                            HelpFeatureRow(
                                title: "Repeat".localized,
                                icon: "arrow.counterclockwise.circle.fill",
                                iconColor: Theme.accent,
                                description: "現在のセッションの記録を保存または破棄したうえで、同じワークアウト設定を使って新しい測定を即座に開始します。"
                            )
                            
                            HelpFeatureRow(
                                title: "Settings".localized,
                                icon: "gearshape.fill",
                                iconColor: .orange,
                                description: "ワークアウト設定の変更、カードの表示サイズ（小・中・大）、グリッドの列数（1列〜3列）、メトリクスの表示選択（ペースやワットなど）、およびデータ取得頻度（Hz）の調整が行えます。"
                            )
                            
                            HelpFeatureRow(
                                title: "Edit".localized,
                                icon: "pencil.and.list.clipboard",
                                iconColor: .cyan,
                                description: "接続されている各PM5の表示名や表示番号、順序などのカスタマイズを行います。"
                            )
                        }
                        
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle("Help".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close".localized) {
                        dismiss()
                    }
                }
            }
        }
    }
}

/// ヘルプアイテムの行表示用コンポーネント
struct HelpFeatureRow: View {
    let title: String
    let icon: String
    let iconColor: Color
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
                .background(iconColor.opacity(0.12))
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(iconColor.opacity(0.2), lineWidth: 1))
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.white)
                
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.7))
                    .lineSpacing(4)
            }
            Spacer()
        }
        .padding()
        .background(Color.white.opacity(0.04))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.05), lineWidth: 1))
    }
}
