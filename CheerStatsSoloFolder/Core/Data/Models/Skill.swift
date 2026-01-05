import CoreData
import Foundation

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
    @NSManaged public var isSharedToGroup: Bool
    @NSManaged public var attempts: NSSet?
    @NSManaged public var owner: User?
    @NSManaged public var sharedWithGroup: StuntGroup?
}

extension Skill: Identifiable {}
