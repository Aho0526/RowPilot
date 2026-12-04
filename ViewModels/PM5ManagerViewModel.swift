import Foundation
import CoreBluetooth
import Combine

// MARK: - Per-Device Metrics Model
/// 各PM5デバイスのリアルタイムメトリクスを保持
class PM5DeviceMetrics: ObservableObject, Identifiable {
    let id: UUID
    let name: String
    
    @Published var isConnected: Bool = true
    @Published var distance: Double = 0.0        // メートル
    @Published var elapsedTime: Double = 0.0      // 秒
    @Published var pace500m: Double = 0.0          // 秒 (500mペース)
    @Published var power: Int = 0                 // ワット
    @Published var averagePower: Int = 0          // 平均ワット (0x33 byte 4-5)
    @Published var strokeRate: Int = 0            // SPM
    @Published var workoutState: UInt8 = 0       // index 8 of 0x31
    @Published var intervalType: UInt8 = 255     // index 7 of 0x31 (255 = None)
    @Published var rowingState: UInt8 = 0        // index 9 of 0x31 (0 = Inactive, 1 = Active)
    @Published var heartRate: Int = 0             // BPM（心拍数）
    @Published var predictedFinishTime: Double = 0.0  // 秒（予測完了時間）
    @Published var calories: Double = 0.0         // カロリー
    
    /// ワークアウト送信ステータス
    enum ConfigStatus: Equatable {
        case idle
        case resetting
        case polling
        case configuring
        case ready
        case degraded(String)
        case error(String)
    }
    @Published var configStatus: ConfigStatus = .idle
    
    /// CSAFE State Machine State (Table 9 - Response Status Byte Bit-Mapping)
    /// Status byte bits 3-0 から取得される PM5 の状態
    enum PM5MachineState: UInt8 {
        case error = 0x00
        case ready = 0x01
        case idle = 0x02
        case haveID = 0x03
        case unassigned = 0x04
        case inUse = 0x05
        case pause = 0x06
        case finish = 0x07
        case manual = 0x08
        case offline = 0x09
        case unknown = 0xFF
        
        var description: String {
            switch self {
            case .error: return "Error"
            case .ready: return "Ready"
            case .idle: return "Idle"
            case .haveID: return "HaveID"
            case .unassigned: return "Unassigned"
            case .inUse: return "InUse"
            case .pause: return "Pause"
            case .finish: return "Finish"
            case .manual: return "Manual"
            case .offline: return "Offline"
            case .unknown: return "Unknown"
            }
        }
    }
    @Published var machineState: PM5MachineState = .unknown
    @Published var isMachineBusy: Bool = false

    
    // Debug Data
    @Published var lastStrokeDataBytes: String = ""
    
    /// 表示番号（ユーザーが設定可能）
    @Published var displayNumber: Int = 0
    
    // Stroke計算用内部状態
    var lastStrokeCount: Int = -1
    var lastStrokeTime: Double = 0
    var lastStrokeDistance: Double = 0
    
    // インターバル累積 & 記録制御用内部状態
    var accumulatedWorkTime: Double = 0.0
    var accumulatedWorkDistance: Double = 0.0
    @Published var currentIntervalWorkTime: Double = 0.0
    @Published var currentIntervalWorkDistance: Double = 0.0
    var intervalStartCalories: Double = 0.0
    var isInWorkInterval: Bool = false
    @Published var completedIntervalCount: Int = 0
    var lastRecordedTimeOffset: Double = -1.0
    var lastRecordedDistance: Double = -1.0
    var lastActiveStrokeAt: Date? = nil
    var lastHeartRateAt: Date? = nil
    
    // ワークアウト中の時系列データポイント
    @Published var workoutDataPoints: [WorkoutDataPoint] = []
    
    init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }
}

/// マネージャー用PM5複数台接続管理ViewModel
/// Bluetooth管理クラスとViewModelを統合し、複数PM5の同時接続に対応
@MainActor
class PM5ManagerViewModel: NSObject, ObservableObject {
    
    // MARK: - Concept2 UUIDs
    private let C2_SERVICE_UUID = CBUUID(string: "CE060030-43E5-11E4-916C-0800200C9A66")
    private let C2_DEVICE_CONTROL_SERVICE = CBUUID(string: "CE060020-43E5-11E4-916C-0800200C9A66")
    private let C2_CHAR_CONTROL_POINT = CBUUID(string: "CE060021-43E5-11E4-916C-0800200C9A66")
    private let C2_CHAR_DATA_POINT = CBUUID(string: "CE060022-43E5-11E4-916C-0800200C9A66")
    
    // データ監視用 Characteristic UUIDs
    private let C2_CHAR_GENERAL_STATUS = CBUUID(string: "CE060031-43E5-11E4-916C-0800200C9A66")
    private let C2_CHAR_ROWING_STATUS_0x32 = CBUUID(string: "CE060032-43E5-11E4-916C-0800200C9A66")
    private let C2_CHAR_STROKE_DATA = CBUUID(string: "CE060035-43E5-11E4-916C-0800200C9A66")
    private let C2_CHAR_POWER_DATA = CBUUID(string: "CE060033-43E5-11E4-916C-0800200C9A66")
    private let C2_CHAR_ADDITIONAL_STROKE_DATA_0x36 = CBUUID(string: "CE060036-43E5-11E4-916C-0800200C9A66")
    private let C2_CHAR_END_OF_WORKOUT = CBUUID(string: "CE060037-43E5-11E4-916C-0800200C9A66")
    private let C2_CHAR_ROWING_STATUS_SAMPLE_RATE = CBUUID(string: "CE060034-43E5-11E4-916C-0800200C9A66")
    
    // Heart Rate BLE Service / Characteristic (標準BLE)
    private let HR_SERVICE_UUID = CBUUID(string: "180D")
    private let HR_CHAR_MEASUREMENT = CBUUID(string: "2A37")
    
    // MARK: - CoreBluetooth
    private var centralManager: CBCentralManager!
    
    /// デバイスごとのControl Point Characteristicを保持
    private var controlCharacteristics: [UUID: CBCharacteristic] = [:]
    /// デバイスごとのSample Rate Characteristicを保持
    private var sampleRateCharacteristics: [UUID: CBCharacteristic] = [:]
    
    // MARK: - Published State（3層分離）
    
    /// BLEスキャンで検出されたPM5デバイス一覧
    @Published var discoveredDevices: [CBPeripheral] = []
    
    /// 接続試行中のデバイスID集合
    @Published var connectingDeviceIDs: Set<UUID> = []
    
    /// 接続成功したPM5デバイス一覧（切断されたものも含む）
    @Published var connectedDevices: [CBPeripheral] = []
    
    /// 切断中のデバイスID集合（グレー表示用）
    @Published var disconnectedDeviceIDs: Set<UUID> = []
    
    /// 意図的に削除され、自動再接続を許可しないデバイスのID集合
    @Published var ignoredDeviceIDs: Set<UUID> = []
    
    /// 現在の有効な最大接続台数（開発者モード時は開発者設定値、それ以外は現在のサブスクリプションプランの上限）
    var effectiveMaxConnections: Int {
        if DeveloperModeManager.shared.isEnabled {
            return DeveloperModeManager.shared.maxPM5Connections
        }
        return SubscriptionManager.shared.currentPlan.maxPM5Connections
    }
    
    /// 最大接続台数に達しているか
    var isConnectionLimitReached: Bool {
        return (connectedDevices.count + connectingDeviceIDs.count) >= effectiveMaxConnections
    }
    
    /// Bluetoothの電源状態
    @Published var isBluetoothPoweredOn: Bool = false
    
    /// スキャン中フラグ
    @Published var isScanning: Bool = false
    
    /// エラーメッセージ（接続失敗時に表示）
    @Published var errorMessage: String? = nil
    
    /// CSAFE送信中フラグ
    @Published var isSending: Bool = false
    
    /// 各デバイスのリアルタイムメトリクス
    @Published var deviceMetrics: [UUID: PM5DeviceMetrics] = [:]
    
    /// ワークアウト設定値
    @Published var workoutDistance: Int? = nil  // メートル
    @Published var workoutTime: Int? = nil      // 秒
    @Published var workoutCalories: Int? = nil  // カロリー
    @Published var workoutSplitDistance: Int? = nil // スプリット距離
    @Published var workoutSplitTime: Int? = nil     // スプリット時間
    @Published var workoutSplitCalories: Int? = nil // スプリットカロリー
    @Published var workoutRestTime: Int? = nil      // 休憩時間（秒）
    @Published var workoutVariableIntervals: [VariableIntervalEntry]? = nil // 可変インターバル設定
    
    /// ダッシュボード表示フラグ
    @Published var showDashboard: Bool = false
    
    /// ダッシュボード遷移元フラグ（設定画面から元のダッシュボードに戻る制御用）
    @Published var isFromDashboard: Bool = false
    @Published var shouldPopToDashboard: Bool = false
    
    /// 保存済みフラグ
    @Published var isSaved: Bool = false
    
    /// 最後に保存したレコード群（共有フロー用）
    @Published var lastSavedRecords: [RowingRecord] = []
    
    /// デバイスごとの表示番号
    @Published var deviceNumbers: [UUID: Int] = [:]
    
    /// デバイスごとのカスタム名（Key: BLE名, Value: カスタム名）
    @Published var deviceCustomNames: [String: String] = [:]
    
    /// 取得スピード (Hz) - 1~4 の値
    @Published var retrievalSpeedHz: Int = 2
    
    // 時系列データ記録タイマー
    nonisolated(unsafe) private var dataRecordingTimer: Timer?
    nonisolated(unsafe) private var activeWorkflowTask: Task<Void, Never>? = nil
    
    /// ワークアウト開始時間
    var workoutStartTime: Date? = nil
    
    /// CSAFE コマンドのシリアライズキュー（複数デバイスへの送信を1台ずつ順次実行）
    private let commandQueue = CSAFECommandQueue()
    
    private var lastHaltTime: Date? = nil
    
    // MARK: - Computed Properties
    
    /// 番号順にソートされた接続デバイス一覧
    var sortedConnectedDevices: [CBPeripheral] {
        connectedDevices.sorted { a, b in
            let numA = deviceNumbers[a.identifier] ?? Int.max
            let numB = deviceNumbers[b.identifier] ?? Int.max
            return numA < numB
        }
    }
    
    /// 検出済みリストから接続済み・接続試行中を除外した表示用リスト
    var availableDevices: [CBPeripheral] {
        let excludedIDs = Set(connectedDevices.map { $0.identifier }).union(connectingDeviceIDs)
        return discoveredDevices.filter { !excludedIDs.contains($0.identifier) }
    }
    
    /// 「次へ」ボタンの有効状態
    var canProceed: Bool {
        !connectedDevices.isEmpty
    }
    
    // MARK: - Init
    
    override init() {
        super.init()
        loadCustomNames()
        self.retrievalSpeedHz = UserDefaults.standard.integer(forKey: "PM5RetrievalSpeedHz")
        if self.retrievalSpeedHz < 1 || self.retrievalSpeedHz > 4 {
            self.retrievalSpeedHz = 2
        }
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }

    deinit {
        dataRecordingTimer?.invalidate()
        activeWorkflowTask?.cancel()
    }
    

    
    // MARK: - Scanning
    
    func startScanning() {
        guard centralManager.state == .poweredOn else { return }
        if !isScanning {
            // 既存の検出リストをクリア（再スキャン時）
            discoveredDevices.removeAll()
            centralManager.scanForPeripherals(
                withServices: nil,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
            )
            isScanning = true
            print("PM5ManagerVM: スキャン開始")
        }
    }
    
    func stopScanning() {
        if isScanning {
            centralManager.stopScan()
            isScanning = false
            print("PM5ManagerVM: スキャン停止")
        }
    }
    
    
    // MARK: - CSAFE Command Generation
    
    /// PM5デバイスを追加（接続試行）
    func addDevice(_ peripheral: CBPeripheral) {
        guard !connectingDeviceIDs.contains(peripheral.identifier),
              !connectedDevices.contains(where: { $0.identifier == peripheral.identifier }) else {
            return
        }
        
        // 接続数の上限を動的制限（Proプランは最大4台、Manager以上は通常10台、開発者モード時は設定値）
        let maxConnections = effectiveMaxConnections
        guard connectedDevices.count + connectingDeviceIDs.count < maxConnections else {
            if SubscriptionManager.shared.currentPlan == .pro && !DeveloperModeManager.shared.isEnabled {
                errorMessage = "Pro Plan Limit Notice".localized
            } else {
                errorMessage = String(format: "Max connection limit is %d devices".localized, maxConnections)
            }
            return
        }
        
        errorMessage = nil
        ignoredDeviceIDs.remove(peripheral.identifier)
        connectingDeviceIDs.insert(peripheral.identifier)
        peripheral.delegate = self
        centralManager.connect(peripheral, options: nil)
        print("PM5ManagerVM: 接続試行 → \(peripheral.name ?? "Unknown")")
    }
    
    /// 接続済みPM5を削除（切断）
    func removeDevice(_ peripheral: CBPeripheral) {
        ignoredDeviceIDs.insert(peripheral.identifier)
        commandQueue.removeDevice(for: peripheral.identifier)
        centralManager.cancelPeripheralConnection(peripheral)
        connectedDevices.removeAll { $0.identifier == peripheral.identifier }
        disconnectedDeviceIDs.remove(peripheral.identifier)
        controlCharacteristics.removeValue(forKey: peripheral.identifier)
        sampleRateCharacteristics.removeValue(forKey: peripheral.identifier)
        deviceMetrics.removeValue(forKey: peripheral.identifier)
        // 再スキャンまで検出一覧には戻さない
        
        // 番号の振り直し
        reassignDeviceNumbers()
        
        print("PM5ManagerVM: 削除 → \(peripheral.name ?? "Unknown")")
    }
    
    /// デバイスの順序を入れ替え
    func moveDevice(from source: IndexSet, to destination: Int) {
        connectedDevices.move(fromOffsets: source, toOffset: destination)
        reassignDeviceNumbers()
        print("PM5ManagerVM: デバイス順序変更")
    }
    
    private func reassignDeviceNumbers() {
        var rebuilt: [UUID: Int] = [:]
        for (index, device) in connectedDevices.enumerated() {
            rebuilt[device.identifier] = index + 1
        }
        deviceNumbers = rebuilt
    }
    
    // MARK: - Custom Name Management
    
    private static let customNamesKey = "PM5DeviceCustomNames"
    
    /// カスタム名を取得（UUID優先、旧BLE名フォールバック）
    func displayName(for peripheral: CBPeripheral) -> String {
        if let custom = deviceCustomNames[peripheral.identifier.uuidString], !custom.isEmpty {
            return custom
        }
        let bleName = peripheral.name ?? "Unknown PM5"
        if let legacy = deviceCustomNames[bleName], !legacy.isEmpty {
            return legacy
        }
        return bleName
    }
    
    /// 設定済みカスタム名を取得（未設定時はnil）
    func customName(for peripheral: CBPeripheral) -> String? {
        if let custom = deviceCustomNames[peripheral.identifier.uuidString] {
            return custom
        }
        if let bleName = peripheral.name, let legacy = deviceCustomNames[bleName] {
            return legacy
        }
        return nil
    }
    
    /// カスタム名をUUIDキーで設定して永続化
    func setCustomName(_ customName: String, for peripheral: CBPeripheral) {
        let key = peripheral.identifier.uuidString
        let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            deviceCustomNames.removeValue(forKey: key)
            if let bleName = peripheral.name,
               !connectedDevices.contains(where: { $0.identifier != peripheral.identifier && $0.name == bleName }) {
                deviceCustomNames.removeValue(forKey: bleName)
            }
        } else {
            deviceCustomNames[key] = trimmed
        }
        saveCustomNames()
    }
    
    /// UserDefaultsからカスタム名を読み込む
    private func loadCustomNames() {
        if let saved = UserDefaults.standard.dictionary(forKey: Self.customNamesKey) as? [String: String] {
            deviceCustomNames = saved
        }
    }
    
    /// UserDefaultsにカスタム名を保存する
    private func saveCustomNames() {
        UserDefaults.standard.set(deviceCustomNames, forKey: Self.customNamesKey)
    }
    
    /// 取得スピードを更新し、すべての接続中デバイスに適用する
    func updateRetrievalSpeed(_ speed: Int) {
        let limitedSpeed = min(max(speed, 1), 4)
        retrievalSpeedHz = limitedSpeed
        UserDefaults.standard.set(limitedSpeed, forKey: "PM5RetrievalSpeedHz")
        
        let val = sampleRateValue(for: limitedSpeed)
        print("PM5ManagerVM: 取得スピードを \(limitedSpeed)Hz (値: \(val)) に変更します")
        
        for (deviceID, char) in sampleRateCharacteristics {
            if let peripheral = connectedDevices.first(where: { $0.identifier == deviceID }) {
                peripheral.writeValue(Data([val]), for: char, type: .withResponse)
                print("PM5ManagerVM: デバイス \(peripheral.name ?? "") の取得スピードを更新")
            }
        }
    }
    
    private func sampleRateValue(for hz: Int) -> UInt8 {
        switch hz {
        case 1: return 0 // 1s (1Hz)
        case 2: return 1 // 500ms (2Hz)
        case 3: return 2 // 250ms (4Hz)
        case 4: return 2 // 250ms (4Hz)
        default: return 1 // 2Hz (Default)
        }
    }
    
    /// 全PM5を切断してリストをクリア
    func disconnectAll() {
        activeWorkflowTask?.cancel()
        activeWorkflowTask = nil
        for device in connectedDevices {
            ignoredDeviceIDs.insert(device.identifier)
            commandQueue.removeDevice(for: device.identifier)
            centralManager.cancelPeripheralConnection(device)
        }
        for id in connectingDeviceIDs {
            ignoredDeviceIDs.insert(id)
            commandQueue.removeDevice(for: id)
        }
        commandQueue.cancelAll()
        connectedDevices.removeAll()
        connectingDeviceIDs.removeAll()
        disconnectedDeviceIDs.removeAll()
        controlCharacteristics.removeAll()
        sampleRateCharacteristics.removeAll()
        discoveredDevices.removeAll()
        deviceMetrics.removeAll()
        deviceNumbers.removeAll()
        showDashboard = false
        workoutDistance = nil
        workoutTime = nil
        workoutCalories = nil
        workoutSplitDistance = nil
        workoutSplitTime = nil
        workoutSplitCalories = nil
        workoutRestTime = nil
        workoutVariableIntervals = nil
        workoutStartTime = nil
        stopDataRecordingTimer()
        stopScanning()
        print("PM5ManagerVM: 全PM5切断・リストクリア")
    }
    
    // MARK: - CSAFE Workout Commands（全PM5に共通送信）
    
    /// CSAFEチェックサムを計算
    private func calculateCSAFEChecksum(for data: Data) -> UInt8 {
        var checksum: UInt8 = 0
        for byte in data {
            checksum ^= byte
        }
        return checksum
    }
    
    /// CSAFE Byte Stuffing: ペイロード内の特殊制御バイトをエスケープ
    private func byteStuff(_ data: Data) -> Data {
        var stuffed = Data()
        for byte in data {
            switch byte {
            case 0xF0: stuffed.append(contentsOf: [0xF3, 0x00])
            case 0xF1: stuffed.append(contentsOf: [0xF3, 0x01])
            case 0xF2: stuffed.append(contentsOf: [0xF3, 0x02])
            case 0xF3: stuffed.append(contentsOf: [0xF3, 0x03])
            default:   stuffed.append(byte)
            }
        }
        return stuffed
    }
    
    /// フレーム送信前に意図しない SET_SCREENSTATE (ScreenType=3) を検出
    /// v4: Extended frame (F0) にも対応
    private func validateCSAFEFrame(_ frame: Data) -> Bool {
        let bytes = [UInt8](frame)
        guard (bytes.first == 0xF0 || bytes.first == 0xF1), bytes.last == 0xF2 else {
            print("PM5ManagerVM: 🚨 Invalid CSAFE frame: Missing start/end flags")
            return false
        }
        // Extended frame の場合、アドレス2バイトをスキップしてペイロードをアンスタッフしてから検査
        let skipCount = (bytes.first == 0xF0) ? 3 : 1  // F0 + Dest + Src vs F1
        var payload: [UInt8] = []
        var idx = skipCount
        let endIdx = bytes.count - 1
        while idx < endIdx {
            let b = bytes[idx]
            if b == 0xF3 && idx + 1 < endIdx {
                payload.append(0xF0 | bytes[idx + 1])
                idx += 2
            } else {
                payload.append(b)
                idx += 1
            }
        }
        guard payload.count >= 4 else { return true }
        for i in 0..<(payload.count - 3) {
            if payload[i] == 0x13 && payload[i+1] == 0x02 {
                let param1 = payload[i+2]
                let param2 = payload[i+3]
                if param1 == 0x03 || param2 == 0x03 {
                    print("PM5ManagerVM: 🚨 BLOCKED: SET_SCREENSTATE would trigger CSAFE User ID screen!")
                    print("   Params: ScreenType=\(String(format: "0x%02X", param1)), ScreenValue=\(String(format: "0x%02X", param2))")
                    return false
                }
            }
        }
        return true
    }
    
    private func buildCSAFEFrame(payload: Data, startFlag: UInt8 = 0xF0) -> Data? {
        if startFlag == 0xF1 {
            // F1 (Standard/Compact) Frame: F1 [Stuffed(FrameContents + Checksum)] F2
            let checksum = calculateCSAFEChecksum(for: payload)
            var stuffingTarget = Data()
            stuffingTarget.append(payload)
            stuffingTarget.append(checksum)
            let stuffed = byteStuff(stuffingTarget)

            var frame = Data()
            frame.append(0xF1)
            frame.append(stuffed)
            frame.append(0xF2)
            guard validateCSAFEFrame(frame) else { return nil }
            return frame
        }
        
        // F0 (Extended) Frame: F0 [Dest] [Src] [FrameContents] [Checksum] F2
        // 1. Checksum = XOR of frame contents only (アドレスを含まない)
        let checksum = calculateCSAFEChecksum(for: payload)
        
        // 2. Byte stuffing 対象: [Dest][Src][FrameContents][Checksum]
        var stuffingTarget = Data()
        stuffingTarget.append(0xFD)  // Destination: Default secondary address
        stuffingTarget.append(0x00)  // Source: Host
        stuffingTarget.append(payload)
        stuffingTarget.append(checksum)
        
        let stuffed = byteStuff(stuffingTarget)
        
        // 3. 完全なフレーム: F0 [Stuffed data] F2
        var frame = Data()
        frame.append(0xF0)  // Extended Start Flag
        frame.append(stuffed)
        frame.append(0xF2)  // Stop Flag
        
        guard validateCSAFEFrame(frame) else { return nil }
        return frame
    }
    
    /// 全接続デバイスに対するCSAFEコマンド配列を構築しキューに投入する
    private func enqueueToAllDevices(
        frame: Data,
        label: String,
        devices: [CBPeripheral]? = nil,
        perDeviceStatus: PM5DeviceMetrics.ConfigStatus? = nil,
        completion: (() -> Void)? = nil
    ) {
        let targets = devices ?? connectedDevices
        var commands: [CSAFECommandQueue.Command] = []
        
        for device in targets {
            guard let char = controlCharacteristics[device.identifier] else {
                print("PM5ManagerVM: Control Point未発見 → \(device.name ?? "Unknown") (\(label))")
                continue
            }
            
            // 送信開始時にステータスを更新
            if let initialStatus = perDeviceStatus {
                DispatchQueue.main.async {
                    self.deviceMetrics[device.identifier]?.configStatus = initialStatus
                }
            }
            
            commands.append(CSAFECommandQueue.Command(
                peripheral: device,
                characteristic: char,
                frame: frame,
                label: label
            ))
        }
        
        if commands.isEmpty {
            completion?()
            return
        }
        
        commandQueue.enqueueSequential(commands, perDeviceCompletion: { [weak self] peripheral, isSuccess in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if let metrics = self.deviceMetrics[peripheral.identifier] {
                    // Phaseに応じて適切な完了ステータスへ遷移させるためのフック
                    // (ここでは簡易的に成功時はそのまま、失敗時はエラーを表示)
                    if !isSuccess {
                        metrics.configStatus = .error("Timeout")
                    } else if label.contains("WORKOUT") {
                        metrics.configStatus = .ready
                    }
                }
            }
        }, completion: completion)
    }
    
    /// ワークアウトコマンドを生成
    private func generateWorkoutCommand(distanceMeters: Int? = nil, timeSeconds: Int? = nil, calories: Int? = nil, splitMeters: Int? = nil, splitSeconds: Int? = nil, splitCalories: Int? = nil) -> Data {
        var payload = Data()
        
        func appendUInt32(_ value: UInt32) {
            let val = value.bigEndian
            withUnsafeBytes(of: val) { payload.append(contentsOf: $0) }
        }
        
        // 1. CSAFE_PM_SET_WORKOUTTYPE
        payload.append(contentsOf: [0x01, 0x01])
        if distanceMeters != nil {
            payload.append(0x03) // FIXEDDIST_SPLITS
        } else if timeSeconds != nil {
            payload.append(0x05) // FIXEDTIME_SPLITS
        } else {
            payload.append(0x0A) // FIXEDCALORIE_SPLITS
        }
        
        // 2. CSAFE_PM_SET_WORKOUTDURATION
        payload.append(contentsOf: [0x03, 0x05])
        if let dist = distanceMeters {
            payload.append(0x80)
            appendUInt32(UInt32(dist))
        } else if let time = timeSeconds {
            payload.append(0x00)
            appendUInt32(UInt32(time * 100))
        } else if let cals = calories {
            payload.append(0x40)
            appendUInt32(UInt32(cals))
        }
        
        // 3. CSAFE_PM_SET_SPLITDURATION
        payload.append(contentsOf: [0x05, 0x05])
        if let dm = distanceMeters {
            payload.append(0x80)
            let minSplit = max(100, Int(ceil(Double(dm) / 50.0)))
            let splitValue = splitMeters.map { min(max($0, minSplit), dm) } ?? dm
            appendUInt32(UInt32(splitValue))
        } else if let tm = timeSeconds {
            payload.append(0x00)
            let minSplit = max(20, Int(ceil(Double(tm) / 50.0)))
            let splitValue = splitSeconds.map { min(max($0, minSplit), tm) } ?? tm
            appendUInt32(UInt32(splitValue * 100))
        } else if let cals = calories {
            payload.append(0x40)
            let minSplit = max(5, Int(ceil(Double(cals) / 50.0)))
            let splitValue = splitCalories.map { min(max($0, minSplit), cals) } ?? cals
            appendUInt32(UInt32(splitValue))
        }
        
        // 4. CSAFE_PM_CONFIGURE_WORKOUT
        payload.append(contentsOf: [0x14, 0x01, 0x01])
        
        // 5. CSAFE_PM_SET_SCREENSTATE
        payload.append(contentsOf: [0x13, 0x02, 0x01, 0x01])
        
        // Wrap in Extended Command
        var fullCommand = Data()
        fullCommand.append(0x76)
        fullCommand.append(UInt8(payload.count))
        fullCommand.append(payload)
        
        return fullCommand
    }
    
    /// 不変インターバル（固定距離/時間/カロリー）ワークアウトコマンドを生成
    /// 公式ドキュメント (P91/92) に準拠したバイナリレベル・シリアライズ実装
    private func generateIntervalWorkoutCommand(distanceMeters: Int? = nil, timeSeconds: Int? = nil, calories: Int? = nil, restSeconds: Int) -> Data {
        var payload = Data()
        
        func appendUInt32(_ value: UInt32) {
            let bytes = withUnsafeBytes(of: value.bigEndian) { Data($0) }
            payload.append(bytes)
        }
        
        // 1. CSAFE_PM_SET_WORKOUTTYPE
        // 公式仕様: 0x06 = Fixed Time Interval, 0x07 = Fixed Distance Interval, 0x0C = Fixed Calorie Interval
        payload.append(contentsOf: [0x01, 0x01])
        if distanceMeters != nil {
            payload.append(0x07)
        } else if timeSeconds != nil {
            payload.append(0x06)
        } else {
            payload.append(0x0C)
        }
        
        // 2. CSAFE_PM_SET_WORKOUTDURATION
        // Byte 0x03, length=0x05: [Type(1)] + [Value(4, Big Endian)]
        payload.append(contentsOf: [0x03, 0x05])
        if let dist = distanceMeters {
            payload.append(0x80) // Meters
            appendUInt32(UInt32(dist))
        } else if let time = timeSeconds {
            payload.append(0x00) // Time (0.01s units)
            appendUInt32(UInt32(time * 100))
        } else if let cals = calories {
            payload.append(0x40) // Calories
            appendUInt32(UInt32(cals))
        }
        
        // 3. CSAFE_PM_SET_SPLITDURATION (Calorie Interval does not use Split Duration)
        
        // 3. CSAFE_PM_SET_RESTDURATION
        // 公式仕様: 0x04, length=0x02, [RestHigh][RestLow] (UInt16, Big Endian, 単位:秒)
        payload.append(0x04)
        payload.append(0x02)
        let rSec = UInt16(min(restSeconds, 595)) // Max 9:55
        payload.append(UInt8((rSec >> 8) & 0xFF))
        payload.append(UInt8(rSec & 0xFF))
        
        // 4. CSAFE_PM_CONFIGURE_WORKOUT
        payload.append(contentsOf: [0x14, 0x01, 0x01])
        
        // 5. CSAFE_PM_SET_SCREENSTATE
        payload.append(contentsOf: [0x13, 0x02, 0x01, 0x01])
        
        // Wrap in CSAFE_SETPMCFG_CMD (0x76): 0x76 [len] [payload]
        var fullCommand = Data()
        fullCommand.append(0x76)
        fullCommand.append(UInt8(payload.count))
        fullCommand.append(payload)
        
        let hexStr = fullCommand.map { String(format: "%02X", $0) }.joined(separator: " ")
        print("PM5ManagerVM: [INTERVAL] CSAFE inner payload = \(hexStr)")
        
        return fullCommand
    }
    
    // MARK: - Variable Interval (P93-96)
    
    /// Variable Interval 1インターバル分のCSAFEブロックを生成
    /// 仕様書P93-96: WORKOUTINTERVALCOUNT + SET_INTERVALTYPE + WORKOUTDURATION + RESTDURATION + TARGETPACETIME + CONFIGURE_WORKOUT
    private func buildVariableIntervalBlock(index: Int, entry: VariableIntervalEntry) -> Data {
        var block = Data()
        
        func appendUInt32(_ v: UInt32, to data: inout Data) {
            withUnsafeBytes(of: v.bigEndian) { data.append(contentsOf: $0) }
        }
        
        // CSAFE_PM_WORKOUTINTERVALCOUNT (0x18): インターバル番号（0-indexed）
        block.append(contentsOf: [0x18, 0x01, UInt8(index)])
        
        // CSAFE_PM_SET_INTERVALTYPE (0x17)
        // 仕様書P94: DIST = 0x01, TIME = 0x00, CALORIE = 0x06
        block.append(contentsOf: [0x17, 0x01])
        if entry.distanceMeters != nil {
            block.append(0x01)
        } else if entry.timeSeconds != nil {
            block.append(0x00)
        } else if entry.calories != nil {
            block.append(0x06)
        } else {
            block.append(0x00)
        }
        
        // CSAFE_PM_SET_WORKOUTDURATION (0x03): 距離 or 時間 or カロリー
        block.append(contentsOf: [0x03, 0x05])
        if let dist = entry.distanceMeters {
            block.append(0x80) // 距離識別子
            appendUInt32(UInt32(dist), to: &block)
        } else if let time = entry.timeSeconds {
            block.append(0x00) // 時間識別子
            appendUInt32(UInt32(time * 100), to: &block) // 0.01s単位
        } else if let cals = entry.calories {
            block.append(0x40) // カロリー識別子
            appendUInt32(UInt32(cals), to: &block)
        } else {
            block.append(0x00)
            appendUInt32(0, to: &block)
        }
        
        // CSAFE_PM_SET_RESTDURATION (0x04): 休憩時間 (UInt16, 秒)
        block.append(0x04)
        block.append(0x02)
        let rSec = UInt16(min(entry.restSeconds, 595))
        block.append(UInt8((rSec >> 8) & 0xFF))
        block.append(UInt8(rSec & 0xFF))
        
        // CSAFE_PM_SET_TARGETPACETIME (0x06): ターゲットペース (4バイト, 0.01s単位)
        // ペース未設定時は0（PM5デフォルト）
        block.append(contentsOf: [0x06, 0x04])
        if let pace = entry.targetPace500mSeconds {
            appendUInt32(UInt32(pace * 100), to: &block)
        } else {
            appendUInt32(0, to: &block)
        }
        
        // CSAFE_PM_CONFIGURE_WORKOUT (0x14)
        block.append(contentsOf: [0x14, 0x01, 0x01])
        
        return block
    }
    
    /// Variable Interval ワークアウトの複数CSAFEペイロードを生成
    /// PM5 Stateful Builder検証: 最大2 interval ごとに frame を分割
    func generateVariableIntervalPayloads(intervals: [VariableIntervalEntry]) -> [Data] {
        var payloads: [Data] = []
        let intervalsPerFrame = 2
        
        var currentPayload = Data()
        var currentIntervalCount = 0
        
        for (i, entry) in intervals.enumerated() {
            if i == 0 {
                // 1. 先頭フレームのみ SET_WORKOUTTYPE: 0x08 = WORKOUTTYPE_VARIABLE_INTERVAL
                currentPayload.append(contentsOf: [0x01, 0x01, 0x08])
            }
            
            // 2. インターバルブロックを追加
            currentPayload.append(buildVariableIntervalBlock(index: i, entry: entry))
            currentIntervalCount += 1
            
            let isLastInterval = (i == intervals.count - 1)
            
            // 指定数に達したか、最後のインターバルならペイロードを確定
            if currentIntervalCount == intervalsPerFrame || isLastInterval {
                if isLastInterval {
                    // 3. 最終フレームのみ SET_SCREENSTATE を追加
                    currentPayload.append(contentsOf: [0x13, 0x02, 0x01, 0x01])
                }
                
                // Wrap in 0x76 (CSAFE_SETPMCFG_CMD)
                var fullCommand = Data()
                fullCommand.append(0x76)
                fullCommand.append(UInt8(currentPayload.count))
                fullCommand.append(currentPayload)
                
                let hexStr = fullCommand.map { String(format: "%02X", $0) }.joined(separator: " ")
                print("PM5ManagerVM: [VAR_INTERVAL] payload chunk = \(hexStr)")
                
                payloads.append(fullCommand)
                
                // 次のフレーム用にリセット
                currentPayload = Data()
                currentIntervalCount = 0
            }
        }
        
        return payloads
    }
    
    /// Variable Interval ワークアウトを全PM5に開始
    func resetAndStartVariableIntervalWorkout(intervals: [VariableIntervalEntry]) {
        print("PM5ManagerVM: Starting Variable Interval workout (\(intervals.count) intervals)")
        
        isSending = true
        if isFromDashboard {
            shouldPopToDashboard = true
        } else {
            showDashboard = true
        }
        workoutDistance = nil
        workoutTime = nil
        workoutCalories = nil
        workoutRestTime = nil
        workoutSplitDistance = nil
        workoutSplitTime = nil
        workoutSplitCalories = nil
        workoutVariableIntervals = intervals
        workoutStartTime = Date()
        initializeAllMetrics()
        
        activeWorkflowTask?.cancel()
        activeWorkflowTask = Task {
            await withTaskGroup(of: Void.self) { group in
                for device in connectedDevices {
                    group.addTask {
                        await self.runV4WorkflowVariable(for: device, intervals: intervals)
                    }
                }
            }
            guard !Task.isCancelled else { return }
            DispatchQueue.main.async {
                self.isSending = false
                self.isSaved = false
            }
        }
    }
    
    /// Variable Interval 専用 v4 ワークフロー
    private func runV4WorkflowVariable(for peripheral: CBPeripheral, intervals: [VariableIntervalEntry]) async {
        let deviceID = peripheral.identifier
        guard deviceMetrics[deviceID] != nil else { return }
        guard let char = controlCharacteristics[deviceID] else {
            handleV4Failure(deviceID: deviceID, phase: "NO_CONTROL_CHAR")
            return
        }
        
        // PHASE 1: TERMINATE
        guard let terminateFrame = buildTerminateExtendedFrame() else {
            handleV4Failure(deviceID: deviceID, phase: "TERMINATE_GEN"); return
        }
        let terminateCmd = CSAFECommandQueue.Command(peripheral: peripheral, characteristic: char, frame: terminateFrame, label: "TERMINATE")
        updatePerDeviceStatus(deviceID, to: .resetting)
        let successTerminate = await executeWithRetry(command: terminateCmd, phase: "TERMINATE")
        guard !Task.isCancelled else { return }
        if !successTerminate { handleV4Failure(deviceID: deviceID, phase: "TERMINATE"); return }
        
        // PHASE 2: POLL
        updatePerDeviceStatus(deviceID, to: .polling)
        let pollFrame = buildGetStatusExtendedFrame()
        let pollCmd = CSAFECommandQueue.Command(peripheral: peripheral, characteristic: char, frame: pollFrame, label: "POLL_STATUS")
        
        let timeoutLimit: TimeInterval = 9.0
        let hardDeadline = Date().addingTimeInterval(20.0)
        var deadline = Date().addingTimeInterval(timeoutLimit)
        var lastObservedState = deviceMetrics[deviceID]?.machineState ?? .unknown
        var isReady = false
        var communicationActive = true
        
        while Date() < deadline && Date() < hardDeadline && !Task.isCancelled {
            do {
                try await commandQueue.writeAsync(command: pollCmd)
                communicationActive = true
                try await Task.sleep(nanoseconds: 20_000_000)
                if let m = deviceMetrics[deviceID] {
                    let currentState = m.machineState
                    let isBusy = m.isMachineBusy
                    if currentState == .ready {
                        isReady = true
                        break
                    }
                    if currentState != lastObservedState {
                        deadline = Date().addingTimeInterval(timeoutLimit)
                        lastObservedState = currentState
                    } else if isBusy || currentState == .inUse || currentState == .finish || currentState == .pause {
                        let extensionDate = Date().addingTimeInterval(2.0)
                        if extensionDate > deadline {
                            deadline = extensionDate
                        }
                    }
                }
            } catch {
                communicationActive = false
                logV4(deviceID: deviceID, phase: "POLLING", retry: 0, state: "NoResponse", message: "BLE write failed. Dead limit: \(Int(deadline.timeIntervalSinceNow))s")
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        if !isReady { handleV4Failure(deviceID: deviceID, phase: "POLLING"); return }
        
        // PHASE 3: CONFIG (F0/Extended frames)
        updatePerDeviceStatus(deviceID, to: .configuring)
        let configPayloads = generateVariableIntervalPayloads(intervals: intervals)
        
        for (index, payload) in configPayloads.enumerated() {
            guard let configFrame = buildCSAFEFrame(payload: payload, startFlag: 0xF0) else {
                handleV4Failure(deviceID: deviceID, phase: "CONFIG_GEN_\(index)"); return
            }
            let configCmd = CSAFECommandQueue.Command(peripheral: peripheral, characteristic: char, frame: configFrame, label: "CONFIG_VAR_\(index)")
            let successConfig = await executeWithRetry(command: configCmd, phase: "CONFIG_\(index)")
            
            if !successConfig {
                handleV4Failure(deviceID: deviceID, phase: "CONFIG_\(index)")
                return
            }
            
            // Frame間に遅延を挿入 (150ms)
            if index < configPayloads.count - 1 {
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
        }
        
        updatePerDeviceStatus(deviceID, to: .ready)
        logV4(deviceID: deviceID, phase: "WORKFLOW", retry: 0, state: "Success", message: "Variable Interval ready (\(configPayloads.count) frames).")
    }

    private func resetMetricsState(_ metrics: PM5DeviceMetrics, status: PM5DeviceMetrics.ConfigStatus = .resetting) {
        metrics.distance = 0
        metrics.elapsedTime = 0
        metrics.pace500m = 0
        metrics.power = 0
        metrics.averagePower = 0
        metrics.strokeRate = 0
        metrics.workoutState = 0
        metrics.intervalType = 255
        metrics.rowingState = 0
        metrics.predictedFinishTime = 0
        metrics.calories = 0
        metrics.lastStrokeCount = -1
        metrics.accumulatedWorkTime = 0
        metrics.accumulatedWorkDistance = 0
        metrics.currentIntervalWorkTime = 0
        metrics.currentIntervalWorkDistance = 0
        metrics.intervalStartCalories = 0
        metrics.isInWorkInterval = false
        metrics.completedIntervalCount = 0
        metrics.lastRecordedTimeOffset = -1.0
        metrics.lastRecordedDistance = -1.0
        metrics.lastActiveStrokeAt = nil
        metrics.configStatus = status
        metrics.workoutDataPoints = []
    }
    
    /// 全デバイスのメトリクスを初期化（新規ワークアウト送信時に以前のデータを完全にクリア）
    private func initializeAllMetrics() {
        stopDataRecordingTimer()
        for device in connectedDevices {
            if let metrics = deviceMetrics[device.identifier] {
                resetMetricsState(metrics, status: .resetting)
            } else {
                let metrics = PM5DeviceMetrics(id: device.identifier, name: device.name ?? "Unknown PM5")
                metrics.configStatus = .resetting
                deviceMetrics[device.identifier] = metrics
            }
        }
        startDataRecordingTimer()
    }
    
    private func startDataRecordingTimer() {
        stopDataRecordingTimer()
        self.dataRecordingTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.recordDataPoints()
            }
        }
    }
    
    private func stopDataRecordingTimer() {
        self.dataRecordingTimer?.invalidate()
        self.dataRecordingTimer = nil
    }
    
    private static let inactiveOrRestWorkoutStates: Set<UInt8> = [0, 2, 3, 6, 7, 8, 9, 10, 11, 12, 13]
    
    private func recordDataPoints() {
        let now = Date()
        for device in connectedDevices {
            guard let metrics = deviceMetrics[device.identifier] else { continue }
            
            if let lastHRAt = metrics.lastHeartRateAt, now.timeIntervalSince(lastHRAt) > 8.0, metrics.heartRate != 0 {
                metrics.heartRate = 0
            }

            let isInactiveWorkout = Self.inactiveOrRestWorkoutStates.contains(metrics.workoutState)
            // CSAFE ポーリングは設定完了後に停止するため、実走行状態は 0x0031 の workoutState と経過時間・距離の変化で判定する
            let isMachineStopped = isInactiveWorkout || metrics.machineState == .pause || metrics.machineState == .finish
            
            // ストローク停止・レスト・終了時は張り付きSPM/Wattを0に戻す (H-6)
            if isMachineStopped {
                if metrics.strokeRate != 0 { metrics.strokeRate = 0 }
                if metrics.power != 0 { metrics.power = 0 }
                if isInactiveWorkout && metrics.pace500m != 0 { metrics.pace500m = 0 }
                continue
            }
            if let lastStroke = metrics.lastActiveStrokeAt, now.timeIntervalSince(lastStroke) > 5.0 {
                if metrics.strokeRate != 0 { metrics.strokeRate = 0 }
                if metrics.power != 0 { metrics.power = 0 }
            }
            
            // 実際にワーク中で経過時間または距離が進んでいる場合のみ記録 (H-6, C-8)
            guard metrics.elapsedTime > 0 || metrics.distance > 0 else { continue }
            guard metrics.elapsedTime > metrics.lastRecordedTimeOffset || metrics.distance > metrics.lastRecordedDistance else {
                continue
            }
            
            metrics.lastRecordedTimeOffset = metrics.elapsedTime
            metrics.lastRecordedDistance = metrics.distance
            
            let validHR: Int? = (metrics.heartRate >= 1 && metrics.heartRate < 255) ? metrics.heartRate : nil
            let point = WorkoutDataPoint(
                timeOffset: metrics.elapsedTime,
                pace: metrics.pace500m,
                spm: metrics.strokeRate,
                power: metrics.power,
                distance: metrics.distance,
                heartRate: validHR
            )
            metrics.workoutDataPoints.append(point)
        }
    }
    
    /// 全デバイスに終了・リセットシーケンスを開始（一括）
    func resetAllDevices() {
        print("PM5ManagerVM: Resetting all devices (Unconditional STOP)")
        lastHaltTime = Date()
        stopDataRecordingTimer()
        
        guard let terminateFrame = buildTerminateExtendedFrame() else {
            print("PM5ManagerVM: ⛔ Failed to build TERMINATE frame")
            return
        }
        
        // 全デバイスのメトリクスをクリア
        for device in connectedDevices {
            if let metrics = deviceMetrics[device.identifier] {
                resetMetricsState(metrics, status: .resetting)
            }
        }
        
        // Terminate を全デバイスに並行送信
        enqueueToAllDevices(
            frame: terminateFrame,
            label: "TERMINATE_RESET",
            perDeviceStatus: .resetting
        )
    }
    
    /// 指定デバイスのワークアウト送信を再試行 (M-5)
    func retryWorkflow(for deviceID: UUID) {
        guard let peripheral = connectedDevices.first(where: { $0.identifier == deviceID }) else { return }
        if let intervals = workoutVariableIntervals, !intervals.isEmpty {
            Task {
                await self.runV4WorkflowVariable(for: peripheral, intervals: intervals)
            }
        } else if workoutDistance != nil || workoutTime != nil || workoutCalories != nil {
            let split = workoutSplitDistance ?? workoutSplitTime ?? workoutSplitCalories
            let workout = (distance: workoutDistance, time: workoutTime, calories: workoutCalories, split: split, rest: workoutRestTime)
            Task {
                await self.runV4Workflow(for: peripheral, workout: workout)
            }
        }
    }
    
    /// TERMINATE コマンドの Extended Frame を構築
    /// Concept2仕様: F1 76 04 13 02 01 02 [CS] F2 → Extended: F0 [Dest][Src] 76 04 13 02 01 02 [CS] F2
    private func buildTerminateExtendedFrame() -> Data? {
        // CSAFE_PM_SET_SCREENSTATE: ScreenType=WORKOUT(01), ScreenValue=TERMINATE(02)
        let payload = Data([0x76, 0x04, 0x13, 0x02, 0x01, 0x02])
        return buildCSAFEFrame(payload: payload)
    }
    
    /// GETSTATUS コマンドの Extended Frame を構築
    /// Standard: F1 80 80 F2 → Extended: F0 [Dest][Src] 80 80 F2
    /// Short command (0x80) の checksum = 0x80
    private func buildGetStatusExtendedFrame() -> Data {
        // CSAFE_GETSTATUS_CMD (0x80) は short command
        let payload = Data([0x80])
        // buildCSAFEFrame を使用して extended frame を構築
        // Checksum = 0x80, byte stuffing 適用
        if let frame = buildCSAFEFrame(payload: payload) {
            return frame
        }
        // Fallback: 手動構築 (buildCSAFEFrame が nil を返すことは通常ない)
        let checksum: UInt8 = 0x80
        let stuffingTarget = Data([0xFD, 0x00, 0x80, checksum])
        let stuffed = byteStuff(stuffingTarget)
        var frame = Data([0xF0])
        frame.append(stuffed)
        frame.append(0xF2)
        return frame
    }
    
    /// v4 ワークフローを使用してワークアウトを開始
    func resetAndStartWorkout(distance: Int? = nil, time: Int? = nil, calories: Int? = nil, split: Int? = nil) {
        print("PM5ManagerVM: Resetting and starting v4 workflow (Immediate transition to dashboard)")
        
        // 1. 即座にダッシュボードへ遷移 / またはポップして戻る
        isSending = true
        if isFromDashboard {
            shouldPopToDashboard = true
        } else {
            showDashboard = true
        }
        workoutDistance = distance
        workoutSplitDistance = distance != nil ? split : nil
        workoutTime = time
        workoutSplitTime = time != nil ? split : nil
        workoutCalories = calories
        workoutSplitCalories = calories != nil ? split : nil
        workoutRestTime = nil
        workoutVariableIntervals = nil
        workoutStartTime = Date()
        initializeAllMetrics()
        
        // 2. 各デバイスに対して独立した v4 ワークフローを並列実行
        activeWorkflowTask?.cancel()
        activeWorkflowTask = Task {
            await withTaskGroup(of: Void.self) { group in
                for device in connectedDevices {
                    group.addTask {
                        await self.runV4Workflow(for: device, workout: (distance: distance, time: time, calories: calories, split: split, rest: nil))
                    }
                }
            }
            guard !Task.isCancelled else { return }
            
            // 全体の完了
            DispatchQueue.main.async {
                self.isSending = false
                self.isSaved = false
                print("PM5ManagerVM: v4 Workflow loop completed for all devices.")
            }
        }
    }
    
    /// 不変インターバルワークアウトを開始
    func resetAndStartIntervalWorkout(distance: Int? = nil, time: Int? = nil, calories: Int? = nil, rest: Int) {
        print("PM5ManagerVM: Resetting and starting Interval workflow")
        
        isSending = true
        if isFromDashboard {
            shouldPopToDashboard = true
        } else {
            showDashboard = true
        }
        workoutDistance = distance
        workoutTime = time
        workoutCalories = calories
        workoutRestTime = rest
        workoutSplitDistance = nil
        workoutSplitTime = nil
        workoutSplitCalories = nil
        workoutVariableIntervals = nil
        workoutStartTime = Date()
        initializeAllMetrics()
        
        activeWorkflowTask?.cancel()
        activeWorkflowTask = Task {
            await withTaskGroup(of: Void.self) { group in
                for device in connectedDevices {
                    group.addTask {
                        await self.runV4Workflow(for: device, workout: (distance: distance, time: time, calories: calories, split: nil, rest: rest))
                    }
                }
            }
            guard !Task.isCancelled else { return }
            
            DispatchQueue.main.async {
                self.isSending = false
                self.isSaved = false
            }
        }
    }
    
    // MARK: - v4 Architecture Core Logic
    
    private func logV4(deviceID: UUID, phase: String, retry: Int, state: String, message: String) {
        let shortID = deviceID.uuidString.prefix(4)
        print("[Device:\(shortID)][Phase:\(phase)][Retry:\(retry)][State:\(state)] \(message)")
    }
    
    /// 特定のデバイスに対して v4 ワークフロー (TERMINATE -> POLL -> CONFIG) を実行
    private func runV4Workflow(for peripheral: CBPeripheral, workout: (distance: Int?, time: Int?, calories: Int?, split: Int?, rest: Int?)) async {
        let deviceID = peripheral.identifier
        guard let metrics = deviceMetrics[deviceID] else { return }
        guard let char = controlCharacteristics[deviceID] else {
            handleV4Failure(deviceID: deviceID, phase: "NO_CONTROL_CHAR")
            return
        }
        
        // PHASE 1: TERMINATE (Extended Frame)
        guard let terminateFrame = buildTerminateExtendedFrame() else {
            handleV4Failure(deviceID: deviceID, phase: "TERMINATE_GEN")
            return
        }
        let terminateCmd = CSAFECommandQueue.Command(peripheral: peripheral, characteristic: char, frame: terminateFrame, label: "TERMINATE")
        
        updatePerDeviceStatus(deviceID, to: .resetting)
        logV4(deviceID: deviceID, phase: "TERMINATE", retry: 0, state: "Start", message: "Sending mandatory reset (extended frame)...")
        
        let successTerminate = await executeWithRetry(command: terminateCmd, phase: "TERMINATE")
        guard !Task.isCancelled else { return }
        if !successTerminate {
            handleV4Failure(deviceID: deviceID, phase: "TERMINATE")
            return
        }
        
        // BLE ACK ≠ PM5内部状態遷移完了。ACK は「packet accepted」を意味するのみ。
        // そのため POLLING で実際の Machine Status を確認する。
        
        // PHASE 2: POLLING (Machine Status による状態同期, Extended Frame)
        updatePerDeviceStatus(deviceID, to: .polling)
        let pollFrame = buildGetStatusExtendedFrame()
        let pollCmd = CSAFECommandQueue.Command(peripheral: peripheral, characteristic: char, frame: pollFrame, label: "POLL_STATUS")
        
        logV4(deviceID: deviceID, phase: "POLLING", retry: 0, state: "Start", message: "Polling Machine Status (v4 State-Aware)...")
        
        let timeoutLimit: TimeInterval = 9.0
        let hardDeadline = Date().addingTimeInterval(20.0)
        var deadline = Date().addingTimeInterval(timeoutLimit)
        var lastObservedState = metrics.machineState
        var isReady = false
        var communicationActive = true
        
        while Date() < deadline && Date() < hardDeadline && !Task.isCancelled {
            do {
                try await commandQueue.writeAsync(command: pollCmd)
                communicationActive = true
                
                // 応答パース待ち (Delegateからの更新を待つ)
                try await Task.sleep(nanoseconds: 20_000_000)
                
                let currentState = metrics.machineState
                let isBusy = metrics.isMachineBusy
                
                if currentState == .ready {
                    isReady = true
                    break
                }
                
                // 1. 状態変化を検知した場合、カウントダウンをリセット
                if currentState != lastObservedState {
                    logV4(deviceID: deviceID, phase: "POLLING", retry: 0, state: "Progress", message: "State changed \(lastObservedState.description) -> \(currentState.description). Extending deadline.")
                    deadline = Date().addingTimeInterval(timeoutLimit)
                    lastObservedState = currentState
                } 
                // 2. 状態変化がなくても、PM5が「忙しい」状態（Busyフラグ or InUse/Finish/Pause）なら期限を延長
                else if isBusy || currentState == .inUse || currentState == .finish || currentState == .pause {
                    // PM5内部で処理が進行中とみなし、タイムアウトを2秒先送り
                    let extensionDate = Date().addingTimeInterval(2.0)
                    if extensionDate > deadline {
                        deadline = extensionDate
                    }
                }
            } catch {
                // BLEレベルの無応答
                communicationActive = false
                logV4(deviceID: deviceID, phase: "POLLING", retry: 0, state: "NoResponse", message: "BLE write failed. Dead limit: \(Int(deadline.timeIntervalSinceNow))s")
            }
            
            // 4Hz polling interval
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        
        if !isReady {
            let reason = communicationActive ? "State stagnation at \(metrics.machineState.description)" : "Communication failure"
            logV4(deviceID: deviceID, phase: "POLLING", retry: 0, state: "Timeout", message: "Failed to reach Ready state. \(reason)")
            handleV4Failure(deviceID: deviceID, phase: "POLLING")
            return
        }
        
        logV4(deviceID: deviceID, phase: "POLLING", retry: 0, state: "Ready", message: "Synchronized. Proceeding to CONFIG.")
        
        // PHASE 3: CONFIG
        updatePerDeviceStatus(deviceID, to: .configuring)
        let configPayload: Data
        
        if let rest = workout.rest {
            // Interval Workout
            configPayload = generateIntervalWorkoutCommand(distanceMeters: workout.distance, timeSeconds: workout.time, calories: workout.calories, restSeconds: rest)
        } else if let dist = workout.distance {
            configPayload = generateWorkoutCommand(distanceMeters: dist, splitMeters: workout.split)
        } else if let time = workout.time {
            configPayload = generateWorkoutCommand(timeSeconds: time, splitSeconds: workout.split)
        } else if let cals = workout.calories {
            configPayload = generateWorkoutCommand(calories: cals, splitCalories: workout.split)
        } else {
            return
        }
        
        guard let configFrame = buildCSAFEFrame(payload: configPayload, startFlag: 0xF0) else {
            handleV4Failure(deviceID: deviceID, phase: "CONFIG_GEN")
            return
        }
        
        let configCmd = CSAFECommandQueue.Command(peripheral: peripheral, characteristic: char, frame: configFrame, label: "CONFIG")
        
        let successConfig = await executeWithRetry(command: configCmd, phase: "CONFIG")
        if successConfig {
            updatePerDeviceStatus(deviceID, to: .ready)
            logV4(deviceID: deviceID, phase: "WORKFLOW", retry: 0, state: "Success", message: "Ready to row.")
        } else {
            handleV4Failure(deviceID: deviceID, phase: "CONFIG")
        }
    }
    
    /// 指数バックオフ付きリトライ実行
    private func executeWithRetry(command: CSAFECommandQueue.Command, phase: String) async -> Bool {
        let deviceID = command.peripheral.identifier
        let maxRetries = 2
        
        for attempt in 0...maxRetries {
            if attempt > 0 {
                // 指数バックオフ: 100ms, 200ms
                let backoffMs = pow(2.0, Double(attempt - 1)) * 100
                logV4(deviceID: deviceID, phase: phase, retry: attempt, state: "Backoff", message: "Waiting \(Int(backoffMs))ms...")
                try? await Task.sleep(nanoseconds: UInt64(backoffMs * 1_000_000))
            }
            
            do {
                try await commandQueue.writeAsync(command: command)
                return true
            } catch {
                logV4(deviceID: deviceID, phase: phase, retry: attempt, state: "Error", message: "Write failed: \(error.localizedDescription)")
            }
        }
        return false
    }
    
    private func updatePerDeviceStatus(_ deviceID: UUID, to status: PM5DeviceMetrics.ConfigStatus) {
        DispatchQueue.main.async {
            self.deviceMetrics[deviceID]?.configStatus = status
        }
    }
    
    private func handleV4Failure(deviceID: UUID, phase: String) {
        logV4(deviceID: deviceID, phase: phase, retry: 0, state: "Failed", message: "Marking as Degraded.")
        DispatchQueue.main.async {
            self.deviceMetrics[deviceID]?.configStatus = .degraded("Failed at \(phase)")
        }
    }
    
    /// 全デバイスの記録を保存
    func saveAllRecords(recordManager: RecordManager) {
        print("PM5ManagerVM: Saving records for all connected devices")
        let sessionId = UUID() // Group all these records under one session
        let saveZero = SettingsManager.shared.settings.saveZeroRecordPM5s
        
        var savedRecords: [RowingRecord] = []
        
        // 接続デバイス番号順（#1, #2, ...）で保存し、順次AirDrop共有の順序を安定させる
        let orderedMetrics: [PM5DeviceMetrics] = sortedConnectedDevices.compactMap { deviceMetrics[$0.identifier] }
            + deviceMetrics.values.filter { m in !sortedConnectedDevices.contains(where: { $0.identifier == m.id }) }

        for metrics in orderedMetrics {
            if saveZero || metrics.distance > 0 || metrics.elapsedTime > 0 {
                let recordDate: Date = workoutStartTime ?? Date()
                let recordDuration: TimeInterval = metrics.elapsedTime
                let recordDistance: Double = metrics.distance
                
                let validSPMs = metrics.workoutDataPoints.map(\.spm).filter { $0 > 0 }
                let recordSPM: Int = !validSPMs.isEmpty
                    ? Int(round(Double(validSPMs.reduce(0, +)) / Double(validSPMs.count)))
                    : metrics.strokeRate
                
                let recordSpeed: Double = recordDuration > 0 ? (recordDistance / recordDuration) * 3.6 : 0.0
                
                let validPaces = metrics.workoutDataPoints.map(\.pace).filter { $0 > 0 }
                let recordPace: TimeInterval
                if recordDistance > 0 && recordDuration > 0 {
                    recordPace = (recordDuration / recordDistance) * 500.0
                } else if !validPaces.isEmpty {
                    recordPace = validPaces.reduce(0.0, +) / Double(validPaces.count)
                } else {
                    recordPace = metrics.pace500m
                }
                
                let validPowers = metrics.workoutDataPoints.map(\.power).filter { $0 > 0 }
                let computedWatt: Int
                if metrics.averagePower > 0 {
                    computedWatt = metrics.averagePower
                } else if !validPowers.isEmpty {
                    computedWatt = Int(round(Double(validPowers.reduce(0, +)) / Double(validPowers.count)))
                } else {
                    computedWatt = metrics.power
                }
                let recordPower: Int? = computedWatt > 0 ? computedWatt : nil
                
                let isIntervalSession = workoutRestTime != nil || workoutVariableIntervals != nil
                let recordType: String = isIntervalSession
                    ? "interval"
                    : (workoutDistance != nil ? "distance" : (workoutTime != nil ? "time" : (workoutCalories != nil ? "calories" : "justRow")))
                let recordNotes: String = "Indoor Workout (Manager Mode) - \(metrics.name)"
                var recordTags: [String] = ["ManagerMode", "Indoor"]
                if !recordTags.contains(recordType) {
                    recordTags.append(recordType)
                }
                
                // Serial Number & Custom Name (UUIDキー優先、旧BLE名フォールバック)
                let customName = deviceCustomNames[metrics.id.uuidString]
                    ?? deviceCustomNames[metrics.name]
                    ?? metrics.name
                
                let validHRs = metrics.workoutDataPoints.compactMap(\.heartRate).filter { (1..<255).contains($0) }
                let avgHR: Int? = {
                    if !validHRs.isEmpty {
                        return Int(round(Double(validHRs.reduce(0, +)) / Double(validHRs.count)))
                    }
                    return (1..<255).contains(metrics.heartRate) ? metrics.heartRate : nil
                }()
                let maxHR: Int? = validHRs.max() ?? avgHR
                let recordCalories: Int? = metrics.calories > 0 ? Int(metrics.calories.rounded()) : nil

                var record = RowingRecord(
                    id: UUID(),
                    date: recordDate,
                    duration: recordDuration,
                    distance: recordDistance,
                    averageSPM: recordSPM,
                    averageSpeed: recordSpeed,
                    averagePace: recordPace,
                    startLocation: nil,
                    endLocation: nil,
                    notes: "\(recordNotes) | Type: \(recordType)",
                    tags: recordTags,
                    isManagerMode: true,
                    managerSessionId: sessionId,
                    pm5SerialNumber: metrics.name, // Usually PM5 XXXX
                    pm5CustomName: customName,
                    averageWatt: recordPower,
                    calories: recordCalories,
                    averageHeartRate: avgHR,
                    maxHeartRate: maxHR,
                    dataPoints: metrics.workoutDataPoints
                )
                let derivedSplits = WorkoutPayloadBuilder.deriveSplits(from: record)
                if !derivedSplits.isEmpty {
                    record.splits = derivedSplits
                }
                recordManager.addRecord(record)
                savedRecords.append(record)
            }
        }
        lastSavedRecords = savedRecords
        isSaved = true
    }
}

// MARK: - CBCentralManagerDelegate
@MainActor extension PM5ManagerViewModel: @preconcurrency CBCentralManagerDelegate {
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        isBluetoothPoweredOn = (central.state == .poweredOn)
        print("PM5ManagerVM: Bluetooth状態 → \(central.state.rawValue)")
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = peripheral.name ?? ""
        guard name.contains("PM5") else { return }
        
        // 重複チェック
        if !discoveredDevices.contains(where: { $0.identifier == peripheral.identifier }) {
            discoveredDevices.append(peripheral)
            print("PM5ManagerVM: PM5検出 → \(name)")
        }
    }
    
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        print("PM5ManagerVM: 接続成功 → \(peripheral.name ?? "Unknown")")
        
        connectingDeviceIDs.remove(peripheral.identifier)
        
        // 切断状態から復帰
        disconnectedDeviceIDs.remove(peripheral.identifier)
        
        // メトリクスの接続状態を更新
        deviceMetrics[peripheral.identifier]?.isConnected = true
        
        // 接続済みリストに追加（重複防止）
        if !connectedDevices.contains(where: { $0.identifier == peripheral.identifier }) {
            // 番号が未割り当てなら自動付与
            if deviceNumbers[peripheral.identifier] == nil {
                let nextNumber = (deviceNumbers.values.max() ?? 0) + 1
                deviceNumbers[peripheral.identifier] = nextNumber
            }
            connectedDevices.append(peripheral)
        }
        
        // サービス検出（Control + Data + HeartRate）
        peripheral.delegate = self
        peripheral.discoverServices([C2_DEVICE_CONTROL_SERVICE, C2_SERVICE_UUID, HR_SERVICE_UUID])
    }
    
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        print("PM5ManagerVM: 接続失敗 → \(peripheral.name ?? "Unknown"): \(error?.localizedDescription ?? "")")
        
        connectingDeviceIDs.remove(peripheral.identifier)
        errorMessage = "\(peripheral.name ?? "Unknown") への接続に失敗しました"
        
        // 3秒後にエラーメッセージをクリア
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            self?.errorMessage = nil
        }
    }
    
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        print("PM5ManagerVM: 切断検出 → \(peripheral.name ?? "Unknown")")
        
        // リストから消さずに切断状態としてマーク
        disconnectedDeviceIDs.insert(peripheral.identifier)
        controlCharacteristics.removeValue(forKey: peripheral.identifier)
        sampleRateCharacteristics.removeValue(forKey: peripheral.identifier)
        
        // メトリクスの接続状態を更新
        deviceMetrics[peripheral.identifier]?.isConnected = false
        // 意図的削除・自動再接続のいずれでも保留中Continuationと劣化状態をクリアする
        commandQueue.removeDevice(for: peripheral.identifier)
        
        // 意図的な削除でなければ自動再接続を試行
        if !ignoredDeviceIDs.contains(peripheral.identifier) {
            centralManager.connect(peripheral, options: nil)
            print("PM5ManagerVM: 自動再接続試行 → \(peripheral.name ?? "Unknown")")
        } else {
            print("PM5ManagerVM: 意図的な削除のため自動再接続をスキップ → \(peripheral.name ?? "Unknown")")
        }
    }
}

// MARK: - CBPeripheralDelegate
@MainActor extension PM5ManagerViewModel: @preconcurrency CBPeripheralDelegate {
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services {
            if service.uuid == C2_DEVICE_CONTROL_SERVICE {
                peripheral.discoverCharacteristics([C2_CHAR_CONTROL_POINT, C2_CHAR_DATA_POINT], for: service)
            }
            if service.uuid == C2_SERVICE_UUID {
                peripheral.discoverCharacteristics(
                    [C2_CHAR_GENERAL_STATUS, C2_CHAR_ROWING_STATUS_0x32, C2_CHAR_STROKE_DATA, C2_CHAR_POWER_DATA, C2_CHAR_ADDITIONAL_STROKE_DATA_0x36, C2_CHAR_END_OF_WORKOUT, C2_CHAR_ROWING_STATUS_SAMPLE_RATE],
                    for: service
                )
            }
            if service.uuid == HR_SERVICE_UUID {
                peripheral.discoverCharacteristics([HR_CHAR_MEASUREMENT], for: service)
                print("PM5ManagerVM: HeartRate Service発見 → \(peripheral.name ?? "Unknown")")
            }
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics {
            if characteristic.uuid == C2_CHAR_CONTROL_POINT {
                controlCharacteristics[peripheral.identifier] = characteristic
                print("PM5ManagerVM: Control Point発見 → \(peripheral.name ?? "Unknown")")
            }
            if characteristic.uuid == C2_CHAR_DATA_POINT {
                peripheral.setNotifyValue(true, for: characteristic)
                print("PM5ManagerVM: Data Point発見 & Notify購読開始 → \(peripheral.name ?? "Unknown")")
            }
            // データ監視用: Notify購読
            if [C2_CHAR_GENERAL_STATUS, C2_CHAR_ROWING_STATUS_0x32, C2_CHAR_STROKE_DATA, C2_CHAR_POWER_DATA, C2_CHAR_ADDITIONAL_STROKE_DATA_0x36].contains(characteristic.uuid) {
                peripheral.setNotifyValue(true, for: characteristic)
                print("PM5ManagerVM: Notify購読開始 → \(characteristic.uuid.uuidString.prefix(8)) on \(peripheral.name ?? "Unknown")")
            }
            if characteristic.uuid == C2_CHAR_ROWING_STATUS_SAMPLE_RATE {
                sampleRateCharacteristics[peripheral.identifier] = characteristic
                let val = sampleRateValue(for: retrievalSpeedHz)
                peripheral.writeValue(Data([val]), for: characteristic, type: .withResponse)
                print("PM5ManagerVM: Sample Rate発見 & 設定適用 (\(retrievalSpeedHz)Hz, 値: \(val)) → \(peripheral.name ?? "Unknown")")
            }
            if characteristic.uuid == HR_CHAR_MEASUREMENT {
                peripheral.setNotifyValue(true, for: characteristic)
                print("PM5ManagerVM: HeartRate Measurement発見 & Notify購読開始 → \(peripheral.name ?? "Unknown")")
            }
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value, !data.isEmpty else { return }
        
        let deviceID = peripheral.identifier
        
        // メトリクスオブジェクトがなければ同期作成 (M-9)
        if deviceMetrics[deviceID] == nil {
            self.deviceMetrics[deviceID] = PM5DeviceMetrics(id: deviceID, name: peripheral.name ?? "Unknown PM5")
        }
        
        if characteristic.uuid == C2_CHAR_GENERAL_STATUS {
            parseManagerGeneralStatus(data, for: deviceID)
        } else if characteristic.uuid == C2_CHAR_ROWING_STATUS_0x32 {
            parseManagerRowingStatus0x32(data, for: deviceID)
        } else if characteristic.uuid == C2_CHAR_STROKE_DATA {
            parseManagerStrokeData(data, for: deviceID)
        } else if characteristic.uuid == C2_CHAR_POWER_DATA {
            parseManagerPowerData(data, for: deviceID)
        } else if characteristic.uuid == C2_CHAR_DATA_POINT {
            parseManagerDataPoint(data, for: deviceID)
        } else if characteristic.uuid == C2_CHAR_ADDITIONAL_STROKE_DATA_0x36 {
            parseManagerStrokeData0x36(data, for: deviceID)
        } else if characteristic.uuid == HR_CHAR_MEASUREMENT {
            parseHeartRate(data, for: deviceID)
        }
    }
    
    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error = error {
            print("PM5ManagerVM: Notify設定エラー \(characteristic.uuid): \(error.localizedDescription)")
            return
        }
        print("PM5ManagerVM: Notify状態更新 \(characteristic.uuid.uuidString.prefix(8)): \(characteristic.isNotifying) on \(peripheral.name ?? "Unknown")")
    }
    
    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        // CSAFE Control Point (0x0021) への書き込み完了のみコマンドキューに通知する
        // 0x0034 (Sample Rate) 等の書き込み完了でCSAFEの待機を誤解除しないようにする
        guard characteristic.uuid == C2_CHAR_CONTROL_POINT else { return }
        commandQueue.handleWriteComplete(for: peripheral, error: error)
    }
}

// MARK: - BLE Data Parsing (per-device)
extension PM5ManagerViewModel {
    
    
    /// General Status (0x31): 距離と経過時間をパース（インターバル累積・レスト制御含む）
    private func parseManagerGeneralStatus(_ data: Data, for deviceID: UUID) {
        guard data.count >= 6 else { return }
        
        // 経過時間: byte[0-2], Little Endian, 0.01秒単位
        let timeVal = UInt32(data[0]) | (UInt32(data[1]) << 8) | (UInt32(data[2]) << 16)
        let timeSec = Double(timeVal) * 0.01
        
        // 距離: byte[3-5], Little Endian, 0.1m単位
        let distRaw = UInt32(data[3]) | (UInt32(data[4]) << 8) | (UInt32(data[5]) << 16)
        let distMeters = Double(distRaw) * 0.1
        
        let intervalTypeByte: UInt8? = data.count >= 8 ? data[7] : nil
        let workoutStateByte: UInt8? = data.count >= 9 ? data[8] : nil
        let rowingStateByte: UInt8? = data.count >= 10 ? data[9] : nil
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let metrics = self.deviceMetrics[deviceID] else { return }
            
            let prevDistance = metrics.distance
            let prevElapsedTime = metrics.elapsedTime
            let prevMachineState = metrics.machineState

            if let it = intervalTypeByte { metrics.intervalType = it }
            if let rs = rowingStateByte { metrics.rowingState = rs }
            if let ws = workoutStateByte { metrics.workoutState = ws }
            
            let ws = workoutStateByte ?? metrics.workoutState
            let isWorkState = [1, 4, 5].contains(ws)
            let isRestState = [3, 6, 7, 8, 9].contains(ws)
            let isEndState = [10, 11, 12].contains(ws)

            // ワークアウト送信・リセット処理中に旧ワークアウトの通知で数値が再汚染されるのを防ぐ
            switch metrics.configStatus {
            case .resetting, .polling, .configuring:
                return
            default:
                break
            }

            let isIntervalMode = self.workoutRestTime != nil
                || self.workoutVariableIntervals != nil
                || metrics.intervalType != 255
                || (ws >= 3 && ws <= 9)
                || metrics.completedIntervalCount > 0
            
            if isWorkState {
                metrics.machineState = .inUse
                if isIntervalMode {
                    // 前インターバルの完了を検出し累積加算（レストを挟まず次ワークに遷移した場合も補完）
                    if metrics.isInWorkInterval &&
                        (timeSec + 0.5 < metrics.currentIntervalWorkTime || distMeters + 1.0 < metrics.currentIntervalWorkDistance) {
                        metrics.accumulatedWorkTime += metrics.currentIntervalWorkTime
                        metrics.accumulatedWorkDistance += metrics.currentIntervalWorkDistance
                        metrics.completedIntervalCount += 1
                        metrics.intervalStartCalories = metrics.calories
                    } else if !metrics.isInWorkInterval {
                        metrics.intervalStartCalories = metrics.calories
                    }
                    metrics.isInWorkInterval = true
                    metrics.currentIntervalWorkTime = timeSec
                    metrics.currentIntervalWorkDistance = distMeters
                    metrics.elapsedTime = metrics.accumulatedWorkTime + timeSec
                    metrics.distance = metrics.accumulatedWorkDistance + distMeters
                } else {
                    if !metrics.isInWorkInterval {
                        metrics.intervalStartCalories = metrics.calories
                    }
                    metrics.isInWorkInterval = true
                    metrics.currentIntervalWorkTime = timeSec
                    metrics.currentIntervalWorkDistance = distMeters
                    metrics.elapsedTime = timeSec
                    metrics.distance = distMeters
                }
            } else if isRestState {
                if metrics.isInWorkInterval {
                    let isTransitionToRest = (ws == 8 || ws == 9)
                    let finalWorkTime = isTransitionToRest ? max(metrics.currentIntervalWorkTime, timeSec) : metrics.currentIntervalWorkTime
                    let finalWorkDist = isTransitionToRest ? max(metrics.currentIntervalWorkDistance, distMeters) : metrics.currentIntervalWorkDistance
                    metrics.accumulatedWorkTime += finalWorkTime
                    metrics.accumulatedWorkDistance += finalWorkDist
                    metrics.currentIntervalWorkTime = 0
                    metrics.currentIntervalWorkDistance = 0
                    metrics.isInWorkInterval = false
                    metrics.completedIntervalCount += 1
                    self.appendBoundaryDataPointIfNeeded(metrics: metrics)
                }
                if isIntervalMode {
                    metrics.elapsedTime = metrics.accumulatedWorkTime
                    metrics.distance = metrics.accumulatedWorkDistance
                }
                metrics.strokeRate = 0
                metrics.power = 0
                metrics.pace500m = 0
            } else if isEndState {
                metrics.machineState = .finish
                if metrics.isInWorkInterval {
                    if isIntervalMode {
                        // 最終ワーク区間の終了直前に0へ戻るPM5通知に備え、最後の有効値を加算
                        let finalWorkTime = max(metrics.currentIntervalWorkTime, timeSec)
                        let finalWorkDist = max(metrics.currentIntervalWorkDistance, distMeters)
                        metrics.accumulatedWorkTime += finalWorkTime
                        metrics.accumulatedWorkDistance += finalWorkDist
                        metrics.elapsedTime = metrics.accumulatedWorkTime
                        metrics.distance = metrics.accumulatedWorkDistance
                        metrics.completedIntervalCount += 1
                    } else {
                        metrics.elapsedTime = max(metrics.elapsedTime, timeSec)
                        metrics.distance = max(metrics.distance, distMeters)
                    }
                    metrics.currentIntervalWorkTime = 0
                    metrics.currentIntervalWorkDistance = 0
                    metrics.isInWorkInterval = false
                    self.appendBoundaryDataPointIfNeeded(metrics: metrics)
                }
                metrics.strokeRate = 0
                metrics.power = 0
            } else {
                // WaitToBegin(0), CountdownPause(2), Rearm(13) 等
                if timeSec == 0 && distMeters == 0 {
                    metrics.elapsedTime = 0
                    metrics.distance = 0
                    metrics.currentIntervalWorkTime = 0
                    metrics.currentIntervalWorkDistance = 0
                    metrics.accumulatedWorkTime = 0
                    metrics.accumulatedWorkDistance = 0
                    metrics.intervalStartCalories = 0
                    metrics.completedIntervalCount = 0
                    metrics.isInWorkInterval = false
                } else if !isIntervalMode {
                    metrics.elapsedTime = timeSec
                    metrics.distance = distMeters
                }
                metrics.strokeRate = 0
                metrics.power = 0
            }
            
            // 予測完了時間の計算（距離ワークアウトかつワーク中のみ）
            if isWorkState, let targetDist = self.workoutDistance, metrics.pace500m > 0 {
                let currentDist = isIntervalMode ? metrics.currentIntervalWorkDistance : metrics.distance
                let currentBaseTime = isIntervalMode ? metrics.currentIntervalWorkTime : metrics.elapsedTime
                let remaining = max(Double(targetDist) - currentDist, 0)
                let predictedExtra = remaining * (metrics.pace500m / 500.0)
                metrics.predictedFinishTime = currentBaseTime + predictedExtra
            } else {
                metrics.predictedFinishTime = 0
            }
            
            // ManagerRaceView 等の距離ランキング再評価が必要な変化時のみ親VMに通知する (M-9)
            if metrics.distance != prevDistance || metrics.elapsedTime != prevElapsedTime || metrics.machineState != prevMachineState {
                self.objectWillChange.send()
            }
        }
    }
    
    private func appendBoundaryDataPointIfNeeded(metrics: PM5DeviceMetrics) {
        guard metrics.elapsedTime > 0 || metrics.distance > 0 else { return }
        guard metrics.elapsedTime > metrics.lastRecordedTimeOffset || metrics.distance > metrics.lastRecordedDistance else { return }
        metrics.lastRecordedTimeOffset = metrics.elapsedTime
        metrics.lastRecordedDistance = metrics.distance
        let validHR: Int? = (metrics.heartRate >= 1 && metrics.heartRate < 255) ? metrics.heartRate : nil
        metrics.workoutDataPoints.append(
            WorkoutDataPoint(
                timeOffset: metrics.elapsedTime,
                pace: metrics.pace500m,
                spm: metrics.strokeRate,
                power: metrics.power,
                distance: metrics.distance,
                heartRate: validHR
            )
        )
    }
    
    /// Rowing Status (0x32): レート(SPM)をパース（byte 5）, 心拍(byte 6), ペース(byte[7-8])
    private func parseManagerRowingStatus0x32(_ data: Data, for deviceID: UUID) {
        // User formula: ((Byte 8 * 256) + Byte 7) / 100
        guard data.count >= 9 else { return }
        let rate = Int(data[5])
        let hr = Int(data[6])
        let paceRaw = UInt16(data[7]) | (UInt16(data[8]) << 8)
        let paceSec = Double(paceRaw) / 100.0
        
        DispatchQueue.main.async { [weak self] in
            guard let metrics = self?.deviceMetrics[deviceID] else { return }
            if (1..<255).contains(hr) {
                metrics.heartRate = hr
                metrics.lastHeartRateAt = Date()
            } else if let lastHR = metrics.lastHeartRateAt, Date().timeIntervalSince(lastHR) > 6.0 {
                metrics.heartRate = 0
            } else if metrics.lastHeartRateAt == nil {
                metrics.heartRate = 0
            }

            let isInactive = Self.inactiveOrRestWorkoutStates.contains(metrics.workoutState)
                || metrics.machineState == .pause
                || metrics.machineState == .finish
            
            if isInactive {
                metrics.strokeRate = 0
                metrics.power = 0
                metrics.pace500m = 0.0
            } else {
                metrics.strokeRate = rate
                if rate > 0 {
                    metrics.lastActiveStrokeAt = Date()
                } else {
                    metrics.power = 0
                }
                metrics.pace500m = paceRaw > 0 ? paceSec : 0.0
            }
        }
    }

    /// Stroke Data (0x35): 生データを保持（デバッグ用）
    private func parseManagerStrokeData(_ data: Data, for deviceID: UUID) {
        let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        DispatchQueue.main.async { [weak self] in
            guard let metrics = self?.deviceMetrics[deviceID] else { return }
            metrics.lastStrokeDataBytes = hex
        }
    }

    /// Additional Stroke Data (0x36): ワット数と精密ペースをパース
    private func parseManagerStrokeData0x36(_ data: Data, for deviceID: UUID) {
        // Target: byte[3-4] for Watts (Little Endian)
        guard data.count >= 5 else { return }
        
        let wattsRaw = UInt16(data[3]) | (UInt16(data[4]) << 8)
        let watts = Int(wattsRaw)
        
        DispatchQueue.main.async { [weak self] in
            guard let metrics = self?.deviceMetrics[deviceID] else { return }
            let isInactive = Self.inactiveOrRestWorkoutStates.contains(metrics.workoutState)
                || metrics.machineState == .pause
                || metrics.machineState == .finish
            if isInactive {
                metrics.power = 0
            } else {
                metrics.power = watts
                if watts > 0 {
                    metrics.lastActiveStrokeAt = Date()
                }
            }
        }
    }
    
    /// Power Data (0x33): 平均ワット数・カロリーなどをパース
    private func parseManagerPowerData(_ data: Data, for deviceID: UUID) {
        // Extra Status 2: avgPower is byte 4-5, totalCalories is byte 6-7
        guard data.count >= 8 else { return }
        
        let avgPowerRaw = UInt16(data[4]) | (UInt16(data[5]) << 8)
        let totalCalRaw = UInt16(data[6]) | (UInt16(data[7]) << 8)
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let metrics = self.deviceMetrics[deviceID] else { return }
            metrics.averagePower = Int(avgPowerRaw)
            metrics.calories = Double(totalCalRaw)
            if metrics.calories < metrics.intervalStartCalories {
                metrics.intervalStartCalories = metrics.calories
            }
        }
    }
    
    /// Data Point (0x22): CSAFE 応答をパースして Machine Status を更新
    /// v4: Extended frame response と byte stuffing (0xF3) に対応
    private func parseManagerDataPoint(_ data: Data, for deviceID: UUID) {
        guard !data.isEmpty else { return }
        
        let rawBytes = [UInt8](data)
        var unstuffed: [UInt8] = []
        var i = 0
        while i < rawBytes.count {
            let b = rawBytes[i]
            if b == 0xF3 && i + 1 < rawBytes.count {
                unstuffed.append(0xF0 | rawBytes[i + 1])
                i += 2
            } else {
                unstuffed.append(b)
                i += 1
            }
        }
        guard !unstuffed.isEmpty else { return }
        
        let statusByte: UInt8
        if unstuffed[0] == 0xF0 && unstuffed.count >= 4 {
            // Extended frame response: F0 [Src] [Dest] [Status] ...
            statusByte = unstuffed[3]
        } else if unstuffed[0] == 0xF1 && unstuffed.count >= 2 {
            // Standard frame response: F1 [Status] ...
            statusByte = unstuffed[1]
        } else {
            // Raw frame contents (BLE stack がフレーミングを除去済み)
            statusByte = unstuffed[0]
        }
        
        let stateValue = statusByte & 0x0F
        let busyFlag = (statusByte & 0x20) != 0
        
        if let state = PM5DeviceMetrics.PM5MachineState(rawValue: stateValue) {
            DispatchQueue.main.async { [weak self] in
                if let metrics = self?.deviceMetrics[deviceID] {
                    metrics.machineState = state
                    metrics.isMachineBusy = busyFlag
                }
            }
        }
    }
}

// MARK: - Heart Rate Parsing
extension PM5ManagerViewModel {
    
    /// Heart Rate Measurement (0x2A37) をパースして heartRate を更新
    /// BLE仕様: Flags byte(bit0=0 → 8bit HR, bit0=1 → 16bit HR)
    private func parseHeartRate(_ data: Data, for deviceID: UUID) {
        guard let bpm = HeartRateSensorManager.parseHeartRateMeasurement(data) else { return }
        
        DispatchQueue.main.async { [weak self] in
            guard let metrics = self?.deviceMetrics[deviceID] else { return }
            metrics.heartRate = bpm
            metrics.lastHeartRateAt = Date()
        }
    }
}
