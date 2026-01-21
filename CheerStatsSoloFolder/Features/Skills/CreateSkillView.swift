import SwiftUI
import CoreData

struct CreateSkillView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var skillName: String = ""
    @State private var selectedEmoji: String = "⭐"
    @State private var selectedColor: Color = .blue
    
    // Common emojis for quick selection
    private let commonEmojis = ["⭐", "🔥", "💪", "🎯", "🏆", "✨", "💫", "🎪", "🤸", "👏"]
    
    // Color options
    private let colorOptions: [Color] = [.blue, .green, .orange, .purple, .pink, .red, .yellow, .cyan]

    init(initialName: String? = nil) {
        _skillName = State(initialValue: initialName ?? "")
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Skill Name")) {
                    TextField("e.g. Standing Tuck", text: $skillName)
                        .autocapitalization(.words)
                }
                
                Section(header: Text("Emoji (Optional)")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(commonEmojis, id: \.self) { emoji in
                                Button(action: {
                                    selectedEmoji = emoji
                                }) {
                                    Text(emoji)
                                        .font(.system(size: 40))
                                        .frame(width: 60, height: 60)
                                        .background(selectedEmoji == emoji ? Color.blue.opacity(0.2) : Color.clear)
                                        .cornerRadius(8)
                                }
                            }
                            
                            // Custom emoji picker
                            Button(action: {
                                // TODO: Show emoji picker
                            }) {
                                Image(systemName: "plus.circle")
                                    .font(.system(size: 30))
                                    .foregroundColor(.secondary)
                                    .frame(width: 60, height: 60)
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                
                Section(header: Text("Color (Optional)")) {
                    HStack(spacing: 12) {
                        ForEach(colorOptions, id: \.self) { color in
                            Button(action: {
                                selectedColor = color
                            }) {
                                Circle()
                                    .fill(color)
                                    .frame(width: 40, height: 40)
                                    .overlay(
                                        Circle()
                                            .stroke(selectedColor == color ? Color.primary : Color.clear, lineWidth: 3)
                                    )
                            }
                        }
                    }
                }
            }
            .navigationTitle("Create Skill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        createSkill()
                    }
                    .disabled(skillName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
    
    private func createSkill() {
        let trimmedName = skillName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        let safeName = String(trimmedName.prefix(50))
        
        let newSkill = Skill(context: viewContext)
        newSkill.id = UUID()
        newSkill.name = safeName
        newSkill.emoji = selectedEmoji
        newSkill.color = colorToHex(selectedColor)
        newSkill.category = nil
        newSkill.difficulty = nil
        newSkill.level = 0
        newSkill.currentStreak = 0
        newSkill.bestStreak = 0
        newSkill.isPinned = false
        newSkill.lastActiveDay = nil
        
        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("Error creating skill: \(error)")
        }
    }
    
    private func colorToHex(_ color: Color) -> String {
        // Simple color to hex conversion
        // For now, store color name - can be enhanced later
        if color == .blue { return "blue" }
        if color == .green { return "green" }
        if color == .orange { return "orange" }
        if color == .purple { return "purple" }
        if color == .pink { return "pink" }
        if color == .red { return "red" }
        if color == .yellow { return "yellow" }
        if color == .cyan { return "cyan" }
        return "blue"
    }
}

