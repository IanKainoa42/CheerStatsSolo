import Foundation
import CoreData

/// `DataMigrator` is responsible for handling data migrations, such as backfilling new columns.
struct DataMigrator {
    private let context: NSManagedObjectContext
    private let userDefaults: UserDefaults
    
    // Use a key to track whether the migration has been run.
    private let migrationKey = "didBackfillSkillCounters"
    private let todayMigrationKey = "didBackfillTodayAttempts"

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
        let needsSkillCounters = !userDefaults.bool(forKey: migrationKey)
        let needsTodayAttempts = !userDefaults.bool(forKey: todayMigrationKey)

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

                // Iterate once through all skills
                for skill in skills {
                    let attempts = skill.attempts as? Set<Attempt> ?? []
                    
                    // Migration 1: Skill Counters (Total Attempts, Total Hits)
                    if needsSkillCounters {
                        let totalAttempts = attempts.count
                        let totalHits = attempts.filter { $0.outcome == "Hit" }.count

                        skill.totalAttempts = Int32(totalAttempts)
                        skill.totalHits = Int32(totalHits)
                    }
                    
                    // Migration 2: Today Attempts
                    if needsTodayAttempts {
                        let todayCount = attempts.filter { attempt in
                            guard let date = attempt.date else { return false }
                            return calendar.isDate(today, inSameDayAs: date)
                        }.count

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
            self.userDefaults.set(true, forKey: self.migrationKey)
        }
        if today {
            self.userDefaults.set(true, forKey: self.todayMigrationKey)
        }
    }
}
