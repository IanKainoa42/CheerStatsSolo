import SwiftUI

// MARK: - Constants

private enum OnboardingConstants {
    static let maxCreatureStage = 5
    static let firstStepIndex = 0
    static let lastStepIndex = 4
}

// MARK: - Onboarding Step Model

struct OnboardingStep: Identifiable {
    let id = UUID()
    let stepNumber: Int
    let title: String
    let subtitle: String
    let description: String
    let icon: String
    let accentColor: Color
}

// MARK: - Onboarding View

struct OnboardingView: View {
    @Binding var hasCompletedOnboarding: Bool
    @State private var currentStep = 0

    private let steps: [OnboardingStep] = [
        OnboardingStep(
            stepNumber: 0,
            title: "Meet Your Creature!",
            subtitle: "Your Practice Buddy",
            description: """
                Each skill you practice becomes a living creature that grows with you. \
                Take care of it by practicing regularly!
                """,
            icon: "sparkles",
            accentColor: .cyan
        ),
        OnboardingStep(
            stepNumber: 1,
            title: "Pick a Skill",
            subtitle: "Hatch Your First Creature",
            description: """
                Type any skill name to hatch a new creature. Focus on ONE skill at a time — \
                that's what feeds your creature!
                """,
            icon: "egg.fill",
            accentColor: .green
        ),
        OnboardingStep(
            stepNumber: 2,
            title: "Feed Your Creature",
            subtitle: "Log Your Attempts",
            description: """
                ✅ HIT = Streak grows!
                ⚠️ BOBBLE = Small hiccup
                🔘 NO-THROW = Streak resets
                💔 FALL = Streak lost, level may drop!
                """,
            icon: "gamecontroller.fill",
            accentColor: .orange
        ),
        OnboardingStep(
            stepNumber: 3,
            title: "Keep It Alive!",
            subtitle: "Practice Every Day",
            description: """
                Your creature loses 1 HP every hour without practice. After 3 days, it starts starving! \
                Regular practice = healthy creature.
                """,
            icon: "heart.fill",
            accentColor: .red
        ),
        OnboardingStep(
            stepNumber: 4,
            title: "Let's Go!",
            subtitle: "Your Journey Begins",
            description: """
                Hit streaks to level up. Watch your creature evolve through 6 stages. \
                Become unstoppable!
                """,
            icon: "flame.fill",
            accentColor: .yellow
        ),
    ]

    var body: some View {
        ZStack {
            // Background
            Color(red: 0.08, green: 0.08, blue: 0.1)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Skip button
                HStack {
                    Spacer()
                    if currentStep < steps.count - 1 {
                        Button("Skip") {
                            completeOnboarding()
                        }
                        .foregroundColor(.gray)
                        .padding()
                    }
                }

                Spacer()

                // Content
                TabView(selection: $currentStep) {
                    ForEach(steps.indices, id: \.self) { index in
                        OnboardingStepView(step: steps[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))

                // Page indicator
                HStack(spacing: 8) {
                    ForEach(steps.indices, id: \.self) { index in
                        Circle()
                            .fill(indicatorColor(for: index))
                            .frame(width: 10, height: 10)
                            .scaleEffect(index == currentStep ? 1.2 : 1.0)
                            .animation(.spring(response: 0.3), value: currentStep)
                    }
                }
                .padding(.vertical, 20)

                // Action button
                Button(action: advanceOrComplete) {
                    Text(currentStep < steps.count - 1 ? "Next" : "Get Started!")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(steps[currentStep].accentColor)
                        .cornerRadius(16)
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
            }
        }
    }

    // MARK: - Helper Methods

    private func indicatorColor(for index: Int) -> Color {
        index == currentStep ? steps[currentStep].accentColor : Color.gray.opacity(0.4)
    }

    private func advanceOrComplete() {
        if currentStep < steps.count - 1 {
            withAnimation {
                currentStep += 1
            }
        } else {
            completeOnboarding()
        }
    }

    private func completeOnboarding() {
        withAnimation {
            hasCompletedOnboarding = true
        }
    }
}

// MARK: - Onboarding Step View

struct OnboardingStepView: View {
    let step: OnboardingStep

    @State private var isAnimating = false

    private var showsCreatureSprite: Bool {
        step.stepNumber == OnboardingConstants.firstStepIndex
            || step.stepNumber == OnboardingConstants.lastStepIndex
    }

    private var creatureSpriteStage: Int {
        min(step.stepNumber, OnboardingConstants.maxCreatureStage)
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Creature preview with animation
            ZStack {
                // Glow effect
                Circle()
                    .fill(step.accentColor.opacity(0.2))
                    .frame(width: 180, height: 180)
                    .blur(radius: 30)
                    .scaleEffect(isAnimating ? 1.1 : 0.9)

                // Creature sprite or icon
                if showsCreatureSprite {
                    Image("creature_stage\(creatureSpriteStage)")
                        .resizable()
                        .interpolation(.none)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 120, height: 120)
                        .colorMultiply(step.accentColor)
                        .shadow(color: step.accentColor.opacity(0.8), radius: 20)
                        .offset(y: isAnimating ? -8 : 8)
                        .accessibilityLabel("Creature at stage \(creatureSpriteStage)")
                } else {
                    Image(systemName: step.icon)
                        .font(.system(size: 80))
                        .foregroundColor(step.accentColor)
                        .shadow(color: step.accentColor.opacity(0.8), radius: 15)
                        .scaleEffect(isAnimating ? 1.05 : 0.95)
                        .accessibilityLabel(step.title)
                }
            }
            .frame(height: 200)

            // Title
            Text(step.title)
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)

            // Subtitle
            Text(step.subtitle)
                .font(.subheadline)
                .foregroundColor(step.accentColor)
                .textCase(.uppercase)
                .tracking(2)

            // Description
            Text(step.description)
                .font(.body)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .lineSpacing(6)
                .padding(.horizontal, 32)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 80)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

#Preview {
    OnboardingView(hasCompletedOnboarding: .constant(false))
}
