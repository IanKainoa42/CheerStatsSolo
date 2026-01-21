import XCTest
import CoreData
@testable import CheerStatsSolo

class AttemptRepositoryTests: XCTestCase {
    var persistenceController: PersistenceController!
    var context: NSManagedObjectContext!
    var repository: AttemptRepository!

    override func setUp() {
        super.setUp()
        persistenceController = PersistenceController(inMemory: true)
        context = persistenceController.container.viewContext
        repository = AttemptRepository(context: context)
    }

    func testLogAttemptSync() {
        let skill = Skill(context: context)
        skill.name = "Test Skill"
        skill.currentStreak = 0

        let attempt = repository.logAttempt(
            for: skill,
            outcome: "Hit",
            date: Date(),
            notes: "Test notes",
            source: "test",
            countDelta: 1
        )

        XCTAssertNotNil(attempt)
        XCTAssertEqual(skill.currentStreak, 1)
        XCTAssertEqual(skill.totalAttempts, 1)
    }
}
