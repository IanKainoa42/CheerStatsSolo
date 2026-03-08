import Foundation
import CoreData
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "CheerStatsSolo", category: "StreakEngine")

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
        // OPTIMIZATION: Filter to only "Hit" outcomes (positive logs) and extract dates in one pass
        // This avoids creating an intermediate [Attempt] array from filter()
        let dates = attempts.compactMap { attempt -> Date? in
            guard attempt.outcome == "Hit" else { return nil }
            return attempt.date
        }
        return calculateStreak(from: dates, calendar: calendar)
    }

    /// Calculate streak information from a sorted array of dates
    /// Optimized to work directly with dates to avoid fetching full objects
    static func calculateStreak(
        from dates: [Date],
        calendar: Calendar = .current,
        isSorted: Bool = false
    ) -> StreakResult {
        guard !dates.isEmpty else {
            return StreakResult(
                currentStreak: 0,
                bestStreak: 0,
                lastActiveDay: nil,
                allStreaks: []
            )
        }
        
        // Ensure dates are sorted to enable linear O(N) scan
        // Sorting already-sorted arrays is very fast (O(N))
        // OPTIMIZATION: Skip sorting if caller guarantees order (e.g., Core Data fetch with sort descriptor)
        let sortedDates = isSorted ? dates : dates.sorted()
        
        // Extract unique sorted days (start of day)
        let sortedDays = extractUniqueSortedDays(from: sortedDates, calendar: calendar)

        guard !sortedDays.isEmpty else {
            return StreakResult(
                currentStreak: 0,
                bestStreak: 0,
                lastActiveDay: nil,
                allStreaks: []
            )
        }
        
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
    
    /// Extract unique days (start of day) from sorted dates
    /// Performs a linear O(N) scan instead of Set overhead
    private static func extractUniqueSortedDays(
        from sortedDates: [Date],
        calendar: Calendar
    ) -> [Date] {
        var uniqueDays: [Date] = []
        var lastDay: Date?
        
        for date in sortedDates {
            let day = calendar.startOfDay(for: date)
            if day != lastDay {
                uniqueDays.append(day)
                lastDay = day
            }
        }
        
        return uniqueDays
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
        // OPTIMIZATION: Use dictionary fetch request to only get dates
        // Filter by 'Hit' outcome in the query to avoid fetching unnecessary rows
        let request = NSFetchRequest<NSDictionary>(entityName: "Attempt")
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["date"]
        request.predicate = NSPredicate(format: "skill == %@ AND outcome == %@", skill, "Hit")
        request.sortDescriptors = [NSSortDescriptor(key: "date", ascending: true)]
        
        do {
            let results = try context.fetch(request)
            let dates = results.compactMap { $0["date"] as? Date }

            // Pass isSorted: true because the fetch request includes a sort descriptor
            let result = calculateStreak(from: dates, calendar: calendar, isSorted: true)

            skill.currentStreak = Int16(result.currentStreak)
            skill.bestStreak = Int16(result.bestStreak)
            skill.lastActiveDay = result.lastActiveDay
        } catch {
            logger.error("Error recalculating streak: \(error.localizedDescription, privacy: .public)")
        }
    }
}
