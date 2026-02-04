import SwiftUI
import CoreData

@main
struct CheerStatsSoloApp: App {
    let persistenceController = PersistenceController.shared
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false

    init() {
        // --- Run Data Migration ---
        // On app start, check if the data migration needs to be performed.
        // Use a background context to avoid blocking the main thread during startup.
        if DataMigrator.requiresMigration() {
            let migrator = DataMigrator(context: persistenceController.container.newBackgroundContext())
            migrator.run()
        }
    }

    var body: some Scene {
        WindowGroup {
            if hasSeenOnboarding {
                ContentView()
                    .environment(\.managedObjectContext, persistenceController.container.viewContext)
            } else {
                OnboardingView()
            }
        }
    }
}
