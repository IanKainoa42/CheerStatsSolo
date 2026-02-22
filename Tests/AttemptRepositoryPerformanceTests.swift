import XCTest
import CoreData
@testable import CheerStatsSolo

class AttemptRepositoryPerformanceTests: XCTestCase {
    var persistenceController: PersistenceController!
    var context: NSManagedObjectContext!
    var repository: AttemptRepository!

    override func setUp() {
        super.setUp()
        persistenceController = PersistenceController(inMemory: true)
        context = persistenceController.container.viewContext
        repository = AttemptRepository(context: context)
    }

    override func tearDown() {
        persistenceController = nil
        context = nil
        repository = nil
        super.tearDown()
    }

    func testGetLastLoggedTime_ReturnsCorrectDate() {
        // Given
        let skill = Skill(context: context)
        skill.name = "Test Skill"
        skill.id = UUID()

        let date1 = Date().addingTimeInterval(-86400) // Yesterday
        let date2 = Date() // Today

        repository.logAttempt(for: skill, outcome: "Hit", date: date1, notes: nil, source: "test", countDelta: 1)
        repository.logAttempt(for: skill, outcome: "Hit", date: date2, notes: nil, source: "test", countDelta: 1)

        // When
        let lastLoggedTime = repository.getLastLoggedTime(for: skill)

        // Then
        XCTAssertNotNil(lastLoggedTime)
        // Check if date2 matches lastLoggedTime (ignoring slight discrepancies if saved/fetched)
        // Core Data might truncate milliseconds, but here we just check equality or proximity
        XCTAssertEqual(lastLoggedTime, date2)
    }

    func testGetLastLoggedTime_ReturnsNil_WhenNoAttempts() {
        // Given
        let skill = Skill(context: context)
        skill.name = "Empty Skill"
        skill.id = UUID()

        // When
        let lastLoggedTime = repository.getLastLoggedTime(for: skill)

        // Then
        XCTAssertNil(lastLoggedTime)
    }
}
