import Foundation
import CoreData

/// Centralized repository for logging attempts and managing chronological integrity
struct AttemptRepository {
    let context: NSManagedObjectContext
    
    /// Log a new attempt for a skill
    /// - Parameters:
    ///   - skill: The skill to log for
    ///   - outcome: The outcome (Hit, Bobble, etc.)
    ///   - date: The date/time of the attempt (defaults to now)
    ///   - notes: Optional notes
    ///   - source: Source of the log (manual, voice, widget)
    ///   - countDelta: Count delta (defaults to 1)
    /// - Returns: The created Attempt, or nil if error
    @discardableResult
    func logAttempt(
        for skill: Skill,
        outcome: String,
        date: Date = Date(),
        notes: String? = nil,
        source: String = "manual",
        countDelta: Int16 = 1
    ) -> Attempt? {
        let attempt = Attempt(context: context)
        attempt.id = UUID()
        attempt.date = date
        attempt.outcome = outcome
        attempt.notes = notes
        attempt.source = source
        attempt.countDelta = countDelta
        attempt.skill = skill
        
        // Ensure chronological order is maintained
        // Attempts are stored with their exact timestamp, sorted when fetched
        
        do {
            try context.save()
            
            // Recalculate streak after logging
            StreakEngine.recalculateStreak(for: skill, in: context)
            try context.save()
            
            return attempt
        } catch {
            print("Error logging attempt: \(error)")
            context.rollback()
            return nil
        }
    }
    
    /// Delete an attempt and recalculate streak
    /// - Parameter attempt: The attempt to delete
    func deleteAttempt(_ attempt: Attempt) {
        guard let skill = attempt.skill else { return }
        
        context.delete(attempt)
        
        do {
            try context.save()
            
            // Recalculate streak after deletion
            StreakEngine.recalculateStreak(for: skill, in: context)
            try context.save()
        } catch {
            print("Error deleting attempt: \(error)")
            context.rollback()
        }
    }
    
    /// Get all attempts for a skill, sorted chronologically
    /// - Parameter skill: The skill
    /// - Returns: Array of attempts sorted by date (ascending)
    func getAttempts(for skill: Skill) -> [Attempt] {
        let request = NSFetchRequest<Attempt>(entityName: "Attempt")
        request.predicate = NSPredicate(format: "skill == %@", skill)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Attempt.date, ascending: true)]
        
        return (try? context.fetch(request)) ?? []
    }
    
    /// Get attempts for a skill grouped by day
    /// - Parameter skill: The skill
    /// - Returns: Dictionary keyed by start of day Date, with arrays of attempts
    func getAttemptsGroupedByDay(for skill: Skill, calendar: Calendar = .current) -> [Date: [Attempt]] {
        let attempts = getAttempts(for: skill)
        var grouped: [Date: [Attempt]] = [:]
        
        for attempt in attempts {
            guard let date = attempt.date else { continue }
            let startOfDay = calendar.startOfDay(for: date)
            
            if grouped[startOfDay] == nil {
                grouped[startOfDay] = []
            }
            grouped[startOfDay]?.append(attempt)
        }
        
        return grouped
    }
    
    /// Get today's attempt count for a skill
    /// - Parameter skill: The skill
    /// - Returns: Count of attempts logged today
    func getTodayAttemptCount(for skill: Skill, calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: Date())
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        
        let request = NSFetchRequest<Attempt>(entityName: "Attempt")
        request.predicate = NSPredicate(format: "skill == %@ AND date >= %@ AND date < %@", skill, today as NSDate, tomorrow as NSDate)
        
        return (try? context.count(for: request)) ?? 0
    }
    
    /// Get the last logged time for a skill
    /// - Parameter skill: The skill
    /// - Returns: Date of most recent attempt, or nil
    func getLastLoggedTime(for skill: Skill) -> Date? {
        let request = NSFetchRequest<Attempt>(entityName: "Attempt")
        request.predicate = NSPredicate(format: "skill == %@", skill)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Attempt.date, ascending: false)]
        request.fetchLimit = 1
        
        return try? context.fetch(request).first?.date
    }
}

