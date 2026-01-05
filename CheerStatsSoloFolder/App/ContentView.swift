import SwiftUI

struct ContentView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @Environment(AuthenticationService.self) var authService
    @State private var showingSignIn = false

    var body: some View {
        TabView {
            LogAttemptView()
                .tabItem {
                    Label("Log", systemImage: "plus.circle.fill")
                }

            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "chart.bar.fill")
                }

            StuntGroupListView()
                .tabItem {
                    Label("Groups", systemImage: "person.3.fill")
                }

            SkillListView()
                .tabItem {
                    Label("Skills", systemImage: "figure.run")
                }
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { !hasCompletedOnboarding },
                set: { if !$0 { hasCompletedOnboarding = true } }
            )
        ) {
            OnboardingView(hasCompletedOnboarding: $hasCompletedOnboarding)
        }
        .sheet(isPresented: $showingSignIn) {
            AuthenticationView()
        }
    }
}
