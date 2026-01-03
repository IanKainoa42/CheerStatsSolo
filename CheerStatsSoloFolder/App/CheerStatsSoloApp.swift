import SwiftUI
import BackgroundTasks
internal import CoreData

@main
struct CheerStatsSoloApp: App {
    let persistenceController = PersistenceController.shared
    @Environment(\.scenePhase) var scenePhase

    init() {
        registerBackgroundTasks()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .background {
                scheduleAppRefresh()
            }
        }
    }

    func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: "com.cheerstats.solo.dailyrefresh", using: nil) { task in
            self.handleAppRefresh(task: task as! BGAppRefreshTask)
        }
    }

    func scheduleAppRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: "com.cheerstats.solo.dailyrefresh")
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60) // Try in 15 mins (dev testing), typically 24h

        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            print("Could not schedule app refresh: \(error)")
        }
    }

    func handleAppRefresh(task: BGAppRefreshTask) {
        scheduleAppRefresh() // Reschedule

        let pipeline = DataPipelineService.shared

        task.expirationHandler = {
            // Cancel operations if needed
        }

        Task {
            let report = await pipeline.runDailyPipeline()
            print("Background refresh complete: \(report)")
            task.setTaskCompleted(success: report.errors.isEmpty)
        }
    }
}
