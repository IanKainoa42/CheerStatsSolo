import SwiftUI
internal import CoreData

struct DashboardView: View {
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Skill.currentStreak, ascending: false)],
        predicate: NSPredicate(format: "currentStreak > 0"),
        animation: .default)
    private var topStreakSkills: FetchedResults<Skill>
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Attempt.date, ascending: false)],
        fetchLimit: 5,
        animation: .default)
    private var recentAttempts: FetchedResults<Attempt>
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    
                    // Streaks Section
                    if !topStreakSkills.isEmpty {
                        Text("Top Streaks 🔥")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(topStreakSkills.prefix(5)) { skill in
                                    VStack {
                                        Text("\(skill.currentStreak)")
                                            .font(.largeTitle)
                                            .bold()
                                            .foregroundColor(.orange)
                                        Text(skill.name ?? "")
                                            .font(.caption)
                                            .lineLimit(1)
                                            .frame(width: 80)
                                    }
                                    .padding()
                                    .background(Color.white)
                                    .cornerRadius(12)
                                    .shadow(radius: 2)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    // Recent Activity
                    Text("Recent Activity")
                        .font(.headline)
                        .padding(.horizontal)
                    
                    LazyVStack {
                        ForEach(recentAttempts) { attempt in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(attempt.skill?.name ?? "Unknown Skill")
                                        .font(.subheadline)
                                        .bold()
                                    Text(attempt.date ?? Date(), style: .relative)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Text(attempt.outcome ?? "-")
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(outcomeColor(attempt.outcome).opacity(0.2))
                                    .foregroundColor(outcomeColor(attempt.outcome))
                                    .cornerRadius(8)
                            }
                            .padding()
                            .background(Color.white)
                            .cornerRadius(10)
                            .padding(.horizontal)
                        }
                    }
                    
                    if recentAttempts.isEmpty {
                        Text("No activity yet. Go log some skills!")
                            .foregroundColor(.secondary)
                            .padding()
                    }
                }
                .padding(.vertical)
            }
            .background(Color(UIColor.systemGroupedBackground))
            .navigationTitle("CheerStats Solo")
        }
    }
    
    func outcomeColor(_ outcome: String?) -> Color {
        switch outcome {
        case "Hit": return .green
        case "Bobble": return .yellow
        case "Athlete Fall", "Building Fall": return .red
        default: return .gray
        }
    }
}
