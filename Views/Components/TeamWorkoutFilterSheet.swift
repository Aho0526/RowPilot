import SwiftUI

struct TeamWorkoutFilterSheet: View {
    @Binding var filter: TeamWorkoutFilterState
    let athleteOptions: [TeamWorkoutAthleteOption]
    let allWorkouts: [CloudflareWorkoutRecord]
    @Environment(\.dismiss) private var dismiss

    private var matchedCount: Int {
        filter.apply(to: allWorkouts).count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        keywordSection
                        athleteSection
                        typeSection
                        standardPieceSection
                        tagAndRPESection
                        reviewSection
                        periodSection
                        actionButtonsSection
                    }
                    .padding()
                }
            }
            .navigationTitle("記録の絞り込み")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("リセット") {
                        filter.reset()
                    }
                    .foregroundColor(filter.isActive ? .orange : .white.opacity(0.35))
                    .disabled(!filter.isActive)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("閉じる") {
                        dismiss()
                    }
                    .foregroundColor(Theme.accent)
                }
            }
        }
    }

    private var keywordSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("キーワード", systemImage: "magnifyingglass")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            HStack(spacing: 8) {
                TextField("選手名・メモ・艇種で検索", text: $filter.query)
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                if !filter.query.isEmpty {
                    Button(action: { filter.query = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.white.opacity(0.45))
                    }
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.06))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
            )
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
    }

    private var athleteSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("選手", systemImage: "person.fill")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            HStack {
                Text("対象選手")
                    .font(.subheadline)
                    .foregroundColor(.white)
                Spacer()
                Picker("選手", selection: $filter.athleteId) {
                    Text("すべての選手").tag("")
                    ForEach(athleteOptions) { option in
                        Text(option.name).tag(option.id)
                    }
                }
                .tint(Theme.accent)
            }
            .padding(12)
            .background(Color.white.opacity(0.06))
            .cornerRadius(12)
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
    }

    private var typeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("種目", systemImage: "figure.rower")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            Picker("種目", selection: $filter.type) {
                ForEach(TeamWorkoutTypeFilter.allCases) { typeCase in
                    Text(typeCase.displayName).tag(typeCase)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
    }

    private var standardPieceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("標準メニュー", systemImage: "trophy")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            HStack {
                Text("対象メニュー")
                    .font(.subheadline)
                    .foregroundColor(.white)
                Spacer()
                Picker("標準メニュー", selection: $filter.standardPiece) {
                    Text("すべて").tag(StandardRowingPiece?.none)
                    ForEach(StandardRowingPiece.allCases) { piece in
                        Text(piece.displayName).tag(Optional(piece))
                    }
                }
                .tint(Theme.accent)
            }
            .padding(12)
            .background(Color.white.opacity(0.06))
            .cornerRadius(12)
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
    }

    private var tagAndRPESection: some View {
        let tags = TeamWorkoutFilterState.tagOptions(from: allWorkouts)
        return VStack(alignment: .leading, spacing: 12) {
            Label("タグ・RPE", systemImage: "tag.fill")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            HStack {
                Text("タグ")
                    .font(.subheadline)
                    .foregroundColor(.white)
                Spacer()
                Picker("タグ", selection: $filter.selectedTag) {
                    Text("すべて").tag("")
                    ForEach(tags, id: \.self) { t in
                        Text(t).tag(t)
                    }
                }
                .tint(Theme.accent)
            }
            .padding(12)
            .background(Color.white.opacity(0.06))
            .cornerRadius(12)

            HStack {
                Text("最小RPE")
                    .font(.subheadline)
                    .foregroundColor(.white)
                Spacer()
                Picker("最小RPE", selection: $filter.minRPE) {
                    Text("指定なし").tag(Int?.none)
                    ForEach(1...10, id: \.self) { v in
                        Text("\(v)以上").tag(Optional(v))
                    }
                }
                .tint(Theme.accent)
            }
            .padding(12)
            .background(Color.white.opacity(0.06))
            .cornerRadius(12)
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
    }

    private var reviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("コーチ確認状況", systemImage: "checkmark.seal.fill")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            Picker("確認状態", selection: $filter.reviewStatus) {
                ForEach(TeamWorkoutReviewFilter.allCases) { st in
                    Text(st.displayName).tag(st)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
    }

    private var periodSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("期間", systemImage: "calendar")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(Theme.accent)

            HStack {
                Text("表示期間")
                    .font(.subheadline)
                    .foregroundColor(.white)
                Spacer()
                Picker("期間", selection: $filter.period) {
                    ForEach(TeamWorkoutPeriodFilter.allCases) { periodCase in
                        Text(periodCase.displayName).tag(periodCase)
                    }
                }
                .tint(Theme.accent)
            }
            .padding(12)
            .background(Color.white.opacity(0.06))
            .cornerRadius(12)

            if filter.period == .custom {
                VStack(spacing: 10) {
                    HStack {
                        Toggle("開始日", isOn: $filter.useCustomFrom)
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .tint(Theme.accent)
                        if filter.useCustomFrom {
                            DatePicker(
                                "",
                                selection: $filter.customFromDate,
                                displayedComponents: .date
                            )
                            .labelsHidden()
                            .environment(\.locale, Locale(identifier: "ja_JP"))
                            .tint(Theme.accent)
                        }
                    }
                    .padding(12)
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)

                    HStack {
                        Toggle("終了日", isOn: $filter.useCustomTo)
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .tint(Theme.accent)
                        if filter.useCustomTo {
                            DatePicker(
                                "",
                                selection: $filter.customToDate,
                                displayedComponents: .date
                            )
                            .labelsHidden()
                            .environment(\.locale, Locale(identifier: "ja_JP"))
                            .tint(Theme.accent)
                        }
                    }
                    .padding(12)
                    .background(Color.white.opacity(0.05))
                    .cornerRadius(12)
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
    }

    private var actionButtonsSection: some View {
        VStack(spacing: 12) {
            Text("該当する記録: \(matchedCount) 件")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.white.opacity(0.65))

            HStack(spacing: 12) {
                Button(action: { filter.reset() }) {
                    Text("条件をリセット")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(filter.isActive ? .white : .white.opacity(0.35))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.08))
                        .cornerRadius(14)
                }
                .disabled(!filter.isActive)

                Button(action: { dismiss() }) {
                    Text("結果を見る")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.primaryGradient)
                        .cornerRadius(14)
                }
            }
        }
        .padding(.top, 4)
    }
}
