import CoreData
import SwiftUI
import UIKit

struct LogAttemptView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State private var selectedSkill: Skill?
    @State private var notes: String = ""
    @State private var skillEntryText = ""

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
                            FilteredSkillList(filter: skillEntryText) { skill in
                                withAnimation {
                                    selectedSkill = skill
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
        // SECURITY: Input sanitization
        // 1. Trim whitespace to prevent "  Skill  " issues
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        // 2. Validate length to prevent DB issues or UI glitches (DoS risk)
        guard !trimmedName.isEmpty else { return }
        let safeName = String(trimmedName.prefix(50)) // Hard limit at 50 chars

        let newSkill = Skill(context: viewContext)
        newSkill.id = UUID()
        newSkill.name = safeName
        newSkill.category = nil  // Optional for user-created skills
        newSkill.difficulty = nil  // Optional for user-created skills
        newSkill.level = 0
        newSkill.currentStreak = 0
        newSkill.bestStreak = 0
        newSkill.isPinned = false
        newSkill.lastActiveDay = nil
        newSkill.emoji = nil
        newSkill.color = nil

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

    @FocusState private var isNotesFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Motivational Mascot
                Image("SpriteCreature")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 60)
                    .padding(.top, 8)
                    .accessibilityHidden(true)

                // Neon Scoreboard - Now reads directly from the skill
                NeonTallyView(
                    skillName: skill.name ?? "Unknown Skill",
                    attempts: Int(skill.totalAttempts),
                    hits: Int(skill.totalHits),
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
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Notes")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(notes.count)/500")
                            .font(.caption2)
                            .foregroundColor(notes.count > 450 ? .red : .secondary)
                            .accessibilityLabel("\(notes.count) of 500 characters")
                    }
                    .padding(.horizontal, 4)

                    TextField("Add details (optional)...", text: $notes)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .accessibilityLabel("Notes")
                        .submitLabel(.done)
                        .onChange(of: notes) { newValue in
                            if newValue.count > 500 {
                                notes = String(newValue.prefix(500))
                                UINotificationFeedbackGenerator().notificationOccurred(.error)
                            }
                        }
                }
                .padding(.horizontal)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    isNotesFocused = false
                }
            }
        }
    }

    private func logOutcome(_ outcome: String) {
        let repository = AttemptRepository(context: viewContext)
        
        // Use repository to log attempt - it handles counter and streak recalculation automatically
        repository.logAttempt(
            for: skill,
            outcome: outcome,
            date: Date(),
            notes: notes.isEmpty ? nil : notes,
            source: "manual",
            countDelta: 1
        )
        
        // Clear notes after logging
        notes = ""

        // Haptic Feedback for outcome
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(outcome == "Hit" ? .success : .warning)
    }
}
