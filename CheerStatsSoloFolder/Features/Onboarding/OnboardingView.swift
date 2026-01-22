import SwiftUI
import UIKit

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
    @State private var currentPage = 0

    // OPTIMIZATION: Generate stars once to prevent flickering and layout thrashing on page change
    private static let stars: [OnboardingStar] = (0..<20).map { i in
        OnboardingStar(
            id: i,
            x: CGFloat.random(in: 0...1),
            y: CGFloat.random(in: 0...1),
            size: CGFloat.random(in: 1...3),
            opacity: Double.random(in: 0.1...0.5)
        )
    }

    let pages = [
        OnboardingPageData(
            title: "INITIALIZE HABITAT",
            description: "Initialize your pocket companion. Objective: Mastery through repetition.",
            imageName: "SpriteCreature",
            color: .blue,
            isSystemImage: false
        ),
        OnboardingPageData(
            title: "FEED THE SYSTEM",
            description: "Designate a **single skill**. Consistency drives **evolution**. Accuracy determines **mood**.",
            imageName: "creature_stage2_happy",
            color: .green,
            isSystemImage: false
        ),
        OnboardingPageData(
            title: "TACTILE CONTROL",
            description: "Navigate via **D-Pad**. Engage **'A'** to input data. Access **'B'** for telemetry.",
            imageName: "gamecontroller.fill",
            color: .purple,
            isSystemImage: true
        ),
        OnboardingPageData(
            title: "VISUAL TELEMETRY",
            description: "Analyze performance metrics on the industrial dashboard. Visualize streaks and hit rates.",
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
            OnboardingBackgroundView(stars: Self.stars)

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
                    // Haptic Feedback
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()

                    if currentPage < pages.count - 1 {
                        triggerHaptic(style: .medium)
                        withAnimation {
                            currentPage += 1
                        }
                    } else {
                        triggerSuccessHaptic()
                        completeOnboarding()
                    }
                }) {
                    Text(currentPage < pages.count - 1 ? "NEXT" : "INITIALIZE")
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
                .padding(.bottom, 20)
            }
        }
        .preferredColorScheme(.dark) // Force dark mode for onboarding
    }

    private func completeOnboarding() {
        withAnimation {
            hasSeenOnboarding = true
        }
    }

    private func triggerHaptic(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    private func triggerSuccessHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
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
            .onAppear {
                withAnimation(
                    .easeInOut(duration: 2.5)
                    .repeatForever(autoreverses: true)
                ) {
                    isAnimating = true
                }
            }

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
            withAnimation(
                .easeInOut(duration: 2.0)
                .repeatForever(autoreverses: true)
            ) {
                isAnimating = true
            }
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

// OPTIMIZATION: Offload starfield rendering to Metal and avoid unnecessary layouts
private struct OnboardingBackgroundView: View {
    let stars: [OnboardingStar]

    var body: some View {
        GeometryReader { proxy in
            ForEach(stars) { star in
                Circle()
                    .fill(Color.white.opacity(star.opacity))
                    .frame(width: star.size)
                    .position(
                        x: star.x * proxy.size.width,
                        y: star.y * proxy.size.height
                    )
            }
        }
        .drawingGroup()
        .ignoresSafeArea()
    }
}

private struct OnboardingStar: Identifiable {
    let id: Int
    let x: CGFloat
    let y: CGFloat
    let size: CGFloat
    let opacity: Double
}

struct OnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView()
            .preferredColorScheme(.dark)
    }
}
