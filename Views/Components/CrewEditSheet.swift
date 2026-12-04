import SwiftUI

/// クルー情報を編集するためのシート
struct CrewEditSheet: View {
    let recordId: UUID
    let existingCrewInfo: CrewInfo?
    let onSave: (CrewInfo) -> Void
    let onDelete: () -> Void
    
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var teamViewModel = CloudflareTeamViewModel.shared
    @ObservedObject private var subManager = SubscriptionManager.shared
    
    @State private var selectedBoatType: BoatType
    @State private var memberNames: [String]
    @State private var memberIds: [String?]
    @State private var showDeleteConfirmation = false
    @State private var showingSubscription = false
    
    init(recordId: UUID, existingCrewInfo: CrewInfo?, onSave: @escaping (CrewInfo) -> Void, onDelete: @escaping () -> Void) {
        self.recordId = recordId
        self.existingCrewInfo = existingCrewInfo
        self.onSave = onSave
        self.onDelete = onDelete
        
        let defaultType: BoatType = (SubscriptionManager.shared.currentPlan.hasMultiSeatCrew || existingCrewInfo != nil) ? (existingCrewInfo?.boatType ?? .eight) : .singleSculls
        _selectedBoatType = State(initialValue: defaultType)
        _memberNames = State(initialValue: existingCrewInfo?.members ?? Array(repeating: "", count: defaultType.totalSeats))
        var initialIds = existingCrewInfo?.memberIds ?? Array(repeating: nil, count: defaultType.totalSeats)
        while initialIds.count < defaultType.totalSeats { initialIds.append(nil) }
        _memberIds = State(initialValue: Array(initialIds.prefix(defaultType.totalSeats)))
    }

    private var activeTeamMembers: [CloudflareUser] {
        guard let team = teamViewModel.myTeam, !team.isSuspended else { return [] }
        return teamViewModel.members.filter { $0.role.lowercased() != "pending" }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        // MARK: - ボートタイプ選択
                        boatTypeSelector
                        
                        // MARK: - プレビュー
                        previewSection
                        
                        // MARK: - クルー名入力
                        crewNameInputs
                        
                        // MARK: - 削除ボタン（既存データがある場合）
                        if existingCrewInfo != nil {
                            deleteButton
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("クルー編集".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel".localized) {
                        dismiss()
                    }
                    .foregroundColor(Theme.accent)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save".localized) {
                        if selectedBoatType.isMultiSeat && !subManager.currentPlan.hasMultiSeatCrew {
                            showingSubscription = true
                            return
                        }
                        let crewInfo = CrewInfo(boatType: selectedBoatType, members: memberNames, memberIds: memberIds)
                        onSave(crewInfo)
                        dismiss()
                    }
                    .foregroundColor(Theme.accent)
                    .fontWeight(.bold)
                }
            }
            .task {
                if let team = teamViewModel.myTeam, teamViewModel.members.isEmpty {
                    await teamViewModel.fetchMembers(teamID: team.id)
                }
            }
            .confirmationDialog("クルー情報を削除しますか？", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                Button("削除".localized, role: .destructive) {
                    onDelete()
                    dismiss()
                }
                Button("Cancel".localized, role: .cancel) {}
            }
            .sheet(isPresented: $showingSubscription) {
                SubscriptionView()
            }
        }
    }
    
    // MARK: - Boat Type Selector
    
    private var boatTypeSelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("艇種を選択".localized, systemImage: "sailboat.fill")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 10) {
                ForEach(BoatType.allCases) { boatType in
                    boatTypeButton(boatType)
                }
            }
        }
        .padding()
        .background(Theme.cardBackground)
        .cornerRadius(20)
    }
    
    private func boatTypeButton(_ boatType: BoatType) -> some View {
        let isSelected = selectedBoatType == boatType
        let isLocked = boatType.isMultiSeat && !subManager.currentPlan.hasMultiSeatCrew
        
        return Button(action: {
            if isLocked {
                showingSubscription = true
            } else {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    selectedBoatType = boatType
                    // 座席数が変わるのでメンバー配列を調整
                    adjustMemberNames(for: boatType)
                }
            }
        }) {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(isSelected ? Theme.accent : Theme.accent.opacity(0.15))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: boatType.iconName)
                        .font(.system(size: 18))
                        .foregroundColor(isSelected ? .white : Theme.accent)
                        .frame(width: 44, height: 44)
                    
                    if isLocked {
                        Text("PRO")
                            .font(.system(size: 8, weight: .black))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Theme.accent)
                            .clipShape(Capsule())
                            .offset(x: 6, y: -4)
                    }
                }
                
                Text(boatType.rawValue)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(isSelected ? Theme.accent : Theme.textMain)
                
                Text(boatType.displayName)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(1)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? Theme.accent.opacity(0.15) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Theme.accent : Color.clear, lineWidth: 2)
            )
        }
    }
    
    // MARK: - Preview Section
    
    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("プレビュー".localized, systemImage: "eye.fill")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)
            
            BoatDiagramView(
                crewInfo: CrewInfo(boatType: selectedBoatType, members: memberNames, memberIds: memberIds)
            )
        }
        .padding()
        .background(Theme.cardBackground)
        .cornerRadius(20)
    }
    
    // MARK: - Crew Name Inputs
    
    private var crewNameInputs: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("クルー名".localized, systemImage: "person.text.rectangle.fill")
                .font(Theme.subHeaderFont())
                .foregroundColor(Theme.textMain)
            
            let labels = selectedBoatType.seatLabels
            
            ForEach(0..<selectedBoatType.totalSeats, id: \.self) { index in
                let isCox = selectedBoatType.hasCoxswain && index == selectedBoatType.totalSeats - 1
                
                HStack(spacing: 12) {
                    // 座席ラベルバッジ
                    ZStack {
                        Circle()
                            .fill(isCox ? Color.orange.opacity(0.2) : Theme.accent.opacity(0.2))
                            .frame(width: 36, height: 36)
                        
                        if isCox {
                            Image(systemName: "megaphone.fill")
                                .font(.system(size: 14))
                                .foregroundColor(.orange)
                        } else {
                            Text(labels[index])
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(Theme.accent)
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            if isCox {
                                Text("コックス".localized)
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            } else {
                                Text(seatDescription(index: index, labels: labels))
                                    .font(.caption)
                                    .foregroundColor(Theme.textSecondary)
                            }
                            if index < memberIds.count, let linkedId = memberIds[index], !linkedId.isEmpty {
                                Label("連携済", systemImage: "link.circle.fill")
                                    .font(.caption2)
                                    .foregroundColor(.green)
                            }
                        }

                        HStack(spacing: 8) {
                            TextField("名前を入力", text: memberNameBinding(at: index))
                                .textFieldStyle(.plain)
                                .font(.body)
                                .foregroundColor(Theme.textMain)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Theme.background.opacity(0.5))
                                .cornerRadius(10)

                            if !activeTeamMembers.isEmpty {
                                Menu {
                                    ForEach(activeTeamMembers) { member in
                                        Button(member.display_name) {
                                            if index < memberNames.count {
                                                memberNames[index] = member.display_name
                                            }
                                            if index < memberIds.count {
                                                memberIds[index] = member.id
                                            }
                                        }
                                    }
                                    if index < memberIds.count, memberIds[index] != nil {
                                        Divider()
                                        Button("連携を解除", role: .destructive) {
                                            memberIds[index] = nil
                                        }
                                    }
                                } label: {
                                    Image(systemName: (index < memberIds.count && memberIds[index] != nil) ? "person.crop.circle.badge.checkmark" : "person.crop.circle.badge.plus")
                                        .font(.title3)
                                        .foregroundColor(Theme.accent)
                                        .padding(6)
                                        .background(Theme.accent.opacity(0.12))
                                        .cornerRadius(8)
                                }
                            }
                        }
                    }
                }
                
                if index < selectedBoatType.totalSeats - 1 {
                    Divider()
                        .background(Theme.textSecondary.opacity(0.2))
                }
            }
        }
        .padding()
        .background(Theme.cardBackground)
        .cornerRadius(20)
    }
    
    // MARK: - Delete Button
    
    private var deleteButton: some View {
        Button(action: {
            showDeleteConfirmation = true
        }) {
            HStack {
                Image(systemName: "trash.fill")
                Text("クルー情報を削除".localized)
            }
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundColor(.red)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.red.opacity(0.1))
            .cornerRadius(14)
        }
    }
    
    // MARK: - Helpers
    
    private func memberNameBinding(at index: Int) -> Binding<String> {
        Binding<String>(
            get: {
                guard index < memberNames.count else { return "" }
                return memberNames[index]
            },
            set: { newValue in
                guard index < memberNames.count else { return }
                memberNames[index] = newValue
                if index < memberIds.count, let linkedId = memberIds[index] {
                    let matchedMemberName = activeTeamMembers.first(where: { $0.id == linkedId })?.display_name
                    if matchedMemberName != newValue {
                        memberIds[index] = nil
                    }
                }
            }
        )
    }

    private func adjustMemberNames(for boatType: BoatType) {
        let targetCount = boatType.totalSeats
        if memberNames.count < targetCount {
            memberNames.append(contentsOf: Array(repeating: "", count: targetCount - memberNames.count))
        } else if memberNames.count > targetCount {
            memberNames = Array(memberNames.prefix(targetCount))
        }
        if memberIds.count < targetCount {
            memberIds.append(contentsOf: Array(repeating: nil, count: targetCount - memberIds.count))
        } else if memberIds.count > targetCount {
            memberIds = Array(memberIds.prefix(targetCount))
        }
    }
    
    private func seatDescription(index: Int, labels: [String]) -> String {
        let label = labels[index]
        switch label {
        case "Bow": return "バウ（1番）"
        case "Stroke": return "ストローク（\(selectedBoatType.rowerCount)番）"
        default: return "\(label)番"
        }
    }
}
