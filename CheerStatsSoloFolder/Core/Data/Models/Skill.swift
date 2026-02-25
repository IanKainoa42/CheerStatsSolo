import Foundation
import CoreData

@objc(Skill)
public class Skill: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Skill> {
        return NSFetchRequest<Skill>(entityName: "Skill")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var name: String?
    @NSManaged public var difficulty: String?
    @NSManaged public var category: String?
    @NSManaged public var level: Int16
    @NSManaged public var currentStreak: Int16
    @NSManaged public var bestStreak: Int16
    @NSManaged public var totalAttempts: Int32
    @NSManaged public var totalHits: Int32
    @NSManaged public var todayAttempts: Int32
    @NSManaged public var isPinned: Bool
    @NSManaged public var lastActiveDay: Date?
    @NSManaged public var emoji: String?
    @NSManaged public var color: String?
    @NSManaged public var attempts: NSSet?
}

extension Skill: Identifiable {}
