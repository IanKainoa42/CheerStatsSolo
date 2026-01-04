import CoreData
import SwiftUI

struct DashboardView: View {
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Skill.currentStreak, ascending: false)],
        animation: .default)
    private var allSkills: FetchedResults<Skill>

    @State private var searchText = ""

    private var filteredSkills: [Skill] {
        if searchText.isEmpty {
            return Array(allSkills)
        }
        return allSkills.filter { skill in
            skill.name?.localizedCaseInsensitiveContains(searchText) ?? false
        }
    }

    var body: some View {
        NavigationView {
            ZStack {
                // Dark background matching Log tab
                Color(red: 0.1, green: 0.1, blue: 0.12)
                    .ignoresSafeArea()

                if allSkills.isEmpty {
                    emptyState
                } else {
                    creatureCardGrid
                }
            }
            .navigationTitle("My Creatures")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(Color(red: 0.1, green: 0.1, blue: 0.12), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .searchable(text: $searchText, prompt: "Search creatures...")
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 24) {
            // Egg icon
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.purple.opacity(0.3), Color.blue.opacity(0.2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 120, height: 120)

                Image(systemName: "egg.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.white.opacity(0.8))
            }

            VStack(spacing: 8) {
                Text("No Creatures Yet")
                    .font(.title2.bold())
                    .foregroundColor(.white)

                Text("Hatch your first creature in the Log tab\nto start tracking your skills!")
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)
                    .font(.subheadline)
            }

            // Arrow pointing to Log tab
            HStack {
                Image(systemName: "arrow.down.left")
                    .font(.title2)
                Text("Go to Log")
                    .font(.headline)
            }
            .foregroundColor(.green)
            .padding()
            .background(Color.green.opacity(0.15))
            .cornerRadius(12)
        }
        .padding()
    }

    // MARK: - Creature Card Grid

    private var creatureCardGrid: some View {
        ScrollView {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 16),
                    GridItem(.flexible(), spacing: 16),
                ],
                spacing: 20
            ) {
                ForEach(filteredSkills, id: \.id) { skill in
                    CreatureCardView(skill: skill)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
    }
}

// MARK: - Preview

#Preview {
    DashboardView()
}
