import Foundation
import Security

enum KeychainHelper {
    private static let service = "aho-project.RowPilot.auth"

    static func save(key: String, value: String) {
        _ = saveSynchronizableIfAbsent(key: key, value: value, overwriteExisting: true)
    }

    /// iCloud同期Keychainに既存値がある場合は上書きせず既存値を返す（2台目端末での未同期上書きを防止）
    @discardableResult
    static func saveSynchronizableIfAbsent(key: String, value: String, overwriteExisting: Bool = false) -> String {
        guard let data = value.data(using: .utf8) else { return value }

        if !overwriteExisting, let existingSynced = readSynchronizable(key: key), !existingSynced.isEmpty {
            saveLocalOnly(key: key, value: existingSynced)
            return existingSynced
        }

        let syncQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrSynchronizable as String: kCFBooleanTrue as Any
        ]
        if overwriteExisting {
            SecItemDelete(syncQuery as CFDictionary)
        }

        var syncAdd = syncQuery
        syncAdd[kSecValueData as String] = data
        syncAdd[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let syncStatus = SecItemAdd(syncAdd as CFDictionary, nil)

        var resolvedValue = value
        if !overwriteExisting && syncStatus == errSecDuplicateItem,
           let existingSynced = readSynchronizable(key: key), !existingSynced.isEmpty {
            resolvedValue = existingSynced
        }

        saveLocalOnly(key: key, value: resolvedValue)

        if syncStatus != errSecSuccess && syncStatus != errSecDuplicateItem {
            print("[KeychainHelper] Save warning for \(key): sync=\(syncStatus)")
        }
        return resolvedValue
    }

    static func saveLocalOnly(key: String, value: String) {
        guard let data = value.data(using: .utf8) else { return }
        let localQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any
        ]
        SecItemDelete(localQuery as CFDictionary)

        var localAdd = localQuery
        localAdd[kSecValueData as String] = data
        localAdd[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let localStatus = SecItemAdd(localAdd as CFDictionary, nil)
        if localStatus != errSecSuccess {
            print("[KeychainHelper] Local save warning for \(key): local=\(localStatus)")
        }
    }

    static func readSynchronizable(key: String) -> String? {
        return readSingle(key: key, synchronizable: kCFBooleanTrue)
    }

    static func readLocalOnly(key: String) -> String? {
        return readSingle(key: key, synchronizable: kCFBooleanFalse)
    }

    static func read(key: String) -> String? {
        // 1. iCloud同期Keychainを優先して参照
        if let synced = readSingle(key: key, synchronizable: kCFBooleanTrue) {
            return synced
        }
        // 2. ローカルKeychainを参照
        return readSingle(key: key, synchronizable: kCFBooleanFalse)
    }

    static func delete(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny
        ]
        SecItemDelete(query as CFDictionary)
    }

    private static func readSingle(key: String, synchronizable: CFBoolean) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrSynchronizable as String: synchronizable,
            kSecReturnData as String: kCFBooleanTrue as Any,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let string = String(data: data, encoding: .utf8),
              !string.isEmpty else {
            return nil
        }
        return string
    }
}
