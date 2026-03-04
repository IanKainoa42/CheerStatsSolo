import Foundation
import CoreData
import os.log

/// `DataMigrator` is responsible for handling data migrations, such as backfilling new columns.
struct DataMigrator {
    private static let logger = Logger(subsystem: "com.IanRichardson.CheerStatsSoloFolder", category: "DataMigrator")
    private let context: NSManagedObjectContext
    private let userDefaults: UserDefaults
    
    // Use a key to track whether the migration has been run.
    private static let migrationKey = "didBackfillSkillCounters"
    private static let todayMigrationKey = "didBackfillTodayAttempts"

    static func requiresMigration(userDefaults: UserDefaults = .standard) -> Bool {
        return !userDefaults.bool(forKey: migrationKey) ||
               !userDefaults.bool(forKey: todayMigrationKey)
    }

    init(context: NSManagedObjectContext, userDefaults: UserDefaults = .standard) {
        self.context = context
        self.userDefaults = userDefaults
    }

    /// Executes the one-time backfill operation for skill counters if it has not been run before.
    func run() {
        runConsolidatedMigrations()
    }

    private func runConsolidatedMigrations() {
        // Check which migrations are needed
        let needsSkillCounters = !userDefaults.bool(forKey: Self.migrationKey)
        let needsTodayAttempts = !userDefaults.bool(forKey: Self.todayMigrationKey)

        // If no migrations are needed, exit early
        guard needsSkillCounters || needsTodayAttempts else {
            return
        }
        
        Self.logger.info("Starting consolidated data migration...")
        
        // Perform the migration on the context's queue (background or main depending on context)
        context.perform {
            do {
                let fetchRequest = NSFetchRequest<Skill>(entityName: "Skill")
                let skills = try context.fetch(fetchRequest)
                
                if skills.isEmpty {
                    Self.logger.info("No skills found to migrate. Marking migrations as complete.")
                    self.markMigrationsComplete(counters: needsSkillCounters, today: needsTodayAttempts)
                    return
                }
                
                // Prepare dictionaries for O(1) lookups
                var totalAttemptsMap: [NSManagedObjectID: Int] = [:]
                var totalHitsMap: [NSManagedObjectID: Int] = [:]
                var todayAttemptsMap: [NSManagedObjectID: Int] = [:]

                if needsSkillCounters {
                    // Fetch total attempts grouped by skill
                    totalAttemptsMap = self.fetchCountsGroupedBySkill(predicate: nil)

                    // Fetch total hits grouped by skill
                    totalHitsMap = self.fetchCountsGroupedBySkill(predicate: NSPredicate(format: "outcome == %@", "Hit"))
                }

                if needsTodayAttempts {
                    let calendar = Calendar.current
                    let today = calendar.startOfDay(for: Date())
                    let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? Date()
                    let predicate = NSPredicate(format: "date >= %@ AND date < %@", today as NSDate, tomorrow as NSDate)

                    todayAttemptsMap = self.fetchCountsGroupedBySkill(predicate: predicate)
                }

                // Iterate once through all skills and update from maps
                for skill in skills {
                    if needsSkillCounters {
                        skill.totalAttempts = Int32(totalAttemptsMap[skill.objectID] ?? 0)
                        skill.totalHits = Int32(totalHitsMap[skill.objectID] ?? 0)
                    }
                    
                    if needsTodayAttempts {
                        skill.todayAttempts = Int32(todayAttemptsMap[skill.objectID] ?? 0)
                    }
                }
                
                // Save changes if any
                if context.hasChanges {
                    try context.save()
                }
                
                self.markMigrationsComplete(counters: needsSkillCounters, today: needsTodayAttempts)
                Self.logger.info("Successfully migrated \(skills.count) skills.")
                
            } catch {
                Self.logger.error("Failed to perform data migration: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Helper to fetch counts grouped by skill.
    /// Returns a dictionary mapping Skill ObjectID -> Count
    private func fetchCountsGroupedBySkill(predicate: NSPredicate?) -> [NSManagedObjectID: Int] {
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: "Attempt")
        request.resultType = .dictionaryResultType
        request.predicate = predicate

        // Expression to count attempts
        let countExp = NSExpressionDescription()
        countExp.name = "count"
        countExp.expression = NSExpression(forFunction: "count:", arguments: [NSExpression(forKeyPath: "skill")])
        countExp.expressionResultType = .integer32AttributeType

        request.propertiesToFetch = ["skill", countExp]
        request.propertiesToGroupBy = ["skill"]

        do {
            let results = try context.fetch(request) as? [[String: Any]] ?? []
            var map: [NSManagedObjectID: Int] = [:]

            for result in results {
                if let skillID = result["skill"] as? NSManagedObjectID,
                   let count = result["count"] as? Int {
                    map[skillID] = count
                }
            }
            return map
        } catch {
            Self.logger.error("Error fetching grouped counts: \(error.localizedDescription, privacy: .public)")
            return [:]
        }
    }

    private func markMigrationsComplete(counters: Bool, today: Bool) {
        if counters {
            self.userDefaults.set(true, forKey: Self.migrationKey)
        }
        if today {
            self.userDefaults.set(true, forKey: Self.todayMigrationKey)
        }
    }
}
