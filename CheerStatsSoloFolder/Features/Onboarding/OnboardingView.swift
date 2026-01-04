import SwiftUI

// MARK: - Onboarding Step Model

struct OnboardingStep {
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
            title: "Meet Your Creature!",
            subtitle: "Your Practice Buddy",
            description:
                "Each skill you practice becomes a living creature that grows with you. Take care of it by practicing regularly!",
            icon: "sparkles",
            accentColor: .cyan
        ),
        OnboardingStep(
            title: "Pick a Skill",
            subtitle: "Hatch Your First Creature",
            description:
                "Type any skill name to hatch a new creature. Focus on ONE skill at a time - that's what feeds your creature!",
            icon: "egg.fill",
            accentColor: .green
        ),
        OnboardingStep(
            title: "Feed Your Creature",
            subtitle: "Log Your Attempts",
            description:
                "✅ HIT = Streak grows!\n⚠️ BOBBLE = No penalty\n🔘 NO-THROW = Streak resets\n💔 FALL = Streak lost, level may drop!",
            icon: "gamecontroller.fill",
            accentColor: .orange
        ),
        OnboardingStep(
            title: "Keep It Alive!",
            subtitle: "Practice Every Day",
            description:
                "Your creature loses 1 HP every hour without practice. After 3 days, it starts starving! Regular practice = healthy creature.",
            icon: "heart.fill",
            accentColor: .red
        ),
        OnboardingStep(
            title: "Let's Go!",
            subtitle: "Your Journey Begins",
            description:
                "Hit streaks to level up. Watch your creature evolve through 6 stages. Become unstoppable!",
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
                    ForEach(0..<steps.count, id: \.self) { index in
                        OnboardingStepView(step: steps[index], stepIndex: index)
                            .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))

                // Page indicator
                HStack(spacing: 8) {
                    ForEach(0..<steps.count, id: \.self) { index in
                        Circle()
                            .fill(
                                index == currentStep
                                    ? steps[currentStep].accentColor : Color.gray.opacity(0.4)
                            )
                            .frame(width: 10, height: 10)
                            .scaleEffect(index == currentStep ? 1.2 : 1.0)
                            .animation(.spring(response: 0.3), value: currentStep)
                    }
                }
                .padding(.vertical, 20)

                // Action button
                Button(action: {
                    if currentStep < steps.count - 1 {
                        withAnimation {
                            currentStep += 1
                        }
                    } else {
                        completeOnboarding()
                    }
                }) {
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

    private func completeOnboarding() {
        withAnimation {
            hasCompletedOnboarding = true
        }
    }
}

// MARK: - Onboarding Step View

struct OnboardingStepView: View {
    let step: OnboardingStep
    let stepIndex: Int

    @State private var isAnimating = false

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
                if stepIndex == 0 || stepIndex == 4 {
                    // Show actual creature on first and last step
                    Image("creature_stage\(min(stepIndex, 3))")
                        .resizable()
                        .interpolation(.none)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 120, height: 120)
                        .colorMultiply(step.accentColor)
                        .shadow(color: step.accentColor.opacity(0.8), radius: 20)
                        .offset(y: isAnimating ? -8 : 8)
                } else {
                    // Show icon for middle steps
                    Image(systemName: step.icon)
                        .font(.system(size: 80))
                        .foregroundColor(step.accentColor)
                        .shadow(color: step.accentColor.opacity(0.8), radius: 15)
                        .scaleEffect(isAnimating ? 1.05 : 0.95)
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

            Spacer()
            Spacer()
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
