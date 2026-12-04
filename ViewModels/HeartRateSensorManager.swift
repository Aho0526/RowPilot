import Foundation
import CoreBluetooth
import Combine

/// 標準BLE心拍センサー (Heart Rate Service 0x180D / 0x2A37) との直接接続・計測を管理するマネージャー
class HeartRateSensorManager: NSObject, ObservableObject {
    static let shared = HeartRateSensorManager()

    static let hrServiceUUID = CBUUID(string: "180D")
    static let hrMeasurementUUID = CBUUID(string: "2A37")
    static let batteryServiceUUID = CBUUID(string: "180F")
    static let batteryLevelUUID = CBUUID(string: "2A19")

    enum ConnectionState: Equatable {
        case disconnected
        case connecting
        case connected
    }

    @Published var isBluetoothPoweredOn: Bool = false
    @Published var isScanning: Bool = false
    @Published var discoveredSensors: [CBPeripheral] = []
    @Published var connectionState: ConnectionState = .disconnected
    @Published var connectedSensorName: String? = nil
    @Published var connectedSensorID: UUID? = nil
    @Published var heartRate: Int = 0
    @Published var batteryLevel: Int? = nil

    private let savedSensorUUIDKey = "RowPilot_SavedHeartRateSensorUUID"
    private let savedSensorNameKey = "RowPilot_SavedHeartRateSensorName"

    private var centralManager: CBCentralManager?
    private var connectedPeripheral: CBPeripheral?
    private var shouldAutoReconnect: Bool = true
    private var lastPacketAt: Date? = nil
    private var scanTimeoutWorkItem: DispatchWorkItem? = nil
    private var watchdogTimer: Timer? = nil

    private enum PendingAction {
        case scan
        case reconnectSaved
    }
    private var pendingAction: PendingAction? = nil

    var savedSensorDisplayName: String? {
        UserDefaults.standard.string(forKey: savedSensorNameKey)
    }

    var hasSavedSensor: Bool {
        UserDefaults.standard.string(forKey: savedSensorUUIDKey) != nil
    }

    private override init() {
        super.init()
        if hasSavedSensor {
            shouldAutoReconnect = true
            pendingAction = .reconnectSaved
            ensureCentralManager()
        }
    }

    deinit {
        watchdogTimer?.invalidate()
        scanTimeoutWorkItem?.cancel()
    }

    private func ensureCentralManager() {
        if centralManager == nil {
            centralManager = CBCentralManager(delegate: self, queue: nil)
        }
    }

    func prepareForUI() {
        ensureCentralManager()
    }

    func startScanning() {
        ensureCentralManager()
        guard let central = centralManager else { return }
        guard central.state == .poweredOn else {
            pendingAction = .scan
            return
        }
        discoveredSensors.removeAll()
        isScanning = true
        central.scanForPeripherals(
            withServices: [Self.hrServiceUUID],
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
        scanTimeoutWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.stopScanning()
        }
        scanTimeoutWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 30.0, execute: work)
    }

    func stopScanning() {
        scanTimeoutWorkItem?.cancel()
        scanTimeoutWorkItem = nil
        if isScanning {
            centralManager?.stopScan()
            isScanning = false
        }
    }

    func connect(to peripheral: CBPeripheral) {
        ensureCentralManager()
        guard let central = centralManager else { return }
        stopScanning()
        shouldAutoReconnect = true
        if let existing = connectedPeripheral, existing.identifier != peripheral.identifier {
            central.cancelPeripheralConnection(existing)
        }
        connectedPeripheral = peripheral
        peripheral.delegate = self
        connectionState = .connecting
        connectedSensorID = peripheral.identifier
        connectedSensorName = peripheral.name ?? savedSensorDisplayName ?? "Heart Rate Sensor"
        central.connect(peripheral, options: nil)
    }

    func reconnectSavedSensorIfAvailable() {
        guard let uuidString = UserDefaults.standard.string(forKey: savedSensorUUIDKey),
              let uuid = UUID(uuidString: uuidString) else {
            return
        }
        ensureCentralManager()
        guard let central = centralManager else { return }
        guard central.state == .poweredOn else {
            pendingAction = .reconnectSaved
            return
        }
        guard connectionState == .disconnected else { return }
        let peripherals = central.retrievePeripherals(withIdentifiers: [uuid])
        if let target = peripherals.first {
            connect(to: target)
        }
    }

    func disconnect(forgetSaved: Bool = false) {
        stopScanning()
        shouldAutoReconnect = !forgetSaved
        if forgetSaved {
            UserDefaults.standard.removeObject(forKey: savedSensorUUIDKey)
            UserDefaults.standard.removeObject(forKey: savedSensorNameKey)
        }
        if let peripheral = connectedPeripheral {
            centralManager?.cancelPeripheralConnection(peripheral)
        }
        resetConnectionState()
    }

    private func resetConnectionState() {
        stopWatchdog()
        connectedPeripheral = nil
        connectionState = .disconnected
        connectedSensorName = nil
        connectedSensorID = nil
        heartRate = 0
        batteryLevel = nil
        lastPacketAt = nil
    }

    private func startWatchdog() {
        stopWatchdog()
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.watchdogTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                if let last = self.lastPacketAt, Date().timeIntervalSince(last) > 8.0, self.heartRate != 0 {
                    DispatchQueue.main.async {
                        self.heartRate = 0
                    }
                }
            }
        }
    }

    private func stopWatchdog() {
        watchdogTimer?.invalidate()
        watchdogTimer = nil
    }

    static func parseHeartRateMeasurement(_ data: Data) -> Int? {
        guard data.count >= 2 else { return nil }
        let flags = data[0]
        let is16Bit = (flags & 0x01) != 0
        let bpm: Int
        if is16Bit {
            guard data.count >= 3 else { return nil }
            bpm = Int(data[1]) | (Int(data[2]) << 8)
        } else {
            bpm = Int(data[1])
        }
        guard bpm >= 1 && bpm < 255 else { return nil }
        return bpm
    }
}

extension HeartRateSensorManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        isBluetoothPoweredOn = (central.state == .poweredOn)
        guard central.state == .poweredOn else {
            if connectionState != .disconnected {
                resetConnectionState()
            }
            return
        }
        if let action = pendingAction {
            pendingAction = nil
            switch action {
            case .scan:
                startScanning()
            case .reconnectSaved:
                reconnectSavedSensorIfAvailable()
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        if !discoveredSensors.contains(where: { $0.identifier == peripheral.identifier }) {
            discoveredSensors.append(peripheral)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connectionState = .connected
        connectedPeripheral = peripheral
        connectedSensorID = peripheral.identifier
        let name = peripheral.name ?? savedSensorDisplayName ?? "Heart Rate Sensor"
        connectedSensorName = name
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: savedSensorUUIDKey)
        UserDefaults.standard.set(name, forKey: savedSensorNameKey)
        startWatchdog()
        peripheral.delegate = self
        peripheral.discoverServices([Self.hrServiceUUID, Self.batteryServiceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        resetConnectionState()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        let shouldRetry = shouldAutoReconnect
        resetConnectionState()
        if shouldRetry {
            central.connect(peripheral, options: nil)
        }
    }
}

extension HeartRateSensorManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services {
            if service.uuid == Self.hrServiceUUID {
                peripheral.discoverCharacteristics([Self.hrMeasurementUUID], for: service)
            } else if service.uuid == Self.batteryServiceUUID {
                peripheral.discoverCharacteristics([Self.batteryLevelUUID], for: service)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics {
            if characteristic.uuid == Self.hrMeasurementUUID {
                peripheral.setNotifyValue(true, for: characteristic)
            } else if characteristic.uuid == Self.batteryLevelUUID {
                peripheral.readValue(for: characteristic)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value, !data.isEmpty else { return }
        if characteristic.uuid == Self.hrMeasurementUUID {
            if let bpm = Self.parseHeartRateMeasurement(data) {
                lastPacketAt = Date()
                if self.heartRate != bpm {
                    self.heartRate = bpm
                }
            }
        } else if characteristic.uuid == Self.batteryLevelUUID, let first = data.first {
            self.batteryLevel = Int(first)
        }
    }
}
