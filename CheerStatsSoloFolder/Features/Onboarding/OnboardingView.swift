import SwiftUI
import UIKit

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
    @State private var currentPage = 0

    let pages = [
        OnboardingPageData(
            title: "Welcome to\nCheerStats Solo",
            description: "The ultimate companion for tracking your individual cheerleading progress.",
            imageName: "figure.jump", // Updated to be more cheer-specific if available, or generic active
            color: .blue
        ),
        OnboardingPageData(
            title: "Smart Logging",
            description: "Log hits, bobbles, falls, and no-throws. Experience the Neon Scoreboard for instant visual feedback.",
            imageName: "bolt.fill", // Represents the "Neon" energy
            color: .green
        ),
        OnboardingPageData(
            title: "Dashboard & Streaks",
            description: "Your central hub. Track your top streaks and monitor recent activity at a glance.",
            imageName: "chart.bar.xaxis",
            color: .orange
        ),
        OnboardingPageData(
            title: "Master Your Skills",
            description: "Organize skills by category, analyze your history, and visualize your improvement over time.",
            imageName: "trophy.fill",
            color: .purple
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

                Image(systemName: page.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)
                    .foregroundColor(page.color)
            }
            .padding(.bottom, 20)

            Text(page.title)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Text(page.description)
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
