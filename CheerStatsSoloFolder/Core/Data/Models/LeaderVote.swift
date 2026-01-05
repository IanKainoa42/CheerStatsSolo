import CoreData
import Foundation

@objc(LeaderVote)
public class LeaderVote: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<LeaderVote> {
        return NSFetchRequest<LeaderVote>(entityName: "LeaderVote")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var createdAt: Date?
    @NSManaged public var isActive: Bool
    @NSManaged public var votingEndsAt: Date?
    @NSManaged public var voter: User?
    @NSManaged public var nominee: User?
    @NSManaged public var group: StuntGroup?
}

// MARK: - Voting Logic

extension LeaderVote {
    /// Default voting duration: 24 hours
    static let votingDuration: TimeInterval = 24 * 60 * 60

    /// Check if voting period has expired
    var hasExpired: Bool {
        guard let endsAt = votingEndsAt else { return true }
        return Date() > endsAt
    }

    /// Create a new vote
    static func castVote(
        voter: User,
        nominee: User,
        group: StuntGroup,
        in context: NSManagedObjectContext
    ) -> LeaderVote {
        let vote = LeaderVote(context: context)
        vote.id = UUID()
        vote.voter = voter
        vote.nominee = nominee
        vote.group = group
        vote.createdAt = Date()
        vote.isActive = true
        vote.votingEndsAt = Date().addingTimeInterval(votingDuration)
        return vote
    }
}

// MARK: - Vote Counting

extension StuntGroup {
    /// Count votes for each nominee in the current voting period
    func tallyVotes() -> [User: Int] {
        guard let votes = votes?.allObjects as? [LeaderVote] else { return [:] }

        let activeVotes = votes.filter { $0.isActive && !$0.hasExpired }
        var tally: [User: Int] = [:]

        for vote in activeVotes {
            if let nominee = vote.nominee {
                tally[nominee, default: 0] += 1
            }
        }

        return tally
    }

    /// Determine the winner (simple majority) or nil if tie/no votes
    func determineWinner() -> User? {
        let tally = tallyVotes()
        guard !tally.isEmpty else { return nil }

        let sorted = tally.sorted { $0.value > $1.value }

        // Check for tie
        if sorted.count > 1 && sorted[0].value == sorted[1].value {
            return nil  // Tie - no winner
        }

        return sorted.first?.key
    }

    /// Finalize voting and promote winner to leader
    func finalizeVoting(in context: NSManagedObjectContext) {
        guard let winner = determineWinner(),
            let memberships = memberships?.allObjects as? [GroupMembership],
            let winnerMembership = memberships.first(where: { $0.user == winner })
        else { return }

        winnerMembership.promoteToLeader(in: context)

        // Mark all votes as inactive
        if let votes = votes?.allObjects as? [LeaderVote] {
            for vote in votes where vote.isActive {
                vote.isActive = false
            }
        }
    }

    /// Check if all members have voted
    var allMembersVoted: Bool {
        guard let votes = votes?.allObjects as? [LeaderVote],
            let memberships = memberships?.allObjects as? [GroupMembership]
        else { return false }

        let activeVotes = votes.filter { $0.isActive && !$0.hasExpired }
        let voters = Set(activeVotes.compactMap { $0.voter?.id })
        let memberIDs = Set(memberships.compactMap { $0.user?.id })

        return voters == memberIDs
    }
}
