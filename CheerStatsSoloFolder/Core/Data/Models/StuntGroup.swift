import CoreData
import Foundation

@objc(StuntGroup)
public class StuntGroup: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<StuntGroup> {
        return NSFetchRequest<StuntGroup>(entityName: "StuntGroup")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var name: String?
    @NSManaged public var inviteCode: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var groupCreatureLevel: Int16
    @NSManaged public var groupCreatureHP: Double
    @NSManaged public var memberships: NSSet?
    @NSManaged public var sharedSkills: NSSet?
    @NSManaged public var votes: NSSet?
}

// MARK: - Computed Properties

extension StuntGroup {
    /// All members of this group
    var members: [User] {
        guard let memberships = memberships?.allObjects as? [GroupMembership] else { return [] }
        return memberships.compactMap { $0.user }
    }

    /// The current leader of the group
    var leader: User? {
        guard let memberships = memberships?.allObjects as? [GroupMembership] else { return nil }
        return memberships.first { $0.role == "leader" }?.user
    }

    /// All athletes (non-leaders) in the group
    var athletes: [User] {
        guard let memberships = memberships?.allObjects as? [GroupMembership] else { return [] }
        return memberships.filter { $0.role == "athlete" }.compactMap { $0.user }
    }

    /// Member count
    var memberCount: Int {
        memberships?.count ?? 0
    }

    /// Combined group creature state based on all members' contributions
    var combinedCreatureLevel: Int {
        guard let memberships = memberships?.allObjects as? [GroupMembership],
            !memberships.isEmpty
        else { return 0 }

        let members = memberships.compactMap { $0.user }
        guard !members.isEmpty else { return 0 }

        let totalLevel = members.reduce(0.0) { $0 + $1.averageLevel }
        return Int(totalLevel / Double(members.count))
    }

    /// Combined HP from all shared skills
    var combinedCreatureHP: Double {
        guard let skills = sharedSkills?.allObjects as? [Skill], !skills.isEmpty else {
            return groupCreatureHP
        }

        let avgSuccessRate = skills.reduce(0.0) { $0 + $1.successRate } / Double(skills.count)
        return avgSuccessRate * 100
    }

    /// Check if there's an active vote in progress
    var hasActiveVote: Bool {
        guard let votes = votes?.allObjects as? [LeaderVote] else { return false }
        return votes.contains { $0.isActive && ($0.votingEndsAt ?? Date.distantPast) > Date() }
    }
}

// MARK: - Convenience Methods

extension StuntGroup {
    /// Generate a unique 6-character invite code
    static func generateInviteCode() -> String {
        let characters = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  // Removed confusing chars (0, O, 1, I)
        return String((0..<6).map { _ in characters.randomElement()! })
    }

    /// Create a new stunt group with the creator as leader
    static func create(
        name: String,
        creator: User,
        in context: NSManagedObjectContext
    ) -> StuntGroup {
        let group = StuntGroup(context: context)
        group.id = UUID()
        group.name = name
        group.inviteCode = generateInviteCode()
        group.createdAt = Date()
        group.groupCreatureLevel = 0
        group.groupCreatureHP = 100

        // Add creator as leader
        let membership = GroupMembership(context: context)
        membership.id = UUID()
        membership.role = "leader"
        membership.joinedAt = Date()
        membership.user = creator
        membership.group = group

        return group
    }

    /// Add a member to the group as an athlete
    func addMember(_ user: User, in context: NSManagedObjectContext) {
        let membership = GroupMembership(context: context)
        membership.id = UUID()
        membership.role = "athlete"
        membership.joinedAt = Date()
        membership.user = user
        membership.group = self
    }
}
