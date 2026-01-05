import CoreData
import SwiftUI
import UIKit

// MARK: - Stunt Group List View

struct StuntGroupListView: View {
    @Environment(AuthenticationService.self) var authService
    @Environment(\.managedObjectContext) private var viewContext

    @State private var showingCreateSheet = false
    @State private var showingJoinSheet = false

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \StuntGroup.createdAt, ascending: false)],
        animation: .default
    )
    private var allGroups: FetchedResults<StuntGroup>

    private var userGroups: [StuntGroup] {
        guard let user = authService.currentUser else { return [] }
        return allGroups.filter { group in
            group.members.contains(user)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Background
                Color(red: 0.08, green: 0.08, blue: 0.1)
                    .ignoresSafeArea()

                if userGroups.isEmpty {
                    emptyState
                } else {
                    groupList
                }
            }
            .navigationTitle("My Groups")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showingCreateSheet = true
                        } label: {
                            Label("Create Group", systemImage: "plus.circle")
                        }

                        Button {
                            showingJoinSheet = true
                        } label: {
                            Label("Join Group", systemImage: "person.badge.plus")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .foregroundColor(.cyan)
                    }
                }
            }
            .sheet(isPresented: $showingCreateSheet) {
                CreateGroupSheet()
            }
            .sheet(isPresented: $showingJoinSheet) {
                JoinGroupSheet()
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 24) {
            Image(systemName: "person.3.fill")
                .font(.system(size: 64))
                .foregroundColor(.gray.opacity(0.5))

            VStack(spacing: 8) {
                Text("No Stunt Groups Yet")
                    .font(.title2.bold())
                    .foregroundColor(.white)

                Text("Create a group or join one\nwith an invite code")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 16) {
                Button {
                    showingCreateSheet = true
                } label: {
                    Label("Create", systemImage: "plus.circle.fill")
                        .font(.headline)
                        .foregroundColor(.black)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.cyan)
                        .cornerRadius(12)
                }

                Button {
                    showingJoinSheet = true
                } label: {
                    Label("Join", systemImage: "person.badge.plus")
                        .font(.headline)
                        .foregroundColor(.cyan)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.cyan, lineWidth: 2)
                        )
                }
            }
        }
        .padding()
    }

    private var groupList: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(userGroups, id: \.id) { group in
                    NavigationLink(destination: StuntGroupDetailView(group: group)) {
                        GroupCard(group: group)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
    }
}

// MARK: - Group Card

struct GroupCard: View {
    @ObservedObject var group: StuntGroup

    var body: some View {
        HStack(spacing: 16) {
            // Mega Zord creature preview
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.cyan.opacity(0.3), .purple.opacity(0.3)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 60, height: 60)

                Image("creature_stage\(min(5, Int(group.groupCreatureLevel)))_happy")
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 40, height: 40)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(group.name ?? "Group")
                    .font(.headline)
                    .foregroundColor(.white)

                HStack(spacing: 12) {
                    Label("\(group.memberCount)", systemImage: "person.2.fill")
                        .font(.caption)
                        .foregroundColor(.gray)

                    Label("LVL \(group.groupCreatureLevel)", systemImage: "star.fill")
                        .font(.caption)
                        .foregroundColor(.yellow)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .foregroundColor(.gray)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(white: 0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        )
    }
}

// MARK: - Create Group Sheet

struct CreateGroupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(AuthenticationService.self) var authService

    @State private var groupName = ""
    @State private var isCreating = false
    @State private var createdGroup: StuntGroup?
    @State private var showingCode = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.08, green: 0.08, blue: 0.1)
                    .ignoresSafeArea()

                VStack(spacing: 24) {
                    if showingCode, let group = createdGroup {
                        inviteCodeView(group: group)
                    } else {
                        createForm
                    }
                }
                .padding()
            }
            .navigationTitle(showingCode ? "Invite Code" : "Create Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var createForm: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Group Name")
                    .font(.caption)
                    .foregroundColor(.gray)

                TextField("e.g., Elite Flyers", text: $groupName)
                    .textFieldStyle(.plain)
                    .padding()
                    .background(Color(white: 0.15))
                    .cornerRadius(12)
                    .foregroundColor(.white)
            }

            Button {
                createGroup()
            } label: {
                HStack {
                    if isCreating {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Text("Create Group")
                    }
                }
                .font(.headline)
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.cyan)
                .cornerRadius(12)
            }
            .disabled(groupName.isEmpty || isCreating)

            Spacer()
        }
    }

    private func inviteCodeView(group: StuntGroup) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundColor(.green)

            Text("Group Created!")
                .font(.title2.bold())
                .foregroundColor(.white)

            VStack(spacing: 8) {
                Text("Share this code with your teammates:")
                    .font(.subheadline)
                    .foregroundColor(.gray)

                Text(group.inviteCode ?? "------")
                    .font(.system(size: 36, weight: .bold, design: .monospaced))
                    .foregroundColor(.cyan)
                    .tracking(8)
                    .padding()
                    .background(Color(white: 0.15))
                    .cornerRadius(12)
            }

            Button {
                UIPasteboard.general.string = group.inviteCode
            } label: {
                Label("Copy Code", systemImage: "doc.on.doc")
                    .font(.headline)
                    .foregroundColor(.cyan)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.cyan)
                    .cornerRadius(12)
            }
        }
    }

    private func createGroup() {
        guard let user = authService.currentUser else { return }
        isCreating = true

        do {
            let group = try StuntGroupService.shared.createGroup(name: groupName, creator: user)
            createdGroup = group
            showingCode = true
        } catch {
            print("Error creating group: \(error)")
        }

        isCreating = false
    }
}

// MARK: - Join Group Sheet

struct JoinGroupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthenticationService.self) var authService

    @State private var inviteCode = ""
    @State private var isJoining = false
    @State private var errorMessage: String?
    @State private var joinedGroup: StuntGroup?

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.08, green: 0.08, blue: 0.1)
                    .ignoresSafeArea()

                VStack(spacing: 24) {
                    if let group = joinedGroup {
                        successView(group: group)
                    } else {
                        joinForm
                    }
                }
                .padding()
            }
            .navigationTitle("Join Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var joinForm: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Invite Code")
                    .font(.caption)
                    .foregroundColor(.gray)

                TextField("Enter 6-character code", text: $inviteCode)
                    .textFieldStyle(.plain)
                    .textCase(.uppercase)
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .padding()
                    .background(Color(white: 0.15))
                    .cornerRadius(12)
                    .foregroundColor(.white)
                    .onChange(of: inviteCode) { _, newValue in
                        inviteCode = String(newValue.prefix(6)).uppercased()
                    }
            }

            if let error = errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            Button {
                joinGroup()
            } label: {
                HStack {
                    if isJoining {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Text("Join Group")
                    }
                }
                .font(.headline)
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.cyan)
                .cornerRadius(12)
            }
            .disabled(inviteCode.count < 6 || isJoining)

            Spacer()
        }
    }

    private func successView(group: StuntGroup) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundColor(.green)

            Text("Joined \(group.name ?? "Group")!")
                .font(.title2.bold())
                .foregroundColor(.white)

            Text("You're now part of the stunt group.\nStart practicing to level up your creature!")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)

            Spacer()

            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.cyan)
                    .cornerRadius(12)
            }
        }
    }

    private func joinGroup() {
        guard let user = authService.currentUser else {
            errorMessage = "Please sign in first"
            return
        }

        isJoining = true
        errorMessage = nil

        do {
            if let group = try StuntGroupService.shared.joinGroup(
                inviteCode: inviteCode, user: user)
            {
                joinedGroup = group
            } else {
                errorMessage = "Group not found. Check your code."
            }
        } catch {
            errorMessage = "Error joining group: \(error.localizedDescription)"
        }

        isJoining = false
    }
}

#Preview {
    StuntGroupListView()
        .environment(\.managedObjectContext, PersistenceController.shared.container.viewContext)
        .environment(AuthenticationService())
}
