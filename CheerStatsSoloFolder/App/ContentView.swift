import SwiftUI

struct ContentView: View {
    @AppStorage("assignedTaskName") private var assignedTaskName: String = ""
    @State private var showingTaskAssignment: Bool = false

    var body: some View {
        ZStack {
            if assignedTaskName.isEmpty {
                // First launch - assign a task
                TaskAssignmentView(onComplete: {
                    // Task assigned, view will update automatically
                })
            } else {
                // Main experience - creature habitat
                CreatureHabitatView()
            }
        }
        .animation(.easeInOut, value: assignedTaskName.isEmpty)
    }
}

#Preview {
    ContentView()
}
