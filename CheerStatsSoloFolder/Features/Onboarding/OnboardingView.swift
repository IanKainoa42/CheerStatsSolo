import SwiftUI
import UIKit

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
    @State private var currentPage = 0

    // Optimization: Store generators to reduce latency
    @State private var feedbackGenerator = UIImpactFeedbackGenerator(style: .medium)
    @State private var successGenerator = UINotificationFeedbackGenerator()

    private var isLastPage: Bool {
        currentPage == pages.count - 1
    }

    let pages = [
        OnboardingPageData(
            title: "INITIALIZE HABITAT",
            description: "Booting up companion protocol. Your creature awaits its **Directive**.",
            imageName: "SpriteCreature",
            color: .blue,
            isSystemImage: false
        ),
        OnboardingPageData(
            title: "MISSION ASSIGNMENT",
            description: "After initialization, define your **Single Mission**. Your companion feeds on **Consistency**. Precision shapes its **Mood**.",
            imageName: "creature_stage2_happy",
            color: .green,
            isSystemImage: false
        ),
        OnboardingPageData(
            title: "EVOLUTIONARY GROWTH",
            description: "Streaks of **3, 5, 10, 20, and 50** trigger Evolution. Precision determines **Mood**—only perfect execution keeps it Happy.",
            imageName: "creature_stage5_happy",
            color: .pink,
            isSystemImage: false
        ),
        OnboardingPageData(
            title: "MANUAL CONTROLS",
            description: "Use **D-Pad** to roam. Press **'A'** (LOG) or **Tap Companion** to track. Only **Success** builds streaks. **Partial** or **Missed** resets them. Press **'B'** (STATS) for Data.",
            imageName: "gamecontroller.fill",
            color: .purple,
            isSystemImage: true
        ),
        OnboardingPageData(
            title: "DATA ANALYSIS",
            description: "Press **'B'** (STATS) to access. Monitor **Streaks** and **Recent Activity**. Visualizing progress is essential for survival.",
            imageName: "chart.bar.xaxis",
            color: .orange,
            isSystemImage: true
        )
    ]

    var body: some View {
        ZStack {
            // Retro/Space Background
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.1, blue: 0.15),
                    Color(red: 0.1, green: 0.15, blue: 0.2),
                    Color(red: 0.05, green: 0.08, blue: 0.12),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Starfield Effect
            StarfieldView()
                .ignoresSafeArea()

            VStack {
                // Pages
                TabView(selection: $currentPage) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        OnboardingPageView(page: pages[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))
                .indexViewStyle(PageIndexViewStyle(backgroundDisplayMode: .always))

                // Navigation Button
                Button(action: {
                    if !isLastPage {
                        triggerHaptic()
                        withAnimation {
                            currentPage += 1
                        }
                    } else {
                        triggerSuccessHaptic()
                        completeOnboarding()
                    }
                }) {
                    HStack {
                        Text(currentPage < pages.count - 1 ? "NEXT" : "INITIALIZE")
                            .fontWeight(.bold)
                        Image(systemName: currentPage < pages.count - 1 ? "arrow.right" : "checkmark")
                            .fontWeight(.bold)
                    }
                    .font(.system(.headline, design: .monospaced))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(
                                    LinearGradient(
                                        gradient: Gradient(colors: [pages[currentPage].color, pages[currentPage].color.opacity(0.6)]),
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        }
                    )
                    .cornerRadius(12)
                    .shadow(color: pages[currentPage].color.opacity(0.5), radius: 8, x: 0, y: 4)
                    .padding(.horizontal)
                }
                .buttonStyle(OnboardingButtonStyle())
                .accessibilityLabel(currentPage < pages.count - 1 ? "Next Step" : "Initialize Habitat")
                .accessibilityHint(currentPage < pages.count - 1 ? "Proceeds to the next onboarding screen" : "Completes setup and enters the main app")
                .padding(.bottom, 20)
                .accessibilityLabel(!isLastPage ? "Next Page" : "Initialize Habitat")
                .accessibilityHint(!isLastPage ? "Moves to the next step of onboarding" : "Completes setup and enters the app")
            }
        }
        .preferredColorScheme(.dark) // Force dark mode for onboarding
        .onAppear {
            feedbackGenerator.prepare()
            successGenerator.prepare()
        }
    }

    private func completeOnboarding() {
        withAnimation {
            hasSeenOnboarding = true
        }
    }

    private func triggerHaptic() {
        feedbackGenerator.impactOccurred()
        feedbackGenerator.prepare() // Prepare for next tap
    }

    private func triggerSuccessHaptic() {
        successGenerator.notificationOccurred(.success)
    }
}

struct OnboardingPageData {
    let title: String
    let description: String
    let imageName: String
    let color: Color
    var isSystemImage: Bool = true
}

struct OnboardingPageView: View {
    let page: OnboardingPageData
    @State private var isAnimating = false

    var body: some View {
        VStack(spacing: 30) {
            Spacer()

            // Icon with glowing circle background
            ZStack {
                // Glow
                Circle()
                    .fill(page.color.opacity(0.2)) // Increased opacity for dark mode
                    .frame(width: 200, height: 200)
                    .shadow(color: page.color.opacity(0.3), radius: 10, x: 0, y: 5)
                    .scaleEffect(isAnimating ? 1.05 : 1.0) // Gentle pulse

                // Ring
                Circle()
                    .stroke(page.color.opacity(0.5), lineWidth: 2)
                    .frame(width: 200, height: 200)

                // Image
                if page.isSystemImage {
                    Image(systemName: page.imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 90, height: 90)
                        .foregroundColor(page.color)
                        .shadow(color: page.color.opacity(0.8), radius: 10)
                        .scaleEffect(isAnimating ? 1.1 : 1.0)
                } else {
                    Image(page.imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 120)
                        .shadow(color: page.color.opacity(0.5), radius: 10)
                        .scaleEffect(isAnimating ? 1.05 : 1.0)
                        .offset(y: isAnimating ? -10 : 0)
                }
            }
            .accessibilityHidden(true)
            .padding(.bottom, 20)

            // Title
            Text(page.title)
                .font(.system(size: 28, weight: .black, design: .monospaced))
                .multilineTextAlignment(.center)
                .foregroundColor(.white)
                .padding(.horizontal)
                .foregroundColor(.white)
                .shadow(color: page.color.opacity(0.5), radius: 5)
                .accessibilityAddTraits(.isHeader)

            // Markdown-enabled text description
            Text(.init(page.description))
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundColor(.white.opacity(0.8))
                .padding(.horizontal, 40)
                .lineSpacing(6)

            Spacer()
        }
        .onAppear {
            // OPTIMIZATION: Consolidated animations to prevent conflict and glitches
            withAnimation(
                .easeInOut(duration: 2.5)
                .repeatForever(autoreverses: true)
            ) {
                isAnimating = true
            }
        }
        .onDisappear {
            // Stop animation when page is not visible to save resources
            isAnimating = false
        }
    }
}

// Custom button style for retro feel
struct OnboardingButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .brightness(configuration.isPressed ? 0.1 : 0.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct OnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView()
            .preferredColorScheme(.dark)
    }
}
