import Foundation
import CoreData

/// `DataMigrator` is responsible for handling data migrations, such as backfilling new columns.
struct DataMigrator {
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
        
        print("Starting consolidated data migration...")
        
        // Perform the migration on the context's queue (background or main depending on context)
        context.perform {
            do {
                let fetchRequest = NSFetchRequest<Skill>(entityName: "Skill")
                let skills = try context.fetch(fetchRequest)
                
                if skills.isEmpty {
                    print("No skills found to migrate. Marking migrations as complete.")
                    self.markMigrationsComplete(counters: needsSkillCounters, today: needsTodayAttempts)
                    return
                }
                
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: Date())
                let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? Date()

                // Iterate once through all skills
                for skill in skills {
                    // Migration 1: Skill Counters (Total Attempts, Total Hits)
                    if needsSkillCounters {
                        // Use count queries to avoid loading all Attempt objects into memory
                        let attemptsRequest = NSFetchRequest<Attempt>(entityName: "Attempt")
                        attemptsRequest.predicate = NSPredicate(format: "skill == %@", skill)
                        let totalAttempts = try context.count(for: attemptsRequest)

                        let hitsRequest = NSFetchRequest<Attempt>(entityName: "Attempt")
                        hitsRequest.predicate = NSPredicate(format: "skill == %@ AND outcome == %@", skill, "Hit")
                        let totalHits = try context.count(for: hitsRequest)

                        skill.totalAttempts = Int32(totalAttempts)
                        skill.totalHits = Int32(totalHits)
                    }
                    
                    // Migration 2: Today Attempts
                    if needsTodayAttempts {
                        let todayRequest = NSFetchRequest<Attempt>(entityName: "Attempt")
                        todayRequest.predicate = NSPredicate(format: "skill == %@ AND date >= %@ AND date < %@", skill, today as NSDate, tomorrow as NSDate)
                        let todayCount = try context.count(for: todayRequest)

                        skill.todayAttempts = Int32(todayCount)
                    }
                }
                
                // Save changes if any
                if context.hasChanges {
                    try context.save()
                }
                
                self.markMigrationsComplete(counters: needsSkillCounters, today: needsTodayAttempts)
                print("Successfully migrated \(skills.count) skills.")
                
            } catch {
                print("Failed to perform data migration. Error: \(error.localizedDescription)")
            }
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
