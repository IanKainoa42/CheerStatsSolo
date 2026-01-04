import CoreData
import Foundation
import SwiftUI

// MARK: - Creature Mood

enum CreatureMood {
    case happy  // High streak, recent practice
    case neutral  // Average performance
    case angry  // Streak broken, poor success rate
    case starving  // No practice in 3+ days
}

// MARK: - Creature State

struct CreatureState {
    let health: Double  // 0.0 - 1.0
    let mood: CreatureMood
    let evolutionStage: Int  // 0 - 5
    let size: Double  // 0.5 - 2.0

    static func calculate(from skill: Skill) -> CreatureState {
        let totalAttempts = skill.totalAttempts
        let successRate = skill.successRate
        let currentStreak = Int(skill.currentStreak)
        let hoursSinceLastPractice = skill.hoursSinceLastPractice

        let decayMultiplier = calculateDecayMultiplier(
            hoursSinceLastPractice: hoursSinceLastPractice)

        let baseHealth = totalAttempts == 0 ? 0.5 : successRate
        let health = max(0.1, min(1.0, baseHealth * decayMultiplier))

        let mood = calculateMood(
            currentStreak: currentStreak,
            hoursSinceLastPractice: hoursSinceLastPractice,
            successRate: successRate
        )

        // Evolution stage comes from skill.level (managed by hit streaks)
        let evolutionStage = min(5, Int(skill.level))
        let size = 0.5 + (health * 1.5)

        return CreatureState(
            health: health,
            mood: mood,
            evolutionStage: evolutionStage,
            size: size
        )
    }

    private static func calculateDecayMultiplier(hoursSinceLastPractice: Double) -> Double {
        // Hourly HP loss: 1 HP per hour, max 100 HP
        // After 100 hours, creature is at minimum health (0.3 = 30 HP)
        let hpLost = hoursSinceLastPractice
        let healthRemaining = max(30.0, 100.0 - hpLost)  // Min 30 HP
        return healthRemaining / 100.0  // Convert to 0.3-1.0 range
    }

    private static func calculateMood(
        currentStreak: Int,
        hoursSinceLastPractice: Double,
        successRate: Double
    ) -> CreatureMood {
        if hoursSinceLastPractice > 72 {
            return .starving
        }
        if currentStreak >= 5 {
            return .happy
        }
        if currentStreak == 0 && successRate < 0.5 {
            return .angry
        }
        return .neutral
    }
}

// MARK: - Skill Extensions

extension Skill {
    var lastPracticeDate: Date? {
        (attempts?.allObjects as? [Attempt])?
            .compactMap { $0.date }
            .max()
    }

    var successRate: Double {
        guard let attempts = attempts?.allObjects as? [Attempt],
            !attempts.isEmpty
        else { return 0.0 }
        let hits = attempts.filter { $0.outcome == "Hit" }.count
        return Double(hits) / Double(attempts.count)
    }

    var totalAttempts: Int {
        attempts?.count ?? 0
    }

    var hoursSinceLastPractice: Double {
        guard let lastDate = lastPracticeDate else {
            return 999.0
        }
        return Date().timeIntervalSince(lastDate) / 3600.0
    }
}

// MARK: - Sprite Helper

extension CreatureView {
    /// Get the sprite image name for the current evolution stage and mood
    private var spriteImageName: String {
        let moodSuffix: String
        switch state.mood {
        case .happy:
            moodSuffix = "_happy"
        case .neutral:
            moodSuffix = "_neutral"
        case .angry:
            moodSuffix = "_angry"
        case .starving:
            moodSuffix = "_starving"
        }
        return "creature_stage\(state.evolutionStage)\(moodSuffix)"
    }
}

// MARK: - Outcome Reaction

/// Represents creature reactions to different logging outcomes
enum OutcomeReaction {
    case hit  // ✓ Hit - Creature celebrates
    case noThrow  // ⊘ No-throw - Disappointed, momentum hurt
    case bobble  // ⚠ Bobble - Minor stumble, slight shake
    case athleteFall  // 🧑‍🦽 Athlete fall - Ouch, creature winces
    case buildingFall  // 🏗️ Building fall - Major damage, creature is hurt

    /// Visual effect duration for this reaction
    var effectDuration: Double {
        switch self {
        case .hit: return 1.0
        case .noThrow: return 0.7  // Sad reaction lingers
        case .bobble: return 0.6
        case .athleteFall: return 0.8
        case .buildingFall: return 1.2
        }
    }

    /// Color flash for the reaction
    var flashColor: Color {
        switch self {
        case .hit: return .green
        case .noThrow: return Color(hue: 0.6, saturation: 0.3, brightness: 0.5)  // Sad blue-gray
        case .bobble: return .yellow
        case .athleteFall: return .orange
        case .buildingFall: return .red
        }
    }
}

// MARK: - Creature View

struct CreatureView: View {
    @ObservedObject var skill: Skill

    // DVD-logo bouncing state
    @State private var position: CGPoint = .zero
    @State private var velocity: CGPoint = CGPoint(x: 1.2, y: 0.9)
    @State private var bounceTimer: Timer?
    @State private var containerSize: CGSize = .zero

    // Animation and reaction state
    @State private var justFed: Bool = false
    @State private var currentReaction: OutcomeReaction? = nil
    @State private var shakeOffset: CGFloat = 0
    @State private var previousAttempts: Int = 0

    private var state: CreatureState {
        CreatureState.calculate(from: skill)
    }

    // Creature sprite size (used for bounce calculations)
    private let creatureSize: CGFloat = 128 * 0.8  // Base size with some margin

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                backgroundLayer

                // Creature with DVD-logo bouncing behavior
                creatureBody
                    .scaleEffect(state.size * (currentReaction == .hit ? 1.1 : 1.0))
                    .offset(x: position.x + shakeOffset, y: position.y)
                    .animation(.spring(response: 0.3), value: currentReaction)

                statsOverlay
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                containerSize = geometry.size
                // Start in center
                position = CGPoint(
                    x: 0,
                    y: 0
                )
                previousAttempts = skill.totalAttempts
                startBouncingAnimation()
            }
            .onDisappear {
                bounceTimer?.invalidate()
            }
            .onChange(of: geometry.size) { _, newSize in
                containerSize = newSize
            }
        }
        .onChange(of: skill.totalAttempts) { oldValue, newValue in
            // Detect new attempt and trigger appropriate reaction
            if newValue > previousAttempts {
                detectAndTriggerReaction()
            }
            previousAttempts = newValue
        }
    }

    // MARK: - DVD Logo Bouncing Animation

    private func startBouncingAnimation() {
        // Update position every frame (~60fps)
        bounceTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { _ in
            updatePosition()
        }
    }

    private func updatePosition() {
        // Don't move if we're reacting to something
        guard currentReaction == nil else { return }

        // Calculate bounds (accounting for creature size and stats overlay)
        let halfWidth = (containerSize.width / 2) - (creatureSize * state.size / 2) - 20
        let halfHeight = (containerSize.height / 2) - (creatureSize * state.size / 2) - 40

        guard halfWidth > 0 && halfHeight > 0 else { return }

        // Move creature
        var newX = position.x + velocity.x
        var newY = position.y + velocity.y
        var newVelocityX = velocity.x
        var newVelocityY = velocity.y

        // Bounce off walls
        if newX <= -halfWidth || newX >= halfWidth {
            newVelocityX = -velocity.x
            newX = max(-halfWidth, min(halfWidth, newX))
            // Add slight randomness on bounce for organic feel
            newVelocityY += Double.random(in: -0.1...0.1)
        }

        if newY <= -halfHeight || newY >= halfHeight {
            newVelocityY = -velocity.y
            newY = max(-halfHeight, min(halfHeight, newY))
            // Add slight randomness on bounce for organic feel
            newVelocityX += Double.random(in: -0.1...0.1)
        }

        // Clamp velocity to keep reasonable speed
        let speed = sqrt(newVelocityX * newVelocityX + newVelocityY * newVelocityY)
        let targetSpeed: Double = 1.2
        if speed > 0 {
            newVelocityX = (newVelocityX / speed) * targetSpeed
            newVelocityY = (newVelocityY / speed) * targetSpeed
        }

        position = CGPoint(x: newX, y: newY)
        velocity = CGPoint(x: newVelocityX, y: newVelocityY)
    }

    // MARK: - Reaction Detection & Animation

    private func detectAndTriggerReaction() {
        // Get the most recent attempt
        guard let attempts = skill.attempts?.allObjects as? [Attempt],
            let lastAttempt = attempts.sorted(by: {
                ($0.date ?? Date.distantPast) > ($1.date ?? Date.distantPast)
            }).first
        else { return }

        let reaction: OutcomeReaction
        switch lastAttempt.outcome {
        case "Hit":
            reaction = .hit
        case "No-Throw":
            reaction = .noThrow
        case "Bobble":
            reaction = .bobble
        case "Athlete Fall":
            reaction = .athleteFall
        case "Building Fall":
            reaction = .buildingFall
        default:
            reaction = .noThrow
        }

        triggerReaction(reaction)
    }

    /// Trigger a visual reaction based on outcome
    func triggerReaction(_ reaction: OutcomeReaction) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            currentReaction = reaction
            justFed = true
        }

        // Shake effect for negative outcomes
        if reaction == .bobble || reaction == .athleteFall || reaction == .buildingFall {
            triggerShakeAnimation(intensity: reaction == .buildingFall ? 12 : 6)
        }

        // Clear reaction after duration
        DispatchQueue.main.asyncAfter(deadline: .now() + reaction.effectDuration) {
            withAnimation(.easeOut(duration: 0.3)) {
                currentReaction = nil
                justFed = false
            }
        }
    }

    private func triggerShakeAnimation(intensity: CGFloat) {
        let shakeSequence = [
            intensity, -intensity, intensity * 0.7, -intensity * 0.7, intensity * 0.4,
            -intensity * 0.4, 0,
        ]

        for (index, offset) in shakeSequence.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.05) {
                withAnimation(.linear(duration: 0.05)) {
                    shakeOffset = offset
                }
            }
        }
    }

    private var backgroundLayer: some View {
        ZStack {
            Color(red: 0.1, green: 0.1, blue: 0.12)

            GridPattern()
                .stroke(Color.white.opacity(0.05), lineWidth: 1)

            // Reaction flash overlay
            if let reaction = currentReaction {
                reaction.flashColor
                    .opacity(0.15)
                    .animation(.easeOut(duration: 0.3), value: currentReaction)
            }
        }
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    LinearGradient(
                        colors: [.gray.opacity(0.5), .gray.opacity(0.2)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 5)
    }

    private var creatureBody: some View {
        ZStack {
            // 64x64 pixel sprite with mood-based color tinting
            Image(spriteImageName)
                .resizable()
                .interpolation(.none)  // Pixel-perfect rendering
                .aspectRatio(contentMode: .fit)
                .frame(width: 128, height: 128)  // Render at 2x size for visibility
                .colorMultiply(currentReactionColor ?? creatureColor)  // Tint sprite based on mood or reaction
                .shadow(color: (currentReactionColor ?? creatureColor).opacity(0.8), radius: 12)
                .shadow(color: (currentReactionColor ?? creatureColor).opacity(0.4), radius: 24)
                .rotationEffect(.degrees(currentReaction == .buildingFall ? -10 : 0))
                .scaleEffect(y: currentReaction == .athleteFall ? 0.85 : 1.0)

            // Feed reaction effect
            if justFed, let reaction = currentReaction {
                Circle()
                    .stroke(reaction.flashColor, lineWidth: 4)
                    .scaleEffect(1.5)
                    .opacity(0.5)
                    .animation(.easeOut(duration: 0.5), value: justFed)
            }

            // Hit celebration particles
            if currentReaction == .hit {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: "sparkle")
                        .font(.title2)
                        .foregroundColor(.yellow)
                        .offset(
                            x: CGFloat.random(in: -30...30),
                            y: CGFloat.random(in: -40...(-20))
                        )
                        .opacity(0.8)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
    }

    private var currentReactionColor: Color? {
        guard let reaction = currentReaction else { return nil }

        switch reaction {
        case .hit:
            return Color(hue: 0.33, saturation: 0.9, brightness: 0.9)  // Bright green
        case .noThrow:
            return Color(hue: 0.6, saturation: 0.2, brightness: 0.6)  // Sad/disappointed blue-gray
        case .bobble:
            return Color(hue: 0.12, saturation: 0.8, brightness: 0.9)  // Yellow-orange
        case .athleteFall:
            return Color(hue: 0.08, saturation: 0.9, brightness: 0.85)  // Orange
        case .buildingFall:
            return Color(hue: 0.0, saturation: 0.9, brightness: 0.8)  // Red
        }
    }

    private var creatureColor: Color {
        switch state.mood {
        case .happy:
            return Color(hue: 0.5, saturation: state.health, brightness: 0.9)
        case .neutral:
            return Color(hue: 0.6, saturation: state.health * 0.7, brightness: 0.8)
        case .angry:
            return Color(hue: 0.05, saturation: state.health, brightness: 0.9)
        case .starving:
            return Color.gray.opacity(0.5)
        }
    }

    // Note: Eyes are now baked into the sprite artwork
    // Color tinting handles mood changes

    private var statsOverlay: some View {
        VStack(spacing: 0) {
            // TOP BEZEL - LCD Stats
            HStack {
                LCDStatDisplay(label: "STK", value: "\(skill.currentStreak)", color: .orange)
                Spacer()
                LCDStatDisplay(label: "HP", value: "\(Int(state.health * 100))", color: .green)
                Spacer()
                LCDStatDisplay(label: "LVL", value: "\(state.evolutionStage)", color: .cyan)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.black.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
            )
            .padding(.horizontal, 8)
            .padding(.top, 8)

            Spacer()

            // BOTTOM BEZEL - Attempts counter
            HStack {
                LCDStatDisplay(label: "HITS", value: "\(calculateHits())", color: .green)
                Spacer()
                LCDStatDisplay(label: "ATT", value: "\(skill.totalAttempts)", color: .white)
                Spacer()
                LCDStatDisplay(label: "BEST", value: "\(skill.bestStreak)", color: .yellow)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.black.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
            )
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
    }

    private func calculateHits() -> Int {
        guard let attempts = skill.attempts?.allObjects as? [Attempt] else { return 0 }
        return attempts.filter { $0.outcome == "Hit" }.count
    }
}

// MARK: - Supporting Views

/// LCD-style stat display with digital alarm clock font
private struct LCDStatDisplay: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            // Label in small caps
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundColor(color.opacity(0.6))
                .tracking(2)

            // Value in digital clock style
            Text(value)
                .font(.system(size: 24, weight: .heavy, design: .monospaced))
                .foregroundColor(color)
                .shadow(color: color.opacity(0.8), radius: 4)
                .shadow(color: color.opacity(0.4), radius: 8)
        }
    }
}

private struct GridPattern: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step: CGFloat = 20

        for x in stride(from: 0, to: rect.width, by: step) {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: rect.height))
        }

        for y in stride(from: 0, to: rect.height, by: step) {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: rect.width, y: y))
        }

        return path
    }
}
