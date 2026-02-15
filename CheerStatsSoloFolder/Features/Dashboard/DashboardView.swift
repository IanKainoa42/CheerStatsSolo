import SwiftUI
import CoreData

struct DashboardView: View {
    var onLogStart: (() -> Void)? = nil

    @FetchRequest(fetchRequest: {
        let request = NSFetchRequest<Skill>(entityName: "Skill")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Skill.currentStreak, ascending: false)]
        request.predicate = NSPredicate(format: "currentStreak > 0")
        request.fetchLimit = 5
        return request
    }())
    private var topStreakSkills: FetchedResults<Skill>
    
    @FetchRequest(fetchRequest: {
        let request = NSFetchRequest<Attempt>(entityName: "Attempt")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Attempt.date, ascending: false)]
        request.relationshipKeyPathsForPrefetching = ["skill"]
        request.fetchLimit = 5
        return request
    }())
    private var recentAttempts: FetchedResults<Attempt>
    
    var onLogStart: (() -> Void)? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if topStreakSkills.isEmpty && recentAttempts.isEmpty {
                        VStack(spacing: 20) {
                            Image("creature_stage0_neutral")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 80, height: 80)
                                .foregroundColor(.blue)
                                .accessibilityHidden(true)
                            
                            Text("Welcome to CheerStats Solo!")
                                .font(.title2)
                                .bold()
                                .accessibilityAddTraits(.isHeader)
                            
                            Text("Start by tracking your first skill attempt.")
                                .multilineTextAlignment(.center)
                                .foregroundColor(.secondary)
                            
                            if let onLogStart = onLogStart {
                                Button(action: {
                                    onLogStart()
                                }) {
                                    Text("Log First Attempt")
                                        .font(.headline)
                                        .foregroundColor(.white)
                                        .padding()
                                        .background(Color.blue)
                                        .cornerRadius(8)
                                }
                                .accessibilityHint("Closes dashboard and opens logging screen")
                            } else {
                                Text("Close this dashboard and press 'A' to log.")
                                    .font(.callout)
                                    .foregroundColor(.blue)
                                    .padding()
                                    .background(Color.blue.opacity(0.1))
                                    .cornerRadius(8)
                            }
                        }
                        .padding(.top, 40)
                        .frame(maxWidth: .infinity)
                    } else {
                        // Streaks Section
                        if !topStreakSkills.isEmpty {
                            Text("Top Streaks 🔥")
                                .font(.headline)
                                .padding(.horizontal)
                                .accessibilityAddTraits(.isHeader)
                            
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack {
                                    ForEach(topStreakSkills) { skill in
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
                                        .accessibilityElement(children: .ignore)
                                        .accessibilityLabel("\(skill.name ?? "Unknown Skill"), Streak of \(skill.currentStreak)")
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                        
                        // Recent Activity
                        Text("Recent Activity")
                            .font(.headline)
                            .padding(.horizontal)
                            .accessibilityAddTraits(.isHeader)
                        
                        VStack {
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
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel(
                                    Text("\(attempt.outcome ?? "Attempt"), \(attempt.skill?.name ?? "Unknown Skill"), ") +
                                    Text(attempt.date ?? Date(), style: .relative) +
                                    Text(" ago")
                                )
                            }
                        }
                        
                        if recentAttempts.isEmpty {
                            Text("No recent activity.")
                                .foregroundColor(.secondary)
                                .padding()
                        }
                    }
                }
                .padding(.vertical)
            }
            .background(Color(UIColor.systemGroupedBackground))
            .navigationTitle("CheerStats Solo")
    }
    
    func outcomeColor(_ outcome: String?) -> Color {
        switch outcome {
        case "Hit": return .green
        case "Bobble": return .yellow
        case "Miss": return .red
        default: return .gray
        }
    }
}
