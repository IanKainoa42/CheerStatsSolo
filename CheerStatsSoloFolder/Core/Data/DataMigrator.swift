import CoreData
import Foundation
import os.log

/// `DataMigrator` is responsible for handling lightweight data migrations, such as backfilling new columns.
struct DataMigrator {
    private static let logger = Logger(subsystem: "com.IanRichardson.CheerStatsSoloFolder", category: "DataMigrator")

    private let context: NSManagedObjectContext
    private let userDefaults: UserDefaults

    // Use keys to track whether migrations have been run.
    private static let migrationKey = "didBackfillSkillCounters"
    private static let todayMigrationKey = "didBackfillTodayAttempts"

    static func requiresMigration(userDefaults: UserDefaults = .standard) -> Bool {
        !userDefaults.bool(forKey: migrationKey) || !userDefaults.bool(forKey: todayMigrationKey)
    }

    init(context: NSManagedObjectContext, userDefaults: UserDefaults = .standard) {
        self.context = context
        self.userDefaults = userDefaults
    }

    /// Executes the one-time backfill operation(s) if they have not been run before.
    func run() {
        runConsolidatedMigrations()
    }

    private func runConsolidatedMigrations() {
        let needsSkillCounters = !userDefaults.bool(forKey: Self.migrationKey)
        let needsTodayAttempts = !userDefaults.bool(forKey: Self.todayMigrationKey)

        guard needsSkillCounters || needsTodayAttempts else {
            return
        }

        Self.logger.info("Starting consolidated data migration")

        // Perform the migration on the context's queue (background or main depending on context)
        context.perform {
            do {
                let fetchRequest = NSFetchRequest<Skill>(entityName: "Skill")
                let skills = try context.fetch(fetchRequest)

                guard !skills.isEmpty else {
                    Self.logger.info("No skills found to migrate. Marking migrations as complete")
                    self.markMigrationsComplete(counters: needsSkillCounters, today: needsTodayAttempts)
                    return
                }

                let calendar = Calendar.current
                let today = calendar.startOfDay(for: Date())
                let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? Date()

                for skill in skills {
                    if needsSkillCounters {
                        // Count queries avoid loading all Attempt objects into memory.
                        let attemptsRequest = NSFetchRequest<Attempt>(entityName: "Attempt")
                        attemptsRequest.predicate = NSPredicate(format: "skill == %@", skill)
                        let totalAttempts = try context.count(for: attemptsRequest)

                        let hitsRequest = NSFetchRequest<Attempt>(entityName: "Attempt")
                        hitsRequest.predicate = NSPredicate(format: "skill == %@ AND outcome == %@", skill, "Hit")
                        let totalHits = try context.count(for: hitsRequest)

                        skill.totalAttempts = Int32(totalAttempts)
                        skill.totalHits = Int32(totalHits)
                    }

                    if needsTodayAttempts {
                        let todayRequest = NSFetchRequest<Attempt>(entityName: "Attempt")
                        todayRequest.predicate = NSPredicate(
                            format: "skill == %@ AND date >= %@ AND date < %@",
                            skill,
                            today as NSDate,
                            tomorrow as NSDate
                        )
                        let todayCount = try context.count(for: todayRequest)
                        skill.todayAttempts = Int32(todayCount)
                    }
                }

                if context.hasChanges {
                    try context.save()
                }

                self.markMigrationsComplete(counters: needsSkillCounters, today: needsTodayAttempts)
                Self.logger.info("Successfully migrated \(skills.count, privacy: .public) skills")
            } catch {
                Self.logger.error("Failed to perform data migration: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func markMigrationsComplete(counters: Bool, today: Bool) {
        if counters {
            userDefaults.set(true, forKey: Self.migrationKey)
        }
        if today {
            userDefaults.set(true, forKey: Self.todayMigrationKey)
        }
    }
}
