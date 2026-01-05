import CoreData
import SwiftUI

// MARK: - Leader Voting View

struct LeaderVotingView: View {
    @ObservedObject var group: StuntGroup
    @Environment(AuthenticationService.self) var authService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.managedObjectContext) private var viewContext

    @State private var selectedNominee: User?
    @State private var isSubmitting = false
    @State private var hasVoted = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.08, green: 0.08, blue: 0.1)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        // Header
                        headerSection

                        // Current standings
                        if group.hasActiveVote {
                            standingsSection
                        }

                        // Nominee selection
                        if !hasVoted && !alreadyVoted {
                            nomineeSection
                        }

                        // Vote button
                        if !hasVoted && !alreadyVoted && selectedNominee != nil {
                            voteButton
                        }

                        // Thank you message
                        if hasVoted || alreadyVoted {
                            thankYouSection
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Leader Vote")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                checkVoteStatus()
            }
        }
    }

    private var alreadyVoted: Bool {
        guard let user = authService.currentUser else { return false }
        return VotingService.shared.hasVoted(voter: user, in: group)
    }

    private func checkVoteStatus() {
        hasVoted = alreadyVoted
    }

    // MARK: - Header Section

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "hand.raised.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(
                    LinearGradient(colors: [.orange, .yellow], startPoint: .top, endPoint: .bottom)
                )

            Text("Vote for Leader")
                .font(.title2.bold())
                .foregroundColor(.white)

            Text(
                "Choose who should lead your stunt group.\nThe winner will have coach/admin privileges."
            )
            .font(.subheadline)
            .foregroundColor(.gray)
            .multilineTextAlignment(.center)

            // Voting timer
            if let vote = activeVote, let endsAt = vote.votingEndsAt {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                    Text("Voting ends \(endsAt, formatter: relativeFormatter)")
                }
                .font(.caption)
                .foregroundColor(.orange)
                .padding(.top, 8)
            }
        }
    }

    private var activeVote: LeaderVote? {
        guard let votes = group.votes?.allObjects as? [LeaderVote] else { return nil }
        return votes.first { $0.isActive && !$0.hasExpired }
    }

    private var relativeFormatter: RelativeDateTimeFormatter {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }

    // MARK: - Standings Section

    private var standingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Current Standings")
                .font(.headline)
                .foregroundColor(.white)

            let tally = VotingService.shared.getVoteTally(for: group)

            if tally.isEmpty {
                Text("No votes yet")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                ForEach(tally, id: \.user.id) { entry in
                    HStack {
                        Text(entry.user.displayName ?? "Athlete")
                            .font(.subheadline)
                            .foregroundColor(.white)

                        Spacer()

                        Text("\(entry.votes) vote\(entry.votes == 1 ? "" : "s")")
                            .font(.subheadline.bold())
                            .foregroundColor(.orange)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(Color(white: 0.15))
                    .cornerRadius(8)
                }
            }
        }
        .padding()
        .background(Color(white: 0.12))
        .cornerRadius(16)
    }

    // MARK: - Nominee Section

    private var nomineeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Select a Nominee")
                .font(.headline)
                .foregroundColor(.white)

            ForEach(eligibleNominees, id: \.id) { user in
                NomineeRow(
                    user: user,
                    isSelected: selectedNominee == user,
                    isCurrentLeader: user == group.leader
                ) {
                    selectedNominee = user
                }
            }
        }
        .padding()
        .background(Color(white: 0.12))
        .cornerRadius(16)
    }

    private var eligibleNominees: [User] {
        group.members
    }

    // MARK: - Vote Button

    private var voteButton: some View {
        Button {
            submitVote()
        } label: {
            HStack {
                if isSubmitting {
                    ProgressView()
                        .tint(.black)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Submit Vote")
                }
            }
            .font(.headline)
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.orange)
            .cornerRadius(12)
        }
        .disabled(isSubmitting)
    }

    private func submitVote() {
        guard let voter = authService.currentUser,
            let nominee = selectedNominee
        else { return }

        isSubmitting = true
        errorMessage = nil

        do {
            try VotingService.shared.startVote(voter: voter, nominee: nominee, in: group)
            try VotingService.shared.checkAndFinalizeVoting(for: group)
            hasVoted = true
        } catch VotingService.VotingError.alreadyVoted {
            errorMessage = "You've already voted!"
            hasVoted = true
        } catch {
            errorMessage = error.localizedDescription
        }

        isSubmitting = false
    }

    // MARK: - Thank You Section

    private var thankYouSection: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundColor(.green)

            Text("Thanks for voting!")
                .font(.headline)
                .foregroundColor(.white)

            Text("Results will be announced when voting ends\nor all members have voted.")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(white: 0.12))
        .cornerRadius(16)
    }
}

// MARK: - Nominee Row

struct NomineeRow: View {
    let user: User
    let isSelected: Bool
    let isCurrentLeader: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Avatar
                Circle()
                    .fill(isSelected ? Color.orange : Color(white: 0.2))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Text(initials)
                            .font(.subheadline.bold())
                            .foregroundColor(isSelected ? .black : .white)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(user.displayName ?? "Athlete")
                        .font(.subheadline)
                        .foregroundColor(.white)

                    if isCurrentLeader {
                        Text("Current Leader")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.orange)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(white: 0.15))
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var initials: String {
        guard let name = user.displayName else { return "?" }
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1))
        }
        return String(name.prefix(2)).uppercased()
    }
}

#Preview {
    LeaderVotingView(group: StuntGroup())
        .environment(AuthenticationService())
}
