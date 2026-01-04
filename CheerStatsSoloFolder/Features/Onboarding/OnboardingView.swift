import SwiftUI
import UIKit

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
    @State private var currentPage = 0

    let pages = [
        OnboardingPageData(
            title: "Welcome to CheerStats",
            description: "The ultimate tool for tracking your cheerleading skills and progress.",
            imageName: "figure.run",
            color: .blue
        ),
        OnboardingPageData(
            title: "Log Your Attempts",
            description: "Easily log hits, bobbles, and falls. Create custom skills or choose from existing ones.",
            imageName: "plus.circle.fill",
            color: .green
        ),
        OnboardingPageData(
            title: "Track Your Streaks",
            description: "Build consistency by tracking your streaks. Visualize your improvements over time.",
            imageName: "flame.fill",
            color: .orange
        ),
        OnboardingPageData(
            title: "Master Your Skills",
            description: "Organize your skills by category and difficulty. Review your history to stay on top.",
            imageName: "chart.bar.fill",
            color: .purple
        )
    ]

    var body: some View {
        ZStack {
            Color(UIColor.systemBackground).ignoresSafeArea()

            VStack {
                TabView(selection: $currentPage) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        OnboardingPageView(page: pages[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))
                .indexViewStyle(PageIndexViewStyle(backgroundDisplayMode: .always))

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
                        .background(Color.blue)
                        .cornerRadius(12)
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
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: page.imageName)
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 120)
                .foregroundColor(page.color)
                .padding()

            Text(page.title)
                .font(.largeTitle)
                .bold()
                .multilineTextAlignment(.center)

            Text(page.description)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal, 32)

            Spacer()
        }
    }
}

struct OnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView()
    }
}
