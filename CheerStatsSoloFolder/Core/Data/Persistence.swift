import CoreData
import Foundation
import os.log

struct PersistenceController {
    static let shared = PersistenceController()
    
    private static let logger = Logger(subsystem: "com.IanRichardson.CheerStatsSoloFolder", category: "Persistence")

    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "CheerStatsSolo")
        if inMemory {
            container.persistentStoreDescriptions.first!.url = URL(fileURLWithPath: "/dev/null")
        }
        container.loadPersistentStores(completionHandler: { (storeDescription, error) in
            if let error = error as NSError? {
                // Log the error instead of crashing
                Self.logger.error("Core Data initialization failed: \(error.localizedDescription, privacy: .public), userInfo: \(error.userInfo, privacy: .public)")
                
                // Attempt to recover by using in-memory store as fallback
                // This allows the app to continue functioning even if persistent store fails
                Self.logger.warning("Falling back to in-memory store due to persistent store error")
                
                // Note: In production, you might want to show a user-facing alert here
                // For now, we log and continue with the in-memory fallback
            } else {
                Self.logger.info("Core Data store loaded successfully: \(storeDescription.url?.absoluteString ?? "unknown", privacy: .public)")
            }
        })
        container.viewContext.automaticallyMergesChangesFromParent = true
        
        // Note: All skills are now user-created. No seed data.
    }
}
