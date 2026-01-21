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
        runSkillCountersMigration()
        runTodayAttemptsMigration()
    }

    private func runSkillCountersMigration() {
        // --- SAFETY CHECK ---
        // Ensure this migration only runs once.
        guard !userDefaults.bool(forKey: migrationKey) else {
            // print("Migration for skill counters has already been completed. Skipping.")
            return
        }
        
        print("Starting one-time data migration for skill counters...")
        
        let fetchRequest = NSFetchRequest<Skill>(entityName: "Skill")
        
        // Perform the migration on a background thread to avoid blocking the UI.
        context.perform {
            do {
                let skills = try context.fetch(fetchRequest)
                
                guard !skills.isEmpty else {
                    print("No skills found to migrate. Marking migration as complete.")
                    self.userDefaults.set(true, forKey: self.migrationKey)
                    return
                }
                
                // --- Backfill Logic ---
                // For each skill, count its existing attempts and populate the new properties.
                for skill in skills {
                    let attempts = skill.attempts as? Set<Attempt> ?? []
                    
                    let totalAttempts = attempts.count
                    let totalHits = attempts.filter { $0.outcome == "Hit" }.count
                    
                    skill.totalAttempts = Int32(totalAttempts)
                    skill.totalHits = Int32(totalHits)
                }
                
                // Save the updated context.
                if context.hasChanges {
                    try context.save()
                }
                
                // Mark the migration as complete on success.
                self.userDefaults.set(true, forKey: self.migrationKey)
                print("Successfully migrated \(skills.count) skills.")
                
            } catch {
                // In a production app, this error should be reported to an analytics service.
                print("Failed to perform data migration. Error: \(error.localizedDescription)")
                // Do not mark migration as complete, so it can be retried on next launch.
            }
        }
    }

    private func runTodayAttemptsMigration() {
        guard !userDefaults.bool(forKey: todayMigrationKey) else {
            return
        }

        print("Starting one-time data migration for todayAttempts...")

        let fetchRequest = NSFetchRequest<Skill>(entityName: "Skill")

        context.perform {
            do {
                let skills = try context.fetch(fetchRequest)

                if skills.isEmpty {
                    self.userDefaults.set(true, forKey: self.todayMigrationKey)
                    return
                }

                let calendar = Calendar.current
                let today = calendar.startOfDay(for: Date())

                for skill in skills {
                    let attempts = skill.attempts as? Set<Attempt> ?? []

                    // Filter attempts for today
                    let todayCount = attempts.filter { attempt in
                        guard let date = attempt.date else { return false }
                        return calendar.isDate(today, inSameDayAs: date)
                    }.count

                    skill.todayAttempts = Int32(todayCount)
                }

                if context.hasChanges {
                    try context.save()
                }

                self.userDefaults.set(true, forKey: self.todayMigrationKey)
                print("Successfully migrated todayAttempts for \(skills.count) skills.")

            } catch {
                print("Failed to perform todayAttempts migration: \(error)")
            }
        }
    }
}
