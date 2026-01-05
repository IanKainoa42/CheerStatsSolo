import CoreData
import Foundation

/// Service for managing stunt group operations
class StuntGroupService {
    static let shared = StuntGroupService()

    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.container.viewContext) {
        self.context = context
    }

    // MARK: - Create Group

    /// Create a new stunt group with the given name and creator
    func createGroup(name: String, creator: User) throws -> StuntGroup {
        let group = StuntGroup.create(name: name, creator: creator, in: context)
        try context.save()
        return group
    }

    // MARK: - Join Group

    /// Join a group using an invite code
    func joinGroup(inviteCode: String, user: User) throws -> StuntGroup? {
        let request: NSFetchRequest<StuntGroup> = StuntGroup.fetchRequest()
        request.predicate = NSPredicate(format: "inviteCode ==[c] %@", inviteCode.uppercased())
        request.fetchLimit = 1

        guard let group = try context.fetch(request).first else {
            return nil  // Group not found
        }

        // Check if user is already a member
        if let memberships = group.memberships?.allObjects as? [GroupMembership],
            memberships.contains(where: { $0.user == user })
        {
            return group  // Already a member
        }

        // Add user as athlete
        group.addMember(user, in: context)
        try context.save()

        return group
    }

    // MARK: - Leave Group

    /// Remove a user from a group
    func leaveGroup(_ group: StuntGroup, user: User) throws {
        guard let memberships = group.memberships?.allObjects as? [GroupMembership],
            let membership = memberships.first(where: { $0.user == user })
        else {
            return
        }

        // If leaving member is leader, must assign new leader first
        if membership.isLeader && group.memberCount > 1 {
            // Assign to longest-tenured member
            let otherMembers =
                memberships
                .filter { $0.user != user }
                .sorted { ($0.joinedAt ?? Date()) < ($1.joinedAt ?? Date()) }

            if let newLeader = otherMembers.first {
                newLeader.promoteToLeader(in: context)
            }
        }

        context.delete(membership)
        try context.save()
    }

    // MARK: - Share Skill

    /// Share a skill with the group
    func shareSkill(_ skill: Skill, with group: StuntGroup) throws {
        skill.isSharedToGroup = true
        skill.sharedWithGroup = group
        try context.save()
    }

    /// Unshare a skill from the group
    func unshareSkill(_ skill: Skill) throws {
        skill.isSharedToGroup = false
        skill.sharedWithGroup = nil
        try context.save()
    }

    // MARK: - Fetch Groups

    /// Get all groups for a user
    func getGroups(for user: User) -> [StuntGroup] {
        return user.groups
    }

    /// Find group by invite code
    func findGroup(byInviteCode code: String) -> StuntGroup? {
        let request: NSFetchRequest<StuntGroup> = StuntGroup.fetchRequest()
        request.predicate = NSPredicate(format: "inviteCode ==[c] %@", code.uppercased())
        request.fetchLimit = 1

        return try? context.fetch(request).first
    }

    // MARK: - Update Group Creature Stats

    /// Recalculate and update the group's combined creature stats
    func updateGroupCreatureStats(_ group: StuntGroup) throws {
        group.groupCreatureLevel = Int16(group.combinedCreatureLevel)
        group.groupCreatureHP = group.combinedCreatureHP
        try context.save()
    }
}

// MARK: - Voting Service

class VotingService {
    static let shared = VotingService()

    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.container.viewContext) {
        self.context = context
    }

    /// Start a new vote for a nominee in a group
    func startVote(voter: User, nominee: User, in group: StuntGroup) throws {
        // Check if voter already voted in active session
        guard !hasVoted(voter: voter, in: group) else {
            throw VotingError.alreadyVoted
        }

        _ = LeaderVote.castVote(voter: voter, nominee: nominee, group: group, in: context)
        try context.save()
    }

    /// Check if a user has already voted in the current session
    func hasVoted(voter: User, in group: StuntGroup) -> Bool {
        guard let votes = group.votes?.allObjects as? [LeaderVote] else { return false }
        return votes.contains { $0.voter == voter && $0.isActive && !$0.hasExpired }
    }

    /// Get the current vote tally for a group
    func getVoteTally(for group: StuntGroup) -> [(user: User, votes: Int)] {
        let tally = group.tallyVotes()
        return tally.sorted { $0.value > $1.value }.map { (user: $0.key, votes: $0.value) }
    }

    /// Check if voting period is over and finalize if needed
    func checkAndFinalizeVoting(for group: StuntGroup) throws {
        guard let votes = group.votes?.allObjects as? [LeaderVote] else { return }

        let activeVotes = votes.filter { $0.isActive }
        guard !activeVotes.isEmpty else { return }

        // Check if voting period expired or all members voted
        let hasExpired = activeVotes.first?.hasExpired ?? true

        if hasExpired || group.allMembersVoted {
            group.finalizeVoting(in: context)
            try context.save()
        }
    }

    enum VotingError: Error {
        case alreadyVoted
        case noActiveVoting
    }
}
