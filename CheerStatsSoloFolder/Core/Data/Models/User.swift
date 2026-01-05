import CoreData
import Foundation

@objc(User)
public class User: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<User> {
        return NSFetchRequest<User>(entityName: "User")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var appleUserID: String?
    @NSManaged public var displayName: String?
    @NSManaged public var avatarURL: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var skills: NSSet?
    @NSManaged public var memberships: NSSet?
}

// MARK: - Computed Properties

extension User {
    /// All stunt groups this user belongs to
    var groups: [StuntGroup] {
        guard let memberships = memberships?.allObjects as? [GroupMembership] else { return [] }
        return memberships.compactMap { $0.group }
    }

    /// Check if user is leader of a specific group
    func isLeader(of group: StuntGroup) -> Bool {
        guard let memberships = memberships?.allObjects as? [GroupMembership] else { return false }
        return memberships.first { $0.group == group }?.role == "leader"
    }

    /// Combined creature stats from all user's skills
    var totalHits: Int {
        guard let skills = skills?.allObjects as? [Skill] else { return 0 }
        return skills.reduce(0) { total, skill in
            let hits =
                (skill.attempts?.allObjects as? [Attempt])?.filter { $0.outcome == "Hit" }.count
                ?? 0
            return total + hits
        }
    }

    var totalAttempts: Int {
        guard let skills = skills?.allObjects as? [Skill] else { return 0 }
        return skills.reduce(0) { $0 + $1.totalAttempts }
    }

    var averageLevel: Double {
        guard let skills = skills?.allObjects as? [Skill], !skills.isEmpty else { return 0 }
        let totalLevel = skills.reduce(0) { $0 + Int($1.level) }
        return Double(totalLevel) / Double(skills.count)
    }
}

// MARK: - Convenience Initializers

extension User {
    /// Create a new user from Apple Sign In
    static func create(
        appleUserID: String,
        displayName: String?,
        in context: NSManagedObjectContext
    ) -> User {
        let user = User(context: context)
        user.id = UUID()
        user.appleUserID = appleUserID
        user.displayName = displayName ?? "Athlete"
        user.createdAt = Date()
        return user
    }
}
