import CoreData
import SwiftUI
import UIKit

// MARK: - Stunt Group Detail View

struct StuntGroupDetailView: View {
    @ObservedObject var group: StuntGroup
    @Environment(AuthenticationService.self) var authService
    @Environment(\.managedObjectContext) private var viewContext

    @State private var showingVotingSheet = false
    @State private var showingShareSheet = false

    var body: some View {
        ZStack {
            Color(red: 0.08, green: 0.08, blue: 0.1)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    // Mega Zord Creature Card
                    GroupCreatureCard(group: group)

                    // Quick actions
                    actionButtons

                    // Member list
                    memberSection

                    // Shared skills
                    sharedSkillsSection

                    // Invite code card
                    inviteCodeCard
                }
                .padding()
            }
        }
        .navigationTitle(group.name ?? "Group")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingVotingSheet) {
            LeaderVotingView(group: group)
        }
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button {
                showingVotingSheet = true
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "hand.raised.fill")
                        .font(.title2)
                    Text("Vote")
                        .font(.caption)
                }
                .foregroundColor(.orange)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.orange.opacity(0.15))
                .cornerRadius(12)
            }
            .disabled(group.hasActiveVote && votedInCurrentSession)

            Button {
                shareInviteCode()
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.title2)
                    Text("Invite")
                        .font(.caption)
                }
                .foregroundColor(.cyan)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.cyan.opacity(0.15))
                .cornerRadius(12)
            }
        }
    }

    private var votedInCurrentSession: Bool {
        guard let user = authService.currentUser else { return false }
        return VotingService.shared.hasVoted(voter: user, in: group)
    }

    private func shareInviteCode() {
        guard let code = group.inviteCode else { return }
        UIPasteboard.general.string = code
    }

    // MARK: - Member Section

    private var memberSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Members")
                    .font(.headline)
                    .foregroundColor(.white)

                Spacer()

                Text("\(group.memberCount)")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }

            ForEach(sortedMembers, id: \.id) { membership in
                GroupMemberRow(
                    membership: membership,
                    isCurrentUser: membership.user == authService.currentUser)
            }
        }
        .padding()
        .background(Color(white: 0.12))
        .cornerRadius(16)
    }

    private var sortedMembers: [GroupMembership] {
        guard let memberships = group.memberships?.allObjects as? [GroupMembership] else {
            return []
        }
        return memberships.sorted { m1, m2 in
            // Leaders first, then by join date
            if m1.isLeader && !m2.isLeader { return true }
            if !m1.isLeader && m2.isLeader { return false }
            return (m1.joinedAt ?? Date()) < (m2.joinedAt ?? Date())
        }
    }

    // MARK: - Shared Skills Section

    private var sharedSkillsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Shared Skills")
                    .font(.headline)
                    .foregroundColor(.white)

                Spacer()

                Button {
                    // TODO: Show skill sharing picker
                } label: {
                    Image(systemName: "plus.circle")
                        .foregroundColor(.cyan)
                }
            }

            if let skills = group.sharedSkills?.allObjects as? [Skill], !skills.isEmpty {
                ForEach(skills, id: \.id) { skill in
                    SharedSkillRow(skill: skill)
                }
            } else {
                Text("No shared skills yet")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            }
        }
        .padding()
        .background(Color(white: 0.12))
        .cornerRadius(16)
    }

    // MARK: - Invite Code Card

    private var inviteCodeCard: some View {
        VStack(spacing: 8) {
            Text("Invite Code")
                .font(.caption)
                .foregroundColor(.gray)

            Text(group.inviteCode ?? "------")
                .font(.system(size: 24, weight: .bold, design: .monospaced))
                .foregroundColor(.cyan)
                .tracking(4)

            Button {
                UIPasteboard.general.string = group.inviteCode
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
                    .font(.caption)
                    .foregroundColor(.cyan)
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(white: 0.12))
        .cornerRadius(16)
    }
}

// MARK: - Group Creature Card (Mega Zord)

struct GroupCreatureCard: View {
    @ObservedObject var group: StuntGroup

    var body: some View {
        VStack(spacing: 16) {
            // Combined creature display
            ZStack {
                // Glow effect for Mega Zord
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.cyan.opacity(0.4), .purple.opacity(0.2), .clear],
                            center: .center,
                            startRadius: 20,
                            endRadius: 100
                        )
                    )
                    .frame(width: 200, height: 200)

                // Multiple creatures merged (if multiple members)
                ForEach(0..<min(group.memberCount, 3), id: \.self) { index in
                    Image("creature_stage\(min(5, Int(group.groupCreatureLevel)))_happy")
                        .resizable()
                        .interpolation(.none)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 80, height: 80)
                        .colorMultiply(creatureColor(for: index))
                        .offset(x: CGFloat(index - 1) * 20, y: CGFloat(index) * -5)
                        .rotationEffect(.degrees(Double(index - 1) * 10))
                }
            }
            .frame(height: 150)

            // Stats
            HStack(spacing: 24) {
                StatBadge(label: "LEVEL", value: "\(group.groupCreatureLevel)", color: .yellow)
                StatBadge(label: "HP", value: "\(Int(group.groupCreatureHP))", color: .green)
                StatBadge(label: "MEMBERS", value: "\(group.memberCount)", color: .cyan)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.15), Color(white: 0.1)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(
                            LinearGradient(
                                colors: [.cyan.opacity(0.5), .purple.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 2
                        )
                )
        )
    }

    private func creatureColor(for index: Int) -> Color {
        let hues: [Double] = [0.5, 0.75, 0.6]  // Cyan, Purple, Blue
        return Color(hue: hues[index % hues.count], saturation: 0.8, brightness: 0.9)
    }
}

// MARK: - Stat Badge

private struct StatBadge: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(color.opacity(0.7))
                .tracking(2)

            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .monospaced))
                .foregroundColor(color)
                .shadow(color: color.opacity(0.5), radius: 4)
        }
    }
}

// MARK: - Group Member Row

struct GroupMemberRow: View {
    @ObservedObject var membership: GroupMembership
    let isCurrentUser: Bool

    var body: some View {
        HStack(spacing: 12) {
            // Avatar
            Circle()
                .fill(Color(white: 0.2))
                .frame(width: 40, height: 40)
                .overlay(
                    Text(initials)
                        .font(.caption.bold())
                        .foregroundColor(.white)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(membership.user?.displayName ?? "Athlete")
                        .font(.subheadline)
                        .foregroundColor(.white)

                    if isCurrentUser {
                        Text("(You)")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }

                HStack(spacing: 8) {
                    // Role badge
                    Text(membership.isLeader ? "LEADER" : "ATHLETE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(membership.isLeader ? .orange : .cyan)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(
                                    membership.isLeader
                                        ? Color.orange.opacity(0.2) : Color.cyan.opacity(0.2))
                        )

                    // Contribution stats
                    if let user = membership.user {
                        Text("\(user.totalHits) hits")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }
            }

            Spacer()

            // User level contribution
            if let user = membership.user {
                Text("LVL \(Int(user.averageLevel))")
                    .font(.caption.bold())
                    .foregroundColor(.yellow)
            }
        }
        .padding(.vertical, 8)
    }

    private var initials: String {
        guard let name = membership.user?.displayName else { return "?" }
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1))
        }
        return String(name.prefix(2)).uppercased()
    }
}

// MARK: - Shared Skill Row

struct SharedSkillRow: View {
    @ObservedObject var skill: Skill

    var body: some View {
        HStack(spacing: 12) {
            // Mini creature
            Image("creature_stage\(min(5, Int(skill.level)))_happy")
                .resizable()
                .interpolation(.none)
                .aspectRatio(contentMode: .fit)
                .frame(width: 24, height: 24)

            Text(skill.name ?? "Skill")
                .font(.subheadline)
                .foregroundColor(.white)

            Spacer()

            Text("STK \(skill.currentStreak)")
                .font(.caption.bold())
                .foregroundColor(.green)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        StuntGroupDetailView(group: StuntGroup())
            .environment(AuthenticationService())
    }
}
