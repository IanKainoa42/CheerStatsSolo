import SwiftUI

struct ContentView: View {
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

            SkillListView()
                .tabItem {
                    Label("Skills", systemImage: "figure.run")
                }
        }
    }
}
