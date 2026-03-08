import CoreData
import Foundation
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "CheerStatsSolo", category: "AttemptRepository")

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
    ///   - skill: The `Skill` the attempt is for.
    ///   - outcome: The result of the attempt (e.g., "Hit", "Bobble").
    ///   - date: The timestamp of the attempt.
    ///   - notes: Optional user-provided notes.
    ///   - source: The origin of the log (e.g., "manual", "import").
    ///   - countDelta: The number of attempts this log represents (typically 1).
    ///   - performSave: Whether to save the context immediately. Defaults to true.
    /// - Returns: The newly created `Attempt` object, or `nil` on failure.
    @discardableResult
    func logAttempt(
        for skill: Skill,
        outcome: String,
        date: Date,
        notes: String?,
        source: String,
        countDelta: Int,
        performSave: Bool = true
    ) -> Attempt? {
        // Use the internal helper to perform the logic
        let newAttempt = Self.performLogLogic(
            context: context,
            skill: skill,
            outcome: outcome,
            date: date,
            notes: notes,
            source: source,
            countDelta: countDelta
        )

        if performSave {
            do {
                try context.save()
            } catch {
                let nsError = error as NSError
                logger.error("Unresolved Core Data error: \(nsError.localizedDescription, privacy: .public), userInfo: \(nsError.userInfo, privacy: .private)")
                context.rollback()
                return nil
            }
        }

        return newAttempt
    }

    /// Logs a new attempt asynchronously on a background context to prevent main thread hangs.
    ///
    /// - Parameters:
    ///   - skillObjectID: The `NSManagedObjectID` of the skill.
    ///   - outcome: The result of the attempt.
    ///   - date: The timestamp of the attempt.
    ///   - notes: Optional user-provided notes.
    ///   - source: The origin of the log.
    ///   - countDelta: The number of attempts this log represents.
    ///   - completion: Optional closure called on the main thread after completion.
    static func logAttemptAsync(
        skillObjectID: NSManagedObjectID,
        outcome: String,
        date: Date,
        notes: String?,
        source: String,
        countDelta: Int,
        completion: (() -> Void)? = nil
    ) {
        PersistenceController.shared.container.performBackgroundTask { backgroundContext in
            backgroundContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy

            do {
                if let skill = try backgroundContext.existingObject(with: skillObjectID) as? Skill {
                    Self.performLogLogic(
                        context: backgroundContext,
                        skill: skill,
                        outcome: outcome,
                        date: date,
                        notes: notes,
                        source: source,
                        countDelta: countDelta
                    )

                    try backgroundContext.save()
                }
            } catch {
                logger.error("Error logging attempt async: \(error.localizedDescription, privacy: .public)")
            }

            if let completion = completion {
                DispatchQueue.main.async {
                    completion()
                }
            }
        }
    }

    /// Internal helper containing the core business logic for logging an attempt.
    /// This ensures consistency between sync and async versions.
    private static func performLogLogic(
        context: NSManagedObjectContext,
        skill: Skill,
        outcome: String,
        date: Date,
        notes: String?,
        source: String,
        countDelta: Int
    ) -> Attempt {
        // SECURITY: Input Validation
        let safeNotes = notes.map { String($0.prefix(500)) }
        let safeSource = String(source.prefix(50))
        let safeOutcome = String(outcome.prefix(20))

        let newAttempt = Attempt(context: context)
        newAttempt.id = UUID()
        newAttempt.date = date
        newAttempt.outcome = safeOutcome
        newAttempt.notes = safeNotes
        newAttempt.source = safeSource
        newAttempt.skill = skill

        // Increment the cached counters on the Skill entity directly
        skill.totalAttempts += Int32(countDelta)
        if outcome == "Hit" {
            skill.totalHits += Int32(countDelta)
        }

        // Update streak logic
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let lastDay = skill.lastActiveDay.map { calendar.startOfDay(for: $0) }

        // Update today's attempt count
        if let lastDay = lastDay, calendar.isDate(today, inSameDayAs: lastDay) {
            skill.todayAttempts += Int32(countDelta)
        } else {
            // Reset count if it's a new day
            skill.todayAttempts = Int32(countDelta)
        }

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

        return newAttempt
    }

    /// Returns the number of attempts for a skill today.
    func getTodayAttemptCount(for skill: Skill) -> Int {
        // OPTIMIZATION: Use cached counters to avoid expensive Core Data fetch
        let calendar = Calendar.current
        if let lastActiveDay = skill.lastActiveDay, calendar.isDateInToday(lastActiveDay) {
            return Int(skill.todayAttempts)
        }
        return 0
    }

    /// Returns the timestamp of the last attempt for a skill.
    func getLastLoggedTime(for skill: Skill) -> Date? {
        let request: NSFetchRequest<NSDictionary> = NSFetchRequest<NSDictionary>(entityName: "Attempt")
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["date"]
        request.predicate = NSPredicate(format: "skill == %@", skill)
        request.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
        request.fetchLimit = 1

        do {
            let results = try context.fetch(request)
            return results.first?["date"] as? Date
        } catch {
            logger.error("Error fetching last attempt: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Returns attempts for a skill grouped by day (start of day).
    /// Optimized to return lightweight models and perform grouping efficiently.
    func getAttemptsGroupedByDay(for skill: Skill, limit: Int? = nil) -> [Date: [AttemptDisplayModel]] {
        let request: NSFetchRequest<NSFetchRequestResult> = Attempt.fetchRequest()
        request.predicate = NSPredicate(format: "skill == %@", skill)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Attempt.date, ascending: false)]
        request.resultType = .dictionaryResultType

        // Fetch only necessary properties to avoid overhead
        request.propertiesToFetch = ["id", "date", "outcome", "notes"]

        if let limit = limit {
            request.fetchLimit = limit
        }

        do {
            let results = try context.fetch(request) as? [[String: Any]] ?? []
            let calendar = Calendar.current

            // Convert to lightweight models
            let models: [AttemptDisplayModel] = results.compactMap { dict in
                guard let id = dict["id"] as? UUID,
                      let date = dict["date"] as? Date,
                      let outcome = dict["outcome"] as? String else {
                    return nil
                }
                let notes = dict["notes"] as? String
                return AttemptDisplayModel(id: id, date: date, outcome: outcome, notes: notes)
            }

            // Group by start of day
            let grouped = Dictionary(grouping: models) { (model: AttemptDisplayModel) -> Date in
                return calendar.startOfDay(for: model.date)
            }
            return grouped
        } catch {
            logger.error("Error fetching history: \(error.localizedDescription, privacy: .public)")
            return [:]
        }
    }
}
