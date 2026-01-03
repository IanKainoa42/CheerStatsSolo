import SwiftUI
import CoreData
import UIKit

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
                    ScrollView {
                        VStack(spacing: 24) {
                            // Header
                            VStack(spacing: 8) {
                                Text("Logging for")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                
                                Text(skill.name ?? "Unknown Skill")
                                    .font(.title)
                                    .bold()
                                    .multilineTextAlignment(.center)
                                
                                Button("Change Skill") {
                                    withAnimation {
                                        selectedSkill = nil
                                        skillEntryText = ""
                                    }
                                }
                                .font(.callout)
                                .buttonStyle(.bordered)
                                .tint(.blue)
                            }
                            .padding(.top)
                            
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
                    
                } else {
                    // --- ENTRY INTERFACE (No Skill Selected) ---
                    VStack(alignment: .leading, spacing: 16) {
                        Text("What are you working on?")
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
                            // We filter the fetched results manually here for flexibility
                            let matches = existingSkills.filter { skill in
                                skillEntryText.isEmpty || (skill.name?.localizedCaseInsensitiveContains(skillEntryText) ?? false)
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
    }
    
    private func createAndSelectSkill(name: String) {
        let newSkill = Skill(context: viewContext)
        newSkill.id = UUID()
        newSkill.name = name
        newSkill.category = "Custom" // Default category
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

            let generator = UINotificationFeedbackGenerator()
            if outcome == "Hit" {
                generator.notificationOccurred(.success)
            } else if outcome.contains("Fall") {
                generator.notificationOccurred(.error)
            } else {
                generator.notificationOccurred(.warning)
            }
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
