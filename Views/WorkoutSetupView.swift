import SwiftUI

struct WorkoutSetupView: View {
    @ObservedObject var ergManager: RowErgManager

    private struct WorkoutOption: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: String
        let iconColor: Color
    }

    private let options: [WorkoutOption] = [
        WorkoutOption(title: "Single Distance",  subtitle: "目標距離を設定してスタート",      icon: "arrow.right.to.line.alt", iconColor: Color(hex: "5E9EFF")),
        WorkoutOption(title: "Single Time",       subtitle: "目標時間を設定してスタート",      icon: "clock.fill",              iconColor: Color(hex: "A78BFA")),
        WorkoutOption(title: "Single Calories",   subtitle: "目標カロリーを設定してスタート",  icon: "flame.fill",              iconColor: Color(hex: "F97316")),
        WorkoutOption(title: "Fixed Interval",    subtitle: "固定インターバルを設定",          icon: "repeat",                  iconColor: Color(hex: "34D399")),
        WorkoutOption(title: "Variable Interval", subtitle: "可変インターバルを設定",          icon: "repeat.1",                iconColor: Color(hex: "FB7185")),
    ]

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                        workoutRow(for: option, index: index)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }

            if ergManager.isResearchWriteBusy {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        ProgressView().tint(Theme.accent)
                        Text("Sending CSAFE...".localized)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(Theme.accent)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .padding(.bottom, 32)
                }
            }
        }
        .navigationTitle("Workout Setup".localized)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func workoutRow(for option: WorkoutOption, index: Int) -> some View {
        let destination: AnyView = {
            switch index {
            case 0: return AnyView(SingleDistanceSetupView(ergManager: ergManager))
            case 1: return AnyView(SingleTimeSetupView(ergManager: ergManager))
            case 2: return AnyView(SingleCaloriesSetupView(ergManager: ergManager))
            case 3: return AnyView(FixedIntervalSetupView(ergManager: ergManager))
            default: return AnyView(VariableIntervalSetupView(ergManager: ergManager))
            }
        }()

        NavigationLink(destination: destination) {
            HStack(spacing: 16) {
                // Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(option.iconColor.opacity(0.15))
                        .frame(width: 48, height: 48)
                    Image(systemName: option.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(option.iconColor)
                }

                // Labels
                VStack(alignment: .leading, spacing: 4) {
                    Text(option.title.localized)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.textMain)
                    Text(option.subtitle)
                        .font(.subheadline)
                        .foregroundColor(Theme.textSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.textSecondary.opacity(0.5))
            }
            .padding(.vertical, 18)
            .padding(.horizontal, 18)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .padding(.top, index == 0 ? 0 : 12)
    }
}

struct SingleDistanceSetupView: View {
    @ObservedObject var ergManager: RowErgManager
    @State private var distance: String = ""
    @State private var splitDistance: String = ""
    @Environment(\.dismiss) var dismiss
    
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
                
                Button(action: {
                    if let d = Int(distance), let s = Int(splitDistance) {
                        let minSplit = max(100, Int(ceil(Double(d) / 50.0)))
                        let finalSplit = min(max(s, minSplit), d)
                        ergManager.setWorkoutDistance(meters: d, split: finalSplit)
                        dismiss()
                    }
                }) {
                    Text("Send to PM5".localized)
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
    }
}

struct SingleTimeSetupView: View {
    @ObservedObject var ergManager: RowErgManager
    @State private var hours: Int = 0
    @State private var minutes: Int = 2
    @State private var seconds: Int = 0
    @State private var splitMinutes: Int = 0
    @State private var splitSeconds: Int = 30
    @State private var isAutoSplit: Bool = true
    @Environment(\.dismiss) var dismiss
    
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
        (hours * 3600) + (minutes * 60) + seconds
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
                
                Button(action: {
                    let total = totalSeconds
                    if total >= 20 && total <= 36000 {
                        let minSplit = max(20, Int(ceil(Double(total) / 50.0)))
                        let maxSplit = min(total, 5400)
                        let split = min(max(splitMinutes * 60 + splitSeconds, minSplit), maxSplit)
                        ergManager.setWorkoutTime(seconds: total, split: split)
                        dismiss()
                    }
                }) {
                    Text("Send to PM5".localized)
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
    }
}

// MARK: - Fixed Interval Setup
struct FixedIntervalSetupView: View {
    @ObservedObject var ergManager: RowErgManager
    @State private var intervalType: Int = 0 // 0: Distance, 1: Time, 2: Calories
    @State private var distance: String = ""
    @State private var calories: String = ""
    @State private var minutes: Int = 2
    @State private var seconds: Int = 0
    @State private var restMinutes: Int = 1
    @State private var restSeconds: Int = 0
    @Environment(\.dismiss) var dismiss
    
    private var totalSeconds: Int { minutes * 60 + seconds }
    private var totalRestSeconds: Int { min(restMinutes * 60 + restSeconds, 595) }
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
                    
                    Button(action: {
                        if intervalType == 0 {
                            if let d = Int(distance), d >= 100, d <= 60000 {
                                ergManager.setFixedIntervalDistance(meters: d, rest: totalRestSeconds)
                                dismiss()
                            }
                        } else if intervalType == 1 {
                            if totalSeconds >= 20 && totalSeconds <= 3599 {
                                ergManager.setFixedIntervalTime(seconds: totalSeconds, rest: totalRestSeconds)
                                dismiss()
                            }
                        } else {
                            if let c = Int(calories), c >= 5, c <= 999 {
                                ergManager.setFixedIntervalCalories(calories: c, rest: totalRestSeconds)
                                dismiss()
                            }
                        }
                    }) {
                        Text("Send to PM5".localized)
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
    }
}

// MARK: - Variable Interval Setup
struct VariableIntervalSetupView: View {
    @ObservedObject var ergManager: RowErgManager
    @State private var intervals: [VariableIntervalEntry] = []
    @State private var isShowingEditor = false
    @State private var editingIndex: Int? = nil
    @State private var hasPresentedInitialEditor = false
    @Environment(\.dismiss) var dismiss
    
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
                
                Button(action: {
                    ergManager.setVariableIntervalWorkout(intervals: intervals)
                    dismiss()
                }) {
                    Text("Send to PM5".localized)
                        .font(.headline)
                        .foregroundColor(Theme.mainBackground)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Theme.accent)
                        .cornerRadius(30)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .disabled(intervals.isEmpty)
                .opacity(intervals.isEmpty ? 0.5 : 1.0)
            }
        }
        .navigationTitle("Variable Interval".localized)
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

// MARK: - Single Calories Setup
struct SingleCaloriesSetupView: View {
    @ObservedObject var ergManager: RowErgManager
    @State private var calories: String = ""
    @State private var splitCalories: String = ""
    @Environment(\.dismiss) var dismiss
    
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
                
                Button(action: {
                    if let c = Int(calories), let s = Int(splitCalories) {
                        let minSplit = max(5, Int(ceil(Double(c) / 50.0)))
                        let finalSplit = min(max(s, minSplit), c)
                        ergManager.setWorkoutCalories(calories: c, split: finalSplit)
                        dismiss()
                    }
                }) {
                    Text("Send to PM5".localized)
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
    }
}

