import Foundation
import CoreData
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "CheerStatsSolo", category: "StreakRepository")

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
            logger.error("Error saving streak recalculation: \(error.localizedDescription, privacy: .public)")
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
            logger.error("Error saving all streak recalculations: \(error.localizedDescription, privacy: .public)")
            context.rollback()
        }
    }
}

