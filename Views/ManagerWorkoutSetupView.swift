import SwiftUI

/// マネージャー用ワークアウト設定画面
/// 接続中の全PM5に共通の距離・時間設定を送信する
struct ManagerWorkoutSetupView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    // ヘッダー (二重タイトルを避けるため、Workout Setup テキストは削除し、件数表示のみを上部に配置)
                    VStack(spacing: 8) {
                        Text("\(viewModel.connectedDevices.count)\("Bulk Send Message".localized)")
                            .font(.subheadline)
                            .foregroundColor(Theme.textSecondary)
                    }
                    .padding(.top, 10)
                    
                    // ワークアウトタイプ選択
                    VStack(spacing: 16) {
                        NavigationLink {
                            ManagerDistanceSetupView(viewModel: viewModel)
                        } label: {
                            ManagerWorkoutButton(title: "Single Distance".localized, icon: "arrow.right.to.line.alt",
                                                 subtitle: "100m 〜 60,000m")
                        }
                        
                        NavigationLink {
                            ManagerTimeSetupView(viewModel: viewModel)
                        } label: {
                            ManagerWorkoutButton(title: "Single Time".localized, icon: "clock.fill",
                                                 subtitle: "Min duration is 20s".localized)
                        }

                        NavigationLink {
                            ManagerCaloriesSetupView(viewModel: viewModel)
                        } label: {
                            ManagerWorkoutButton(title: "Single Calories".localized, icon: "flame.fill",
                                                 subtitle: "5cal 〜 65,535cal")
                        }
                        
                        NavigationLink {
                            ManagerIntervalSetupView(viewModel: viewModel)
                        } label: {
                            ManagerWorkoutButton(title: "Fixed Interval".localized, icon: "repeat",
                                                 subtitle: "Fixed distance or time intervals")
                        }
                        
                        NavigationLink {
                            ManagerVariableIntervalSetupView(viewModel: viewModel)
                        } label: {
                            ManagerWorkoutButton(title: "Variable Interval".localized, icon: "repeat.1",
                                                 subtitle: "Different duration/rest per interval")
                        }
                    }
                    
                    // 送信中インジケーター
                    if viewModel.isSending {
                        HStack {
                            ProgressView()
                                .scaleEffect(1.2)
                                .tint(Theme.accent)
                            Text("Sending CSAFE...".localized)
                                .foregroundColor(Theme.accent)
                                .bold()
                        }
                        .padding(.vertical, 10)
                    }
                    
                    // 接続中PM5一覧（コンパクト表示 - 横スクロールスワイプ可能）
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Connected PM5s".localized)
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                            .padding(.horizontal, 4)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(viewModel.connectedDevices, id: \.identifier) { device in
                                    let isDisconnected = viewModel.disconnectedDeviceIDs.contains(device.identifier)
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(isDisconnected ? Color.gray : Color.green)
                                            .frame(width: 8, height: 8)
                                        Text(device.name ?? "Unknown PM5")
                                            .font(.caption)
                                            .foregroundColor(isDisconnected ? .gray : Theme.textMain)
                                        if isDisconnected {
                                            Text("Reconnecting".localized)
                                                .font(.caption2)
                                                .foregroundColor(.gray)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.08))
                                    .cornerRadius(8)
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)
                }
                .padding()
            }
        }
        .navigationTitle("Workout Setup".localized)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Workout Button
struct ManagerWorkoutButton: View {
    let title: String
    let icon: String
    let subtitle: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title2)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title2)
                    .fontWeight(.bold)
                Text(subtitle)
                    .font(.caption)
                    .opacity(0.8)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.title3)
                .opacity(0.6)
        }
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .frame(height: 100)
        .background(Theme.primaryGradient)
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.3), radius: 10, x: 0, y: 5)
    }
}

// MARK: - Distance Setup
struct ManagerDistanceSetupView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    @State private var distance: String = ""
    @State private var splitDistance: String = ""
    @State private var navigateToDashboard: Bool = false
    
    private var isSendDisabled: Bool {
        guard let d = Int(distance), d >= 100, d <= 60000 else { return true }
        if let s = Int(splitDistance) {
            let minSplit = max(100, Int(ceil(Double(d) / 50.0)))
            if s < minSplit || s > d {
                return true
            }
        } else {
            return true
        }
        return false
    }
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 24) {
                Text("Single Distance".localized)
                    .font(Theme.headerFont())
                    .foregroundColor(Theme.textMain)
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Distance".localized + " (m)")
                        .foregroundColor(Theme.textSecondary)
                    TextField("100 - 60000", text: $distance)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                        .padding()
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)
                        .foregroundColor(.white)
                        .font(.title)
                        .onChange(of: distance) { _, newValue in
                            if let d = Int(newValue), d > 0 {
                                // 距離が入力されたら、自動でその1/5をスプリットに設定
                                let clampedD = min(d, 60000)
                                let minSplit = max(100, Int(ceil(Double(clampedD) / 50.0)))
                                let autoSplit = min(max(clampedD / 5, minSplit), clampedD)
                                splitDistance = "\(autoSplit)"
                            }
                        }
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Split Distance".localized + " (m)")
                        .foregroundColor(Theme.textSecondary)
                    TextField("Min 100m", text: $splitDistance)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                        .padding()
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)
                        .foregroundColor(.white)
                        .font(.title2)
                }
                
                Text("Distance Range".localized)
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
                
                Text("※ \(viewModel.connectedDevices.count)\("Bulk Send Message".localized)")
                    .font(.subheadline)
                    .foregroundColor(Theme.accent)
                
                Button(action: {
                    if let d = Int(distance), d >= 100, d <= 60000, let s = Int(splitDistance) {
                        let minSplit = max(100, Int(ceil(Double(d) / 50.0)))
                        let finalSplit = min(max(s, minSplit), d)
                        viewModel.resetAndStartWorkout(distance: d, split: finalSplit)
                    }
                }) {
                    Text("Send to all PM5s".localized)
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Theme.primaryGradient)
                        .cornerRadius(12)
                }
                .disabled(isSendDisabled)
                
                Spacer()
            }
            .padding()
        }
        .navigationTitle("Distance Setup".localized)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完了".localized) {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .navigationDestination(isPresented: $navigateToDashboard) {
            ManagerWorkoutDashboardView(viewModel: viewModel)
        }
        .onChange(of: viewModel.showDashboard) { _, newValue in
            if newValue {
                navigateToDashboard = true
                viewModel.showDashboard = false
            }
        }
    }
}

// MARK: - Time Setup
struct ManagerTimeSetupView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    @State private var hours: Int = 0
    @State private var minutes: Int = 2
    @State private var seconds: Int = 0
    @State private var splitMinutes: Int = 0
    @State private var splitSeconds: Int = 30
    @State private var navigateToDashboard: Bool = false
    
    @State private var isAutoSplit: Bool = true
    
    private var isSendDisabled: Bool {
        let total = totalSeconds
        if total < 20 || total > 36000 { return true }
        if !isAutoSplit {
            let split = splitMinutes * 60 + splitSeconds
            let minSplit = max(20, Int(ceil(Double(total) / 50.0)))
            let maxSplit = min(total, 5400)
            if split < minSplit || split > maxSplit {
                return true
            }
        }
        return false
    }
    
    private var totalSeconds: Int {
        hours * 3600 + minutes * 60 + seconds
    }
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 24) {
                Text("Single Time".localized)
                    .font(Theme.headerFont())
                    .foregroundColor(Theme.textMain)
                
                HStack(spacing: 0) {
                    TimePickerColumn(value: $hours, range: 0...10, label: "hh")
                    Text(":").font(.title).foregroundColor(.white).offset(y: -10)
                    TimePickerColumn(value: $minutes, range: 0...59, label: "mm")
                    Text(":").font(.title).foregroundColor(.white).offset(y: -10)
                    TimePickerColumn(value: $seconds, range: 0...59, label: "ss")
                }
                .padding()
                .background(Color.white.opacity(0.05))
                .cornerRadius(16)
                .onChange(of: totalSeconds) { _, newValue in
                    if isAutoSplit {
                        let effective = min(max(newValue, 20), 36000)
                        let minSplit = max(20, Int(ceil(Double(effective) / 50.0)))
                        let rawSplit = effective / 5
                        let autoSplit = min(max(rawSplit, minSplit), min(effective, 5400))
                        splitMinutes = autoSplit / 60
                        splitSeconds = autoSplit % 60
                    }
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Split Time".localized + " (max 90:00)")
                            .foregroundColor(Theme.textSecondary)
                        Spacer()
                        Button(action: { isAutoSplit.toggle() }) {
                            Text(isAutoSplit ? "Auto (1/5)".localized : "Manual".localized)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(isAutoSplit ? Theme.accent.opacity(0.2) : Color.gray.opacity(0.2))
                                .foregroundColor(isAutoSplit ? Theme.accent : .gray)
                                .cornerRadius(8)
                        }
                    }
                    
                    HStack(spacing: 0) {
                        TimePickerColumn(value: $splitMinutes, range: 0...90, label: "mm")
                            .disabled(isAutoSplit)
                        Text(":").font(.title).foregroundColor(.white).offset(y: -10)
                        TimePickerColumn(value: $splitSeconds, range: 0...59, label: "ss")
                            .disabled(isAutoSplit)
                    }
                    .padding()
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(16)
                    .opacity(isAutoSplit ? 0.6 : 1.0)
                    .onChange(of: splitMinutes) { _, newMin in
                        if newMin >= 90 { splitSeconds = 0 }
                    }
                }
                
                Text("※ \(viewModel.connectedDevices.count)\("Bulk Send Message".localized)")
                    .font(.subheadline)
                    .foregroundColor(Theme.accent)
                
                Button(action: {
                    if totalSeconds >= 20 && totalSeconds <= 36000 {
                        let minSplit = max(20, Int(ceil(Double(totalSeconds) / 50.0)))
                        let maxSplit = min(totalSeconds, 5400)
                        let split = min(max(splitMinutes * 60 + splitSeconds, minSplit), maxSplit)
                        viewModel.resetAndStartWorkout(time: totalSeconds, split: split)
                    }
                }) {
                    Text("Send to all PM5s".localized)
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Theme.primaryGradient)
                        .cornerRadius(12)
                }
                .disabled(isSendDisabled)
                
                Text("Min Time Message".localized)
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
                
                Spacer()
            }
            .padding()
        }
        .navigationTitle("Time Setup".localized)
        .navigationDestination(isPresented: $navigateToDashboard) {
            ManagerWorkoutDashboardView(viewModel: viewModel)
        }
        .onChange(of: viewModel.showDashboard) { _, newValue in
            if newValue {
                navigateToDashboard = true
                viewModel.showDashboard = false
            }
        }
    }
}

// MARK: - Interval Setup
struct ManagerIntervalSetupView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    @State private var intervalType: Int = 0 // 0: Distance, 1: Time, 2: Calories
    
    // Distance Interval
    @State private var distance: String = ""
    
    // Calories Interval
    @State private var calories: String = ""
    
    // Time Interval
    @State private var minutes: Int = 2
    @State private var seconds: Int = 0
    
    // Rest Time (Max 9:55)
    @State private var restMinutes: Int = 1
    @State private var restSeconds: Int = 0
    
    @State private var navigateToDashboard: Bool = false
    
    private var totalSeconds: Int {
        minutes * 60 + seconds
    }
    
    private var totalRestSeconds: Int {
        min(restMinutes * 60 + restSeconds, 595) // Max 9:55
    }

    private var isSendDisabled: Bool {
        if intervalType == 0 {
            guard let d = Int(distance) else { return true }
            return d < 100 || d > 60000
        } else if intervalType == 1 {
            return totalSeconds < 20 || totalSeconds > 3599
        } else {
            guard let c = Int(calories) else { return true }
            return c < 5 || c > 999
        }
    }
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 24) {
                    Text("Fixed Interval".localized)
                        .font(Theme.headerFont())
                        .foregroundColor(Theme.textMain)
                    
                    Picker("Interval Type", selection: $intervalType) {
                        Text("Distance".localized).tag(0)
                        Text("Time".localized).tag(1)
                        Text("Calories".localized).tag(2)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    
                    if intervalType == 0 {
                        // Distance Setup
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Interval Distance".localized + " (m)")
                                .foregroundColor(Theme.textSecondary)
                            TextField("100 - 60000", text: $distance)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.plain)
                                .padding()
                                .background(Color.white.opacity(0.1))
                                .cornerRadius(12)
                                .foregroundColor(.white)
                                .font(.title)
                        }
                    } else if intervalType == 1 {
                        // Time Setup
                        VStack(spacing: 8) {
                            Text("Interval Time".localized + " (0:20 - 59:59)")
                                .foregroundColor(Theme.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            
                            HStack(spacing: 0) {
                                Spacer()
                                TimePickerColumn(value: $minutes, range: 0...59, label: "mm")
                                Text(":").font(.title).foregroundColor(.white).offset(y: -10)
                                TimePickerColumn(value: $seconds, range: 0...59, label: "ss")
                                Spacer()
                            }
                            .padding()
                            .background(Color.white.opacity(0.05))
                            .cornerRadius(16)
                        }
                    } else {
                        // Calories Setup
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Interval Calories".localized + " (cal)")
                                .foregroundColor(Theme.textSecondary)
                            TextField("5 - 999", text: $calories)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.plain)
                                .padding()
                                .background(Color.white.opacity(0.1))
                                .cornerRadius(12)
                                .foregroundColor(.white)
                                .font(.title)
                        }
                    }
                    
                    // Rest Time Setup
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Rest Duration (Max 9:55)".localized)
                            .foregroundColor(Theme.textSecondary)
                        
                        HStack(spacing: 0) {
                            Spacer()
                            TimePickerColumn(value: $restMinutes, range: 0...9, label: "mm")
                            Text(":").font(.title).foregroundColor(.white).offset(y: -10)
                            TimePickerColumn(value: $restSeconds, range: 0...59, label: "ss")
                            Spacer()
                        }
                        .padding()
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(16)
                    }
                    
                    Text("※ \(viewModel.connectedDevices.count)\("Bulk Send Message".localized)")
                        .font(.subheadline)
                        .foregroundColor(Theme.accent)
                    
                    Button(action: {
                        if intervalType == 0 {
                            if let d = Int(distance), d >= 100, d <= 60000 {
                                viewModel.resetAndStartIntervalWorkout(distance: d, rest: totalRestSeconds)
                            }
                        } else if intervalType == 1 {
                            if totalSeconds >= 20 && totalSeconds <= 3599 {
                                viewModel.resetAndStartIntervalWorkout(time: totalSeconds, rest: totalRestSeconds)
                            }
                        } else {
                            if let c = Int(calories), c >= 5, c <= 999 {
                                viewModel.resetAndStartIntervalWorkout(calories: c, rest: totalRestSeconds)
                            }
                        }
                    }) {
                        Text("Send to all PM5s".localized)
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Theme.primaryGradient)
                            .cornerRadius(12)
                    }
                    .disabled(isSendDisabled)
                    
                    Spacer()
                }
                .padding()
            }
        }
        .navigationTitle("Interval Setup".localized)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完了".localized) {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .navigationDestination(isPresented: $navigateToDashboard) {
            ManagerWorkoutDashboardView(viewModel: viewModel)
        }
        .onChange(of: viewModel.showDashboard) { _, newValue in
            if newValue {
                navigateToDashboard = true
                viewModel.showDashboard = false
            }
        }
    }
}

// MARK: - Variable Interval Setup
struct ManagerVariableIntervalSetupView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    @State private var intervals: [VariableIntervalEntry] = []
    @State private var isShowingEditor = false
    @State private var editingIndex: Int? = nil
    @State private var hasPresentedInitialEditor = false
    @State private var navigateToDashboard: Bool = false
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                // Main List
                List {
                    ForEach(intervals.indices, id: \.self) { index in
                        VariableIntervalRowView(
                            index: index,
                            entry: intervals[index],
                            onCopy: {
                                copyInterval(at: index)
                            },
                            onTap: {
                                editingIndex = index
                                isShowingEditor = true
                            }
                        )
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                    .onDelete(perform: deleteIntervals)
                    .onMove(perform: moveIntervals)
                    
                    // Add Button
                    Button(action: {
                        editingIndex = nil
                        isShowingEditor = true
                    }) {
                        Text(intervals.count >= 50 ? "Max 50 Intervals Reached".localized : (intervals.isEmpty ? "Add Interval".localized : "Add Next Interval".localized))
                            .font(.headline)
                            .foregroundColor(Theme.mainBackground)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.white)
                            .cornerRadius(30)
                    }
                    .disabled(intervals.count >= 50)
                    .opacity(intervals.count >= 50 ? 0.45 : 1.0)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 24, leading: 40, bottom: 24, trailing: 40))
                }
                .listStyle(PlainListStyle())
                .padding(.top, 16)
                
                // 送信ボタン
                VStack(spacing: 8) {
                    Text("※ \(viewModel.connectedDevices.count)\("Bulk Send Message".localized)")
                        .font(.caption)
                        .foregroundColor(Theme.accent)
                    
                    Button(action: {
                        viewModel.resetAndStartVariableIntervalWorkout(intervals: intervals)
                    }) {
                        Text("Send to all PM5s".localized)
                            .font(.headline)
                            .foregroundColor(Theme.mainBackground)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Theme.accent)
                            .cornerRadius(30)
                    }
                    .disabled(intervals.isEmpty)
                    .opacity(intervals.isEmpty ? 0.5 : 1.0)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Variable Interval".localized)
        .navigationDestination(isPresented: $navigateToDashboard) {
            ManagerWorkoutDashboardView(viewModel: viewModel)
        }
        .onChange(of: viewModel.showDashboard) { _, newValue in
            if newValue { navigateToDashboard = true; viewModel.showDashboard = false }
        }
        .onAppear {
            if intervals.isEmpty && !hasPresentedInitialEditor {
                hasPresentedInitialEditor = true
                isShowingEditor = true
            }
        }
        .sheet(isPresented: $isShowingEditor, onDismiss: { editingIndex = nil }) {
            let isEditingExisting = editingIndex != nil && intervals.indices.contains(editingIndex!)
            let currentEntry = isEditingExisting ? intervals[editingIndex!] : intervals.last
            VariableIntervalEditorView(
                entry: currentEntry,
                isEditing: isEditingExisting
            ) { newEntry in
                if let index = editingIndex, intervals.indices.contains(index) {
                    intervals[index] = newEntry
                } else if intervals.count < 50 {
                    intervals.append(newEntry)
                }
                editingIndex = nil
            }
        }
    }
    
    private func copyInterval(at index: Int) {
        guard intervals.count < 50, intervals.indices.contains(index) else { return }
        let entryToCopy = intervals[index]
        intervals.insert(entryToCopy, at: index + 1)
    }
    
    private func deleteIntervals(at offsets: IndexSet) {
        editingIndex = nil
        intervals.remove(atOffsets: offsets)
    }
    
    private func moveIntervals(from source: IndexSet, to destination: Int) {
        intervals.move(fromOffsets: source, toOffset: destination)
    }
}

// MARK: - Manager Calories Setup
struct ManagerCaloriesSetupView: View {
    @ObservedObject var viewModel: PM5ManagerViewModel
    @State private var calories: String = ""
    @State private var splitCalories: String = ""
    @State private var navigateToDashboard: Bool = false
    
    private var isSendDisabled: Bool {
        guard let c = Int(calories), c >= 5 && c <= 65535 else { return true }
        if let s = Int(splitCalories) {
            let minSplit = max(5, Int(ceil(Double(c) / 50.0)))
            if s < minSplit || s > c {
                return true
            }
        } else {
            return true
        }
        return false
    }
    
    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 24) {
                Text("Single Calories".localized)
                    .font(Theme.headerFont())
                    .foregroundColor(Theme.textMain)
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Calories".localized + " (cal)")
                        .foregroundColor(Theme.textSecondary)
                    TextField("5 - 65535", text: $calories)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                        .padding()
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)
                        .foregroundColor(.white)
                        .font(.title)
                        .onChange(of: calories) { _, newValue in
                            if let c = Int(newValue) {
                                let autoSplit = c / 5
                                splitCalories = "\(max(autoSplit, 5))"
                            }
                        }
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Split Calories".localized + " (cal)")
                        .foregroundColor(Theme.textSecondary)
                    TextField("Min 5 cal", text: $splitCalories)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                        .padding()
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)
                        .foregroundColor(.white)
                        .font(.title2)
                }
                
                Text("Calories Range".localized)
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
                
                Text("※ \(viewModel.connectedDevices.count)\("Bulk Send Message".localized)")
                    .font(.subheadline)
                    .foregroundColor(Theme.accent)
                
                Button(action: {
                    if let c = Int(calories), let s = Int(splitCalories) {
                        let minSplit = max(5, Int(ceil(Double(c) / 50.0)))
                        let finalSplit = min(max(s, minSplit), c)
                        viewModel.resetAndStartWorkout(calories: c, split: finalSplit)
                    }
                }) {
                    Text("Send to all PM5s".localized)
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Theme.primaryGradient)
                        .cornerRadius(12)
                }
                .disabled(isSendDisabled)
                
                Spacer()
            }
            .padding()
        }
        .navigationTitle("Calories Setup".localized)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完了".localized) {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .navigationDestination(isPresented: $navigateToDashboard) {
            ManagerWorkoutDashboardView(viewModel: viewModel)
        }
        .onChange(of: viewModel.showDashboard) { _, newValue in
            if newValue {
                navigateToDashboard = true
                viewModel.showDashboard = false
            }
        }
    }
}
