import SwiftUI

struct TeamAssignmentsView: View {
    @ObservedObject private var teamViewModel = CloudflareTeamViewModel.shared
    @State private var showCreateSheet = false
    @State private var expandedAssignmentIds: Set<String> = []

    private var canManageAssignments: Bool {
        guard let team = teamViewModel.myTeam, !team.isSuspended else { return false }
        let role = (teamViewModel.myRole ?? "").lowercased()
        return ["owner", "admin", "manager"].contains(role)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    if teamViewModel.assignments.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "checklist")
                                .font(.system(size: 46))
                                .foregroundColor(.white.opacity(0.22))
                            Text("配信中のチーム課題はありません")
                                .font(.headline)
                                .foregroundColor(.white.opacity(0.75))
                            Text("標準メニューや期間内の目標距離を設定すると、各選手の提出・達成状況を自動で追跡できます。")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.55))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 36)
                        .glassCardStyle(glowColor: Theme.accent, opacity: 0.05, cornerRadius: 18)
                    } else {
                        ForEach(teamViewModel.assignments) { assignment in
                            let evaluation = TeamWorkoutAnalyticsEngine.evaluateAssignment(
                                assignment,
                                members: teamViewModel.members,
                                workouts: teamViewModel.teamWorkouts
                            )
                            assignmentCard(evaluation)
                        }
                    }
                }
                .padding()
            }
            .refreshable {
                if let team = teamViewModel.myTeam {
                    await teamViewModel.fetchAssignments(teamID: team.id)
                    await teamViewModel.fetchTeamWorkouts(teamID: team.id)
                }
            }
        }
        .navigationTitle("チーム課題・目標管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if canManageAssignments {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showCreateSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(Theme.accent)
                    }
                }
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            if let team = teamViewModel.myTeam {
                CreateTeamAssignmentSheet(teamID: team.id)
            }
        }
        .task {
            if let team = teamViewModel.myTeam {
                await teamViewModel.fetchAssignments(teamID: team.id)
            }
        }
    }

    private func assignmentCard(_ eval: AssignmentEvaluation) -> some View {
        let assignment = eval.assignment
        let isExpanded = expandedAssignmentIds.contains(assignment.id)
        let completionRate = eval.totalCount > 0 ? Double(eval.completedCount) / Double(eval.totalCount) : 0

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(assignment.title)
                        .font(.headline.weight(.bold))
                        .foregroundColor(.white)

                    HStack(spacing: 8) {
                        Text(assignmentTargetBadge(assignment))
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.accent.opacity(0.2))
                            .foregroundColor(Theme.accent)
                            .clipShape(Capsule())

                        Text("\(assignment.start_date) 〜 \(assignment.due_date)")
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
                Spacer()

                if canManageAssignments, let teamId = teamViewModel.myTeam?.id {
                    Button(role: .destructive) {
                        Task {
                            _ = await teamViewModel.deleteAssignment(teamID: teamId, assignmentID: assignment.id)
                        }
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundColor(.red.opacity(0.85))
                            .padding(6)
                    }
                }
            }

            if let desc = assignment.description, !desc.isEmpty {
                Text(desc)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.72))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("達成者: \(eval.completedCount) / \(eval.totalCount) 名")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("\(Int((completionRate * 100).rounded()))%")
                        .font(.caption.weight(.bold))
                        .foregroundColor(completionRate >= 1.0 ? .green : Theme.accent)
                }
                ProgressView(value: completionRate)
                    .tint(completionRate >= 1.0 ? .green : Theme.accent)
            }

            Button {
                if isExpanded {
                    expandedAssignmentIds.remove(assignment.id)
                } else {
                    expandedAssignmentIds.insert(assignment.id)
                }
            } label: {
                HStack {
                    Text(isExpanded ? "提出状況一覧を閉じる" : "メンバー別の提出状況を見る")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2)
                }
                .foregroundColor(Theme.accent)
                .padding(.top, 2)
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider().background(Color.white.opacity(0.1))
                VStack(spacing: 8) {
                    ForEach(eval.memberStatuses) { st in
                        HStack(spacing: 10) {
                            Image(systemName: st.isCompleted ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(st.isCompleted ? .green : .white.opacity(0.35))
                            Text(st.member.display_name)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.white)
                            Spacer()
                            Text(statusDetailText(assignment: assignment, status: st))
                                .font(.caption2.monospacedDigit())
                                .foregroundColor(st.isCompleted ? .green : .white.opacity(0.6))
                        }
                    }
                }
            }
        }
        .padding()
        .glassCardStyle(glowColor: Theme.accent, opacity: 0.08, cornerRadius: 18)
    }

    private func assignmentTargetBadge(_ a: TeamAssignment) -> String {
        switch a.target_kind {
        case "distance_total":
            let km = (a.target_value ?? 0) / 1000.0
            return String(format: "合計距離 %.1f km", km)
        case "workout_count":
            return "練習回数 \(Int((a.target_value ?? 0).rounded()))回"
        default:
            return "メニュー \(a.piece_key ?? "-")"
        }
    }

    private func statusDetailText(assignment: TeamAssignment, status: AssignmentMemberProgress) -> String {
        switch assignment.target_kind {
        case "distance_total":
            return String(format: "%.1f km", status.accumulatedDistanceM / 1000.0)
        case "workout_count":
            return "\(status.matchedWorkoutsCount) 回"
        default:
            if let best = status.bestWorkout {
                return best.formattedSplitShort
            }
            return "未提出"
        }
    }
}

struct CreateTeamAssignmentSheet: View {
    let teamID: String
    @ObservedObject private var teamViewModel = CloudflareTeamViewModel.shared
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var description: String = ""
    @State private var targetKind: String = "standard_piece"
    @State private var pieceKey: StandardRowingPiece = .m2000
    @State private var workoutMode: String = "any"
    @State private var targetKmText: String = "20"
    @State private var targetCountText: String = "3"
    @State private var startDate: Date = Date()
    @State private var dueDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var isSaving = false

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && startDate <= dueDate
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("課題タイトル")
                                .font(.caption.weight(.bold))
                                .foregroundColor(Theme.accent)
                            TextField("例: 今週の 2000m TT", text: $title)
                                .padding(12)
                                .background(Color.white.opacity(0.08))
                                .cornerRadius(10)
                                .foregroundColor(.white)

                            Text("メモ・説明 (任意)")
                                .font(.caption.weight(.bold))
                                .foregroundColor(Theme.accent)
                            TextField("目標ペースや注意点など", text: $description)
                                .padding(12)
                                .background(Color.white.opacity(0.08))
                                .cornerRadius(10)
                                .foregroundColor(.white)
                        }
                        .padding()
                        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("達成条件")
                                .font(.caption.weight(.bold))
                                .foregroundColor(Theme.accent)

                            Picker("種別", selection: $targetKind) {
                                Text("標準メニュー").tag("standard_piece")
                                Text("期間合計距離").tag("distance_total")
                                Text("練習回数").tag("workout_count")
                            }
                            .pickerStyle(.segmented)

                            if targetKind == "standard_piece" {
                                HStack {
                                    Text("メニュー")
                                        .foregroundColor(.white)
                                    Spacer()
                                    Picker("メニュー", selection: $pieceKey) {
                                        ForEach(StandardRowingPiece.allCases) { p in
                                            Text(p.displayName).tag(p)
                                        }
                                    }
                                    .tint(Theme.accent)
                                }
                            } else if targetKind == "distance_total" {
                                HStack {
                                    Text("目標合計距離 (km)")
                                        .foregroundColor(.white)
                                    Spacer()
                                    TextField("20", text: $targetKmText)
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .frame(width: 90)
                                        .padding(8)
                                        .background(Color.white.opacity(0.08))
                                        .cornerRadius(8)
                                        .foregroundColor(.white)
                                }
                            } else {
                                HStack {
                                    Text("目標回数 (回)")
                                        .foregroundColor(.white)
                                    Spacer()
                                    TextField("3", text: $targetCountText)
                                        .keyboardType(.numberPad)
                                        .multilineTextAlignment(.trailing)
                                        .frame(width: 90)
                                        .padding(8)
                                        .background(Color.white.opacity(0.08))
                                        .cornerRadius(8)
                                        .foregroundColor(.white)
                                }
                            }

                            Picker("対象種目", selection: $workoutMode) {
                                Text("すべて").tag("any")
                                Text("エルゴ").tag("erg")
                                Text("水上").tag("onwater")
                            }
                            .pickerStyle(.segmented)
                        }
                        .padding()
                        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)

                        VStack(alignment: .leading, spacing: 10) {
                            DatePicker("開始日", selection: $startDate, displayedComponents: .date)
                                .foregroundColor(.white)
                                .tint(Theme.accent)
                            DatePicker("期限日", selection: $dueDate, in: startDate..., displayedComponents: .date)
                                .foregroundColor(.white)
                                .tint(Theme.accent)
                        }
                        .padding()
                        .glassCardStyle(glowColor: Theme.accent, opacity: 0.06, cornerRadius: 16)

                        Button {
                            submit()
                        } label: {
                            HStack {
                                if isSaving { ProgressView().tint(.white) }
                                Text(isSaving ? "配信中..." : "課題を配信")
                                    .fontWeight(.bold)
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(isValid ? AnyShapeStyle(Theme.primaryGradient) : AnyShapeStyle(Color.gray.opacity(0.3)))
                            .cornerRadius(14)
                        }
                        .disabled(!isValid || isSaving)
                    }
                    .padding()
                }
            }
            .navigationTitle("課題を作成")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("キャンセル") { dismiss() }
                        .foregroundColor(Theme.accent)
                }
            }
        }
    }

    private func submit() {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"

        let targetVal: Double? = {
            if targetKind == "distance_total" {
                let km = Double(targetKmText.replacingOccurrences(of: ",", with: ".")) ?? 20
                return max(100, km * 1000.0)
            }
            if targetKind == "workout_count" {
                let cnt = Double(targetCountText) ?? 1
                return max(1, cnt)
            }
            return nil
        }()

        isSaving = true
        Task {
            let ok = await teamViewModel.createAssignment(
                teamID: teamID,
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                description: description.trimmingCharacters(in: .whitespacesAndNewlines),
                targetKind: targetKind,
                pieceKey: targetKind == "standard_piece" ? pieceKey.rawValue : nil,
                workoutMode: workoutMode,
                targetValue: targetVal,
                startDate: df.string(from: startDate),
                dueDate: df.string(from: dueDate)
            )
            await MainActor.run {
                isSaving = false
                if ok { dismiss() }
            }
        }
    }
}
