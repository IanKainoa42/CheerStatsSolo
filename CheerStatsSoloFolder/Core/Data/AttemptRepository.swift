import Foundation
import CoreData

/// A repository for managing `Attempt` entities and their related `Skill` updates.
/// This class ensures data integrity by handling counting and streak logic in one place.
struct AttemptRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    /// Logs a new attempt for a given skill and updates all related statistics.
    ///
    /// - Parameters:
    - for skill: The `Skill` the attempt is for.
    - outcome: The result of the attempt (e.g., "Hit", "Bobble").
    - date: The timestamp of the attempt.
    - notes: Optional user-provided notes.
    - source: The origin of the log (e.g., "manual", "import").
    - countDelta: The number of attempts this log represents (typically 1).
    /// - Returns: The newly created `Attempt` object, or `nil` on failure.
    @discardableResult
    func logAttempt(
        for skill: Skill,
        outcome: String,
        date: Date,
        notes: String?,
        source: String,
        countDelta: Int
    ) -> Attempt? {
        let newAttempt = Attempt(context: context)
        newAttempt.id = UUID()
        newAttempt.date = date
        newAttempt.outcome = outcome
        newAttempt.notes = notes
        newAttempt.source = source
        newAttempt.skill = skill
        
        // --- CRITICAL PERFORMANCE UPDATE ---
        // Increment the cached counters on the Skill entity directly
        // instead of relying on expensive re-counts later.
        skill.totalAttempts += Int32(countDelta)
        if outcome == "Hit" {
            skill.totalHits += Int32(countDelta)
        }
        
        // Update streak logic
        // (This logic should be reviewed to ensure it's correct)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let lastDay = skill.lastActiveDay.map { calendar.startOfDay(for: $0) }
        
        if outcome == "Hit" {
            if let lastDay = lastDay, calendar.isDate(today, inSameDayAs: lastDay) {
                // Already had a hit today, do nothing to streak
            } else {
                skill.currentStreak += 1
            }
        } else {
            // Any non-hit outcome resets the streak
            skill.currentStreak = 0
        }
        
        // Update best streak if current surpasses it
        if skill.currentStreak > skill.bestStreak {
            skill.bestStreak = skill.currentStreak
        }
        
        // Mark the last active day
        skill.lastActiveDay = date
        
        do {
            try context.save()
            return newAttempt
        } catch {
            let nsError = error as NSError
            // In a real app, use a proper logging framework
            print("Unresolved error \(nsError), \(nsError.userInfo)")
            // To prevent data corruption, roll back the context
            context.rollback()
            return nil
        }
    }
}