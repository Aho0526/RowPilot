import Foundation
import UIKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Shared Workout Data (Transfer Format)

/// AirDrop/共有で送受信するワークアウトデータの包括構造体
struct SharedWorkoutData: Codable {
    let version: Int
    let record: RowingRecord
    let dataPoints: [WorkoutDataPoint]?
    let crewInfo: CrewInfo?
    let routePoints: [LocationData]?
    
    init(record: RowingRecord) {
        self.version = 1
        self.record = record
        self.dataPoints = record.dataPoints
        self.crewInfo = record.crewInfo
        self.routePoints = record.routePoints
    }
}

// MARK: - Custom UTI

extension UTType {
    static var rowpilotWorkout: UTType {
        UTType(exportedAs: "com.rowpilot.workout")
    }
}

// MARK: - WorkoutShareManager

/// ワークアウトデータの共有・インポートを管理
class WorkoutShareManager {
    static let shared = WorkoutShareManager()
    
    private let fileExtension = "rowpilot"
    
    // MARK: - File Load Helpers for Export
    
    private func loadDataPointsFromFile(for id: UUID) -> [WorkoutDataPoint]? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = docs.appendingPathComponent("DataPoints/\(id.uuidString).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([WorkoutDataPoint].self, from: data)
    }
    
    private func loadCrewInfoFromFile(for id: UUID) -> CrewInfo? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = docs.appendingPathComponent("CrewInfo/\(id.uuidString).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CrewInfo.self, from: data)
    }
    
    private func loadRoutePointsFromFile(for id: UUID) -> [LocationData]? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = docs.appendingPathComponent("RoutePoints/\(id.uuidString).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([LocationData].self, from: data)
    }

    private func loadWorkoutMetaFromFile(for id: UUID) -> WorkoutExtendedMeta? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = docs.appendingPathComponent("WorkoutMeta/\(id.uuidString).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WorkoutExtendedMeta.self, from: data)
    }

    /// 遅延読み込みで未ロードとなっている詳細データをローカルJSONファイルから補完して返す
    func resolvedRecordForExport(_ record: RowingRecord) -> RowingRecord {
        var resolved = record
        if resolved.dataPoints == nil || resolved.dataPoints?.isEmpty == true {
            if let loadedPoints = loadDataPointsFromFile(for: record.id) {
                resolved.dataPoints = loadedPoints
            }
        }
        if resolved.crewInfo == nil {
            if let loadedCrew = loadCrewInfoFromFile(for: record.id) {
                resolved.crewInfo = loadedCrew
            }
        }
        if resolved.routePoints == nil || resolved.routePoints?.isEmpty == true {
            if let loadedRoute = loadRoutePointsFromFile(for: record.id) {
                resolved.routePoints = loadedRoute
            }
        }
        if let meta = loadWorkoutMetaFromFile(for: record.id) {
            if resolved.splits == nil || resolved.splits?.isEmpty == true { resolved.splits = meta.splits }
            if resolved.weather == nil { resolved.weather = meta.weather }
            if resolved.tide == nil { resolved.tide = meta.tide }
            if resolved.rpe == nil { resolved.rpe = meta.rpe }
            if resolved.weightKg == nil { resolved.weightKg = meta.weightKg }
        }
        return resolved
    }
    
    // MARK: - Export
    
    /// RowingRecordをJSONファイルとしてtempディレクトリに書き出す
    func exportRecord(_ record: RowingRecord) -> URL? {
        let recordToShare = resolvedRecordForExport(record)
        let sharedData = SharedWorkoutData(record: recordToShare)
        
        guard let jsonData = try? JSONEncoder().encode(sharedData) else {
            print("WorkoutShareManager: Failed to encode record")
            return nil
        }
        
        let fileName = "RowPilot_\(formatDateForFileName(record.date))_\(record.id.uuidString.prefix(8)).\(fileExtension)"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        
        do {
            try jsonData.write(to: tempURL)
            return tempURL
        } catch {
            print("WorkoutShareManager: Failed to write file: \(error)")
            return nil
        }
    }
    
    /// マネージャーモード用のレコードを共有用に加工（メモに「Recorded by Manager Mode」を追加）
    func prepareManagerRecord(_ record: RowingRecord) -> RowingRecord {
        var modified = record
        let managerNote = "Recorded by Manager Mode"
        if let existingNotes = modified.notes, !existingNotes.isEmpty {
            if !existingNotes.contains(managerNote) {
                modified.notes = "\(existingNotes)\n\(managerNote)"
            }
        } else {
            modified.notes = managerNote
        }
        return modified
    }
    
    // MARK: - Import
    
    /// .rowpilotファイルからRowingRecordを復元
    func importRecord(from url: URL) -> SharedWorkoutData? {
        // セキュリティスコープの開始
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing { url.stopAccessingSecurityScopedResource() }
        }
        
        guard let data = try? Data(contentsOf: url) else {
            print("WorkoutShareManager: Failed to read file at \(url)")
            return nil
        }
        
        guard let sharedData = try? JSONDecoder().decode(SharedWorkoutData.self, from: data) else {
            print("WorkoutShareManager: Failed to decode SharedWorkoutData")
            return nil
        }
        
        return sharedData
    }
    
    /// レコードをRecordManagerにインポート（重複チェック付き。ただし詳細データが不足している場合は復元する）
    @discardableResult
    func importToRecordManager(_ sharedData: SharedWorkoutData, recordManager: RecordManager) -> ImportResult {
        let recordId = sharedData.record.id
        let isDuplicate = recordManager.records.contains(where: { $0.id == recordId })
        
        if isDuplicate {
            var updatedAny = false
            
            // dataPoints の復元
            if let points = sharedData.dataPoints, !points.isEmpty {
                let url = recordManager.dataPointsURL(for: recordId)
                if !FileManager.default.fileExists(atPath: url.path) {
                    recordManager.saveDataPoints(points, for: recordId)
                    updatedAny = true
                }
            }
            
            // crewInfo の復元
            if let crewInfo = sharedData.crewInfo {
                let url = recordManager.crewInfoURL(for: recordId)
                if !FileManager.default.fileExists(atPath: url.path) {
                    recordManager.saveCrewInfo(crewInfo, for: recordId)
                    updatedAny = true
                }
            }
            
            // routePoints の復元
            if let routePoints = sharedData.routePoints, !routePoints.isEmpty {
                let url = recordManager.routePointsURL(for: recordId)
                if !FileManager.default.fileExists(atPath: url.path) {
                    recordManager.saveRoutePoints(routePoints, for: recordId)
                    updatedAny = true
                }
            }
            
            if updatedAny {
                recordManager.fetchRecords()
                return .success
            }
            return .duplicate
        }
        
        // レコードを復元（dataPoints, crewInfo, routePointsを再結合）
        var record = sharedData.record
        record.dataPoints = sharedData.dataPoints
        record.crewInfo = sharedData.crewInfo
        record.routePoints = sharedData.routePoints
        
        // マネージャーモードで記録されたものを受信した場合は、マネージャーモードフラグを保持したまま
        // セッション紐付けのみ外し、選手個人の記録として保存する (C1)
        if record.isManagerMode {
            record.isManagerMode = true
            record.managerSessionId = nil
            
            let noteLabel = "Recorded by Manager Mode"
            if let existingNotes = record.notes, !existingNotes.isEmpty {
                if !existingNotes.contains(noteLabel) {
                    record.notes = "\(existingNotes)\n📋 \(noteLabel)"
                }
            } else {
                record.notes = "📋 \(noteLabel)"
            }
        }
        
        // 外部ファイルからの取り込みは閲覧用のローカル記録として扱い、チーム自動送信/一括送信対象から除外する (C-2)
        recordManager.unmarkRecordDeleted(recordID: recordId)
        recordManager.markAsExternalImport(recordID: recordId)
        recordManager.addRecord(record, shouldUploadToTeam: false, syncToICloud: true)
        return .success
    }
    
    // MARK: - Share Sheet

    /// 最前面VCかつiPad Popover対応でUIActivityViewControllerを表示する共通ヘルパー
    private func presentActivitySheet(for fileURL: URL, from sourceView: UIView? = nil) {
        DispatchQueue.main.async {
            guard let presenter = self.getTopViewController() else { return }

            let activityVC = UIActivityViewController(
                activityItems: [fileURL],
                applicationActivities: nil
            )

            // iPad対応: sourceView未指定でも画面中央をアンカーにしてクラッシュを防止
            if let popover = activityVC.popoverPresentationController {
                if let sourceView = sourceView {
                    popover.sourceView = sourceView
                    popover.sourceRect = sourceView.bounds
                } else {
                    popover.sourceView = presenter.view
                    popover.sourceRect = CGRect(
                        x: presenter.view.bounds.midX,
                        y: presenter.view.bounds.midY,
                        width: 0,
                        height: 0
                    )
                    popover.permittedArrowDirections = []
                }
            }

            activityVC.completionWithItemsHandler = { _, _, _, _ in
                try? FileManager.default.removeItem(at: fileURL)
            }

            presenter.present(activityVC, animated: true)
        }
    }
    
    /// UIActivityViewControllerを表示
    func presentShareSheet(for record: RowingRecord, from sourceView: UIView? = nil) {
        guard let fileURL = exportRecord(record) else { return }
        presentActivitySheet(for: fileURL, from: sourceView)
    }
    
    /// RowingRecordをCSVファイルとしてtempディレクトリに書き出して共有
    func presentCSVShareSheet(for record: RowingRecord, from sourceView: UIView? = nil) {
        guard let fileURL = exportRecordToCSV(record) else { return }
        presentActivitySheet(for: fileURL, from: sourceView)
    }

    /// 複数のRowingRecord（マネージャーセッション等）を1つのCSVにまとめて共有
    func presentMultiCSVShareSheet(for records: [RowingRecord], titlePrefix: String = "ManagerSession", from sourceView: UIView? = nil) {
        guard let fileURL = exportRecordsToCSV(records, titlePrefix: titlePrefix) else { return }
        presentActivitySheet(for: fileURL, from: sourceView)
    }

    /// クラウドのチーム記録一覧（1件または複数件）をCSVとして共有
    func presentTeamWorkoutsCSVShareSheet(for workouts: [CloudflareWorkoutRecord], teamName: String = "Team", from sourceView: UIView? = nil) {
        guard let fileURL = exportTeamWorkoutsToCSV(workouts, teamName: teamName) else { return }
        presentActivitySheet(for: fileURL, from: sourceView)
    }
    
    /// RowingRecordをCSV形式で保存し、その一時ファイルのURLを返す
    func exportRecordToCSV(_ record: RowingRecord) -> URL? {
        let recordToShare = resolvedRecordForExport(record)
        var csvString = ""
        
        // メタデータ部
        csvString += "RowPilot Workout Record Summary\n"
        csvString += "Date,Duration (seconds),Distance (meters),Avg SPM,Avg Pace (seconds/500m),Avg Pace (formatted),Avg Speed (km/h),Avg Watt,Calories (kcal),Avg Heart Rate (bpm),Max Heart Rate (bpm),Device,Notes\n"
        
        let csvDateFormatter = DateFormatter()
        csvDateFormatter.locale = Locale(identifier: "en_US_POSIX")
        csvDateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let dateStr = csvDateFormatter.string(from: recordToShare.date)
        let durationVal = recordToShare.duration
        let distanceVal = recordToShare.distance
        let avgSPM = recordToShare.averageSPM
        let avgPaceSec = recordToShare.averagePace
        let avgPaceFormatted = recordToShare.formattedPace
        let avgSpeed = recordToShare.averageSpeed
        let avgWatt = recordToShare.averageWatt ?? 0
        let calStr = recordToShare.calories.map { String($0) } ?? ""
        let avgHrStr = recordToShare.averageHeartRate.map { String($0) } ?? ""
        let maxHrStr = recordToShare.maxHeartRate.map { String($0) } ?? ""
        let device = recordToShare.pm5CustomName ?? recordToShare.pm5SerialNumber ?? "N/A"
        let notesRaw = recordToShare.notes ?? ""
        
        let summaryRow = [
            escapeCSVCell(dateStr),
            String(durationVal),
            String(distanceVal),
            String(avgSPM),
            String(avgPaceSec),
            escapeCSVCell(avgPaceFormatted),
            String(avgSpeed),
            String(avgWatt),
            calStr,
            avgHrStr,
            maxHrStr,
            escapeCSVCell(device),
            escapeCSVCell(notesRaw)
        ].joined(separator: ",")
        csvString += "\(summaryRow)\n"

        // 時系列データポイント部
        if let dataPoints = recordToShare.dataPoints, !dataPoints.isEmpty {
            csvString += "\nTime Series Data Points\n"
            csvString += "Time Offset (seconds),Distance (meters),Pace (seconds/500m),SPM,Watt,Heart Rate (bpm)\n"
            for point in dataPoints {
                let distStr = point.distance.map { String($0) } ?? ""
                let hrStr = point.heartRate.map { String($0) } ?? ""
                csvString += "\(point.timeOffset),\(distStr),\(point.pace),\(point.spm),\(point.power),\(hrStr)\n"
            }
        }
        
        // Excelで文字化けしないようにBOM付き of UTF-8にする
        let bom = "\u{FEFF}"
        let finalCSVString = bom + csvString
        
        let fileName = "RowPilot_\(formatDateForFileName(record.date))_\(record.id.uuidString.prefix(8)).csv"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        
        do {
            try finalCSVString.write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            print("WorkoutShareManager: Failed to write CSV file: \(error)")
            return nil
        }
    }

    /// 複数のRowingRecordを1つの一覧CSVとして書き出す
    func exportRecordsToCSV(_ records: [RowingRecord], titlePrefix: String = "ManagerSession") -> URL? {
        guard !records.isEmpty else { return nil }
        let csvDateFormatter = DateFormatter()
        csvDateFormatter.locale = Locale(identifier: "en_US_POSIX")
        csvDateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"

        var csvString = "Date,Device,Duration (seconds),Distance (meters),Avg SPM,Avg Pace (seconds/500m),Avg Pace (formatted),Avg Speed (km/h),Avg Watt,Calories (kcal),Avg Heart Rate (bpm),Max Heart Rate (bpm),Notes\n"

        for raw in records {
            let r = resolvedRecordForExport(raw)
            let dateStr = csvDateFormatter.string(from: r.date)
            let isIndoor = (r.tags?.contains("Indoor") == true) || r.isManagerMode || (r.pm5SerialNumber != nil)
            let device = r.pm5CustomName ?? r.pm5SerialNumber ?? (isIndoor ? "PM5" : "GPS")
            let avgWatt = r.averageWatt ?? 0
            let calStr = r.calories.map { String($0) } ?? ""
            let avgHR = r.averageHeartRate.map { String($0) } ?? ""
            let maxHR = r.maxHeartRate.map { String($0) } ?? ""
            let notes = r.notes?.replacingOccurrences(of: "\n", with: " ") ?? ""
            csvString += "\(escapeCSVCell(dateStr)),\(escapeCSVCell(device)),\(String(format: "%.1f", r.duration)),\(String(format: "%.1f", r.distance)),\(String(format: "%.1f", r.averageSPM)),\(String(format: "%.1f", r.averagePace)),\(escapeCSVCell(r.formattedPace)),\(String(format: "%.2f", r.averageSpeed)),\(avgWatt),\(calStr),\(avgHR),\(maxHR),\(escapeCSVCell(notes))\n"
        }

        let safePrefix = titlePrefix.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: " ", with: "_")
        let fileName = "RowPilot_\(safePrefix)_\(formatDateForFileName(records.first?.date ?? Date())).csv"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try ("\u{FEFF}" + csvString).write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            print("WorkoutShareManager: Failed to write multi CSV file: \(error)")
            return nil
        }
    }

    /// クラウドのチーム記録一覧をCSVとして書き出す
    func exportTeamWorkoutsToCSV(_ workouts: [CloudflareWorkoutRecord], teamName: String = "Team") -> URL? {
        guard !workouts.isEmpty else { return nil }
        var csvString = "Recorded On,Athlete,Type,Format,Distance (m),Duration (s),Avg Pace (500m),Avg SPM,Avg Watt,Calories (kcal),Avg HR,Max HR,RPE,Weight (kg),Notes\n"

        for w in workouts {
            let athlete = w.athlete_name ?? "Unknown"
            let paceFormatted = w.split_500m_sec.map { formatPace($0) } ?? ""
            let spmStr = w.stroke_rate.map { String(format: "%.1f", $0) } ?? ""
            let wattStr = w.average_watt.map { String(format: "%.0f", $0) } ?? ""
            let calStr = w.calories.map { String(format: "%.0f", $0) } ?? ""
            let avgHR = w.avg_heart_rate.map { String(format: "%.0f", $0) } ?? ""
            let maxHR = w.max_heart_rate.map { String(format: "%.0f", $0) } ?? ""
            let rpeStr = w.rpe.map { String($0) } ?? ""
            let weightVal = w.effective_weight_kg ?? w.weight_kg
            let weightStr = weightVal.map { String(format: "%.1f", $0) } ?? ""
            let distStr = w.distance_m.map { String(format: "%.1f", $0) } ?? "0.0"
            let durStr = w.duration_sec.map { String(format: "%.1f", $0) } ?? "0.0"
            let notes = (w.notes ?? "").replacingOccurrences(of: "\n", with: " ")

            csvString += "\(escapeCSVCell(w.recorded_on)),\(escapeCSVCell(athlete)),\(escapeCSVCell(w.type)),\(escapeCSVCell(w.format)),\(distStr),\(durStr),\(escapeCSVCell(paceFormatted)),\(spmStr),\(wattStr),\(calStr),\(avgHR),\(maxHR),\(rpeStr),\(weightStr),\(escapeCSVCell(notes))\n"
        }

        let safeTeam = teamName.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: " ", with: "_")
        let fileName = "RowPilot_\(safeTeam)_\(formatDateForFileName(Date())).csv"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try ("\u{FEFF}" + csvString).write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            print("WorkoutShareManager: Failed to write team CSV file: \(error)")
            return nil
        }
    }
    
    private func escapeCSVCell(_ value: String) -> String {
        var sanitized = value
        if let first = sanitized.first, first == "=" || first == "+" || first == "-" || first == "@" || first == "\t" || first == "\r" {
            sanitized = "'" + sanitized
        }
        let escaped = sanitized.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    private func formatPace(_ pace: TimeInterval) -> String {
        guard pace.isFinite && pace > 0 else { return "0:00" }
        let totalSeconds = Int(pace)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    // MARK: - Manager Mode Sequential Share Flow
    
    /// 最前面に表示されているUIViewControllerを再帰的に取得
    private func getTopViewController(from viewController: UIViewController? = nil) -> UIViewController? {
        let base = viewController ?? UIApplication.shared.connectedScenes
            .filter { $0.activationState == .foregroundActive }
            .compactMap { $0 as? UIWindowScene }
            .first?.windows
            .first { $0.isKeyWindow }?.rootViewController
        
        if let nav = base as? UINavigationController {
            return getTopViewController(from: nav.visibleViewController)
        }
        if let tab = base as? UITabBarController {
            if let selected = tab.selectedViewController {
                return getTopViewController(from: selected)
            }
        }
        if let presented = base?.presentedViewController {
            return getTopViewController(from: presented)
        }
        return base
    }
    
    /// マネージャーモードの順次共有フロー
    /// 各レコードに対して確認ダイアログ → AirDrop共有シートを表示
    func startManagerShareFlow(records: [RowingRecord], completion: @escaping () -> Void) {
        guard !records.isEmpty else {
            completion()
            return
        }
        
        var remainingRecords = records
        // SwiftUIのアラート閉じるアニメーションなどを考慮して、わずかにディレイを置いてから開始する
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.shareNextManagerRecord(&remainingRecords, completion: completion)
        }
    }
    
    private func shareNextManagerRecord(_ records: inout [RowingRecord], completion: @escaping () -> Void) {
        guard let record = records.first else {
            completion()
            return
        }
        
        let remaining = Array(records.dropFirst())
        let displayName = record.pm5CustomName ?? record.pm5SerialNumber ?? "PM5"
        let preparedRecord = prepareManagerRecord(record)
        
        guard let fileURL = exportRecord(preparedRecord) else {
            // エクスポート失敗時は次へ
            var mutableRemaining = remaining
            shareNextManagerRecord(&mutableRemaining, completion: completion)
            return
        }
        
        DispatchQueue.main.async {
            guard let presenter = self.getTopViewController() else {
                print("WorkoutShareManager: Failed to get top view controller")
                try? FileManager.default.removeItem(at: fileURL)
                completion()
                return
            }
            
            let alert = UIAlertController(
                title: "Share Confirmation".localized,
                message: String(format: "Share to \"%@\"?".localized, displayName),
                preferredStyle: .alert
            )
            
            alert.addAction(UIAlertAction(title: "Share".localized, style: .default) { _ in
                let activityVC = UIActivityViewController(
                    activityItems: [fileURL],
                    applicationActivities: nil
                )
                
                activityVC.completionWithItemsHandler = { _, _, _, _ in
                    try? FileManager.default.removeItem(at: fileURL)
                    // アニメーション完了後に次のレコードへ進むためディレイ
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        var mutableRemaining = remaining
                        self.shareNextManagerRecord(&mutableRemaining, completion: completion)
                    }
                }
                
                // iPad対応
                activityVC.popoverPresentationController?.sourceView = presenter.view
                activityVC.popoverPresentationController?.sourceRect = CGRect(
                    x: presenter.view.bounds.midX,
                    y: presenter.view.bounds.midY,
                    width: 0, height: 0
                )
                
                presenter.present(activityVC, animated: true)
            })
            
            alert.addAction(UIAlertAction(title: "Skip".localized, style: .cancel) { _ in
                try? FileManager.default.removeItem(at: fileURL)
                // アニメーション完了後に次のレコードへ進むためディレイ
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    var mutableRemaining = remaining
                    self.shareNextManagerRecord(&mutableRemaining, completion: completion)
                }
            })
            
            presenter.present(alert, animated: true)
        }
    }
    
    // MARK: - Helpers
    
    private func formatDateForFileName(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmm"
        return formatter.string(from: date)
    }
    
    enum ImportResult {
        case success
        case duplicate
        case failed
    }
}
