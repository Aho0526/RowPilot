import SwiftUI

class AppDelegate: NSObject, UIApplicationDelegate {
    static var orientationLock = UIInterfaceOrientationMask.portrait

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return AppDelegate.orientationLock
    }
}

@main
struct RowPilotApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var app = AppViewModel()
    @ObservedObject private var settingsManager = SettingsManager.shared
    @Environment(\.scenePhase) private var scenePhase
    
    // Import state
    @State private var showImportConfirmation = false
    @State private var pendingImportData: SharedWorkoutData?
    @State private var importBannerMessage: String?
    @State private var showImportBanner = false
    
    // iCloud起動読み込み
    @State private var iCloudImportBannerMessage: String?
    @State private var showICloudImportBanner = false

    // Web認証ディープリンク
    @State private var webAuthDeepLinkCode: String?
    @State private var showWebAuthDeepLinkSheet = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                // メインビュー: 常にPortraitRootViewを表示
                // RowModeタブ内でGeometryReaderにより縦横切り替え
                PortraitRootView()
                
                // オーバーレイ：スプラッシュ画面
                if app.isSplashVisible {
                    SplashView()
                        .transition(.opacity)
                        .zIndex(1) // 最前面に表示
                }
                
                // インポート完了バナー
                if showImportBanner, let message = importBannerMessage {
                    VStack {
                        Spacer()
                        HStack(spacing: 8) {
                            let isError = message.contains("失敗") || message.contains("エラー") || message.contains("停止") || message.contains("拒否")
                            let isWarning = message.contains("済み")
                            
                            Image(systemName: isError ? "xmark.circle.fill" : (isWarning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"))
                                .foregroundColor(isError ? .red : (isWarning ? .orange : .green))
                            Text(message)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(.ultraThinMaterial)
                        .background(Color.black.opacity(0.4))
                        .cornerRadius(16)
                        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
                        .padding(.bottom, 100)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(2)
                }
            }
            .environmentObject(app)
            .environmentObject(app.ergManager)
            .environmentObject(app.pm5Manager)
            .animation(.default, value: app.isSplashVisible)
            // アプリ全体のテーマ設定を適用
            .preferredColorScheme(getPreferredColorScheme())
            .onChange(of: scenePhase) { _, newPhase in
                app.handleScenePhaseChange(newPhase)
                if newPhase == .active {
                    TeamRecordUploader.shared.flushPendingOperations()
                    Task {
                        await SubscriptionManager.shared.refreshSubscriptionStatusIfNeeded()
                    }
                }
            }
            .onChange(of: app.isSplashVisible) { _, isVisible in
                // スプラッシュ終了後（起動時）にGPS権限リクエストおよびiCloud同期を実行
                if !isVisible {
                    app.onSplashFinished()
                    importFromICloudOnLaunchIfReady()
                    TeamRecordUploader.shared.flushPendingOperations()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .nPersistentStoreChanged)) { _ in
                importFromICloudOnLaunchIfReady()
            }
            .onOpenURL { url in
                if url.scheme?.lowercased() == "rowpilot" {
                    handleDeepLink(url: url)
                } else {
                    handleIncomingFile(url: url)
                }
            }
            .sheet(isPresented: $showWebAuthDeepLinkSheet) {
                WebLoginApproveSheet(initialCode: webAuthDeepLinkCode)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("TeamWorkoutUploadFailed"))) { notification in
                if let errorMsg = notification.userInfo?["error"] as? String {
                    showBanner(errorMsg)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("TeamWorkoutUploadSuccess"))) { notification in
                if let successMsg = notification.userInfo?["message"] as? String {
                    showBanner(successMsg)
                }
            }
            .alert("ワークアウトのインポート", isPresented: $showImportConfirmation) {
                Button("インポート".localized) {
                    if let data = pendingImportData {
                        performImport(data)
                    }
                    pendingImportData = nil
                }
                Button("キャンセル".localized, role: .cancel) {
                    pendingImportData = nil
                }
            } message: {
                if let data = pendingImportData {
                    let dateStr = data.record.formattedDate
                    let distStr = data.record.formattedDistance
                    Text("受信したワークアウトデータをインポートしますか？\n日付: \(dateStr)\n距離: \(distStr)")
                } else {
                    Text("受信したワークアウトデータをインポートしますか？".localized)
                }
            }
        }
    }
    
    // MARK: - Deep Link & File Import Handling

    private func handleDeepLink(url: URL) {
        guard url.host?.lowercased() == "web-auth" else { return }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let code = components?.queryItems?.first(where: { $0.name == "code" })?.value
        webAuthDeepLinkCode = code
        showWebAuthDeepLinkSheet = true
    }

    private func handleIncomingFile(url: URL) {
        let settings = SettingsManager.shared.settings
        
        // 受信拒否設定の場合は何もしない
        guard settings.importBehavior != .reject else { return }
        
        guard let sharedData = WorkoutShareManager.shared.importRecord(from: url) else {
            showBanner("インポートに失敗しました")
            return
        }
        
        switch settings.importBehavior {
        case .autoImport:
            performImport(sharedData)
        case .askEachTime:
            pendingImportData = sharedData
            showImportConfirmation = true
        case .reject:
            break // 到達しないがswitch網羅のため
        }
    }
    
    private func performImport(_ data: SharedWorkoutData) {
        let result = WorkoutShareManager.shared.importToRecordManager(data, recordManager: app.recordManager)
        
        switch result {
        case .success:
            showBanner("ワークアウトをインポートしました")
        case .duplicate:
            showBanner("この記録は既にインポート済みです")
        case .failed:
            showBanner("インポートに失敗しました")
        }
    }
    
    private func showBanner(_ message: String) {
        importBannerMessage = message
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            showImportBanner = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            withAnimation {
                showImportBanner = false
            }
        }
    }
    
    // MARK: - iCloud Launch Import

    @State private var hasImportedICloudOnLaunch = false

    private func importFromICloudOnLaunchIfReady() {
        guard !app.isSplashVisible,
              PersistenceController.shared.isStoreLoaded,
              !hasImportedICloudOnLaunch else {
            return
        }
        hasImportedICloudOnLaunch = true
        importFromICloudOnLaunch()
    }

    private func importFromICloudOnLaunch() {
        let settings = SettingsManager.shared.settings
        guard settings.iCloudSyncEnabled else { return }
        
        ICloudSyncManager.shared.importAll(into: app.recordManager) { importedCount in
            guard importedCount > 0 else { return }
            let message = "iCloudから\(importedCount)件の記録を取得しました"
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                importBannerMessage = message
                showImportBanner = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                withAnimation { showImportBanner = false }
            }
        }
    }
    
    private func getPreferredColorScheme() -> ColorScheme? {
        let settings = UserSettings.load()
        switch settings.preferredColorScheme {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}
