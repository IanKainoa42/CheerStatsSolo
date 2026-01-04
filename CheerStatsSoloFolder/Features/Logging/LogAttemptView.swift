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
            ZStack {
                // Background
                Color(red: 0.1, green: 0.1, blue: 0.12).ignoresSafeArea()

                if let skill = selectedSkill {
                    // --- LOGGING INTERFACE (Care Mode) ---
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
                    .transition(
                        .asymmetric(insertion: .move(edge: .bottom), removal: .move(edge: .bottom)))
                } else {
                    // --- ENTRY INTERFACE (Creature Selection) ---
                    VStack(alignment: .leading, spacing: 16) {
                        Text("My Creatures")
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal)
                            .padding(.top)

                        // Search / New
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.gray)
                            TextField("", text: $skillEntryText)
                                .placeholder(when: skillEntryText.isEmpty) {
                                    Text("Find or hatch new creature...").foregroundColor(.gray)
                                }
                                .foregroundColor(.white)
                                .submitLabel(.done)
                        }
                        .padding()
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)
                        .padding(.horizontal)

                        ScrollView {
                            LazyVStack(spacing: 16) {
                                // 1. "Hatch New" Option (if text is not empty)
                                if !skillEntryText.isEmpty {
                                    Button(action: { createAndSelectSkill(name: skillEntryText) }) {
                                        HStack {
                                            Circle()
                                                .fill(Color.green.opacity(0.2))
                                                .frame(width: 50, height: 50)
                                                .overlay(
                                                    Image(systemName: "egg.fill").foregroundColor(
                                                        .green))

                                            Text("Hatch \"\(skillEntryText)\"")
                                                .font(.headline)
                                                .foregroundColor(.green)

                                            Spacer()
                                        }
                                        .padding()
                                        .background(Color.white.opacity(0.05))
                                        .cornerRadius(16)
                                    }
                                    .padding(.horizontal)
                                }

                                // 2. Creature Cards
                                let matches = existingSkills.filter { skill in
                                    skillEntryText.isEmpty
                                        || (skill.name?.localizedCaseInsensitiveContains(
                                            skillEntryText)
                                            ?? false)
                                }

                                ForEach(matches) { skill in
                                    CreatureCardButton(skill: skill) {
                                        withAnimation(.spring()) {
                                            selectedSkill = skill
                                        }
                                    }
                                }
                            }
                            .padding(.bottom, 20)
                        }
                    }
                }
            }
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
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

    @State private var showNotes = false
    @State private var feedbackText: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            // --- TOP HUD ---
            HStack {
                Button(action: onChangeSkill) {
                    Image(systemName: "chevron.down")
                        .font(.title3.bold())
                        .foregroundColor(.white.opacity(0.6))
                        .padding()
                        .background(Color.white.opacity(0.1))
                        .clipShape(Circle())
                }

                Spacer()

                VStack(alignment: .trailing) {
                    Text(skill.name ?? "Unknown")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("Lvl \(skill.level)")
                        .font(.caption)
                        .foregroundColor(.yellow)
                }
            }
            .padding()

            // --- HERO CREATURE ---
            ZStack {
                CreatureView(skill: skill)
                    .padding(.horizontal)

                // Active Feedback
                if let feedback = feedbackText {
                    Text(feedback)
                        .font(.system(size: 40, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: .black, radius: 2)
                        .transition(.scale.combined(with: .opacity))
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                                withAnimation {
                                    feedbackText = nil
                                }
                            }
                        }
                }
            }
            .frame(maxHeight: .infinity)

            // --- ARCADE DECK ---
            VStack(spacing: 16) {

                // Notes Toggle
                if showNotes {
                    TextField("Add session notes...", text: $notes)
                        .textFieldStyle(PlainTextFieldStyle())
                        .padding()
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)
                        .foregroundColor(.white)
                        .padding(.horizontal)
                }

                // Main action buttons
                HStack(alignment: .center, spacing: 16) {
                    // Left column - Minor issues
                    VStack(spacing: 12) {
                        ArcadeButton(icon: "nosign", color: .gray, size: 50) {
                            logOutcome("No-Throw")
                            feedbackText = "😔"
                        }
                        ArcadeButton(
                            icon: "exclamationmark.triangle.fill", color: .yellow, size: 50
                        ) {
                            logOutcome("Bobble")
                            feedbackText = "Steady!"
                        }
                    }

                    // BIG HIT BUTTON (Center)
                    ArcadeButton(icon: "checkmark", color: .green, size: 100) {
                        logOutcome("Hit")
                        feedbackText = "NICE!"
                    }

                    // Right column - Falls
                    VStack(spacing: 12) {
                        ArcadeButton(icon: "figure.fall", color: .orange, size: 50) {
                            logOutcome("Athlete Fall")
                            feedbackText = "Ouch..."
                        }
                        ArcadeButton(icon: "building.2.fill", color: .red, size: 50) {
                            logOutcome("Building Fall")
                            feedbackText = "💔"
                        }
                    }
                }

                // Bottom row - Notes toggle
                HStack {
                    Spacer()
                    Button(action: { withAnimation { showNotes.toggle() } }) {
                        HStack(spacing: 8) {
                            Image(systemName: "pencil")
                                .font(.subheadline)
                            Text("Notes")
                                .font(.caption)
                        }
                        .foregroundColor(.white.opacity(0.7))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(showNotes ? Color.blue.opacity(0.3) : Color.white.opacity(0.1))
                        .cornerRadius(20)
                    }
                    Spacer()
                }
                .padding(.bottom, 20)
            }
            .padding(.horizontal)
            .padding(.top, 16)
            .background(
                Rectangle()
                    .fill(Color.black.opacity(0.3))
                    .ignoresSafeArea()
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 30,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: 30
                        )
                    )
            )
        }
        .background(Color(red: 0.1, green: 0.1, blue: 0.12).ignoresSafeArea())
    }

    private func logOutcome(_ outcome: String) {
        let attempt = Attempt(context: viewContext)
        attempt.id = UUID()
        attempt.date = Date()
        attempt.outcome = outcome
        attempt.notes = notes
        attempt.skill = skill

        // ===== OUTCOME BEHAVIOR RULES =====
        // Each outcome type affects the creature differently:

        switch outcome {
        case "Hit":
            // ✓ SUCCESS: Build streak, check for evolution
            skill.currentStreak += 1
            if skill.currentStreak > skill.bestStreak {
                skill.bestStreak = skill.currentStreak
            }

            // Progressive evolution thresholds:
            // Stage 0 → 1: 3 hits in a row
            // Stage 1 → 2: 5 hits in a row
            // Stage 2 → 3: 10 hits in a row
            // Stage 3 → 4: 20 hits in a row
            // Stage 4 → 5: 50 hits in a row
            let evolutionThresholds: [Int16: Int64] = [
                0: 3,
                1: 5,
                2: 10,
                3: 20,
                4: 50,
            ]

            if let threshold = evolutionThresholds[skill.level],
                skill.currentStreak >= threshold,
                skill.level < 5
            {
                skill.level += 1
                // Reset streak after evolution (start fresh at new stage)
                skill.currentStreak = 0
            }

        case "No-Throw":
            // ⊘ NO-THROW = MISS: Resets the streak
            // They attempted but didn't commit - that's not a hit
            // Creature gets disappointed, momentum is lost
            skill.currentStreak = 0

        case "Bobble":
            // ⚠ MINOR ISSUE: Small penalty, doesn't break streak
            // Bobble is a controlled catch - not ideal but not a fall
            // Streak continues but doesn't increment
            // No level change
            break

        case "Athlete Fall":
            // 🧑‍🦽 ATHLETE FALL: Medium penalty
            // Streak is broken - back to zero
            skill.currentStreak = 0
        // No level change (athlete can recover)

        case "Building Fall":
            // 🏗️ BUILDING FALL: SEVERE penalty
            // This is the worst outcome - entire stunt collapses
            // Streak is destroyed
            skill.currentStreak = 0
            // ⚠️ CRITICAL: Building fall can DECREASE level
            // Evolution does NOT go up, and may regress
            if skill.level > 0 {
                skill.level -= 1  // Lose a level on building fall
            }
        // Reset best streak if this was a catastrophic failure
        // (optional: uncomment to be even more punishing)
        // skill.bestStreak = max(0, skill.bestStreak - 1)

        default:
            break
        }

        do {
            try viewContext.save()
            notes = ""
        } catch {
            print("Error logging attempt: \(error)")
        }
    }
}

// MARK: - New Components

struct CreatureCardButton: View {
    @ObservedObject var skill: Skill
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                // Miniature Avatar
                ZStack {
                    Circle()
                        .fill(Color.black.opacity(0.3))
                        .frame(width: 60, height: 60)

                    // Safe calculation for stage
                    let stage = min(5, (skill.attempts?.count ?? 0) / 20)
                    Image("creature_stage\(stage)")
                        .resizable()
                        .interpolation(.none)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 40, height: 40)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(skill.name ?? "Unknown")
                        .font(.headline)
                        .foregroundColor(.white)

                    HStack {
                        if skill.currentStreak > 0 {
                            Label("\(skill.currentStreak)", systemImage: "flame.fill")
                                .font(.caption).bold()
                                .foregroundColor(.orange)
                        }
                        Text("Level \(skill.level)")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundColor(.white.opacity(0.3))
            }
            .padding()
            .background(Color.white.opacity(0.08))
            .cornerRadius(16)
            .padding(.horizontal)
        }
    }
}

struct ArcadeButton: View {
    let icon: String
    let color: Color
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.2))
                    .frame(width: size, height: size)

                Circle()
                    .stroke(color, lineWidth: 3)
                    .frame(width: size, height: size)

                Image(systemName: icon)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundColor(color)
            }
            .shadow(color: color.opacity(0.5), radius: 10, x: 0, y: 0)
        }
    }
}

extension View {
    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .leading,
        @ViewBuilder placeholder: () -> Content
    ) -> some View {

        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}
