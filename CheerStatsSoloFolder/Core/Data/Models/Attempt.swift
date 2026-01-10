import Foundation
import CoreData

@objc(Attempt)
public class Attempt: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Attempt> {
        return NSFetchRequest<Attempt>(entityName: "Attempt")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var date: Date?
    @NSManaged public var outcome: String?
    @NSManaged public var notes: String?
    @NSManaged public var source: String?
    @NSManaged public var countDelta: Int16
    @NSManaged public var skill: Skill?
}

extension Attempt: Identifiable {}
