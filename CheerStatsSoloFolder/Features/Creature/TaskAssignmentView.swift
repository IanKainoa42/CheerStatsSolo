import SwiftUI
import UIKit

/// First-launch view to assign a task to the creature
struct TaskAssignmentView: View {
    @AppStorage("assignedTaskName") private var assignedTaskName: String = ""
    @State private var taskInput: String = ""
    @FocusState private var isTextFieldFocused: Bool

    let onComplete: () -> Void

    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.1, blue: 0.15),
                    Color(red: 0.1, green: 0.15, blue: 0.2),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 30) {
                Spacer()

                // Creature
                Image("SpriteCreature")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120, height: 120)
                    .shadow(color: .white.opacity(0.3), radius: 20)
                    .accessibilityHidden(true)

                // Welcome text
                VStack(spacing: 12) {
                    Text("You have a new companion!")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(.white)

                    Text("This little creature's life depends on you.")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                }

                // Task input
                VStack(alignment: .leading, spacing: 12) {
                    Text("What task or skill are you trying to track?")
                        .font(.headline)
                        .foregroundColor(.white.opacity(0.9))

                    TextField("e.g. Practice piano, Study Spanish, Exercise...", text: $taskInput)
                        .textFieldStyle(.plain)
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.white.opacity(0.1))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
                                )
                        )
                        .foregroundColor(.white)
                        .font(.body)
                        .focused($isTextFieldFocused)
                        .accessibilityLabel("Task Name")
                        .accessibilityHint("Enter the name of the skill you want to track")
                        .submitLabel(.done)
                        .onChange(of: taskInput) { newValue in
                            if newValue.count > 100 {
                                taskInput = String(newValue.prefix(100))
                                let generator = UINotificationFeedbackGenerator()
                                generator.notificationOccurred(.warning)
                            }
                        }
                        .onSubmit {
                            assignTask()
                        }

                    // Character count
                    HStack {
                        Spacer()
                        Text("\(taskInput.count)/100")
                            .font(.caption)
                            .foregroundColor(taskInput.count >= 100 ? .red : (taskInput.count > 80 ? .yellow : .white.opacity(0.5)))
                            .accessibilityLabel("\(taskInput.count) of 100 characters")
                    }
                }
                .padding(.horizontal, 30)

                // Helper text
                Text(
                    "Feed it by completing your task consistently.\nNeglect it and it will suffer."
                )
                .font(.caption)
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

                Spacer()

                // Begin button
                Button(action: assignTask) {
                    HStack {
                        Image(systemName: "arrow.right.circle.fill")
                        Text("Begin")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            colors: taskInput.isEmpty
                                ? [Color.gray.opacity(0.5), Color.gray.opacity(0.3)]
                                : [Color.green, Color.green.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .cornerRadius(12)
                    .shadow(radius: 4)
                }
                .disabled(taskInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityHint(taskInput.isEmpty ? "Enter a task name to enable this button" : "Starts tracking your new skill")
                .padding(.horizontal, 30)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isTextFieldFocused = true
            }
        }
    }

    private func assignTask() {
        let trimmed = taskInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // Save the task name
        assignedTaskName = String(trimmed.prefix(100))  // Limit to 100 chars

        // Haptic feedback
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        onComplete()
    }
}

#Preview {
    TaskAssignmentView(onComplete: {})
}
