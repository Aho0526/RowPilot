import SwiftUI
import CoreBluetooth

struct HeartRateSensorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var hrManager = HeartRateSensorManager.shared

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        statusCard
                        scanControlSection
                        discoveredListSection
                    }
                    .padding()
                }
            }
            .navigationTitle("Heart Rate Sensor".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close".localized) {
                        hrManager.stopScanning()
                        dismiss()
                    }
                    .foregroundColor(Theme.accent)
                }
            }
            .onAppear {
                hrManager.prepareForUI()
            }
            .onDisappear {
                hrManager.stopScanning()
            }
        }
    }

    private var statusCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(statusColor.opacity(0.18))
                        .frame(width: 52, height: 52)
                    Image(systemName: hrManager.connectionState == .connected ? "heart.fill" : "heart.slash.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(statusColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(statusTitle)
                        .font(.headline)
                        .foregroundColor(Theme.textMain)
                    if let sensorName = hrManager.connectedSensorName, hrManager.connectionState != .disconnected {
                        HStack(spacing: 8) {
                            Text(sensorName)
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                            if let battery = hrManager.batteryLevel {
                                Text("Battery \(battery)%")
                                    .font(.caption2)
                                    .foregroundColor(.green)
                            }
                        }
                    } else {
                        Text("BLE心拍センサーをiPhoneへ直接接続できます（PM5へ接続済みのセンサー値も自動読取します）".localized)
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }
                }

                Spacer()

                if hrManager.connectionState == .connected {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(hrManager.heartRate > 0 ? "\(hrManager.heartRate)" : "--")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundColor(.pink)
                        Text("BPM")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(Theme.textSecondary)
                    }
                }
            }

            if hrManager.connectionState != .disconnected {
                Button(role: .destructive) {
                    hrManager.disconnect(forgetSaved: true)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark.circle")
                        Text("切断して記憶を解除".localized)
                            .fontWeight(.semibold)
                    }
                    .font(.subheadline)
                    .foregroundColor(.red)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.red.opacity(0.12))
                    .cornerRadius(12)
                }
            } else if let savedName = hrManager.savedSensorDisplayName, hrManager.hasSavedSensor {
                Button {
                    hrManager.reconnectSavedSensorIfAvailable()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                        Text("前回のセンサーに再接続: \(savedName)")
                            .fontWeight(.semibold)
                    }
                    .font(.subheadline)
                    .foregroundColor(Theme.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Theme.accent.opacity(0.14))
                    .cornerRadius(12)
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: statusColor, opacity: 0.08, cornerRadius: 18)
    }

    private var scanControlSection: some View {
        Button {
            if hrManager.isScanning {
                hrManager.stopScanning()
            } else {
                hrManager.startScanning()
            }
        } label: {
            HStack(spacing: 8) {
                if hrManager.isScanning {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                }
                Text(hrManager.isScanning ? "スキャン停止".localized : "心拍センサーをスキャン".localized)
                    .fontWeight(.bold)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(hrManager.isBluetoothPoweredOn ? Theme.primaryGradient : LinearGradient(colors: [Color.gray.opacity(0.4)], startPoint: .top, endPoint: .bottom))
            .cornerRadius(14)
        }
        .disabled(!hrManager.isBluetoothPoweredOn)
    }

    private var discoveredListSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("検出された心拍センサー".localized)
                .font(.subheadline.weight(.bold))
                .foregroundColor(Theme.textSecondary)

            if hrManager.discoveredSensors.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 32))
                        .foregroundColor(.white.opacity(0.25))
                    Text(hrManager.isScanning ? "付近のBLE心拍計(0x180D)を検索中...".localized : "スキャンを開始してセンサーを選択してください".localized)
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(Color.white.opacity(0.04))
                .cornerRadius(16)
            } else {
                VStack(spacing: 10) {
                    ForEach(hrManager.discoveredSensors, id: \.identifier) { sensor in
                        Button {
                            hrManager.connect(to: sensor)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "heart.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.pink)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sensor.name ?? "Unknown HR Sensor")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(Theme.textMain)
                                    Text(sensor.identifier.uuidString.prefix(8) + "...")
                                        .font(.caption2)
                                        .foregroundColor(Theme.textSecondary)
                                }
                                Spacer()
                                if hrManager.connectedSensorID == sensor.identifier && hrManager.connectionState == .connecting {
                                    ProgressView().tint(Theme.accent)
                                } else {
                                    Text("接続".localized)
                                        .font(.caption.weight(.bold))
                                        .foregroundColor(Theme.accent)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Theme.accent.opacity(0.16))
                                        .clipShape(Capsule())
                                }
                            }
                            .padding(12)
                            .background(Color.white.opacity(0.06))
                            .cornerRadius(14)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var statusColor: Color {
        switch hrManager.connectionState {
        case .connected: return .pink
        case .connecting: return .orange
        case .disconnected: return Theme.textSecondary
        }
    }

    private var statusTitle: String {
        switch hrManager.connectionState {
        case .connected: return "接続済み".localized
        case .connecting: return "接続中...".localized
        case .disconnected: return "未接続".localized
        }
    }
}
