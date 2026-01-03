import CoreData
import Foundation

struct PersistenceController {
    static let shared = PersistenceController()

    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "CheerStatsSolo")
        if inMemory {
            container.persistentStoreDescriptions.first!.url = URL(fileURLWithPath: "/dev/null")
        }
        container.loadPersistentStores(completionHandler: { (storeDescription, error) in
            if let error = error as NSError? {
                fatalError("Unresolved error \(error), \(error.userInfo)")
            }
        })
        container.viewContext.automaticallyMergesChangesFromParent = true
        
        // Seed data if needed
        seedDataIfNeeded()
    }
    
    private func seedDataIfNeeded() {
        let context = container.newBackgroundContext()
        context.perform {
            let request: NSFetchRequest<Skill> = Skill.fetchRequest()
            request.fetchLimit = 1
            
            do {
                let count = try context.count(for: request)
                if count == 0 {
                    self.seedOfficialSkills(context: context)
                }
            } catch {
                print("Error checking for seed data: \(error)")
            }
        }
    }
    
    private func seedOfficialSkills(context: NSManagedObjectContext) {
        print("Seeding official skills...")
        
        // Process levels 1-6
        let fileNames = [
            (1, "Level1Skills"),
            (2, "Level2Skills"),
            (3, "Level3Skills"),
            (4, "Level4Skills"),
            (5, "Level5Skills"),
            (6, "Level6JuniorSkills"),
            (6, "Level6WorldsSkills")
        ]
        
        for (level, fileName) in fileNames {
            // Try to find file in subdirectory first, then fallback to root
            let url = Bundle.main.url(forResource: fileName, withExtension: "md", subdirectory: "OfficialScoring") 
                ?? Bundle.main.url(forResource: fileName, withExtension: "md")
            
            guard let fileUrl = url else {
                print("Could not find \(fileName).md in bundle")
                continue
            }
            
            do {
                let content = try String(contentsOf: fileUrl, encoding: .utf8)
                let parsedSkills = MarkdownParser.parseSkills(from: content, level: level)
                
                for parsed in parsedSkills {
                    let skill = Skill(context: context)
                    skill.id = UUID()
                    skill.name = parsed.name
                    skill.category = parsed.category
                    skill.difficulty = parsed.difficulty
                    skill.level = Int16(parsed.level)
                    skill.currentStreak = 0
                    skill.bestStreak = 0
                }
            } catch {
                print("Error reading \(fileName): \(error)")
            }
        }
        
        // Save
        do {
            try context.save()
            print("Seeding complete.")
        } catch {
            print("Error saving seed data: \(error)")
        }
    }
}
