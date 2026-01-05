import CoreData
import SwiftUI

@main
struct CheerStatsSoloApp: App {
    let persistenceController = PersistenceController.shared
    @State private var authService = AuthenticationService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
                .environment(authService)
        }
    }
}
