import XCTest
@testable import CheerStatsSoloFolder

class AttemptRepositoryTests: XCTestCase {
    var context: NSManagedObjectContext!
    var repository: AttemptRepository!

    override func setUp() {
        super.setUp()
        // Create an in-memory persistent container for testing
        let container = NSPersistentContainer(name: "CheerStatsSolo")
        let description = NSPersistentStoreDescription()
        description.type = NSInMemoryStoreType
        container.persistentStoreDescriptions = [description]

        container.loadPersistentStores { (description, error) in
            if let error = error {
                fatalError("Failed to load in-memory store: \(error)")
            }
        }

        context = container.viewContext
        repository = AttemptRepository(context: context)
    }

    override func tearDown() {
        context = nil
        repository = nil
        super.tearDown()
    }

    func testLogAttemptInputTruncation() {
        // Create a dummy skill
        let skill = Skill(context: context)
        skill.id = UUID()
        skill.name = "Test Skill"
        skill.totalAttempts = 0
        skill.totalHits = 0

        let longSource = String(repeating: "A", count: 100)
        let longOutcome = String(repeating: "B", count: 100)

        let attempt = repository.logAttempt(
            for: skill,
            outcome: longOutcome,
            date: Date(),
            notes: nil,
            source: longSource,
            countDelta: 1
        )

        XCTAssertNotNil(attempt)
        // Check if source was truncated to 50 chars
        XCTAssertEqual(attempt?.source?.count, 50)
        XCTAssertEqual(attempt?.source, String(longSource.prefix(50)))

        // Check if outcome was truncated to 20 chars
        XCTAssertEqual(attempt?.outcome?.count, 20)
        XCTAssertEqual(attempt?.outcome, String(longOutcome.prefix(20)))
    }
}
