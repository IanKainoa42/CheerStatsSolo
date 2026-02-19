import SwiftUI
import CoreData

@main
struct CheerStatsSoloApp: App {
    let persistenceController = PersistenceController.shared
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false

    var body: some Scene {
        WindowGroup {
            Group {
                if hasSeenOnboarding {
                    ContentView()
                        .environment(\.managedObjectContext, persistenceController.container.viewContext)
                } else {
                    OnboardingView()
                }
            }
            .task {
                // --- Run Data Migration ---
                // On app start, check if the data migration needs to be performed.
                // Use a background context to avoid blocking the main thread during startup.
                // Running this in .task ensures the persistence stack is ready.
                if DataMigrator.requiresMigration() {
                    let context = persistenceController.container.newBackgroundContext()
                    let migrator = DataMigrator(context: context)
                    migrator.run()
                }
            }
        }
    }
}
