import CoreData
import SwiftUI

struct LogAttemptView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State private var selectedSkill: Skill?
    @State private var notes: String = ""
    @State private var skillEntryText = ""

    // Fetch user's existing skills
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Skill.name, ascending: true)],
        animation: .default)
    private var existingSkills: FetchedResults<Skill>

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                if let skill = selectedSkill {
                    // --- LOGGING INTERFACE (Skill Selected) ---
                    ActiveLoggingView(
                        skill: skill,
                        notes: $notes,
                        onChangeSkill: {
                            withAnimation {
                                selectedSkill = nil
                                skillEntryText = ""
                            }
                        }
                    )
                } else {
                    // --- ENTRY INTERFACE (No Skill Selected) ---
                    VStack(alignment: .leading, spacing: 16) {
                        Text("What skill do you want to track?")
                            .font(.title2)
                            .bold()
                            .padding(.horizontal)
                            .padding(.top)

                        TextField("e.g. Standing Tuck", text: $skillEntryText)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .font(.title3)
                            .padding(.horizontal)
                            .submitLabel(.done)

                        List {
                            // 1. "Create New" Option (if text is not empty)
                            if !skillEntryText.isEmpty {
                                Button(action: { createAndSelectSkill(name: skillEntryText) }) {
                                    HStack {
                                        Image(systemName: "plus.circle.fill")
                                            .foregroundColor(.blue)
                                        Text("Create \"\(skillEntryText)\"")
                                            .foregroundColor(.blue)
                                            .bold()
                                    }
                                }
                            }

                            // 2. Matching Existing/Official Skills
                            let matches = existingSkills.filter { skill in
                                skillEntryText.isEmpty
                                    || (skill.name?.localizedCaseInsensitiveContains(skillEntryText)
                                        ?? false)
                            }

                            ForEach(matches) { skill in
                                Button(action: {
                                    withAnimation {
                                        selectedSkill = skill
                                    }
                                }) {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(skill.name ?? "Unknown")
                                                .font(.body)
                                                .foregroundColor(.primary)
                                            if let cat = skill.category {
                                                Text(cat)
                                                    .font(.caption)
                                                    .foregroundColor(.secondary)
                                            }
                                        }
                                        Spacer()
                                        if skill.currentStreak > 0 {
                                            HStack(spacing: 4) {
                                                Image(systemName: "flame.fill")
                                                    .font(.caption)
                                                    .foregroundColor(.orange)
                                                Text("\(skill.currentStreak)")
                                                    .font(.caption)
                                                    .foregroundColor(.orange)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .listStyle(.plain)
                    }
                }
            }
            .navigationTitle("Log Attempt")
            .navigationBarTitleDisplayMode(.inline)
        }
        .navigationViewStyle(.stack)  // Force single column (removes sidebar on Mac/iPad)
    }

    private func createAndSelectSkill(name: String) {
        let newSkill = Skill(context: viewContext)
        newSkill.id = UUID()
        newSkill.name = name
        newSkill.category = "Custom"  // Default category
        newSkill.difficulty = "User Defined"
        newSkill.level = 0
        newSkill.currentStreak = 0
        newSkill.bestStreak = 0

        do {
            try viewContext.save()
            withAnimation {
                selectedSkill = newSkill
                skillEntryText = ""
            }
        } catch {
            print("Error creating skill: \(error)")
        }
    }
}

// Subview to observe Skill changes properly
struct ActiveLoggingView: View {
    @ObservedObject var skill: Skill
    @Binding var notes: String
    @Environment(\.managedObjectContext) private var viewContext
    var onChangeSkill: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Neon Scoreboard
                NeonTallyView(
                    skillName: skill.name ?? "Unknown Skill",
                    attempts: calculateAttempts(),
                    hits: calculateHits(),
                    streak: Int(skill.currentStreak)
                )
                .padding(.horizontal)

                // Change Skill Button
                Button("Change Skill") {
                    onChangeSkill()
                }
                .font(.callout)
                .foregroundColor(.secondary)

                // Outcome Buttons
                VStack(spacing: 16) {
                    TactileButton(title: "HIT", icon: "checkmark.circle.fill", color: .green) {
                        logOutcome("Hit")
                    }

                    HStack(spacing: 16) {
                        TactileButton(
                            title: "Bobble", icon: "exclamationmark.triangle.fill", color: .yellow
                        ) {
                            logOutcome("Bobble")
                        }

                        TactileButton(title: "No-Throw", icon: "nosign", color: .gray) {
                            logOutcome("No-Throw")
                        }
                    }

                    HStack(spacing: 16) {
                        TactileButton(title: "Athlete Fall", icon: "figure.fall", color: .orange) {
                            logOutcome("Athlete Fall")
                        }

                        TactileButton(title: "Building Fall", icon: "house.fill", color: .red) {
                            logOutcome("Building Fall")
                        }
                    }
                }
                .padding(.horizontal)

                // Notes
                VStack(alignment: .leading) {
                    Text("Notes")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.leading, 4)

                    TextField("Add details (optional)...", text: $notes)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }
                .padding(.horizontal)
            }
        }
    }

    private func calculateAttempts() -> Int {
        return skill.attempts?.count ?? 0
    }

    private func calculateHits() -> Int {
        let request = NSFetchRequest<Attempt>(entityName: "Attempt")
        request.predicate = NSPredicate(format: "skill == %@ AND outcome == %@", skill, "Hit")
        request.resultType = .countResultType

        do {
            return try viewContext.count(for: request)
        } catch {
            return 0
        }
    }

    private func logOutcome(_ outcome: String) {
        let attempt = Attempt(context: viewContext)
        attempt.id = UUID()
        attempt.date = Date()
        attempt.outcome = outcome
        attempt.notes = notes
        attempt.skill = skill

        // Update Stats
        if outcome == "Hit" {
            skill.currentStreak += 1
            if skill.currentStreak > skill.bestStreak {
                skill.bestStreak = skill.currentStreak
            }
        } else if outcome != "No-Throw" {
            // Falls and Bobbles break the streak
            skill.currentStreak = 0
        }

        do {
            try viewContext.save()
            notes = ""
        } catch {
            print("Error logging attempt: \(error)")
        }
    }
}
