import SwiftUI

/// マネージャー用PM5接続管理画面
/// 検出済みPM5の追加・接続済みPM5の削除・ワークアウト設定への遷移を提供
struct PM5ManagerView: View {
    @EnvironmentObject var viewModel: PM5ManagerViewModel
    @EnvironmentObject var appViewModel: AppViewModel
    @ObservedObject private var subManager = SubscriptionManager.shared

    private var hasActiveSession: Bool {
        guard !viewModel.connectedDevices.isEmpty else { return false }
        let hasConfiguredWorkout = viewModel.workoutDistance != nil
            || viewModel.workoutTime != nil
            || viewModel.workoutCalories != nil
            || (viewModel.workoutVariableIntervals?.isEmpty == false)
        let hasMetricsProgress = viewModel.deviceMetrics.values.contains { $0.elapsedTime > 0 || $0.distance > 0 }
        return hasConfiguredWorkout || hasMetricsProgress
    }
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    // MARK: - 1:1接続との競合警告バナー
                    if appViewModel.ergManager.connectionState != .disconnected {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("個人1:1接続中のPM5があります".localized)
                                    .font(.subheadline)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            }
                            Text("1対1接続中のPM5はBluetoothスキャンに表示されません。複数台モードで使用するには一度解除してください。".localized)
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.75))
                            Button(action: {
                                appViewModel.ergManager.disconnect()
                                if viewModel.isBluetoothPoweredOn && !viewModel.isScanning {
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        viewModel.startScanning()
                                    }
                                }
                            }) {
                                HStack {
                                    Image(systemName: "bolt.slash.fill")
                                    Text("1:1接続を解除してスキャン".localized)
                                        .fontWeight(.bold)
                                }
                                .font(.caption)
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Color.orange)
                                .cornerRadius(8)
                            }
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.orange.opacity(0.16))
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.orange.opacity(0.45), lineWidth: 1)
                        )
                    }

                    // MARK: - 進行中セッション復帰ボタン
                    if hasActiveSession {
                        NavigationLink {
                            ManagerWorkoutDashboardView(viewModel: viewModel)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "play.circle.fill")
                                    .font(.title3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("進行中のダッシュボードに戻る".localized)
                                        .font(.headline)
                                        .fontWeight(.bold)
                                    Text("計測データを保持したまま画面を再開します".localized)
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.8))
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.bold())
                            }
                            .foregroundColor(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(
                                LinearGradient(colors: [Color(hex: "10B981"), Color(hex: "059669")], startPoint: .leading, endPoint: .trailing)
                            )
                            .cornerRadius(14)
                            .shadow(color: Color(hex: "10B981").opacity(0.35), radius: 8, x: 0, y: 4)
                        }
                    }
                    
                    // MARK: - Bluetooth Status & Scan Control
                    PracticeSection(title: "Bluetooth", icon: "antenna.radiowaves.left.and.right") {
                        HStack {
                            Text(viewModel.isBluetoothPoweredOn ? "Bluetooth ON".localized : "Bluetooth OFF".localized)
                                .fontWeight(.bold)
                                .foregroundColor(viewModel.isBluetoothPoweredOn ? .green : .red)
                            Spacer()
                            if viewModel.isScanning {
                                ProgressView()
                                    .tint(Theme.accent)
                            }
                        }
                        
                        Button(action: {
                            if viewModel.isScanning {
                                viewModel.stopScanning()
                            } else {
                                viewModel.startScanning()
                            }
                        }) {
                            Text(viewModel.isScanning ? "Stop Scan".localized : "Scanning PM5".localized)
                                .fontWeight(.bold)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(viewModel.isBluetoothPoweredOn
                                    ? Theme.primaryGradient
                                    : LinearGradient(colors: [.gray], startPoint: .top, endPoint: .bottom))
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                        .disabled(!viewModel.isBluetoothPoweredOn)
                    }
                    
                    // MARK: - Error Message
                    if let error = viewModel.errorMessage {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.yellow)
                            Text(error)
                                .foregroundColor(.white)
                                .font(.subheadline)
                        }
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.red.opacity(0.3))
                        .cornerRadius(12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    
                    // MARK: - Discovered Devices
                    if !viewModel.availableDevices.isEmpty {
                        PracticeSection(title: "Discovered PM5".localized, icon: "rower") {
                            ForEach(viewModel.availableDevices, id: \.identifier) { device in
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(device.name ?? "Unknown PM5")
                                            .foregroundColor(Theme.textMain)
                                            .fontWeight(.medium)
                                        Text(device.identifier.uuidString.prefix(8) + "...")
                                            .font(.caption2)
                                            .foregroundColor(Theme.textSecondary)
                                    }
                                    
                                    Spacer()
                                    
                                    if viewModel.connectingDeviceIDs.contains(device.identifier) {
                                        ProgressView()
                                            .tint(Theme.accent)
                                            .padding(.trailing, 8)
                                        Text("Connecting...".localized)
                                            .font(.caption)
                                            .foregroundColor(Theme.accent)
                                    } else {
                                        let isLimitReached = viewModel.isConnectionLimitReached
                                        Button(action: {
                                            viewModel.addDevice(device)
                                        }) {
                                            Text("Add".localized)
                                                .font(.subheadline)
                                                .fontWeight(.bold)
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 16)
                                                .padding(.vertical, 8)
                                                .background(isLimitReached
                                                    ? LinearGradient(colors: [.gray], startPoint: .top, endPoint: .bottom)
                                                    : Theme.primaryGradient)
                                                .cornerRadius(8)
                                        }
                                        .disabled(isLimitReached)
                                    }
                                }
                                .padding()
                                .background(Color.white.opacity(0.05))
                                .cornerRadius(8)
                            }
                        }
                    }
                    
                    // MARK: - Connected Devices
                    PracticeSection(title: "\("Connected PM5".localized) (\(viewModel.connectedDevices.count) / \(viewModel.effectiveMaxConnections))", icon: "checkmark.circle.fill") {
                        if viewModel.connectedDevices.isEmpty {
                            HStack {
                                Image(systemName: "info.circle")
                                    .foregroundColor(Theme.textSecondary)
                                Text("Add PM5 Message".localized)
                                    .foregroundColor(Theme.textSecondary)
                            }
                            .padding(.vertical, 8)
                        } else {
                            ForEach(viewModel.connectedDevices, id: \.identifier) { device in
                                let isDisconnected = viewModel.disconnectedDeviceIDs.contains(device.identifier)
                                HStack {
                                    Image(systemName: isDisconnected ? "circle.slash" : "checkmark.circle.fill")
                                        .foregroundColor(isDisconnected ? .gray : .green)
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(device.name ?? "Unknown PM5")
                                            .foregroundColor(isDisconnected ? Theme.textSecondary : Theme.textMain)
                                            .fontWeight(.medium)
                                        Text(isDisconnected ? "Reconnecting".localized : "Connected".localized)
                                            .font(.caption)
                                            .foregroundColor(isDisconnected ? .gray : .green)
                                    }
                                    
                                    Spacer()
                                    
                                    if isDisconnected {
                                        ProgressView()
                                            .tint(.gray)
                                            .scaleEffect(0.8)
                                    }
                                    
                                    Button(action: {
                                        viewModel.removeDevice(device)
                                    }) {
                                        Text("Delete".localized)
                                            .font(.subheadline)
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 8)
                                            .background(Color.red.opacity(0.8))
                                            .cornerRadius(8)
                                    }
                                }
                                .padding()
                                .background(isDisconnected ? Color.gray.opacity(0.1) : Color.white.opacity(0.05))
                                .cornerRadius(8)
                            }
                        }
                    }
                    
                    // MARK: - Next Button
                    NavigationLink {
                        ManagerWorkoutSetupView(viewModel: viewModel)
                    } label: {
                        HStack {
                            Text("Next".localized)
                                .font(.headline)
                                .fontWeight(.bold)
                            Image(systemName: "arrow.right")
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(viewModel.canProceed
                            ? Theme.primaryGradient
                            : LinearGradient(colors: [.gray.opacity(0.5)], startPoint: .top, endPoint: .bottom))
                        .cornerRadius(16)
                        .shadow(color: viewModel.canProceed ? Theme.accent.opacity(0.3) : .clear,
                                radius: 10, x: 0, y: 5)
                    }
                    .disabled(!viewModel.canProceed)
                    .padding(.top, 8)
                    
                    // MARK: - BLE Debug Panel (開発者モード時のみ)
                    if DeveloperModeManager.shared.isEnabled {
                        PracticeSection(title: "BLE Debug", icon: "ant.circle.fill") {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("接続上限")
                                        .font(.caption)
                                        .foregroundColor(Theme.textSecondary)
                                    Spacer()
                                    Text("\(viewModel.connectedDevices.count + viewModel.connectingDeviceIDs.count) / \(viewModel.effectiveMaxConnections)")
                                        .font(.caption)
                                        .fontWeight(.bold)
                                        .foregroundColor(Theme.accent)
                                }
                                
                                Divider().background(Color.white.opacity(0.1))
                                
                                if viewModel.deviceMetrics.isEmpty {
                                    Text("接続中のデバイスなし")
                                        .font(.caption2)
                                        .foregroundColor(Theme.textSecondary)
                                } else {
                                    ForEach(viewModel.connectedDevices, id: \.identifier) { device in
                                        if let metrics = viewModel.deviceMetrics[device.identifier] {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(device.name ?? "Unknown")
                                                    .font(.caption)
                                                    .fontWeight(.bold)
                                                    .foregroundColor(Theme.textMain)
                                                
                                                if !metrics.lastStrokeDataBytes.isEmpty {
                                                    ScrollView(.horizontal, showsIndicators: false) {
                                                        Text(metrics.lastStrokeDataBytes)
                                                            .font(.system(.caption2, design: .monospaced))
                                                            .foregroundColor(.green)
                                                    }
                                                }
                                                
                                                HStack(spacing: 12) {
                                                    Text("State: \(metrics.machineState.description)")
                                                    Text("SPM: \(metrics.strokeRate)")
                                                    Text("W: \(metrics.power)W")
                                                }
                                                .font(.caption2)
                                                .foregroundColor(Theme.textSecondary)
                                            }
                                            .padding(8)
                                            .background(Color.white.opacity(0.03))
                                            .cornerRadius(8)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    
                }
                .padding()
            }
        }
        .navigationTitle(subManager.currentPlan.pm5FeatureTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .animation(.easeInOut(duration: 0.3), value: viewModel.errorMessage)
        .animation(.easeInOut(duration: 0.3), value: viewModel.connectedDevices.count)
    }
}
