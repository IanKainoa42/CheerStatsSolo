import SwiftUI
import UIKit

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
    @State private var currentPage = 0

    let pages = [
        OnboardingPageData(
            title: "Welcome to\nCheerStats Solo",
            description: "The ultimate retro-styled companion for tracking your cheerleading progress. Simple, focused, and satisfying.",
            imageName: "SpriteCreature",
            color: .blue,
            isSystemImage: false
        ),
        OnboardingPageData(
            title: "Grow Your Companion",
            description: "Assign a focus task to hatch your companion. Consistency fuels **evolution**, while accuracy shapes its **mood**.",
            imageName: "creature_stage2_happy",
            color: .green,
            isSystemImage: false
        ),
        OnboardingPageData(
            title: "Retro Tactile Control",
            description: "Navigate the habitat with the D-Pad. Press **'A'** to log attempts and **'B'** to view your dashboard. Feel every click with haptic feedback.",
            imageName: "gamecontroller.fill",
            color: .purple,
            isSystemImage: true
        ),
        OnboardingPageData(
            title: "Track Your Progress",
            description: "Log every attempt as a **Success**, **Partial**, or **Missed**. Monitor your streaks and activity history on your personal **Dashboard**.",
            imageName: "chart.bar.xaxis",
            color: .orange,
            isSystemImage: true
        )
    ]

    var body: some View {
        ZStack {
            // Background
            Color(UIColor.systemBackground).ignoresSafeArea()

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
                    if currentPage < pages.count - 1 {
                        withAnimation {
                            currentPage += 1
                        }
                    } else {
                        completeOnboarding()
                    }
                }) {
                    Text(currentPage < pages.count - 1 ? "Next" : "Get Started")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [pages[currentPage].color, pages[currentPage].color.opacity(0.8)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .cornerRadius(12)
                        .shadow(radius: 4)
                        .padding(.horizontal)
                }
                .padding(.bottom, 20)
            }
        }
    }

    private func completeOnboarding() {
        withAnimation {
            hasSeenOnboarding = true
        }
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

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Icon with circle background
            ZStack {
                Circle()
                    .fill(page.color.opacity(0.1))
                    .frame(width: 200, height: 200)
                    .shadow(color: page.color.opacity(0.3), radius: 10, x: 0, y: 5)

                if page.isSystemImage {
                    Image(systemName: page.imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 100, height: 100)
                        .foregroundColor(page.color)
                        .accessibilityHidden(true)
                } else {
                    Image(page.imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 120) // Slightly larger for the sprite
                        .accessibilityHidden(true)
                }
            }
            .padding(.bottom, 20)

            Text(page.title)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
                .padding(.horizontal)
                .accessibilityAddTraits(.isHeader)

            // Using AttributedString for markdown parsing if needed, but Text supports markdown by default in SwiftUI
            Text(.init(page.description))
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal, 32)
                .lineSpacing(4)

            Spacer()
        }
    }
}

struct OnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView()
    }
}
