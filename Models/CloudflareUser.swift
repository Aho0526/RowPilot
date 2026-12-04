import Foundation

struct CloudflareUser: Codable, Identifiable, Hashable {
    let id: String
    let display_name: String
    let email: String?
    let is_ghost: Int?
    let role: String // owner, admin, manager, athlete, pending
    let has_manager_share: Int?
    let entitlement: String // free, pro, manager, team, max
    let created_at: String
    let weight_kg: Double?

    /// チームからのManager共有枠（managerロール、またはManager共有兼任のadminロール）を持っているか
    var hasManagerShareBenefit: Bool {
        let normalizedRole = role.lowercased()
        if normalizedRole == "manager" { return true }
        if normalizedRole == "admin" && (has_manager_share ?? 0) == 1 { return true }
        return false
    }

    enum CodingKeys: String, CodingKey {
        case id, display_name, email, is_ghost, role, has_manager_share, entitlement, created_at, weight_kg
    }

    init(
        id: String,
        display_name: String,
        email: String? = nil,
        is_ghost: Int? = nil,
        role: String,
        has_manager_share: Int? = nil,
        entitlement: String = "free",
        created_at: String = "",
        weight_kg: Double? = nil
    ) {
        self.id = id
        self.display_name = display_name
        self.email = email
        self.is_ghost = is_ghost
        self.role = role
        self.has_manager_share = has_manager_share
        self.entitlement = entitlement
        self.created_at = created_at
        self.weight_kg = weight_kg
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.display_name = (try? c.decodeIfPresent(String.self, forKey: .display_name)) ?? "No Name"
        self.email = try? c.decodeIfPresent(String.self, forKey: .email)
        self.is_ghost = try? c.decodeIfPresent(Int.self, forKey: .is_ghost)
        self.role = (try? c.decodeIfPresent(String.self, forKey: .role)) ?? "athlete"
        self.has_manager_share = try? c.decodeIfPresent(Int.self, forKey: .has_manager_share)
        self.entitlement = (try? c.decodeIfPresent(String.self, forKey: .entitlement)) ?? "free"
        self.created_at = (try? c.decodeIfPresent(String.self, forKey: .created_at)) ?? ""
        self.weight_kg = try? c.decodeIfPresent(Double.self, forKey: .weight_kg)
    }
}
