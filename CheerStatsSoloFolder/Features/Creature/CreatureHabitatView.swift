import CoreData
import SwiftUI
import UIKit

/// The main creature habitat view - shows the creature in its living environment
struct CreatureHabitatView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @AppStorage("assignedTaskName") private var assignedTaskName: String = ""

    // Creature evolution and mood state
    @State private var evolutionStage: Int = 0  // 0-5
    @State private var mood: String = "neutral"  // happy, neutral, sad

    @State private var creaturePosition: CGPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var creatureDirection: CGFloat = 1  // 1 = right, -1 = left
    @State private var isWalking: Bool = false
    @State private var walkTimer: Timer?
    @State private var showingDashboard: Bool = false
    @State private var showingLogSheet: Bool = false

    // Creature idle bobbing animation
    @State private var idleOffset: CGFloat = 0
    @State private var jumpOffset: CGFloat = 0

    /// Dynamic sprite name based on evolution stage and mood
    private var creatureSpriteName: String {
        "creature_stage\(evolutionStage)_\(mood)"
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Optimized Background Rendering
                CreatureBackgroundView(size: geometry.size)
                    .ignoresSafeArea()

                VStack {
                    // Task name header
                    if !assignedTaskName.isEmpty {
                        Text(assignedTaskName)
                            .font(.system(size: 18, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.8))
                            .padding(.top, 60)
                    }

                    Spacer()

                    // Creature with dynamic sprite
                    Image(creatureSpriteName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 100, height: 100)
                        .scaleEffect(x: creatureDirection, y: 1)
                        .offset(y: idleOffset + jumpOffset)
                        .position(
                            x: geometry.size.width * creaturePosition.x,
                            y: geometry.size.height * 0.55
                        )
                        .accessibilityLabel("Creature")
                        .accessibilityValue("\(mood) mood, evolution stage \(evolutionStage)")
                        .accessibilityHint("Double tap to Log Attempt.")
                        .onTapGesture { showingLogSheet = true }
                        .accessibilityAction(named: "Log Attempt") { showingLogSheet = true }
                        .accessibilityAction(named: "Show Stats") { showingDashboard = true }

                    Spacer()

                    // Game Boy-style controls
                    GameBoyControlsView(
                        onDPadPress: { direction in
                            moveCreature(direction: direction)
                        },
                        onAPress: {
                            showingLogSheet = true
                        },
                        onBPress: {
                            showingDashboard = true
                        },
                        aButtonDesc: "Log Attempt",
                        bButtonDesc: "Dashboard",
                        aButtonLabel: "LOG",
                        bButtonLabel: "STATS"
                    )
                    .padding(.bottom, 40)
                }
            }
        }
        .onAppear {
            startIdleAnimation()
            startAutoWalk()
            updateCreatureState()
        }
        .onDisappear {
            stopAutoWalk()
        }
        .onChange(of: showingDashboard) { isShowing in
            if isShowing {
                stopAutoWalk()
                stopIdleAnimation()
            } else {
                startAutoWalk()
                startIdleAnimation()
            }
        }
        .onChange(of: showingLogSheet) { isShowing in
            if isShowing {
                stopAutoWalk()
                stopIdleAnimation()
            } else {
                startAutoWalk()
                startIdleAnimation()
                updateCreatureState()

                // Visual feedback: Jump for joy (or just to say hello)
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    jumpOffset = -20
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        jumpOffset = 0
                    }
                }
            }
        }
        .accessibilityAction(.magicTap) {
            showingLogSheet = true
        }
        .sheet(isPresented: $showingDashboard) {
            NavigationView {
                DashboardView(onLogStart: {
                    showingDashboard = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        showingLogSheet = true
                    }
                })
                .navigationBarItems(
                    trailing: Button("Done") {
                        showingDashboard = false
                    })
            }
        }
        .sheet(isPresented: $showingLogSheet) {
            LogAttemptSheet(taskName: assignedTaskName)
                .environment(\.managedObjectContext, viewContext)
        }
    }

    private func startIdleAnimation() {
        withAnimation(
            .easeInOut(duration: 1.5)
                .repeatForever(autoreverses: true)
        ) {
            idleOffset = -8
        }
    }

    private func stopIdleAnimation() {
        // Reset animation state smoothly to stop the loop
        withAnimation(.linear(duration: 0.2)) {
            idleOffset = 0
        }
    }

    private func stopAutoWalk() {
        walkTimer?.invalidate()
        walkTimer = nil
    }

    private func startAutoWalk() {
        stopAutoWalk() // Ensure any existing timer is invalidated
        walkTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
            // Random walk in a direction
            let randomDirection = Int.random(in: 0...3)
            let directions: [DPadDirection] = [.up, .down, .left, .right]
            moveCreature(direction: directions[randomDirection])
        }
    }

    private func moveCreature(direction: DPadDirection) {
        let step: CGFloat = 0.1

        withAnimation(.easeInOut(duration: 0.3)) {
            switch direction {
            case .up:
                creaturePosition.y = max(0.3, creaturePosition.y - step)
            case .down:
                creaturePosition.y = min(0.7, creaturePosition.y + step)
            case .left:
                creatureDirection = -1
                creaturePosition.x = max(0.15, creaturePosition.x - step)
            case .right:
                creatureDirection = 1
                creaturePosition.x = min(0.85, creaturePosition.x + step)
            }
        }
    }

    /// Update creature evolution stage and mood based on skill progress
    private func updateCreatureState() {
        let taskName = assignedTaskName
        guard !taskName.isEmpty else { return }

        // Offload fetch to background context to prevent main thread hitches
        PersistenceController.shared.backgroundReadContext.perform {
            let context = PersistenceController.shared.backgroundReadContext
            let fetchRequest = NSFetchRequest<Skill>(entityName: "Skill")
            fetchRequest.predicate = NSPredicate(format: "name == %@", taskName)
            fetchRequest.fetchLimit = 1

            do {
                let results = try context.fetch(fetchRequest)
                if let skill = results.first {
                    // Calculate evolution stage based on consecutive hits (streak)
                    let streak = Int(skill.currentStreak)
                    let newStage = Self.calculateEvolutionStage(from: streak)

                    // Calculate mood based on recent performance
                    let newMood = Self.calculateMood(for: skill, context: context)

                    // Update UI on main thread
                    DispatchQueue.main.async {
                        self.evolutionStage = newStage
                        self.mood = newMood
                    }
                }
            } catch {
                print("Error fetching skill: \(error)")
            }
        }
    }

    /// Calculate evolution stage from streak
    /// Stages: 0 (0-2), 1 (3-4), 2 (5-9), 3 (10-19), 4 (20-49), 5 (50+)
    private static func calculateEvolutionStage(from streak: Int) -> Int {
        switch streak {
        case 0...2: return 0
        case 3...4: return 1
        case 5...9: return 2
        case 10...19: return 3
        case 20...49: return 4
        default: return 5
        }
    }

    /// Calculate mood based on recent skill performance
    private static func calculateMood(for skill: Skill, context: NSManagedObjectContext) -> String {
        // Check recent attempts to determine mood
        let fetchRequest = NSFetchRequest<NSDictionary>(entityName: "Attempt")
        fetchRequest.resultType = .dictionaryResultType
        fetchRequest.propertiesToFetch = ["outcome"]
        fetchRequest.predicate = NSPredicate(format: "skill == %@", skill)
        fetchRequest.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
        fetchRequest.fetchLimit = 3

        do {
            let results = try context.fetch(fetchRequest)
            if results.isEmpty {
                return "neutral"
            }

            let outcomes = results.compactMap { $0["outcome"] as? String }
            let hitCount = outcomes.filter { $0 == "Hit" }.count
            let total = outcomes.count

            if hitCount == total {
                return "happy"
            } else if hitCount == 0 {
                return "sad"
            } else {
                return "neutral"
            }
        } catch {
            return "neutral"
        }
    }

}

/// A static background view optimized for performance
private struct CreatureBackgroundView: View {
    let size: CGSize

    var body: some View {
        ZStack {
            // Living Environment Background
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.1, blue: 0.15),
                    Color(red: 0.1, green: 0.15, blue: 0.2),
                    Color(red: 0.05, green: 0.08, blue: 0.12),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Ground texture
            VStack {
                Spacer()
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.15, green: 0.2, blue: 0.15),
                                Color(red: 0.1, green: 0.15, blue: 0.1),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: size.height * 0.3)
            }

            // Stars / ambient particles (stable positions)
            StarfieldView()
                .frame(height: size.height * 0.6)
                .position(x: size.width / 2, y: size.height * 0.3)
        }
        .drawingGroup() // OPTIMIZATION: Rasterize static background
    }
}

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
                    isSaving ? ProgressView().scaleEffect(1.5) : nil
                )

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

                    dismiss()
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

#Preview {
    CreatureHabitatView()
}
