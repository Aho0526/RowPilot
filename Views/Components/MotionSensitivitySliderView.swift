import SwiftUI

/// RowMode 表示設定モーダル内で使用するモーション感度調整スライダー
struct MotionSensitivitySliderView: View {
    @ObservedObject private var settingsManager = SettingsManager.shared
    private let defaultThreshold: Double = 0.10

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Motion Sensitivity".localized)
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)

                Spacer()

                HStack(spacing: 8) {
                    if abs(settingsManager.settings.accelerationThreshold - defaultThreshold) >= 0.005 {
                        Button(action: {
                            settingsManager.settings.accelerationThreshold = defaultThreshold
                        }) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.caption2)
                                .foregroundColor(Theme.textSecondary)
                        }
                    }

                    Text(String(format: "%.2f G", settingsManager.settings.accelerationThreshold))
                        .font(.caption)
                        .bold()
                        .monospacedDigit()
                        .foregroundColor(Theme.accent)
                }
            }

            Slider(
                value: Binding(
                    get: { settingsManager.settings.accelerationThreshold },
                    set: { settingsManager.settings.accelerationThreshold = $0 }
                ),
                in: 0.03...0.30,
                step: 0.01
            )
            .tint(Theme.accent)

            Text("Motion Sensitivity Hint".localized)
                .font(.caption2)
                .foregroundColor(Theme.textSecondary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal)
    }
}
