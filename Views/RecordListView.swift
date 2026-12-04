import SwiftUI
import MapKit

struct RecordListView: View {
    @EnvironmentObject var app: AppViewModel
    private var recordManager: RecordManager { app.recordManager }
    
    @State private var sortOrder: SortOrder = .dateDescending
    @State private var selectedRecord: RowingRecord?
    @State private var showingDetail = false
    
    var body: some View {
        NavigationStack {
            Group {
                if recordManager.records.isEmpty {
                    emptyView
                } else {
                    recordsList
                }
            }
            .navigationTitle("Records".localized)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Picker("Sort By".localized, selection: $sortOrder) {
                            ForEach(SortOrder.allCases, id: \.self) { order in
                                Text(order.localized).tag(order)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                }
            }
            .sheet(item: $selectedRecord) { record in
                NavigationStack {
                    RecordDetailView(record: record)
                }
            }
        }
    }
    
    // MARK: - Empty 
    private var emptyView: some View {
        VStack(spacing: 20) {
            Image(systemName: "list.bullet.clipboard")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text("No Records".localized)
                .font(.title2)
                .foregroundColor(.secondary)
            
            Text("Try recording a session".localized)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
    
    // MARK: - Records List
    private var recordsList: some View {
        List {
            ForEach(sortedRecords) { record in
                RecordRow(record: record)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedRecord = record
                        showingDetail = true
                    }
            }
        }
        .listStyle(.insetGrouped)
    }
    
    // MARK: - Computed Properties
    private var sortedRecords: [RowingRecord] {
        switch sortOrder {
        case .dateDescending:
            return recordManager.records.sorted { $0.date > $1.date }
        case .dateAscending:
            return recordManager.records.sorted { $0.date < $1.date }
        case .distanceDescending:
            return recordManager.records.sorted { $0.distance > $1.distance }
        case .durationDescending:
            return recordManager.records.sorted { $0.duration > $1.duration }
        }
    }
}

// MARK: - Sort Order
enum SortOrder: String, CaseIterable {
    case dateDescending = "Sort_Date_Desc"
    case dateAscending = "Sort_Date_Asc"
    case distanceDescending = "Sort_Dist_Desc"
    case durationDescending = "Sort_Duration_Desc"
    
    var localized: String {
        return self.rawValue.localized
    }
}

// MARK: - Record Row
struct RecordRow: View {
    let record: RowingRecord
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(record.formattedDate)
                    .font(.headline)
                if record.isManagerMode {
                    Label("Manager Mode", systemImage: "person.2.badge.gearshape.fill")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.purple.opacity(0.2))
                        .foregroundColor(.purple)
                        .cornerRadius(6)
                }
                Spacer()
                if let tags = record.tags, !tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(tags.prefix(2), id: \.self) { tag in
                            Text(tag)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.2))
                                .cornerRadius(8)
                        }
                    }
                }
            }
            
            HStack(spacing: 20) {
                MetricLabel(icon: "clock", value: record.formattedDuration)
                MetricLabel(icon: "ruler", value: record.formattedDistance)
                MetricLabel(icon: "metronome", value: "\(record.averageSPM) SPM")
            }
            .font(.subheadline)
            .foregroundColor(.secondary)
            
            if let notes = record.notes, !notes.isEmpty {
                Text(notes)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Metric Label
struct MetricLabel: View {
    let icon: String
    let value: String
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption)
            Text(value)
        }
    }
}

// MARK: - Record Detail View
struct RecordDetailView: View {
    let record: RowingRecord
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var app: AppViewModel
    
    @AppStorage("userSubscriptionPlan") private var currentPlan: SubscriptionPlan = .free
    @State private var showMaxPlanAlert = false
    @State private var showSubscriptionView = false
    @State private var showingShareHelp = false
    
    @State private var editedNotes: String = ""
    @State private var editedTags: [String] = []
    @State private var editedRPE: Int? = nil
    @State private var editedWeightText: String = ""
    @State private var newTag: String = ""
    @State private var isEditing = false
    @State private var showingSaveConfirmation = false
    @State private var showCrewSheet = false
    @State private var currentCrewInfo: CrewInfo? = nil
    @State private var loadedDataPoints: [WorkoutDataPoint] = []
    @State private var loadedRoutePoints: [LocationData] = []
    @State private var loadedSplits: [TeamWorkoutSplitItem] = []
    @State private var loadedWeather: WorkoutWeatherSnapshot? = nil
    @State private var loadedTide: WorkoutTideSnapshot? = nil
    @State private var showingExpandedMap = false
    @State private var showingDeleteConfirmation = false
    
    private var isIndoorRecord: Bool {
        if let tags = record.tags, tags.contains("Indoor") { return true }
        if record.isManagerMode { return true }
        if record.pm5SerialNumber != nil { return true }
        return false
    }
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 20) {
                    // Header with date
                    headerSection
                    
                    // Map section (if location available)
                    if record.startLocation != nil || record.endLocation != nil {
                        mapSection
                    }

                    // Weather / Tide conditions (if captured)
                    if loadedWeather != nil || loadedTide != nil {
                        conditionsSection
                    }
                    
                    // Performance metrics
                    metricsSection

                    // Splits breakdown (if available)
                    if !loadedSplits.isEmpty {
                        splitsSection
                    }
                    
                    // Crew section (PM5/Indoor/Manager以外のRowMode記録のみ表示)
                    if !isIndoorRecord {
                        crewSection
                    }
                    
                    // Workout Details Graph Button
                    if !loadedDataPoints.isEmpty {
                        NavigationLink {
                            WorkoutGraphView(dataPoints: loadedDataPoints)
                        } label: {
                            HStack {
                                Image(systemName: "chart.xyaxis.line")
                                Text("Workout Details".localized)
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .padding()
                            .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
                            .foregroundColor(Theme.accent)
                        }
                    }

                    // RPE & Weight section
                    rpeAndWeightSection
                    
                    // Tags section
                    tagsSection
                    
                    // Notes section
                    notesSection
                    
                    Divider()
                        .padding(.vertical, 10)
                    
                    // 記録を削除するボタン
                    Button(role: .destructive) {
                        showingDeleteConfirmation = true
                    } label: {
                        HStack {
                            Image(systemName: "trash")
                            Text("記録を削除する".localized)
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.red.opacity(0.15))
                        .foregroundColor(.red)
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.red.opacity(0.3), lineWidth: 1)
                        )
                    }
                    .padding(.top, 10)
                }
                .padding()
            }
        }
        .navigationTitle("Record Detail".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 12) {
                    if !isEditing {
                        // 共有メニュー（保存済みの確定データを共有）
                        HStack(spacing: 8) {
                            Menu {
                                Button {
                                    let latest = resolvedLatestStoredRecord()
                                    WorkoutShareManager.shared.presentShareSheet(for: latest)
                                } label: {
                                    Label("Share RowPilot Data (.rowpilot)".localized, systemImage: "doc.text")
                                }
                                
                                Button {
                                    if SubscriptionManager.shared.canUseCSVExport {
                                        let latest = resolvedLatestStoredRecord()
                                        WorkoutShareManager.shared.presentCSVShareSheet(for: latest)
                                    } else {
                                        showMaxPlanAlert = true
                                    }
                                } label: {
                                    if SubscriptionManager.shared.canUseCSVExport {
                                        Label("Export CSV (.csv)".localized, systemImage: "tablecells")
                                    } else {
                                        Label("Export CSV (.csv) 👑".localized, systemImage: "tablecells")
                                    }
                                }
                                
                                Button {
                                    let latest = resolvedLatestStoredRecord()
                                    TeamRecordUploader.shared.uploadManual(record: latest)
                                } label: {
                                    Label("チームに共有".localized, systemImage: "person.3.fill")
                                }
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .foregroundColor(Theme.accent)
                            }
                            
                            Button {
                                showingShareHelp = true
                            } label: {
                                Image(systemName: "questionmark.circle")
                                    .foregroundColor(Theme.accent)
                            }
                        }
                    } else {
                        Button("Cancel".localized) {
                            let stored = resolvedLatestStoredRecord()
                            editedNotes = stored.notes ?? ""
                            editedTags = RowingTagPreset.visibleUserTags(from: stored.tags)
                            editedRPE = stored.rpe
                            editedWeightText = stored.weightKg.map { String(format: "%.1f", $0) } ?? ""
                            currentCrewInfo = stored.crewInfo
                            newTag = ""
                            isEditing = false
                        }
                        .foregroundColor(.secondary)
                    }
                    
                    // 編集/保存ボタン
                    Button(isEditing ? "Save".localized : "Edit".localized) {
                        if isEditing {
                            saveChanges()
                        } else {
                            let stored = resolvedLatestStoredRecord()
                            editedNotes = stored.notes ?? ""
                            editedTags = RowingTagPreset.visibleUserTags(from: stored.tags)
                            editedRPE = stored.rpe
                            editedWeightText = stored.weightKg.map { String(format: "%.1f", $0) } ?? ""
                            currentCrewInfo = stored.crewInfo
                        }
                        isEditing.toggle()
                    }
                    .foregroundColor(Theme.accent)
                }
            }
        }
        .onAppear {
            let latestRecord = app.recordManager.records.first(where: { $0.id == record.id }) ?? record
            let resolved = app.recordManager.resolvedRecord(latestRecord)
            editedNotes = resolved.notes ?? ""
            editedTags = RowingTagPreset.visibleUserTags(from: resolved.tags)
            editedRPE = resolved.rpe
            editedWeightText = resolved.weightKg.map { String(format: "%.1f", $0) } ?? ""
            currentCrewInfo = resolved.crewInfo
            loadedDataPoints = resolved.dataPoints ?? []
            loadedRoutePoints = resolved.routePoints ?? []
            loadedWeather = resolved.weather
            loadedTide = resolved.tide
            let existingSplits = resolved.splits ?? []
            loadedSplits = existingSplits.isEmpty ? WorkoutPayloadBuilder.deriveSplits(from: resolved) : existingSplits
        }
        .sheet(isPresented: $showCrewSheet) {
            CrewEditSheet(
                recordId: record.id,
                existingCrewInfo: currentCrewInfo,
                onSave: { crewInfo in
                    currentCrewInfo = crewInfo
                    app.recordManager.updateCrewInfo(for: record.id, crewInfo: crewInfo)
                },
                onDelete: {
                    currentCrewInfo = nil
                    app.recordManager.updateCrewInfo(for: record.id, crewInfo: nil)
                }
            )
        }
        .sheet(isPresented: $showingExpandedMap) {
            ExpandedMapView(record: record, routePoints: loadedRoutePoints)
        }
        .alert("RowPilot MAX Exclusive".localized, isPresented: $showMaxPlanAlert) {
            Button("Cancel".localized, role: .cancel) { }
            Button("View Plans".localized) {
                showSubscriptionView = true
            }
        } message: {
            Text("CSV export is a RowPilot MAX exclusive feature. Upgrade to unlock this feature.".localized)
        }
        .sheet(isPresented: $showSubscriptionView) {
            NavigationStack {
                SubscriptionView()
            }
        }
        .sheet(isPresented: $showingShareHelp) {
            ShareHelpView()
        }
        .alert("記録の削除".localized, isPresented: $showingDeleteConfirmation) {
            Button("削除".localized, role: .destructive) {
                // ローカルおよびクラウド(iCloud/D1)から削除 (RecordManager.deleteRecord内で一括処理)
                app.recordManager.deleteRecord(record)
                dismiss()
            }
            Button("キャンセル".localized, role: .cancel) { }
        } message: {
            Text("この記録を削除しますか？チームに共有された記録も削除されます。".localized)
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "figure.rower")
                .font(.system(size: 40))
                .foregroundStyle(Theme.primaryGradient)
            
            Text(record.formattedDate)
                .font(Theme.headerFont())
                .foregroundColor(Theme.textMain)

            if record.isManagerMode {
                Label("Manager Mode", systemImage: "person.2.badge.gearshape.fill")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.purple.opacity(0.2))
                    .foregroundColor(.purple)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }
    
    // MARK: - Map Section
    private var mapSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Route".localized, systemImage: "map.fill")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)
            
            RecordMapView(startLocation: record.startLocation, endLocation: record.endLocation, routePoints: loadedRoutePoints.isEmpty ? record.routePoints : loadedRoutePoints)
                .frame(height: 200)
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Theme.accent.opacity(0.3), lineWidth: 1)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    showingExpandedMap = true
                }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }
    
    // MARK: - Metrics Section
    private var metricsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Performance".localized, systemImage: "figure.outdoor.rowing")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                MetricCard(icon: "clock.fill", label: "Duration".localized, value: record.formattedDuration)
                MetricCard(icon: "ruler.fill", label: "Distance".localized, value: record.formattedDistance)
                MetricCard(icon: "metronome.fill", label: "Avg SPM", value: "\(record.averageSPM)")
                if !(record.pm5SerialNumber != nil || record.isManagerMode || (record.tags?.contains("Indoor") == true)) {
                    MetricCard(icon: "speedometer", label: "Avg Speed".localized, value: record.formattedSpeed)
                }
                MetricCard(icon: "timer", label: "Pace".localized, value: record.formattedPace)
                if let avgWatt = record.averageWatt, avgWatt > 0 {
                    MetricCard(icon: "bolt.fill", label: "Avg Power".localized, value: "\(avgWatt) W")
                }
                if let calories = record.calories, calories > 0 {
                    MetricCard(icon: "flame.fill", label: "Calories".localized, value: "\(calories) cal")
                }
                if let avgHR = record.averageHeartRate, avgHR > 0 {
                    MetricCard(icon: "heart.fill", label: "Avg HR".localized, value: "\(avgHR) bpm")
                }
                if let maxHR = record.maxHeartRate, maxHR > 0 {
                    MetricCard(icon: "waveform.path.ecg", label: "Max HR".localized, value: "\(maxHR) bpm")
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.secondaryAccent, opacity: 0.08, cornerRadius: 20)
    }
    
    // MARK: - Crew Section
    private var crewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let crewInfo = currentCrewInfo {
                // クルー情報が登録済みの場合：ボート図を表示
                HStack {
                    Label("Crew", systemImage: "person.3.fill")
                        .font(Theme.subHeaderFont())
                        .foregroundColor(Theme.textMain)
                    
                    Spacer()
                    
                    Button(action: {
                        showCrewSheet = true
                    }) {
                        HStack(spacing: 4) {
                            Text("Edit".localized)
                               .font(.subheadline)
                            Image(systemName: "pencil")
                               .font(.caption)
                        }
                        .foregroundColor(Theme.accent)
                    }
                }
                
                BoatDiagramView(crewInfo: crewInfo)
                
                // 入力済みメンバー数
                HStack {
                    Image(systemName: "person.fill.checkmark")
                        .font(.caption)
                        .foregroundColor(Theme.accent)
                    Text("\(crewInfo.filledCount)/\(crewInfo.members.count) 名登録済み")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }
            } else {
                // クルー未登録：追加ボタン
                Button(action: {
                    showCrewSheet = true
                }) {
                    HStack {
                        Image(systemName: "person.badge.plus")
                            .font(.title3)
                            .foregroundStyle(Theme.primaryGradient)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Add Crew")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(Theme.textMain)
                            Text("クルーメンバーを記録".localized)
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary.opacity(0.5))
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }
    
    // MARK: - Conditions & Splits Sections
    private var conditionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("環境コンディション", systemImage: "cloud.sun.fill")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                if let weather = loadedWeather {
                    let tempStr = weather.temperatureC.map { String(format: "%.1f℃", $0) } ?? "--℃"
                    let rainStr = weather.precipitationProb.map { "降水 \($0)%" } ?? ""
                    MetricCard(
                        icon: WeatherManager.symbolAndLabel(for: weather.weatherCode).symbol,
                        label: weather.label,
                        value: rainStr.isEmpty ? tempStr : "\(tempStr) / \(rainStr)"
                    )
                }
                if let tide = loadedTide {
                    let levelStr = tide.tideLevelCm.map { "\($0)cm" } ?? ""
                    let phaseLabel: String = {
                        switch tide.phase {
                        case "rising": return "上げ潮"
                        case "falling": return "下げ潮"
                        case "slack": return "潮止まり"
                        default: return ""
                        }
                    }()
                    let valParts = [tide.tideType, levelStr, phaseLabel].filter { !$0.isEmpty }.joined(separator: " ")
                    MetricCard(
                        icon: "water.waves",
                        label: tide.stationName,
                        value: valParts.isEmpty ? "-" : valParts
                    )
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }

    private var splitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("スプリット内訳", systemImage: "list.number")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)

            VStack(spacing: 6) {
                HStack {
                    Text("#").frame(width: 28, alignment: .leading)
                    Text("距離").frame(maxWidth: .infinity, alignment: .trailing)
                    Text("時間").frame(maxWidth: .infinity, alignment: .trailing)
                    Text("/500m").frame(maxWidth: .infinity, alignment: .trailing)
                    Text("SPM").frame(width: 38, alignment: .trailing)
                }
                .font(.caption2.weight(.bold))
                .foregroundColor(Theme.textSecondary)

                Divider().background(Theme.textSecondary.opacity(0.2))

                ForEach(loadedSplits) { sp in
                    HStack {
                        Text(sp.label ?? "\(sp.index)").lineLimit(1).frame(width: 48, alignment: .leading)
                        Text("\(Int(sp.distanceM.rounded()))m").frame(maxWidth: .infinity, alignment: .trailing)
                        Text(TeamWorkoutAnalyticsEngine.formatDuration(sp.durationSec)).frame(maxWidth: .infinity, alignment: .trailing)
                        Text(TeamWorkoutAnalyticsEngine.formatSplit(sp.paceSec)).frame(maxWidth: .infinity, alignment: .trailing)
                        Text(sp.spm.map { "\($0)" } ?? "-").frame(width: 38, alignment: .trailing)
                    }
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(Theme.textMain)
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }

    // MARK: - RPE & Weight Section
    private var rpeAndWeightSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("主観強度 RPE・体重", systemImage: "gauge.with.dots.needle.67percent")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)

            if isEditing {
                VStack(alignment: .leading, spacing: 10) {
                    Text("RPE 1〜10")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Button("未設定") { editedRPE = nil }
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(editedRPE == nil ? Theme.accent : Color.white.opacity(0.1))
                                .foregroundColor(editedRPE == nil ? .white : Theme.textSecondary)
                                .cornerRadius(8)

                            ForEach(1...10, id: \.self) { level in
                                Button("\(level)") { editedRPE = level }
                                    .font(.caption.weight(.bold))
                                    .frame(width: 32, height: 30)
                                    .background(editedRPE == level ? Theme.accent : Color.white.opacity(0.1))
                                    .foregroundColor(editedRPE == level ? .white : Theme.textMain)
                                    .cornerRadius(8)
                            }
                        }
                    }

                    HStack {
                        Text("記録時の体重 (kg)")
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                        Spacer()
                        TextField("例: 68.5", text: $editedWeightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Theme.background.opacity(0.5))
                            .cornerRadius(8)
                            .foregroundColor(Theme.textMain)
                    }
                }
            } else {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("RPE")
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                        Text(editedRPE.map { "\($0) / 10" } ?? "未設定")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(editedRPE != nil ? Theme.accent : Theme.textSecondary)
                    }
                    Spacer()
                    let displayWeight = Double(editedWeightText) ?? SettingsManager.shared.settings.bodyWeightKg
                    if let w = displayWeight, (20.0...250.0).contains(w) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("体重 / 補正")
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                            if isIndoorRecord, let adj = TeamWorkoutAnalyticsEngine.adjustedSplitSec(rawSplitSec: record.averagePace, weightKg: w) {
                                Text("\(String(format: "%.1f", w))kg / \(TeamWorkoutAnalyticsEngine.formatSplit(adj))")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(Theme.textMain)
                            } else {
                                Text("\(String(format: "%.1f", w)) kg")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(Theme.textMain)
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }

    // MARK: - Tags Section
    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Tags".localized, systemImage: "tag.fill")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)
            
            if isEditing {
                // 定番プリセット
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(RowingTagPreset.allPresets, id: \.self) { preset in
                            let selected = editedTags.contains(preset)
                            Button {
                                if selected {
                                    editedTags.removeAll { $0 == preset }
                                } else {
                                    editedTags.append(preset)
                                }
                            } label: {
                                Text(preset)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(selected ? Theme.accent : Theme.accent.opacity(0.12))
                                    .foregroundColor(selected ? .white : Theme.accent)
                                    .cornerRadius(10)
                            }
                        }
                    }
                }

                // Tag input
                HStack {
                    TextField("New Tag".localized, text: $newTag)
                        .textFieldStyle(.roundedBorder)
                        .foregroundColor(Theme.textMain)
                    
                    Button {
                        let trimmed = newTag.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty && !editedTags.contains(trimmed) {
                            editedTags.append(trimmed)
                            newTag = ""
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(Theme.accent)
                            .font(.title2)
                    }
                }
            }
            
            if editedTags.isEmpty {
                Text("No Tags".localized)
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
            } else {
                FlowLayout(spacing: 8) {
                    ForEach(editedTags, id: \.self) { tag in
                        TagChip(tag: tag, isEditing: isEditing) {
                            editedTags.removeAll { $0 == tag }
                        }
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }
    
    // MARK: - Notes Section
    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Notes".localized, systemImage: "note.text")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)
            
            if isEditing {
                TextEditor(text: $editedNotes)
                    .frame(minHeight: 100)
                    .scrollContentBackground(.hidden)
                    .background(Theme.background.opacity(0.5))
                    .cornerRadius(12)
                    .foregroundColor(Theme.textMain)
            } else {
                Text(editedNotes.isEmpty ? "No Notes".localized : editedNotes)
                    .font(.body)
                    .foregroundColor(editedNotes.isEmpty ? Theme.textSecondary : Theme.textMain)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 20)
    }
    
    // MARK: - Save
    private func latestStoredRecord() -> RowingRecord {
        app.recordManager.records.first(where: { $0.id == record.id }) ?? record
    }

    private func resolvedLatestStoredRecord() -> RowingRecord {
        app.recordManager.resolvedRecord(latestStoredRecord())
    }

    private func saveChanges() {
        let existing = latestStoredRecord()
        let mergedTags = RowingTagPreset.mergePreservingSystemTags(existing: existing.tags, editedVisibleTags: editedTags)
        let normalizedWeightStr = editedWeightText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedWeight: Double? = {
            if let v = Double(normalizedWeightStr), (20.0...250.0).contains(v) {
                return (v * 10.0).rounded() / 10.0
            }
            return nil
        }()
        app.recordManager.updateRecord(
            record.id,
            notes: editedNotes,
            tags: mergedTags,
            crewInfo: nil,
            rpe: editedRPE,
            weightKg: parsedWeight,
            updateMetaFields: true
        )
    }
}
 
// MARK: - Metric Card
struct MetricCard: View {
    let icon: String
    let label: String
    let value: String
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(Theme.primaryGradient)
            
            Text(value)
                .font(.headline)
                .foregroundColor(Theme.textMain)
            
            Text(label)
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 12)
    }
}


// MARK: - Tag Chip
struct TagChip: View {
    let tag: String
    let isEditing: Bool
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 4) {
            Text(tag)
                .font(.subheadline)
            
            if isEditing {
                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Theme.accent.opacity(0.2))
        .foregroundColor(Theme.accent)
        .cornerRadius(12)
    }
}

// MARK: - Record Map View
struct RecordMapView: View {
    let startLocation: LocationData?
    let endLocation: LocationData?
    let routePoints: [LocationData]?
    
    var body: some View {
        Map {
            // 経路の描画 (セグメントに分割して、GPSロスト区間を破線で描画)
            if let points = routePoints, !points.isEmpty {
                // 正常区間 (ソリッド線)
                ForEach(Array(points.solidSegments().enumerated()), id: \.offset) { _, coords in
                    MapPolyline(coordinates: coords)
                        .stroke(Theme.accent, lineWidth: 4)
                }
                
                // GPSロスト復帰区間 (グレーの破線)
                ForEach(Array(points.gapSegments().enumerated()), id: \.offset) { _, coords in
                    MapPolyline(coordinates: coords)
                        .stroke(.gray, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [6, 6]))
                }
            }
            
            if let start = startLocation {
                Annotation("Start", coordinate: CLLocationCoordinate2D(latitude: start.latitude, longitude: start.longitude)) {
                    Image(systemName: "flag.fill")
                        .foregroundColor(.green)
                        .padding(6)
                        .background(Color.white)
                        .clipShape(Circle())
                }
            }
            
            if let end = endLocation {
                Annotation("Goal", coordinate: CLLocationCoordinate2D(latitude: end.latitude, longitude: end.longitude)) {
                    Image(systemName: "flag.checkered")
                        .foregroundColor(.red)
                        .padding(6)
                        .background(Color.white)
                        .clipShape(Circle())
                }
            }
        }
        .mapStyle(.standard(elevation: .realistic))
    }
}

// MARK: - Expanded Map View
struct ExpandedMapView: View {
    let record: RowingRecord
    var routePoints: [LocationData]? = nil
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                RecordMapView(startLocation: record.startLocation, endLocation: record.endLocation, routePoints: routePoints ?? record.routePoints)
                    .ignoresSafeArea(edges: [.bottom, .horizontal])
            }
            .navigationTitle("Route".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close".localized) {
                        dismiss()
                    }
                    .foregroundColor(Theme.accent)
                }
            }
        }
    }
}

// MARK: - LocationData Array Extension
extension Array where Element == LocationData {
    func solidSegments() -> [[CLLocationCoordinate2D]] {
        var segments: [[CLLocationCoordinate2D]] = []
        var currentSegment: [CLLocationCoordinate2D] = []
        
        for point in self {
            let coord = CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
            if point.isPostGap == true {
                if !currentSegment.isEmpty {
                    segments.append(currentSegment)
                }
                currentSegment = [coord]
            } else {
                currentSegment.append(coord)
            }
        }
        if !currentSegment.isEmpty {
            segments.append(currentSegment)
        }
        return segments
    }
    
    func gapSegments() -> [[CLLocationCoordinate2D]] {
        var segments: [[CLLocationCoordinate2D]] = []
        for i in 1..<self.count {
            if self[i].isPostGap == true {
                let prev = self[i - 1]
                let curr = self[i]
                segments.append([
                    CLLocationCoordinate2D(latitude: prev.latitude, longitude: prev.longitude),
                    CLLocationCoordinate2D(latitude: curr.latitude, longitude: curr.longitude)
                ])
            }
        }
        return segments
    }
}

// MARK: - Flow Layout (Simple Implementation)
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = FlowResult(in: proposal.replacingUnspecifiedDimensions().width, subviews: subviews, spacing: spacing)
        return result.size
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = FlowResult(in: bounds.width, subviews: subviews, spacing: spacing)
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + result.frames[index].minX, y: bounds.minY + result.frames[index].minY), proposal: .unspecified)
        }
    }
    
    struct FlowResult {
        var frames: [CGRect] = []
        var size: CGSize = .zero
        
        init(in maxWidth: CGFloat, subviews: Subviews, spacing: CGFloat) {
            var x: CGFloat = 0
            var y: CGFloat = 0
            var lineHeight: CGFloat = 0
            
            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)
                
                if x + size.width > maxWidth && x > 0 {
                    x = 0
                    y += lineHeight + spacing
                    lineHeight = 0
                }
                
                frames.append(CGRect(x: x, y: y, width: size.width, height: size.height))
                lineHeight = max(lineHeight, size.height)
                x += size.width + spacing
            }
            
            self.size = CGSize(width: maxWidth, height: y + lineHeight)
        }
    }
}
