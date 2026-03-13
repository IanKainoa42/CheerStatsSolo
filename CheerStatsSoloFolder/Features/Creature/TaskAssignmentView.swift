import AudioToolbox
import CoreData
import SwiftUI
import UIKit

/// First-launch view to assign a task to the creature
struct TaskAssignmentView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @AppStorage("assignedTaskName") private var assignedTaskName: String = ""
    @State private var taskInput: String = ""
    @State private var showError: Bool = false
    @State private var isSaving: Bool = false
    @FocusState private var isTextFieldFocused: Bool

    // Optimize haptic latency
    private static let feedbackGenerator = UINotificationFeedbackGenerator()

    let onComplete: () -> Void

    private var isValid: Bool {
        !taskInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ZStack {
            // Retro/Space Background
            SpaceBackgroundView()

            VStack(spacing: 30) {
                Spacer()

                // Creature with Glow
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.1))
                        .frame(width: 180, height: 180)
                        .blur(radius: 20)

                    Image("creature_stage0_neutral")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 120)
                        .shadow(color: .green.opacity(0.3), radius: 20)
                }
                .accessibilityHidden(true)

                // Welcome text
                VStack(spacing: 12) {
                    Text("CREATE FIRST SKILL")
                        .font(.system(size: 24, weight: .black, design: .monospaced))
                        .foregroundColor(.white)
                        .shadow(color: .green.opacity(0.5), radius: 5)

                    Text("What skill do you want to track first?")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                }

                // Task input
                VStack(alignment: .leading, spacing: 12) {
                    Text("SKILL NAME:")
                        .font(.system(.headline, design: .monospaced))
                        .foregroundColor(.white.opacity(0.9))

                    TextField("e.g. Practice piano, Study Spanish...", text: $taskInput)
                        .textFieldStyle(.plain)
                        .padding()
                        .background(
                            ZStack {
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.white.opacity(0.05))
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(showError ? Color.red : Color.white.opacity(0.2), lineWidth: 1)
                            }
                        )
                        .foregroundColor(.white)
                        .font(.system(.body, design: .monospaced))
                        .focused($isTextFieldFocused)
                        .accessibilityLabel("Task Name")
                        .accessibilityHint("Enter the name of the skill you want to track")
                        .submitLabel(.done)
                        .onChange(of: taskInput) { newValue in
                            if newValue.count > 100 {
                                taskInput = String(newValue.prefix(100))
                                Self.feedbackGenerator.notificationOccurred(.warning)
                            }
                        }
                        .onSubmit {
                            assignTask()
                        }

                    // Character count
                    HStack {
                        Spacer()
                        Text("\(taskInput.count)/100")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(taskInput.count >= 100 ? .red : (taskInput.count > 80 ? .yellow : .white.opacity(0.5)))
                            .accessibilityLabel("\(taskInput.count) of 100 characters")
                    }
                }
                .padding(.horizontal, 30)

                // Helper text
                Text(
                    "You can add more skills later."
                )
                .font(.caption)
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
                .lineSpacing(4)

                Spacer()

                // Begin button
                Button(action: {
                    if isValid && !isSaving {
                        DispatchQueue.global(qos: .userInitiated).async {
                            AudioServicesPlaySystemSound(1104)
                        }
                        assignTask()
                    }
                }) {
                    HStack {
                        if isSaving {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "arrow.right.circle.fill")
                            Text("CREATE SKILL")
                        }
                    }
                    .font(.system(.headline, design: .monospaced))
                    .foregroundColor(.white)
                    .opacity(isValid && !isSaving ? 1.0 : 0.6)
                    .grayscale(isValid && !isSaving ? 0.0 : 1.0)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        ZStack {
                            // Base Layer
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color(white: 0.15))
                                .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 4)
                                .offset(y: isPressed ? 0 : 6)

                            // Face Layer
                            RoundedRectangle(cornerRadius: 12)
                                .fill(
                                    LinearGradient(
                                        colors: !isValid
                                            ? [Color.gray.opacity(0.5), Color.gray.opacity(0.3)]
                                            : [Color.green, Color.green.opacity(0.7)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                )
                        }
                        .drawingGroup() // OPTIMIZATION: Cache complex gradient and shadows
                    )
                    .offset(y: isPressed ? 6 : 0)
                    .shadow(color: !isValid ? .clear : .green.opacity(0.4), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(TaskButtonStyle(isValid: isValid && !isSaving))
                .disabled(!isValid || isSaving)
                .accessibilityHint(!isValid ? "Enter a task name to enable this button" : "Starts tracking your new skill")
                .padding(.horizontal, 30)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            Self.feedbackGenerator.prepare()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isTextFieldFocused = true
            }
        }
    }

    private func assignTask() {
        let trimmed = taskInput.trimmingCharacters(in: .whitespacesAndNewlines)

        guard isValid else {
            Self.feedbackGenerator.notificationOccurred(.error)
            withAnimation { showError = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation { showError = false }
            }
            return
        }

        let taskName = String(trimmed.prefix(100))

        isSaving = true

        // Yield main thread to allow UI to update and show loading indicator
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            let newSkill = Skill(context: viewContext)
            newSkill.id = UUID()
            newSkill.name = taskName
            newSkill.category = "Skill"
            newSkill.currentStreak = 0
            newSkill.bestStreak = 0
            newSkill.level = 0

            do {
                try viewContext.save()
            } catch {
                print("Failed to save first skill: \(error)")
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isSaving = false
                // Save the task name to AppStorage *after* saving to CoreData
                assignedTaskName = taskName

                // Haptic feedback
                Self.feedbackGenerator.notificationOccurred(.success)
                DispatchQueue.global(qos: .userInitiated).async {
                    AudioServicesPlaySystemSound(1104)
                }

                onComplete()
            }
        }
    }
}

struct TaskButtonStyle: ButtonStyle {
    let isValid: Bool

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed
        configuration.label
            .opacity(isValid ? 1.0 : 0.6)
            .grayscale(isValid ? 0.0 : 1.0)
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                ZStack {
                    // Base Layer
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(white: 0.15))
                        .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 4)
                        .offset(y: isPressed ? 0 : 6)

                    // Face Layer
                    RoundedRectangle(cornerRadius: 12)
                        .fill(
                            LinearGradient(
                                colors: !isValid
                                    ? [Color.gray.opacity(0.5), Color.gray.opacity(0.3)]
                                    : [Color.green, Color.green.opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                }
                .drawingGroup()
            )
            .offset(y: isPressed ? 6 : 0)
            .shadow(color: !isValid ? .clear : .green.opacity(0.4), radius: 8, x: 0, y: 4)
            .animation(.spring(response: 0.1, dampingFraction: 0.6), value: isPressed)
    }
}

#Preview {
    TaskAssignmentView(onComplete: {})
}
