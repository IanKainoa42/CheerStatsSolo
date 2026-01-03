import Foundation
import CoreData
import Combine
import OSLog

// Models for Ingestion
struct RawSkillData: Decodable {
    let sourceId: String
    let userId: String
    let skillName: String
    let category: String
    let difficultyLevel: Int
    let timestamp: String // ISO8601
    let result: String // HIT, MISS, etc.
    let notes: String?
}

struct PipelineReport {
    var totalProcessed: Int = 0
    var duplicatesSkipped: Int = 0
    var errors: [String] = []
    var newAttempts: Int = 0
}

class DataPipelineService {
    static let shared = DataPipelineService()
    private let logger = Logger(subsystem: "com.cheerstats.solo", category: "DataPipeline")
    let context: NSManagedObjectContext

    // Dependencies
    var fetcher: DataFetcher = MockDataFetcher()

    init(context: NSManagedObjectContext = PersistenceController.shared.container.newBackgroundContext()) {
        self.context = context
    }

    func runDailyPipeline() async -> PipelineReport {
        logger.info("Starting Daily Data Pipeline")
        var report = PipelineReport()

        do {
            // 1. Fetch
            let rawData = try await fetcher.fetchYesterdayData()
            logger.info("Fetched \(rawData.count) records")

            // 2. Normalize & Process
            report = await context.perform { [weak self] in
                var localReport = report
                guard let self = self else { return localReport }

                for item in rawData {
                    do {
                        try self.processRecord(item, report: &localReport)
                    } catch {
                        localReport.errors.append("Error processing \(item.sourceId): \(error.localizedDescription)")
                    }
                }

                // 3. Save
                if self.context.hasChanges {
                    do {
                        try self.context.save()
                        self.logger.info("Pipeline completed successfully. Saved changes.")
                    } catch {
                        localReport.errors.append("Failed to save context: \(error.localizedDescription)")
                    }
                }
                return localReport
            }

            // 4. Report
            self.postReport(report)

        } catch {
            report.errors.append("Fatal pipeline error: \(error.localizedDescription)")
            logger.error("Pipeline failed: \(error.localizedDescription)")
        }

        return report
    }

    private func processRecord(_ raw: RawSkillData, report: inout PipelineReport) throws {
        report.totalProcessed += 1

        // Validate
        guard let date = ISO8601DateFormatter().date(from: raw.timestamp) else {
            throw NSError(domain: "DataPipeline", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid date format"])
        }

        guard raw.difficultyLevel >= 1 && raw.difficultyLevel <= 7 else {
             throw NSError(domain: "DataPipeline", code: 2, userInfo: [NSLocalizedDescriptionKey: "Invalid level"])
        }

        // Normalize Category
        let category = normalizeCategory(raw.category)

        // Find or Create Skill
        let skill = try fetchOrCreateSkill(name: raw.skillName, category: category, level: Int16(raw.difficultyLevel))

        // Deduplicate Attempt (User + Skill + Timestamp)
        if try attemptExists(userId: raw.userId, skill: skill, date: date) {
            report.duplicatesSkipped += 1
            return
        }

        // Create Attempt
        let attempt = Attempt(context: context)
        attempt.id = UUID()
        attempt.date = date
        attempt.outcome = raw.result
        attempt.notes = raw.notes
        attempt.skill = skill
        // attempt.user_id = raw.userId // Model doesn't have user_id yet based on previous read, but plan assumes it.
        // Logic: The current Core Data model `Attempt` didn't show `user_id`.
        // If this is "Solo", maybe there's only one user?
        // Assuming single user app for now or that we don't store user_id on Attempt if the app is local-first.
        // However, deduplication logic uses userId. I will ignore storing userId for now if the model doesn't have it.

        report.newAttempts += 1

        // Update Aggregates (Skill Stats)
        updateSkillStats(skill, outcome: raw.result)
    }

    private func normalizeCategory(_ raw: String) -> String {
        switch raw.lowercased() {
        case "tumbling", "tumble": return "Tumbling"
        case "stunts", "stunt": return "Stunts"
        case "jumps", "jump": return "Jumps"
        default: return "Other"
        }
    }

    private func fetchOrCreateSkill(name: String, category: String, level: Int16) throws -> Skill {
        let req: NSFetchRequest<Skill> = Skill.fetchRequest()
        req.predicate = NSPredicate(format: "name == %@ AND category == %@", name, category)
        req.fetchLimit = 1

        if let existing = try context.fetch(req).first {
            return existing
        }

        let newSkill = Skill(context: context)
        newSkill.id = UUID()
        newSkill.name = name
        newSkill.category = category
        newSkill.level = level
        newSkill.difficulty = level >= 5 ? "Elite" : (level >= 3 ? "Advanced" : "Intermediate")
        newSkill.currentStreak = 0
        newSkill.bestStreak = 0
        return newSkill
    }

    private func attemptExists(userId: String, skill: Skill, date: Date) throws -> Bool {
        let req: NSFetchRequest<Attempt> = Attempt.fetchRequest()
        // Deduplicate logic: Same skill, same second (or small window)
        // Since we don't have user_id in Attempt model, we assume single user context.
        req.predicate = NSPredicate(format: "skill == %@ AND date == %@", skill, date as CVarArg)
        req.fetchLimit = 1
        return try context.count(for: req) > 0
    }

    private func updateSkillStats(_ skill: Skill, outcome: String) {
        if outcome == "HIT" {
            skill.currentStreak += 1
            if skill.currentStreak > skill.bestStreak {
                skill.bestStreak = skill.currentStreak
            }
        } else {
            skill.currentStreak = 0
        }
    }

    private func postReport(_ report: PipelineReport) {
        logger.info("REPORT: Processed \(report.totalProcessed), New \(report.newAttempts), Dups \(report.duplicatesSkipped), Errors \(report.errors.count)")
        if !report.errors.isEmpty {
            logger.error("Errors: \(report.errors)")
        }
    }
}

// Protocol for fetching
protocol DataFetcher {
    func fetchYesterdayData() async throws -> [RawSkillData]
}

// Mock Implementation with Retry Logic
class MockDataFetcher: DataFetcher {
    func fetchYesterdayData() async throws -> [RawSkillData] {
        return try await fetchWithRetry(maxRetries: 5)
    }

    private func fetchWithRetry(maxRetries: Int, currentAttempt: Int = 1) async throws -> [RawSkillData] {
        do {
            return try await performFetch()
        } catch {
            if currentAttempt >= maxRetries {
                throw error
            }

            let delay = UInt64(pow(2.0, Double(currentAttempt))) * 1_000_000_000 // Exponential backoff in nanoseconds
            try await Task.sleep(nanoseconds: delay)

            return try await fetchWithRetry(maxRetries: maxRetries, currentAttempt: currentAttempt + 1)
        }
    }

    private func performFetch() async throws -> [RawSkillData] {
        // Simulate network delay
        try await Task.sleep(nanoseconds: 500_000_000)

        // Simulate random failure (10% chance)
        if Int.random(in: 1...10) == 1 {
            throw NSError(domain: "MockDataFetcher", code: 503, userInfo: [NSLocalizedDescriptionKey: "Simulated Network Error"])
        }

        let yesterday = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-86400))

        return [
            RawSkillData(sourceId: "1", userId: "u1", skillName: "Back Tuck", category: "Tumbling", difficultyLevel: 3, timestamp: yesterday, result: "HIT", notes: "Good height"),
            RawSkillData(sourceId: "2", userId: "u1", skillName: "Full", category: "Tumbling", difficultyLevel: 5, timestamp: yesterday, result: "MISS", notes: "Underrated"),
            RawSkillData(sourceId: "3", userId: "u1", skillName: "Back Tuck", category: "tumbling", difficultyLevel: 3, timestamp: yesterday, result: "HIT", notes: "Duplicate check")
        ]
    }
}
