import SwiftUI

/// 下部タブを管理する親ビュー
struct PortraitRootView: View {
    @EnvironmentObject var app: AppViewModel
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ObservedObject private var themeManager = ThemeManager.shared
    @ObservedObject private var soundManager = SoundManager.shared

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $app.activeTab) {
                // ① Home
                HomeView()
                    .tabItem {
                        Image(systemName: "house")
                        Text("Home".localized)
                    }
                    .tag(0)

                // ② Tide (Placeholder)
                TideView()
                    .tabItem {
                        Image(systemName: "water.waves")
                        Text("Tide".localized)
                    }
                    .tag(1)
                
                // ③ RowMode (Container with Geometry-based rotation)
                RowModeContainerView()
                    .tabItem {
                        Image(systemName: "figure.outdoor.rowing")
                        Text("RowMode")
                    }
                    .tag(2)
                
                // ④ Practice (New)
                PracticeView()
                    .tabItem {
                        Image(systemName: "figure.rower")
                        Text("Practice".localized)
                    }
                    .tag(3)

                // ⑤ RowSettings (Existing SettingView)
                SettingView()
                    .tabItem {
                        Image(systemName: "gearshape")
                        Text("Settings".localized)
                    }
                    .tag(4)
            }
            .tint(Theme.accent)
            .onChange(of: app.activeTab) { oldTab, newTab in
                if oldTab == 3 {
                    app.lastPracticeTabLeaveTime = Date()
                }
                if newTab == 3 {
                    let hasActivePM5Session = app.ergManager.connectionState != .disconnected
                        || !app.pm5Manager.connectedDevices.isEmpty
                    if !hasActivePM5Session,
                       let leaveTime = app.lastPracticeTabLeaveTime,
                       Date().timeIntervalSince(leaveTime) > 300 {
                        app.practiceNavigationPath = NavigationPath()
                    }
                    app.lastPracticeTabLeaveTime = nil
                }
            }

            // タブ切り替え後もSOS警報を停止できるグローバルフローティングバナー（横画面時は上部操作バーと重ならないよう下部配置）
            if soundManager.isSOSActive {
                VStack {
                    if verticalSizeClass == .compact {
                        Spacer()
                    }
                    HStack(spacing: 12) {
                        Image(systemName: "sos.circle.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                        Text("SOS Alarm Active".localized)
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                        Spacer()
                        Button(action: {
                            soundManager.stopSOS()
                        }) {
                            Text("Stop SOS".localized)
                                .font(.caption.bold())
                                .foregroundColor(.red)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.white)
                                .cornerRadius(14)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.red.opacity(0.92))
                    .cornerRadius(14)
                    .padding(.horizontal, 16)
                    .padding(.top, verticalSizeClass == .compact ? 0 : 12)
                    .padding(.bottom, verticalSizeClass == .compact ? 12 : 0)
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
                    if verticalSizeClass != .compact {
                        Spacer()
                    }
                }
                .zIndex(999)
            }
        }
    }
}
