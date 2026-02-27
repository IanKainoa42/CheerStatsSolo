// IMPORTANT: This file must be added to a Test Target in Xcode, NOT the main app target.
// 
// To fix the "No such module 'XCTest'" error:
// 1. In Xcode, select your project in the navigator
// 2. Select the CheerStatsSoloFolder target (main app target)
// 3. Go to "Build Phases" → "Compile Sources"
// 4. Remove StreakEngineTests.swift from the list (if it's there)
// 5. Create a new Test Target: Click "+" → "Unit Testing Bundle" → Name it "CheerStatsSoloFolderTests"
// 6. Add this file to the new test target's "Compile Sources"
// 7. The test target should link against CheerStatsSoloFolder framework/target
//
// Alternatively, you can exclude this file from compilation in the main target's build settings.

import XCTest
import CoreData
@testable import CheerStatsSoloFolder

final class StreakEngineTests: XCTestCase {
    var context: NSManagedObjectContext!
    var calendar: Calendar!
    
    override func setUp() {
        super.setUp()
        
        // Create in-memory Core Data stack for testing
        let container = NSPersistentContainer(name: "CheerStatsSolo")
        let description = NSPersistentStoreDescription()
        description.type = NSInMemoryStoreType
        container.persistentStoreDescriptions = [description]
        container.loadPersistentStores { _, error in
            if let error = error {
                fatalError("Failed to load test store: \(error)")
            }
        }
        context = container.viewContext
        
        // Use a fixed calendar for consistent testing
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
    }
    
    override func tearDown() {
        context = nil
        calendar = nil
        super.tearDown()
    }
    
    // MARK: - Helper Methods
    
    func createSkill(name: String) -> Skill {
        let skill = Skill(context: context)
        skill.id = UUID()
        skill.name = name
        skill.currentStreak = 0
        skill.bestStreak = 0
        return skill
    }
    
    func createAttempt(skill: Skill, outcome: String, date: Date) -> Attempt {
        let attempt = Attempt(context: context)
        attempt.id = UUID()
        attempt.date = date
        attempt.outcome = outcome
        attempt.skill = skill
        attempt.source = "test"
        attempt.countDelta = 1
        return attempt
    }
    
    // MARK: - Test Cases
    
    func testEmptyAttempts() {
        let skill = createSkill(name: "Test Skill")
        let attempts: [Attempt] = []
        
        let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        XCTAssertEqual(result.currentStreak, 0)
        XCTAssertEqual(result.bestStreak, 0)
        XCTAssertNil(result.lastActiveDay)
    }
    
    func testNoHits() {
        let skill = createSkill(name: "Test Skill")
        let date = Date()
        let attempts = [
            createAttempt(skill: skill, outcome: "Bobble", date: date),
            createAttempt(skill: skill, outcome: "No-Throw", date: date)
        ]
        
        let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        XCTAssertEqual(result.currentStreak, 0)
        XCTAssertEqual(result.bestStreak, 0)
        XCTAssertNil(result.lastActiveDay)
    }
    
    func testSameDayMultipleLogs() {
        let skill = createSkill(name: "Test Skill")
        let date = calendar.startOfDay(for: Date())
        
        // Multiple hits on the same day
        let attempts = [
            createAttempt(skill: skill, outcome: "Hit", date: date),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .hour, value: 2, to: date)!),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .hour, value: 5, to: date)!)
        ]
        
        let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        // Should count as 1 day for streak
        XCTAssertEqual(result.currentStreak, 1)
        XCTAssertEqual(result.bestStreak, 1)
        XCTAssertNotNil(result.lastActiveDay)
    }
    
    func testThreeDayStreak() {
        let skill = createSkill(name: "Test Skill")
        let startDate = calendar.startOfDay(for: Date())
        
        let attempts = [
            createAttempt(skill: skill, outcome: "Hit", date: startDate),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 1, to: startDate)!),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 2, to: startDate)!)
        ]
        
        let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        XCTAssertEqual(result.currentStreak, 3)
        XCTAssertEqual(result.bestStreak, 3)
    }
    
    func testStreakBreaksOnMissedDay() {
        let skill = createSkill(name: "Test Skill")
        let startDate = calendar.startOfDay(for: Date())
        
        // Day 1, 2, 3 (streak), skip day 4, then day 5
        let attempts = [
            createAttempt(skill: skill, outcome: "Hit", date: startDate),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 1, to: startDate)!),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 2, to: startDate)!),
            // Day 4 skipped
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 4, to: startDate)!)
        ]
        
        let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        // Should have two streaks: 3 days, then 1 day
        // Current streak is the most recent (1 day)
        XCTAssertEqual(result.currentStreak, 1)
        // Best streak is the longest (3 days)
        XCTAssertEqual(result.bestStreak, 3)
    }
    
    func testBackfillYesterdayRepairsStreak() {
        let skill = createSkill(name: "Test Skill")
        let today = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: today)!
        
        // Log today, then backfill yesterday
        var attempts = [
            createAttempt(skill: skill, outcome: "Hit", date: today)
        ]
        
        var result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        XCTAssertEqual(result.currentStreak, 1)
        
        // Backfill yesterday
        attempts.append(createAttempt(skill: skill, outcome: "Hit", date: yesterday))
        result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        // Streak should now be 2 days
        XCTAssertEqual(result.currentStreak, 2)
        
        // Backfill two days ago
        attempts.append(createAttempt(skill: skill, outcome: "Hit", date: twoDaysAgo))
        result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        // Streak should now be 3 days
        XCTAssertEqual(result.currentStreak, 3)
    }
    
    func testLogsAroundMidnight() {
        let skill = createSkill(name: "Test Skill")
        let calendar = Calendar.current
        let timeZone = TimeZone.current
        
        // Create dates at 11:59 PM and 12:01 AM
        var components = calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = 23
        components.minute = 59
        components.timeZone = timeZone
        let lateNight = calendar.date(from: components)!
        
        components.hour = 0
        components.minute = 1
        let earlyMorning = calendar.date(from: components)!
        
        // If they're on the same calendar day, should count as one day
        if calendar.isDate(lateNight, inSameDayAs: earlyMorning) {
            let attempts = [
                createAttempt(skill: skill, outcome: "Hit", date: lateNight),
                createAttempt(skill: skill, outcome: "Hit", date: earlyMorning)
            ]
            
            let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
            XCTAssertEqual(result.currentStreak, 1)
        } else {
            // Different days - should be 2 day streak if consecutive
            let attempts = [
                createAttempt(skill: skill, outcome: "Hit", date: lateNight),
                createAttempt(skill: skill, outcome: "Hit", date: earlyMorning)
            ]
            
            let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
            // Should be 2 days if they're consecutive calendar days
            XCTAssertGreaterThanOrEqual(result.currentStreak, 1)
        }
    }
    
    func testDeleteMiddleLogRecalculates() {
        let skill = createSkill(name: "Test Skill")
        let startDate = calendar.startOfDay(for: Date())
        
        // Create 5-day streak
        var attempts = [
            createAttempt(skill: skill, outcome: "Hit", date: startDate),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 1, to: startDate)!),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 2, to: startDate)!),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 3, to: startDate)!),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .day, value: 4, to: startDate)!)
        ]
        
        var result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        XCTAssertEqual(result.currentStreak, 5)
        
        // Delete middle attempt (day 2)
        attempts.remove(at: 1)
        result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        // Should still be 5 days if day 2 had other attempts, or recalculate correctly
        // In this case, removing the only hit on day 2 breaks the streak
        // So we'd have: day 1 (streak 1), gap, days 3-5 (streak 3)
        XCTAssertEqual(result.currentStreak, 3)
        XCTAssertEqual(result.bestStreak, 3)
    }
    
    func testDSTBoundary() {
        // Test around daylight savings time transition
        // Spring forward: 2 AM becomes 3 AM (lose an hour)
        // Fall back: 2 AM happens twice (gain an hour)
        
        let skill = createSkill(name: "Test Skill")
        let calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        
        // Create dates around DST transition (second Sunday in March)
        var components = DateComponents()
        components.year = 2024
        components.month = 3
        components.day = 10 // Second Sunday in March 2024
        components.hour = 1
        components.minute = 0
        components.timeZone = calendar.timeZone
        
        let beforeDST = calendar.date(from: components)!
        components.hour = 3 // After spring forward
        let afterDST = calendar.date(from: components)!
        
        // Both should be treated as the same calendar day
        let attempts = [
            createAttempt(skill: skill, outcome: "Hit", date: beforeDST),
            createAttempt(skill: skill, outcome: "Hit", date: afterDST)
        ]
        
        let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        // Should count as 1 day (same calendar day despite DST transition)
        XCTAssertEqual(result.currentStreak, 1)
    }
    
    func testMixedOutcomes() {
        let skill = createSkill(name: "Test Skill")
        let date = calendar.startOfDay(for: Date())
        
        // Mix of outcomes - only Hits should count
        let attempts = [
            createAttempt(skill: skill, outcome: "Hit", date: date),
            createAttempt(skill: skill, outcome: "Bobble", date: calendar.date(byAdding: .hour, value: 1, to: date)!),
            createAttempt(skill: skill, outcome: "Hit", date: calendar.date(byAdding: .hour, value: 2, to: date)!),
            createAttempt(skill: skill, outcome: "Athlete Fall", date: calendar.date(byAdding: .hour, value: 3, to: date)!)
        ]
        
        let result = StreakEngine.calculateStreak(from: attempts, calendar: calendar)
        
        // Should still be 1 day (has at least one Hit)
        XCTAssertEqual(result.currentStreak, 1)
    }

    func testSortedOptimization() {
        // Test that isSorted: true works correctly with sorted input
        let date1 = calendar.startOfDay(for: Date())
        let date2 = calendar.date(byAdding: .day, value: 1, to: date1)!
        let date3 = calendar.date(byAdding: .day, value: 2, to: date1)!

        // Sorted dates
        let dates = [date1, date2, date3]

        let result = StreakEngine.calculateStreak(from: dates, calendar: calendar, isSorted: true)

        XCTAssertEqual(result.currentStreak, 3)
        XCTAssertEqual(result.bestStreak, 3)
    }
}
