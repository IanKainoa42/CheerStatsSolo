import Foundation
import CoreData

/// Repository for streak calculation coordination
struct StreakRepository {
    let context: NSManagedObjectContext
    
    /// Recalculate streak for a skill
    /// - Parameter skill: The skill to recalculate
    func recalculateStreak(for skill: Skill) {
        StreakEngine.recalculateStreak(for: skill, in: context)
        
        do {
            try context.save()
        } catch {
            print("Error saving streak recalculation: \(error)")
            context.rollback()
        }
    }
    
    /// Recalculate streaks for all skills
    func recalculateAllStreaks() {
        let request = NSFetchRequest<Skill>(entityName: "Skill")
        
        guard let skills = try? context.fetch(request) else { return }
        
        for skill in skills {
            StreakEngine.recalculateStreak(for: skill, in: context)
        }
        
        do {
            try context.save()
        } catch {
            print("Error saving all streak recalculations: \(error)")
            context.rollback()
        }
    }
}

