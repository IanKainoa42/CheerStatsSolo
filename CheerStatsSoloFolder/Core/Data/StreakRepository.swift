import Foundation
import CoreData
import os.log

/// Repository for streak calculation coordination
struct StreakRepository {
    private static let logger = Logger(subsystem: "com.IanRichardson.CheerStatsSoloFolder", category: "StreakRepository")
    let context: NSManagedObjectContext
    
    /// Recalculate streak for a skill
    /// - Parameter skill: The skill to recalculate
    func recalculateStreak(for skill: Skill) {
        StreakEngine.recalculateStreak(for: skill, in: context)
        
        do {
            try context.save()
        } catch {
            Self.logger.error("Failed to save streak recalculation: \(error.localizedDescription, privacy: .public)")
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
            Self.logger.error("Failed to save all streak recalculations: \(error.localizedDescription, privacy: .public)")
            context.rollback()
        }
    }
}

