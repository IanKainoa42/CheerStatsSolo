import SwiftUI
internal import CoreData

struct LogAttemptView: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    @State private var selectedSkill: Skill?
    @State private var notes: String = ""
    @State private var searchText = ""
    @State private var showingSkillSheet = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                if let skill = selectedSkill {
                    // Selected Skill Header
                    VStack {
                        Text("Logging for:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(skill.name ?? "Unknown Skill")
                            .font(.title2)
                            .bold()
                            .multilineTextAlignment(.center)
                        
                        Button("Change Skill") {
                            showingSkillSheet = true
                        }
                        .font(.caption)
                    }
                    .padding()
                    
                    // Outcome Buttons
                    VStack(spacing: 12) {
                        Button(action: { logOutcome("Hit") }) {
                            OutcomeButtonLabel(title: "HIT", color: .green, icon: "checkmark.circle.fill")
                        }
                        
                        HStack(spacing: 12) {
                            Button(action: { logOutcome("Bobble") }) {
                                OutcomeButtonLabel(title: "Bobble", color: .yellow, icon: "exclamationmark.triangle.fill")
                            }
                            Button(action: { logOutcome("No-Throw") }) {
                                OutcomeButtonLabel(title: "No-Throw", color: .gray, icon: "nosign")
                            }
                        }
                        
                        HStack(spacing: 12) {
                            Button(action: { logOutcome("Athlete Fall") }) {
                                OutcomeButtonLabel(title: "Athlete Fall", color: .orange, icon: "figure.fall")
                            }
                            Button(action: { logOutcome("Building Fall") }) {
                                OutcomeButtonLabel(title: "Building Fall", color: .red, icon: "house.fill")
                            }
                        }
                    }
                    .padding()
                    
                    TextField("Notes (Optional)", text: $notes)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .padding()
                    
                } else {
                    // No skill selected
                    VStack {
                        Text("Select a skill to start logging")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        Button("Select Skill") {
                            showingSkillSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .navigationTitle("Log Attempt")
            .sheet(isPresented: $showingSkillSheet) {
                SkillSelectionSheet(selectedSkill: $selectedSkill)
            }
        }
    }
    
    private func logOutcome(_ outcome: String) {
        guard let skill = selectedSkill else { return }
        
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
            // Reset for next log? Or keep selected? Keep selected for rapid logging.
            notes = ""
            // Feedback haptic?
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(outcome == "Hit" ? .success : .warning)
        } catch {
            print("Error logging attempt: \(error)")
        }
    }
}

struct OutcomeButtonLabel: View {
    let title: String
    let color: Color
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
            Text(title)
                .fontWeight(.bold)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(color.opacity(0.2))
        .foregroundColor(color)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(color, lineWidth: 2)
        )
    }
}

struct SkillSelectionSheet: View {
    @Binding var selectedSkill: Skill?
    @Environment(\.dismiss) var dismiss
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Skill.name, ascending: true)],
        animation: .default)
    private var skills: FetchedResults<Skill>
    
    @State private var searchText = ""
    
    var body: some View {
        NavigationView {
            List(skills) { skill in
                if searchText.isEmpty || (skill.name?.localizedCaseInsensitiveContains(searchText) ?? false) {
                    Button(action: {
                        selectedSkill = skill
                        dismiss()
                    }) {
                        Text(skill.name ?? "Unknown")
                            .foregroundColor(.primary)
                    }
                }
            }
            .searchable(text: $searchText)
            .navigationTitle("Select Skill")
        }
    }
}
