import CoreData
import Foundation

@objc(GroupMembership)
public class GroupMembership: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<GroupMembership> {
        return NSFetchRequest<GroupMembership>(entityName: "GroupMembership")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var role: String?
    @NSManaged public var joinedAt: Date?
    @NSManaged public var user: User?
    @NSManaged public var group: StuntGroup?
}

// MARK: - Role Helpers

extension GroupMembership {
    /// Available membership roles
    enum Role: String {
        case athlete = "athlete"
        case leader = "leader"
    }

    var memberRole: Role {
        get { Role(rawValue: role ?? "athlete") ?? .athlete }
        set { role = newValue.rawValue }
    }

    var isLeader: Bool {
        memberRole == .leader
    }

    /// Promote this member to leader (and demote current leader)
    func promoteToLeader(in context: NSManagedObjectContext) {
        guard let group = group,
            let memberships = group.memberships?.allObjects as? [GroupMembership]
        else { return }

        // Demote current leader to athlete
        for membership in memberships where membership.role == "leader" {
            membership.role = "athlete"
        }

        // Promote this member
        self.role = "leader"
    }
}
