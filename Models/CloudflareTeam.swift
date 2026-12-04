import Foundation
import SwiftUI

struct Team: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let plan: String
    let invite_code: String
    let slug: String?
    let owner_id: String
    let created_at: String
    var my_role: String? // Added to support GET /users/:id/team response
    var my_has_manager_share: Int?
    
    let scheduled_for_deletion_at: String?
    let members_scheduled_for_deletion_at: String?
    let live_tracking_visibility: String?

    var hasMyManagerShare: Bool {
        (my_has_manager_share ?? 0) == 1
    }

    var liveTrackingVisibility: LiveTrackingVisibility {
        LiveTrackingVisibility(rawValue: live_tracking_visibility ?? "") ?? .staffOnly
    }

    func canViewLiveTracking(role: String?) -> Bool {
        guard !isSuspended else { return false }
        guard SubscriptionPlan.parse(plan).hasLiveTracking else { return false }
        guard let role, !role.isEmpty, role != "pending" else { return false }
        if role == "owner" || role == "admin" || role == "manager" {
            return true
        }
        return liveTrackingVisibility == .allMembers
    }

    var webDashboardPathKey: String {
        if let slug, !slug.isEmpty {
            return slug
        }
        return id
    }

    var webDashboardURLString: String {
        "https://rowpilot.jp/teams/\(webDashboardPathKey)/"
    }

    var hasCustomSlug: Bool {
        guard let slug else { return false }
        return !slug.isEmpty
    }
}

struct WebCoachAccount: Codable, Identifiable, Equatable {
    let id: String
    let team_id: String
    let email: String
    let display_name: String
    let role: String
    let status: String
    let failed_attempts: Int?
    let locked_until: String?
    let last_login_at: String?
    let created_at: String?

    var isLocked: Bool {
        guard let locked_until else { return false }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fallback = ISO8601DateFormatter()
        guard let date = formatter.date(from: locked_until) ?? fallback.date(from: locked_until) else {
            return false
        }
        return date > Date()
    }
}

struct WebCoachInviteResult: Codable {
    let success: Bool
    let email_sent: Bool?
    let email_reason: String?
    let invite_url: String?
    let coach: WebCoachAccount?
}

struct WebAppApprovalResult: Codable {
    let success: Bool
    let team_id: String
    let team_name: String
    let team_slug: String?
    let role: String
}

extension Team {
    /// 猶予期間（30日間）が終了し、チームがアーカイブ（閲覧のみ）されているか
    var isSuspended: Bool {
        guard let scheduledDeletion = scheduled_for_deletion_at else { return false }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        
        // サーバーが返す日付フォーマットに対応するため、複数のフォーマットでトライ
        var deletionDate = formatter.date(from: scheduledDeletion)
        if deletionDate == nil {
            let fallbackFormatter = ISO8601DateFormatter()
            fallbackFormatter.formatOptions = [.withInternetDateTime]
            deletionDate = fallbackFormatter.date(from: scheduledDeletion)
        }
        
        guard let date = deletionDate else { return false }
        
        // 猶予期間は30日間（サーバー側で設定されたscheduled_for_deletion_atの日時そのものがアーカイブ開始日となる）
        return Date() > date
    }
    
    /// 猶予期間（制限なしで利用可能）が終了し、アーカイブ（機能制限開始）される日
    var gracePeriodEndDate: Date? {
        guard let scheduledDeletion = scheduled_for_deletion_at else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        
        var deletionDate = formatter.date(from: scheduledDeletion)
        if deletionDate == nil {
            let fallbackFormatter = ISO8601DateFormatter()
            fallbackFormatter.formatOptions = [.withInternetDateTime]
            deletionDate = fallbackFormatter.date(from: scheduledDeletion)
        }
        
        return deletionDate
    }
}

enum TeamDisplayHelper {
    static func roleLevel(_ role: String) -> Int {
        switch role.lowercased() {
        case "owner": return 3
        case "admin": return 2
        case "manager": return 1
        case "athlete": return 0
        default: return 0
        }
    }

    static func effectivePlan(for team: Team?, members: [CloudflareUser]) -> String {
        guard let team = team else { return "team" }
        if let owner = members.first(where: { $0.role == "owner" }),
           !owner.entitlement.isEmpty {
            let ownerPlan = SubscriptionPlan.parse(owner.entitlement)
            if ownerPlan.hasTeamFeature || team.isSuspended {
                return owner.entitlement
            }
        }
        return team.plan
    }

    /// オーナーおよび承認待ちを除いたメンバー数（上限カウント対象）
    static func activeMemberCount(members: [CloudflareUser]) -> Int {
        members.filter { $0.role != "pending" && $0.role != "owner" }.count
    }

    static func usedManagerSlots(members: [CloudflareUser]) -> Int {
        members.filter { $0.hasManagerShareBenefit && !hasPersonalManagerPlan(entitlement: $0.entitlement) }.count
    }

    static func usedAdminSlots(members: [CloudflareUser]) -> Int {
        members.filter { $0.role == "admin" }.count
    }

    static func webCoachLimit(for plan: String) -> Int {
        switch SubscriptionPlan.parse(plan) {
        case .max: return 10
        case .team: return 3
        default: return 0
        }
    }

    static func hasPersonalManagerPlan(entitlement: String) -> Bool {
        let plan = SubscriptionPlan.parse(entitlement)
        return plan.isAtLeast(.manager)
    }

    static func hasManagerShareFeature(for plan: String) -> Bool {
        let p = SubscriptionPlan.parse(plan)
        return p.isAtLeast(.team)
    }

    static func managerLimit(for plan: String) -> Int {
        switch SubscriptionPlan.parse(plan) {
        case .team: return 1
        case .max: return 3
        default: return 0
        }
    }

    static func adminLimit(for plan: String) -> Int {
        switch SubscriptionPlan.parse(plan) {
        case .max: return 3
        default: return 0
        }
    }

    static func memberLimit(for plan: String) -> Int {
        switch SubscriptionPlan.parse(plan) {
        case .team: return 30
        case .max: return 100
        default: return 30
        }
    }

    static func displayRole(for role: String) -> String {
        switch role.lowercased() {
        case "owner": return "最高管理者"
        case "admin": return "管理者"
        case "manager": return "Manager"
        case "athlete": return "選手"
        default: return role.capitalized
        }
    }

    static func roleColor(for role: String) -> Color {
        switch role.lowercased() {
        case "owner": return .red
        case "admin": return .orange
        case "manager": return .blue
        case "athlete": return .green
        default: return .gray
        }
    }

    static func planColor(for plan: String) -> Color {
        switch SubscriptionPlan.parse(plan) {
        case .max: return .purple
        case .team: return .orange
        case .manager: return .blue
        default: return .gray
        }
    }

    static func excessMemberIds(team: Team, members: [CloudflareUser]) -> Set<String> {
        guard team.members_scheduled_for_deletion_at != nil else { return [] }

        // オーナーは上限カウントおよび自動削除対象から除外
        let activeMembers = members.filter { $0.role != "pending" && $0.role != "owner" }
        let sortedMembers = activeMembers.sorted { lhs, rhs in
            let lPriority = roleLevel(lhs.role)
            let rPriority = roleLevel(rhs.role)
            if lPriority != rPriority {
                return lPriority > rPriority
            }
            return lhs.created_at < rhs.created_at
        }

        let owner = members.first(where: { $0.role == "owner" })
        let targetPlan = owner?.entitlement ?? team.plan
        let limit = memberLimit(for: targetPlan)

        if sortedMembers.count <= limit {
            return []
        }

        let excessMembers = sortedMembers.suffix(sortedMembers.count - limit)
        return Set(excessMembers.map { $0.id })
    }
}


