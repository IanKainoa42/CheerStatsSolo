import Foundation
import CoreData

/// Pure functions for calculating streaks from attempt logs
/// Handles timezone-aware day calculations, DST transitions, and edge cases
struct StreakEngine {
    
    /// Calculate streak information from a sorted array of attempts
    /// - Parameter attempts: Array of attempts sorted by date (ascending)
    /// - Parameter calendar: Calendar to use for day calculations (defaults to current)
    /// - Returns: StreakResult with current streak, best streak, and last active day
    static func calculateStreak(
        from attempts: [Attempt],
        calendar: Calendar = .current
    ) -> StreakResult {
        // Filter to only "Hit" outcomes (positive logs)
        let hitAttempts = attempts.filter { $0.outcome == "Hit" }
        
        // Map to dates, filtering out nils
        let dates = hitAttempts.compactMap { $0.date }

        return calculateStreak(from: dates, calendar: calendar)
    }

    /// Calculate streak information from a sorted array of dates (assumed to be valid hits)
    /// - Parameter dates: Array of dates sorted by date (ascending)
    /// - Parameter calendar: Calendar to use for day calculations (defaults to current)
    /// - Returns: StreakResult with current streak, best streak, and last active day
    static func calculateStreak(
        from dates: [Date],
        calendar: Calendar = .current
    ) -> StreakResult {
        guard !dates.isEmpty else {
            return StreakResult(
                currentStreak: 0,
                bestStreak: 0,
                lastActiveDay: nil,
                allStreaks: []
            )
        }
        
        // Extract unique days (start of day)
        let activeDays = extractActiveDays(from: dates, calendar: calendar)
        
        guard !activeDays.isEmpty else {
            return StreakResult(
                currentStreak: 0,
                bestStreak: 0,
                lastActiveDay: nil,
                allStreaks: []
            )
        }
        
        // Sort days chronologically
        let sortedDays = activeDays.sorted()
        
        // Find all streak periods
        let allStreaks = findStreakPeriods(from: sortedDays, calendar: calendar)
        
        // Current streak is the most recent streak period
        let currentStreak = allStreaks.last?.length ?? 0
        
        // Best streak is the maximum length across all periods
        let bestStreak = allStreaks.map { $0.length }.max() ?? 0
        
        // Last active day is the most recent day with a hit
        let lastActiveDay = sortedDays.last
        
        return StreakResult(
            currentStreak: currentStreak,
            bestStreak: bestStreak,
            lastActiveDay: lastActiveDay,
            allStreaks: allStreaks
        )
    }
    
    /// Extract unique days (start of day) from attempts
    /// Handles timezone and DST correctly
    private static func extractActiveDays(
        from attempts: [Attempt],
        calendar: Calendar
    ) -> Set<Date> {
        let dates = attempts.compactMap { $0.date }
        return extractActiveDays(from: dates, calendar: calendar)
    }

    /// Extract unique days (start of day) from dates
    private static func extractActiveDays(
        from dates: [Date],
        calendar: Calendar
    ) -> Set<Date> {
        var activeDays = Set<Date>()
        
        for date in dates {
            // Get start of day for this date in the user's timezone
            let startOfDay = calendar.startOfDay(for: date)
            activeDays.insert(startOfDay)
        }
        
        return activeDays
    }
    
    /// Find all continuous streak periods from sorted days
    /// A streak continues as long as days are consecutive
    private static func findStreakPeriods(
        from sortedDays: [Date],
        calendar: Calendar
    ) -> [StreakPeriod] {
        guard !sortedDays.isEmpty else { return [] }
        
        var streaks: [StreakPeriod] = []
        var currentStreakStart: Date = sortedDays[0]
        var currentStreakEnd: Date = sortedDays[0]
        
        for i in 1..<sortedDays.count {
            let previousDay = sortedDays[i - 1]
            let currentDay = sortedDays[i]
            
            // Check if current day is exactly 1 day after previous day
            if let expectedNextDay = calendar.date(byAdding: .day, value: 1, to: previousDay),
               calendar.isDate(expectedNextDay, inSameDayAs: currentDay) {
                // Consecutive day - continue current streak
                currentStreakEnd = currentDay
            } else {
                // Gap found - save current streak and start new one
                let length = calendar.dateComponents([.day], from: currentStreakStart, to: currentStreakEnd).day ?? 0
                streaks.append(StreakPeriod(
                    startDate: currentStreakStart,
                    endDate: currentStreakEnd,
                    length: length + 1 // +1 because we count both start and end
                ))
                
                currentStreakStart = currentDay
                currentStreakEnd = currentDay
            }
        }
        
        // Don't forget the last streak
        let length = calendar.dateComponents([.day], from: currentStreakStart, to: currentStreakEnd).day ?? 0
        streaks.append(StreakPeriod(
            startDate: currentStreakStart,
            endDate: currentStreakEnd,
            length: length + 1
        ))
        
        return streaks
    }
    
    /// Recalculate streak for a skill and update its properties
    /// - Parameter skill: The skill to update
    /// - Parameter context: Core Data context containing the skill
    /// - Parameter calendar: Calendar to use (defaults to current)
    static func recalculateStreak(
        for skill: Skill,
        in context: NSManagedObjectContext,
        calendar: Calendar = .current
    ) {
        // Optimized: Fetch only dates for "Hit" outcomes to avoid heavy object instantiation
        let request = NSFetchRequest<NSDictionary>(entityName: "Attempt")
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["date"]
        request.predicate = NSPredicate(format: "skill == %@ AND outcome == %@", skill, "Hit")
        request.sortDescriptors = [NSSortDescriptor(key: "date", ascending: true)]
        
        do {
            let results = try context.fetch(request)

            // Extract dates from dictionaries
            let dates = results.compactMap { dict -> Date? in
                return dict["date"] as? Date
            }

            let result = calculateStreak(from: dates, calendar: calendar)

            skill.currentStreak = Int16(result.currentStreak)
            skill.bestStreak = Int16(result.bestStreak)
            skill.lastActiveDay = result.lastActiveDay

        } catch {
            print("Error recalculating streak: \(error)")
            // If fetch fails, maintain existing state or reset if critical failure logic dictates (omitted for safety)
        }
    }
}
