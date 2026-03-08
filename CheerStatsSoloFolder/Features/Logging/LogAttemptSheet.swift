import SwiftUI
import CoreData
import UIKit

// MARK: - Log Attempt Sheet (simplified for single task)
struct LogAttemptSheet: View {
    let taskName: String
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    // UI Responsiveness: Track saving state to prevent double taps and show feedback
    @State private var isSaving: Bool = false

    // Performance: Reuse generator to reduce latency
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Text("Log: \(taskName)")
                    .font(.title2)
                    .bold()
                    .padding(.top, 20)

                // Outcome buttons
                VStack(spacing: 16) {
                    TactileButton(
                        title: "SUCCESS",
                        icon: "checkmark.circle.fill",
                        color: .green,
                        accessibilityHint: "Maintains and builds your streak."
                    ) {
                        logOutcome("Hit")
                    }

                    HStack(spacing: 16) {
                        TactileButton(
                            title: "Partial",
                            icon: "exclamationmark.triangle.fill",
                            color: .yellow,
                            accessibilityHint: "Resets your current streak to zero."
                        ) {
                            logOutcome("Bobble")
                        }

                        TactileButton(
                            title: "Missed",
                            icon: "xmark.circle.fill",
                            color: .red,
                            accessibilityHint: "Resets your current streak to zero."
                        ) {
                            logOutcome("Miss")
                        }
                    }
                }
                .padding(.horizontal)
                .disabled(isSaving)
                .opacity(isSaving ? 0.6 : 1.0)
                .overlay(
                    Group {
                        if isSaving {
                            ProgressView().scaleEffect(1.5)
                        }
                    }
                )
                .animation(.easeInOut(duration: 0.2), value: isSaving)

                Spacer()
            }
            .navigationTitle("Track Progress")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        if !isSaving {
                            dismiss()
                        }
                    }
                }
            }
        }
        .onAppear {
            Self.notificationGenerator.prepare()
        }
    }

    private func logOutcome(_ outcome: String) {
        isSaving = true
        let currentTaskName = taskName

        // Use background task to prevent main thread blocking during save
        PersistenceController.shared.container.performBackgroundTask { context in
            // Find or create the skill for this task
            let fetchRequest = NSFetchRequest<Skill>(entityName: "Skill")
            fetchRequest.predicate = NSPredicate(format: "name == %@", currentTaskName)
            fetchRequest.fetchLimit = 1

            do {
                let results = try context.fetch(fetchRequest)
                let skill: Skill

                if let existingSkill = results.first {
                    skill = existingSkill
                } else {
                    // Create new skill for this task
                    skill = Skill(context: context)
                    skill.id = UUID()
                    skill.name = currentTaskName
                    skill.category = "Task"
                    skill.currentStreak = 0
                    skill.bestStreak = 0
                    skill.level = 0
                }

                // Log the attempt
                let repository = AttemptRepository(context: context)
                repository.logAttempt(
                    for: skill,
                    outcome: outcome,
                    date: Date(),
                    notes: nil,
                    source: "habitat",
                    countDelta: 1
                )

                // Dispatch UI updates to main thread
                DispatchQueue.main.async {
                    // Haptic feedback
                    Self.notificationGenerator.notificationOccurred(outcome == "Hit" ? .success : .warning)

                    // Delay dismiss slightly to allow tactile animation/haptics to complete cleanly without UI flash
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        dismiss()
                    }
                }
            } catch {
                print("Error logging outcome: \(error)")
                DispatchQueue.main.async {
                    isSaving = false
                }
            }
        }
    }
}
