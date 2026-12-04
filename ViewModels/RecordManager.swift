import Foundation
import SwiftUI
import CoreData
import Combine
/// 記録の絞り込み種別
enum RecordFilter: String, CaseIterable {
    case both = "Both"
    case outdoor = "Outdoor"
    case indoor = "Indoor"
    
    var localized: String {
        switch self {
        case .both: return "両方" // Could use LocalizationManager
        case .outdoor: return "屋外"
        case .indoor: return "屋内"
        }
    }
}

/// 練習記録を管理するViewModel (Core Data + CloudKit Version)
class RecordManager: ObservableObject {
    @Published var records: [RowingRecord] = []
    
    private var context: NSManagedObjectContext {
        PersistenceController.shared.container.viewContext
    }
    
    private let legacyRecordsKey = "RowPilotRecords"
    private let externalImportIDsKey = "RowPilot_ExternalImportedRecordIDs"
    private let deletedRecordIDsKey = "RowPilot_DeletedRecordIDs"
    private var cancellables = Set<AnyCancellable>()

    func markAsExternalImport(recordID: UUID) {
        var ids = Set(UserDefaults.standard.stringArray(forKey: externalImportIDsKey) ?? [])
        ids.insert(recordID.uuidString)
        UserDefaults.standard.set(Array(ids), forKey: externalImportIDsKey)
    }

    func isExternalImport(recordID: UUID) -> Bool {
        let ids = UserDefaults.standard.stringArray(forKey: externalImportIDsKey) ?? []
        return ids.contains(recordID.uuidString)
    }

    func removeExternalImportFlag(recordID: UUID) {
        var ids = UserDefaults.standard.stringArray(forKey: externalImportIDsKey) ?? []
        let before = ids.count
        ids.removeAll { $0 == recordID.uuidString }
        if ids.count != before {
            UserDefaults.standard.set(ids, forKey: externalImportIDsKey)
        }
    }

    func markRecordDeleted(recordID: UUID) {
        var ids = UserDefaults.standard.stringArray(forKey: deletedRecordIDsKey) ?? []
        if !ids.contains(recordID.uuidString) {
            ids.append(recordID.uuidString)
            if ids.count > 2000 {
                ids.removeFirst(ids.count - 2000)
            }
            UserDefaults.standard.set(ids, forKey: deletedRecordIDsKey)
        }
    }

    func unmarkRecordDeleted(recordID: UUID) {
        var ids = UserDefaults.standard.stringArray(forKey: deletedRecordIDsKey) ?? []
        let before = ids.count
        ids.removeAll { $0 == recordID.uuidString }
        if ids.count != before {
            UserDefaults.standard.set(ids, forKey: deletedRecordIDsKey)
        }
    }

    func isDeletedTombstone(recordID: UUID) -> Bool {
        let ids = UserDefaults.standard.stringArray(forKey: deletedRecordIDsKey) ?? []
        return ids.contains(recordID.uuidString)
    }
    
    // MARK: - dataPoints JSONファイル管理
    // CoreDataのTransformableでSwift structを保存する際の制限を避けるため、
    // dataPointsはDocuments/DataPoints/配下のJSONファイルで管理する
    var dataPointsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("DataPoints", isDirectory: true)
    }
    
    func dataPointsURL(for id: UUID) -> URL {
        dataPointsDirectory.appendingPathComponent("\(id.uuidString).json")
    }
    
    func saveDataPoints(_ points: [WorkoutDataPoint], for id: UUID) {
        do {
            try FileManager.default.createDirectory(at: dataPointsDirectory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(points)
            try data.write(to: dataPointsURL(for: id))
        } catch {
            print("RecordManager: Failed to save dataPoints: \(error)")
        }
    }
    
    func loadDataPoints(for id: UUID) -> [WorkoutDataPoint]? {
        let url = dataPointsURL(for: id)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([WorkoutDataPoint].self, from: data)
    }
    
    func deleteDataPoints(for id: UUID) {
        try? FileManager.default.removeItem(at: dataPointsURL(for: id))
    }
    
    // MARK: - crewInfo JSONファイル管理
    // dataPointsと同様にDocuments/CrewInfo/配下のJSONファイルで管理する
    var crewInfoDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("CrewInfo", isDirectory: true)
    }
    
    func crewInfoURL(for id: UUID) -> URL {
        crewInfoDirectory.appendingPathComponent("\(id.uuidString).json")
    }
    
    func saveCrewInfo(_ crewInfo: CrewInfo, for id: UUID) {
        do {
            try FileManager.default.createDirectory(at: crewInfoDirectory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(crewInfo)
            try data.write(to: crewInfoURL(for: id))
        } catch {
            print("RecordManager: Failed to save crewInfo: \(error)")
        }
    }
    
    func loadCrewInfo(for id: UUID) -> CrewInfo? {
        let url = crewInfoURL(for: id)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CrewInfo.self, from: data)
    }
    
    func deleteCrewInfo(for id: UUID) {
        try? FileManager.default.removeItem(at: crewInfoURL(for: id))
    }
    
    // MARK: - routePoints JSONファイル管理
    var routePointsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("RoutePoints", isDirectory: true)
    }
    
    func routePointsURL(for id: UUID) -> URL {
        routePointsDirectory.appendingPathComponent("\(id.uuidString).json")
    }
    
    func saveRoutePoints(_ points: [LocationData], for id: UUID) {
        do {
            try FileManager.default.createDirectory(at: routePointsDirectory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(points)
            try data.write(to: routePointsURL(for: id))
        } catch {
            print("RecordManager: Failed to save routePoints: \(error)")
        }
    }
    
    func loadRoutePoints(for id: UUID) -> [LocationData]? {
        let url = routePointsURL(for: id)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([LocationData].self, from: data)
    }
    
    func deleteRoutePoints(for id: UUID) {
        try? FileManager.default.removeItem(at: routePointsURL(for: id))
    }

    // MARK: - workoutMeta JSONファイル管理
    var workoutMetaDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("WorkoutMeta", isDirectory: true)
    }

    func workoutMetaURL(for id: UUID) -> URL {
        workoutMetaDirectory.appendingPathComponent("\(id.uuidString).json")
    }

    func saveWorkoutMeta(_ meta: WorkoutExtendedMeta, for id: UUID) {
        do {
            try FileManager.default.createDirectory(at: workoutMetaDirectory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(meta)
            try data.write(to: workoutMetaURL(for: id), options: .atomic)
        } catch {
            print("RecordManager: Failed to save workoutMeta: \(error)")
        }
    }

    func loadWorkoutMeta(for id: UUID) -> WorkoutExtendedMeta? {
        let url = workoutMetaURL(for: id)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WorkoutExtendedMeta.self, from: data)
    }

    func deleteWorkoutMeta(for id: UUID) {
        try? FileManager.default.removeItem(at: workoutMetaURL(for: id))
    }

    private func applyWorkoutMeta(_ meta: WorkoutExtendedMeta?, to record: inout RowingRecord) {
        guard let meta else { return }
        if record.splits == nil || record.splits?.isEmpty == true {
            record.splits = meta.splits
        }
        if record.weather == nil {
            record.weather = meta.weather
        }
        if record.tide == nil {
            record.tide = meta.tide
        }
        if record.rpe == nil {
            record.rpe = meta.rpe
        }
        if record.weightKg == nil {
            record.weightKg = meta.weightKg
        }
    }
    
    init() {
        // Listen for store reload (iCloud toggle or initial load)
        NotificationCenter.default.publisher(for: .nPersistentStoreChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.handleStoreLoaded()
            }
            .store(in: &cancellables)
            
        // Automatically fetch updates when context changes
        NotificationCenter.default.addObserver(self, selector: #selector(contextObjectsDidChange(_:)), name: .NSManagedObjectContextObjectsDidChange, object: nil)
        
        // If already loaded (unlikely in init but safe)
        if PersistenceController.shared.isStoreLoaded {
            handleStoreLoaded()
        }
    }

    private var isSavingLocally = false
    
    private func handleStoreLoaded() {
        print("RecordManager: Store is ready. Loading records...")
        performMigrationIfNeeded()
        fetchRecords()
    }
    
    @objc private func contextObjectsDidChange(_ notification: Notification) {
        guard let notificationContext = notification.object as? NSManagedObjectContext,
              notificationContext === context,
              !isSavingLocally else { return }
              
        DispatchQueue.main.async {
            self.fetchRecords()
        }
    }
    
    // MARK: - Core Data Operations
    
    func fetchRecords() {
        guard PersistenceController.shared.isStoreLoaded else { return }
        
        let request = NSFetchRequest<NSManagedObject>(entityName: "RowingRecordEntity")
        request.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
        
        do {
            let entities = try context.fetch(request)
            self.records = entities.compactMap { entity -> RowingRecord? in
                guard var record = self.mapEntityToModel(entity) else { return nil }
                // dataPoints と routePoints は詳細画面や共有時に遅延読み込みする (M9)
                record.crewInfo = self.loadCrewInfo(for: record.id)
                self.applyWorkoutMeta(self.loadWorkoutMeta(for: record.id), to: &record)
                return record
            }
        } catch {
            print("Failed to fetch records: \(error)")
        }
    }

    func resolvedRecord(_ record: RowingRecord) -> RowingRecord {
        var resolved = record
        if resolved.dataPoints == nil || resolved.dataPoints?.isEmpty == true {
            resolved.dataPoints = loadDataPoints(for: record.id)
        }
        if resolved.crewInfo == nil {
            resolved.crewInfo = loadCrewInfo(for: record.id)
        }
        if resolved.routePoints == nil || resolved.routePoints?.isEmpty == true {
            resolved.routePoints = loadRoutePoints(for: record.id)
        }
        applyWorkoutMeta(loadWorkoutMeta(for: record.id), to: &resolved)
        return resolved
    }
    
    func addRecord(_ record: RowingRecord, shouldUploadToTeam: Bool = true, syncToICloud: Bool = true) {
        guard PersistenceController.shared.isStoreLoaded else { return }
        
        // dataPointsはJSONファイルで保存
        if let points = record.dataPoints, !points.isEmpty {
            saveDataPoints(points, for: record.id)
        }
        
        // crewInfoはJSONファイルで保存
        if let crewInfo = record.crewInfo {
            saveCrewInfo(crewInfo, for: record.id)
        }
        
        // routePointsはJSONファイルで保存
        if let routePoints = record.routePoints, !routePoints.isEmpty {
            saveRoutePoints(routePoints, for: record.id)
        }

        // workoutMeta (splits / weather / tide / rpe / weightKg) はJSONファイルで保存
        if record.splits != nil || record.weather != nil || record.tide != nil || record.rpe != nil || record.weightKg != nil {
            let meta = WorkoutExtendedMeta(
                splits: record.splits,
                weather: record.weather,
                tide: record.tide,
                rpe: record.rpe,
                weightKg: record.weightKg
            )
            saveWorkoutMeta(meta, for: record.id)
        }
        
        let entity = NSEntityDescription.insertNewObject(forEntityName: "RowingRecordEntity", into: context)
        mapModelToEntity(record, entity: entity)
        saveContext()
        fetchRecords()
        
        // マネージャーの複数台セッション記録および外部インポート記録は自動アップロード対象外にする (C-1, C-2)
        if shouldUploadToTeam && record.managerSessionId == nil && !isExternalImport(recordID: record.id) {
            TeamRecordUploader.shared.uploadIfNeeded(record: record)
        }
        
        // iCloud Driveに.rowpilotファイルとしてアップロード（フルデータ）
        if syncToICloud {
            let recordForCloud = resolvedRecord(record)
            ICloudSyncManager.shared.upload(record: recordForCloud)
        }
    }

    /// iCloud Driveからの自己バックアップ復元専用メソッド (C-1, M-6)
    @discardableResult
    func restoreFromICloud(_ sharedData: SharedWorkoutData) -> Bool {
        guard PersistenceController.shared.isStoreLoaded else { return false }
        let recordId = sharedData.record.id

        // オフライン削除された記録はiCloudから復活させない (M-6)
        if isDeletedTombstone(recordID: recordId) {
            ICloudSyncManager.shared.delete(recordId: recordId)
            return false
        }

        if records.contains(where: { $0.id == recordId }) || recordExists(id: recordId) {
            var updatedAny = false
            if let points = sharedData.dataPoints, !points.isEmpty,
               !FileManager.default.fileExists(atPath: dataPointsURL(for: recordId).path) {
                saveDataPoints(points, for: recordId)
                updatedAny = true
            }
            if let crewInfo = sharedData.crewInfo,
               !FileManager.default.fileExists(atPath: crewInfoURL(for: recordId).path) {
                saveCrewInfo(crewInfo, for: recordId)
                updatedAny = true
            }
            if let routePoints = sharedData.routePoints, !routePoints.isEmpty,
               !FileManager.default.fileExists(atPath: routePointsURL(for: recordId).path) {
                saveRoutePoints(routePoints, for: recordId)
                updatedAny = true
            }
            let src = sharedData.record
            if (src.splits != nil || src.weather != nil || src.tide != nil || src.rpe != nil || src.weightKg != nil),
               !FileManager.default.fileExists(atPath: workoutMetaURL(for: recordId).path) {
                saveWorkoutMeta(
                    WorkoutExtendedMeta(splits: src.splits, weather: src.weather, tide: src.tide, rpe: src.rpe, weightKg: src.weightKg),
                    for: recordId
                )
                updatedAny = true
            }
            if updatedAny {
                fetchRecords()
                return true
            }
            return false
        }

        var record = sharedData.record
        record.dataPoints = sharedData.dataPoints
        record.crewInfo = sharedData.crewInfo
        record.routePoints = sharedData.routePoints
        // managerSessionId / notes は改変せずそのまま復元し、チームへの再アップロードは抑止する (C-1)
        addRecord(record, shouldUploadToTeam: false, syncToICloud: false)
        return true
    }
    
    func deleteAllRecords() {
        guard PersistenceController.shared.isStoreLoaded else { return }
        
        for record in records {
            markRecordDeleted(recordID: record.id)
        }
        UserDefaults.standard.removeObject(forKey: externalImportIDsKey)
        TeamRecordUploader.shared.clearAllPendingAndUploadedCaches()

        let fileManager = FileManager.default
        
        // 1. 各フォルダ配下の全JSONファイルを削除
        for dir in [dataPointsDirectory, crewInfoDirectory, routePointsDirectory, workoutMetaDirectory] {
            if let files = try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
                for file in files {
                    try? fileManager.removeItem(at: file)
                }
            }
        }
        
        // 2. iCloud Driveからも全ファイルを削除
        ICloudSyncManager.shared.deleteAllFromICloud { success in
            print("ICloudSyncManager: deleteAll result: \(success)")
        }
        
        // 3. CoreDataからすべてのエンティティを削除しコンテキストへマージ
        let fetchRequest: NSFetchRequest<NSFetchRequestResult> = NSFetchRequest(entityName: "RowingRecordEntity")
        let deleteRequest = NSBatchDeleteRequest(fetchRequest: fetchRequest)
        deleteRequest.resultType = .resultTypeObjectIDs
        
        do {
            if let result = try context.execute(deleteRequest) as? NSBatchDeleteResult,
               let objectIDs = result.result as? [NSManagedObjectID], !objectIDs.isEmpty {
                NSManagedObjectContext.mergeChanges(
                    fromRemoteContextSave: [NSDeletedObjectsKey: objectIDs],
                    into: [context]
                )
            }
            context.reset()
            fetchRecords() // メモリ上のリストを空にリセット
            print("RecordManager: All records and JSON files deleted successfully.")
        } catch {
            print("RecordManager: Failed to delete all records: \(error)")
        }
    }
    
    func deleteRecord(_ record: RowingRecord) {
        guard PersistenceController.shared.isStoreLoaded else { return }
        
        let wasExternalImport = isExternalImport(recordID: record.id)
        markRecordDeleted(recordID: record.id)
        removeExternalImportFlag(recordID: record.id)

        // JSONファイルも削除
        deleteDataPoints(for: record.id)
        deleteCrewInfo(for: record.id)
        deleteRoutePoints(for: record.id)
        deleteWorkoutMeta(for: record.id)
        
        // iCloud Driveからも削除
        ICloudSyncManager.shared.delete(recordId: record.id)
        // Cloudflare D1 チーム記録からも削除（外部インポート品以外）
        if !wasExternalImport {
            TeamRecordUploader.shared.deleteFromTeam(recordID: record.id)
        }
        
        let request = NSFetchRequest<NSManagedObject>(entityName: "RowingRecordEntity")
        request.predicate = NSPredicate(format: "id == %@", record.id as CVarArg)
        
        do {
            let results = try context.fetch(request)
            for object in results {
                context.delete(object)
            }
            saveContext()
            fetchRecords()
        } catch {
            print("Failed to delete record: \(error)")
        }
    }
    
    func updateRecord(_ id: UUID, notes: String?, tags: [String]?, crewInfo: CrewInfo? = nil) {
        updateRecord(id, notes: notes, tags: tags, crewInfo: crewInfo, rpe: nil, weightKg: nil, updateMetaFields: false)
    }

    func updateRecord(
        _ id: UUID,
        notes: String?,
        tags: [String]?,
        crewInfo: CrewInfo? = nil,
        rpe: Int?,
        weightKg: Double?,
        updateMetaFields: Bool = true
    ) {
        guard PersistenceController.shared.isStoreLoaded else { return }

        let request = NSFetchRequest<NSManagedObject>(entityName: "RowingRecordEntity")
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)

        do {
            let results = try context.fetch(request)
            if let entity = results.first {
                entity.setValue(notes, forKey: "notes")
                entity.setValue(tags, forKey: "tags")
                saveContext()

                // crewInfoはJSONファイルで管理
                if let crewInfo = crewInfo {
                    saveCrewInfo(crewInfo, for: id)
                }

                if updateMetaFields {
                    var meta = loadWorkoutMeta(for: id) ?? WorkoutExtendedMeta(splits: nil, weather: nil, tide: nil, rpe: nil, weightKg: nil)
                    meta.rpe = rpe
                    meta.weightKg = weightKg
                    saveWorkoutMeta(meta, for: id)
                }

                fetchRecords()
                if let updated = self.records.first(where: { $0.id == id }) {
                    let fullUpdated = resolvedRecord(updated)
                    ICloudSyncManager.shared.upload(record: fullUpdated)
                    if fullUpdated.managerSessionId == nil && !isExternalImport(recordID: fullUpdated.id) {
                        TeamRecordUploader.shared.syncUpdatedMetadata(record: fullUpdated)
                    }
                }
            }
        } catch {
            print("Failed to update record: \(error)")
        }
    }

    /// crewInfoのみを更新する専用メソッド
    func updateCrewInfo(for id: UUID, crewInfo: CrewInfo?) {
        if let crewInfo = crewInfo {
            saveCrewInfo(crewInfo, for: id)
        } else {
            deleteCrewInfo(for: id)
        }
        fetchRecords()
        if let updated = self.records.first(where: { $0.id == id }) {
            let fullUpdated = resolvedRecord(updated)
            ICloudSyncManager.shared.upload(record: fullUpdated)
            if fullUpdated.managerSessionId == nil && !isExternalImport(recordID: fullUpdated.id) {
                TeamRecordUploader.shared.syncUpdatedMetadata(record: fullUpdated)
            }
        }
    }
    
    func clearAllRecords() {
        guard PersistenceController.shared.isStoreLoaded else { return }
        
        TeamRecordUploader.shared.clearAllPendingAndUploadedCaches()
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: "RowingRecordEntity")
        let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
        deleteRequest.resultType = .resultTypeObjectIDs
        
        do {
            if let result = try context.execute(deleteRequest) as? NSBatchDeleteResult,
               let objectIDs = result.result as? [NSManagedObjectID], !objectIDs.isEmpty {
                NSManagedObjectContext.mergeChanges(
                    fromRemoteContextSave: [NSDeletedObjectsKey: objectIDs],
                    into: [context]
                )
            }
            context.reset()
            fetchRecords()
        } catch {
            print("Failed to clear records: \(error)")
        }
    }
    
    private func saveContext() {
        if context.hasChanges {
            isSavingLocally = true
            defer { isSavingLocally = false }
            do {
                try context.save()
            } catch {
                print("Error saving Core Data: \(error)")
            }
        }
    }
    
    // MARK: - Mapping
    
    private func mapEntityToModel(_ entity: NSManagedObject) -> RowingRecord? {
        // ... (same as before)
        guard let id = entity.value(forKey: "id") as? UUID,
              let date = entity.value(forKey: "date") as? Date else {
            print("RecordManager: Warning - Skipping invalid record entity (missing ID or Date)")
            return nil
        }
        
        let duration = entity.value(forKey: "duration") as? Double ?? 0
        let distance = entity.value(forKey: "distance") as? Double ?? 0
        let avgSPM = entity.value(forKey: "averageSPM") as? Int ?? 0
        let avgSpeed = entity.value(forKey: "averageSpeed") as? Double ?? 0
        let avgPace = entity.value(forKey: "averagePace") as? Double ?? 0
        let notes = entity.value(forKey: "notes") as? String
        let tags = entity.value(forKey: "tags") as? [String]
        
        var startLoc: LocationData? = nil
        if let sLat = entity.value(forKey: "startLat") as? Double,
           let sLon = entity.value(forKey: "startLon") as? Double, sLat != 0 {
            startLoc = LocationData(latitude: sLat, longitude: sLon)
        }
        
        var endLoc: LocationData? = nil
        if let eLat = entity.value(forKey: "endLat") as? Double,
           let eLon = entity.value(forKey: "endLon") as? Double, eLat != 0 {
            endLoc = LocationData(latitude: eLat, longitude: eLon)
        }
        
        let isManagerMode = entity.value(forKey: "isManagerMode") as? Bool ?? false
        let managerSessionId = entity.value(forKey: "managerSessionId") as? UUID
        let pm5SerialNumber = entity.value(forKey: "pm5SerialNumber") as? String
        let pm5CustomName = entity.value(forKey: "pm5CustomName") as? String
        let rawWatt = entity.value(forKey: "averageWatt") as? Int
        let averageWatt = (rawWatt ?? 0) > 0 ? rawWatt : nil
        let rawCalories = entity.value(forKey: "calories") as? Int
        let calories = (rawCalories ?? 0) > 0 ? rawCalories : nil
        let rawAvgHR = entity.value(forKey: "averageHeartRate") as? Int
        let averageHeartRate = (rawAvgHR ?? 0) > 0 ? rawAvgHR : nil
        let rawMaxHR = entity.value(forKey: "maxHeartRate") as? Int
        let maxHeartRate = (rawMaxHR ?? 0) > 0 ? rawMaxHR : nil
        // dataPointsはJSONファイルから取得 (fetchRecordsで別途ロード)
        
        return RowingRecord(
            id: id,
            date: date,
            duration: duration,
            distance: distance,
            averageSPM: avgSPM,
            averageSpeed: avgSpeed,
            averagePace: avgPace,
            startLocation: startLoc,
            endLocation: endLoc,
            notes: notes,
            tags: tags,
            isManagerMode: isManagerMode,
            managerSessionId: managerSessionId,
            pm5SerialNumber: pm5SerialNumber,
            pm5CustomName: pm5CustomName,
            averageWatt: averageWatt,
            calories: calories,
            averageHeartRate: averageHeartRate,
            maxHeartRate: maxHeartRate,
            dataPoints: nil // fetchRecordsでJSONファイルから注入
        )
    }
    
    private func mapModelToEntity(_ model: RowingRecord, entity: NSManagedObject) {
        entity.setValue(model.id, forKey: "id")
        entity.setValue(model.date, forKey: "date")
        entity.setValue(model.duration, forKey: "duration")
        entity.setValue(model.distance, forKey: "distance")
        entity.setValue(model.averageSPM, forKey: "averageSPM")
        entity.setValue(model.averageSpeed, forKey: "averageSpeed")
        entity.setValue(model.averagePace, forKey: "averagePace")
        entity.setValue(model.notes, forKey: "notes")
        entity.setValue(model.tags, forKey: "tags")
        
        if let start = model.startLocation {
            entity.setValue(start.latitude, forKey: "startLat")
            entity.setValue(start.longitude, forKey: "startLon")
        }
        
        if let end = model.endLocation {
            entity.setValue(end.latitude, forKey: "endLat")
            entity.setValue(end.longitude, forKey: "endLon")
        }
        
        entity.setValue(model.isManagerMode, forKey: "isManagerMode")
        entity.setValue(model.managerSessionId, forKey: "managerSessionId")
        entity.setValue(model.pm5SerialNumber, forKey: "pm5SerialNumber")
        entity.setValue(model.pm5CustomName, forKey: "pm5CustomName")
        entity.setValue(model.averageWatt ?? 0, forKey: "averageWatt")
        entity.setValue(model.calories ?? 0, forKey: "calories")
        entity.setValue(model.averageHeartRate ?? 0, forKey: "averageHeartRate")
        entity.setValue(model.maxHeartRate ?? 0, forKey: "maxHeartRate")
        // dataPointsはCoreDataに保存しない（JSONファイルで管理）
        // entity.setValue(model.dataPoints, forKey: "dataPoints") -- 削除
    }
    
    // MARK: - Migration
    
    private func performMigrationIfNeeded() {
        if let data = UserDefaults.standard.data(forKey: legacyRecordsKey),
           let legacyRecords = try? JSONDecoder().decode([RowingRecord].self, from: data),
           !legacyRecords.isEmpty {
            
            print("Core Data Migration: Found \(legacyRecords.count) legacy records.")
            for record in legacyRecords {
                if !recordExists(id: record.id) {
                    addRecord(record)
                }
            }
            UserDefaults.standard.removeObject(forKey: legacyRecordsKey)
        }
    }
    
    private func recordExists(id: UUID) -> Bool {
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: "RowingRecordEntity")
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        
        do {
            let count = try context.count(for: request)
            return count > 0
        } catch {
            return false
        }
    }
    
    // MARK: - Statistics

    /// マネージャー複数台計測セッション（managerSessionId != nil）を除いた個人記録
    private var personalRecords: [RowingRecord] {
        records.filter { $0.managerSessionId == nil }
    }
    
    var totalDistance: Double { personalRecords.reduce(0) { $0 + $1.distance } }
    var totalDuration: TimeInterval { personalRecords.reduce(0) { $0 + $1.duration } }
    var totalCount: Int { personalRecords.count }
    
    var recordsThisMonth: [RowingRecord] {
        let calendar = Calendar.current
        let now = Date()
        return personalRecords.filter { calendar.isDate($0.date, equalTo: now, toGranularity: .month) }
    }
    
    var monthlyDistance: Double { recordsThisMonth.reduce(0) { $0 + $1.distance } }
    var monthlyDuration: TimeInterval { recordsThisMonth.reduce(0) { $0 + $1.duration } }
    
    // MARK: - Advanced Filtering
    
    func records(for month: Date, filter: RecordFilter) -> [RowingRecord] {
        let calendar = Calendar.current
        return records.filter { record in
            guard calendar.isDate(record.date, equalTo: month, toGranularity: .month) else {
                return false
            }
            switch filter {
            case .both: return true
            case .outdoor: return isOutdoor(record)
            case .indoor: return !isOutdoor(record)
            }
        }
    }
    
    func allRecords(filter: RecordFilter) -> [RowingRecord] {
        switch filter {
        case .both: return records
        case .outdoor: return records.filter { isOutdoor($0) }
        case .indoor: return records.filter { !isOutdoor($0) }
        }
    }
    
    func stats(for records: [RowingRecord]) -> (distance: Double, duration: TimeInterval, count: Int) {
        let personalOnly = records.filter { $0.managerSessionId == nil }
        let dist = personalOnly.reduce(0) { $0 + $1.distance }
        let dur = personalOnly.reduce(0) { $0 + $1.duration }
        return (dist, dur, personalOnly.count)
    }
    
    func isOutdoor(_ record: RowingRecord) -> Bool {
        // Indoor records typically have tags containing "Indoor" or isManagerMode == true
        if let tags = record.tags, tags.contains("Indoor") {
            return false
        }
        if record.isManagerMode {
            return false
        }
        if record.startLocation != nil {
            return true
        }
        // Default assumption
        return true
    }
}
