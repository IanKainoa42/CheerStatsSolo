import SwiftUI
import CoreData

struct SkillListView: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Skill.name, ascending: true)],
        animation: .default)
    private var skills: FetchedResults<Skill>
    
    @State private var searchText = ""
    @State private var selectedCategory: String = "All"
    
    var categories: [String] {
        let all = Set(skills.compactMap { $0.category })
        return ["All"] + Array(all).sorted()
    }
    
    var filteredSkills: [Skill] {
        skills.filter { skill in
            let matchesSearch = searchText.isEmpty || (skill.name?.localizedCaseInsensitiveContains(searchText) ?? false)
            let matchesCategory = selectedCategory == "All" || skill.category == selectedCategory
            return matchesSearch && matchesCategory
        }
    }

    var body: some View {
        NavigationView {
            VStack {
                // Category Filter
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(categories, id: \.self) { category in
                            Button(action: { selectedCategory = category }) {
                                Text(category)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selectedCategory == category ? Color.blue : Color.gray.opacity(0.2))
                                    .foregroundColor(selectedCategory == category ? .white : .primary)
                                    .cornerRadius(16)
                            }
                        }
                    }
                    .padding()
                }
                
                List(filteredSkills) { skill in
                    NavigationLink(destination: SkillDetailView(skill: skill)) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(skill.name ?? "Unknown")
                                    .font(.headline)
                                Text("\(skill.difficulty ?? "") • Level \(skill.level)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if skill.currentStreak > 0 {
                                HStack(spacing: 4) {
                                    Image(systemName: "flame.fill")
                                        .foregroundColor(.orange)
                                    Text("\(skill.currentStreak)")
                                        .font(.subheadline)
                                        .bold()
                                }
                            }
                        }
                    }
                }
                .searchable(text: $searchText)
            }
            .navigationTitle("Skills")
        }
    }
}

struct SkillDetailView: View {
    @ObservedObject var skill: Skill
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header Stats
                HStack {
                    StatCard(title: "Current Streak", value: "\(skill.currentStreak)", icon: "flame.fill", color: .orange)
                    StatCard(title: "Best Streak", value: "\(skill.bestStreak)", icon: "trophy.fill", color: .yellow)
                }
                .padding(.horizontal)
                
                // History List (Fetch attempts for this skill)
                Text("Recent Attempts")
                    .font(.headline)
                    .padding(.horizontal)
                
                SkillHistoryList(skill: skill)
            }
        }
        .navigationTitle(skill.name ?? "Skill Details")
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack {
            Image(systemName: icon)
                .font(.title)
                .foregroundColor(color)
            Text(value)
                .font(.largeTitle)
                .bold()
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(12)
    }
}

struct SkillHistoryList: View {
    @FetchRequest var attempts: FetchedResults<Attempt>
    
    init(skill: Skill) {
        let request = NSFetchRequest<Attempt>(entityName: "Attempt")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Attempt.date, ascending: false)]
        request.predicate = NSPredicate(format: "skill == %@", skill)
        request.fetchBatchSize = 20
        _attempts = FetchRequest(fetchRequest: request, animation: .default)
    }
    
    var body: some View {
        LazyVStack {
            ForEach(attempts) { attempt in
                HStack {
                    Text(attempt.date ?? Date(), style: .date)
                    Spacer()
                    Text(attempt.outcome ?? "-")
                        .bold()
                        .foregroundColor(outcomeColor(attempt.outcome))
                }
                .padding()
                .background(Color.white)
                .cornerRadius(8)
                .shadow(radius: 1)
                .padding(.horizontal)
            }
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
