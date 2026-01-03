import XCTest
import CoreData
@testable import CheerStatsSolo // Assuming target name

class DataPipelineTests: XCTestCase {
    var service: DataPipelineService!
    var mockFetcher: MockFetcher!
    var container: NSPersistentContainer!

    override func setUp() {
        super.setUp()
        // In-memory Core Data container
        container = NSPersistentContainer(name: "CheerStatsSolo")
        let description = NSPersistentStoreDescription()
        description.type = NSInMemoryStoreType
        container.persistentStoreDescriptions = [description]

        container.loadPersistentStores { (description, error) in
            XCTAssertNil(error)
        }

        mockFetcher = MockFetcher()
        service = DataPipelineService(context: container.newBackgroundContext())
        service.fetcher = mockFetcher
    }

    func testRunPipeline_IngestsData() async {
        let raw = RawSkillData(sourceId: "1", userId: "u1", skillName: "TestSkill", category: "Tumbling", difficultyLevel: 3, timestamp: ISO8601DateFormatter().string(from: Date()), result: "HIT", notes: nil)
        mockFetcher.dataToReturn = [raw]

        let report = await service.runDailyPipeline()

        XCTAssertEqual(report.totalProcessed, 1)
        XCTAssertEqual(report.newAttempts, 1)
        XCTAssertEqual(report.errors.count, 0)

        // Verify DB
        let context = service.context // It's a copy in the service class but we can assume it saved to persistent store
        // Wait, background context saves to persistent store.
        // We need to fetch from viewContext or a new context attached to the same coordinator to verify.
        let viewContext = container.viewContext
        let req: NSFetchRequest<Attempt> = Attempt.fetchRequest()

        let attempts = try? viewContext.fetch(req)
        XCTAssertEqual(attempts?.count, 1)
        XCTAssertEqual(attempts?.first?.skill?.name, "TestSkill")
    }

    func testRunPipeline_Deduplicates() async {
        let dateStr = ISO8601DateFormatter().string(from: Date())
        let raw = RawSkillData(sourceId: "1", userId: "u1", skillName: "TestSkill", category: "Tumbling", difficultyLevel: 3, timestamp: dateStr, result: "HIT", notes: nil)

        mockFetcher.dataToReturn = [raw, raw] // Duplicate in same batch

        let report = await service.runDailyPipeline()

        XCTAssertEqual(report.totalProcessed, 2)
        XCTAssertEqual(report.newAttempts, 1)
        XCTAssertEqual(report.duplicatesSkipped, 1)

        let viewContext = container.viewContext
        let req: NSFetchRequest<Attempt> = Attempt.fetchRequest()
        let attempts = try? viewContext.fetch(req)
        XCTAssertEqual(attempts?.count, 1)
    }

    func testRunPipeline_UpdatesStreak() async {
        let date1 = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-100))
        let date2 = ISO8601DateFormatter().string(from: Date())

        let raw1 = RawSkillData(sourceId: "1", userId: "u1", skillName: "StreakSkill", category: "Tumbling", difficultyLevel: 3, timestamp: date1, result: "HIT", notes: nil)
        let raw2 = RawSkillData(sourceId: "2", userId: "u1", skillName: "StreakSkill", category: "Tumbling", difficultyLevel: 3, timestamp: date2, result: "HIT", notes: nil)

        mockFetcher.dataToReturn = [raw1, raw2]

        _ = await service.runDailyPipeline()

        let viewContext = container.viewContext
        let req: NSFetchRequest<Skill> = Skill.fetchRequest()
        req.predicate = NSPredicate(format: "name == %@", "StreakSkill")
        let skill = try? viewContext.fetch(req).first

        XCTAssertEqual(skill?.currentStreak, 2)
        XCTAssertEqual(skill?.bestStreak, 2)
    }
}

class MockFetcher: DataFetcher {
    var dataToReturn: [RawSkillData] = []

    func fetchYesterdayData() async throws -> [RawSkillData] {
        return dataToReturn
    }
}

// Needed because XCTest is not available in normal swift build environment if I try to compile it directly
// But I will just create the file.
