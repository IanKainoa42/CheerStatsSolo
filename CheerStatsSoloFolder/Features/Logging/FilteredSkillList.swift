import CoreData
import SwiftUI

struct FilteredSkillList: View {
    var filter: String
    var onSelect: (Skill) -> Void

    @FetchRequest var skills: FetchedResults<Skill>

    init(filter: String, onSelect: @escaping (Skill) -> Void) {
        self.filter = filter
        self.onSelect = onSelect

        let predicate: NSPredicate?
        if filter.isEmpty {
            predicate = nil
        } else {
            predicate = NSPredicate(format: "name CONTAINS[cd] %@", filter)
        }

        let request = NSFetchRequest<Skill>(entityName: "Skill")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Skill.name, ascending: true)]
        request.predicate = predicate

        // PERFORMANCE: Limit results to 50 to prevent over-fetching when filter is broad
        request.fetchLimit = 50

        _skills = FetchRequest(fetchRequest: request, animation: .default)
    }

    var body: some View {
        ForEach(skills) { skill in
            Button(action: {
                onSelect(skill)
            }) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(skill.name ?? "Unknown")
                            .font(.body)
                            .foregroundColor(.primary)
                        if let cat = skill.category {
                            Text(cat)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    if skill.currentStreak > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill")
                                .font(.caption)
                                .foregroundColor(.orange)
                            Text("\(skill.currentStreak)")
                                .font(.caption)
                                .foregroundColor(.orange)
                        }
                    }
                }
            }
        }
    }
}
