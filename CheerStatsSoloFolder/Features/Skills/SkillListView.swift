import CoreData
import SwiftUI

struct SkillListView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State private var searchText = ""
    @State private var showingCreateSkill = false
    @State private var showingUndo = false
    @State private var lastLoggedSkill: Skill?
    @State private var lastLoggedAttempt: Attempt?

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Undo banner
                if showingUndo, let skill = lastLoggedSkill {
                    QuickLogUndoView(
                        skillName: skill.name ?? "Skill",
                        onUndo: {
                            undoLastLog()
                        },
                        onDismiss: {
                            withAnimation {
                                showingUndo = false
                            }
                        }
                    )
                    .transition(.move(edge: .top))
                }

                // Skills list or empty state
                SkillListContent(searchText: searchText) { skill in
                    // Quick log on tap
                    quickLogHit(for: skill)
                } onLongPress: { skill in
                    // Show quick actions menu
                    showQuickActions(for: skill)
                }
                .searchable(text: $searchText, prompt: "Search skills")
            }
            .navigationTitle("Skills")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        showingCreateSkill = true
                    }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingCreateSkill) {
                CreateSkillView()
            }
        }
    }

    private func quickLogHit(for skill: Skill) {
        let repository = AttemptRepository(context: viewContext)

        // Haptic feedback
        let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
        impactFeedback.impactOccurred()

        // Log the attempt
        if let attempt = repository.logAttempt(
            for: skill,
            outcome: "Hit",
            date: Date(),
            notes: nil,
            source: "quick",
            countDelta: 1
        ) {
            lastLoggedSkill = skill
            lastLoggedAttempt = attempt

            // Show undo banner
            withAnimation {
                showingUndo = true
            }
        }
    }

    private func undoLastLog() {
        guard let attempt = lastLoggedAttempt else { return }

        // Delete the attempt and reverse the stats
        if let skill = attempt.skill {
            skill.totalAttempts -= 1
            if attempt.outcome == "Hit" {
                skill.totalHits -= 1
                skill.currentStreak = max(0, skill.currentStreak - 1)
            }
        }
        viewContext.delete(attempt)
        try? viewContext.save()

        lastLoggedAttempt = nil
        lastLoggedSkill = nil
    }

    private func showQuickActions(for skill: Skill) {
        // TODO: Show action sheet with options:
        // - +1 Hit
        // - +1 Bobble
        // - Remove Last
        // - Add Note
        // - View History
        // For now, just log a hit
        quickLogHit(for: skill)
    }
}

struct SkillListContent: View {
    @FetchRequest var skills: FetchedResults<Skill>
    let onTap: (Skill) -> Void
    let onLongPress: (Skill) -> Void

    @Environment(\.managedObjectContext) private var viewContext

    init(
        searchText: String, onTap: @escaping (Skill) -> Void, onLongPress: @escaping (Skill) -> Void
    ) {
        let predicate =
            searchText.isEmpty
            ? nil
            : NSPredicate(format: "name CONTAINS[cd] %@", searchText)

        let request = NSFetchRequest<Skill>(entityName: "Skill")
        request.sortDescriptors = [
            NSSortDescriptor(keyPath: \Skill.isPinned, ascending: false),
            NSSortDescriptor(keyPath: \Skill.lastActiveDay, ascending: false),
            NSSortDescriptor(keyPath: \Skill.name, ascending: true),
        ]
        request.predicate = predicate
        request.fetchBatchSize = 20

        _skills = FetchRequest(fetchRequest: request, animation: .default)

        self.onTap = onTap
        self.onLongPress = onLongPress
    }

    var body: some View {
        if skills.isEmpty {
            EmptySkillsView()
        } else {
            List {
                ForEach(skills) { skill in
                    SkillRowView(
                        skill: skill,
                        onTap: { onTap(skill) },
                        onLongPress: { onLongPress(skill) }
                    )
                }
            }
        }
    }
}

struct SkillRowView: View {
    @ObservedObject var skill: Skill
    let onTap: () -> Void
    let onLongPress: () -> Void

    @Environment(\.managedObjectContext) private var viewContext
    @State private var todayCount: Int = 0
    @State private var lastLoggedTime: Date?

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Emoji or default icon
                if let emoji = skill.emoji, !emoji.isEmpty {
                    Text(emoji)
                        .font(.system(size: 32))
                } else {
                    Image(systemName: "figure.run")
                        .font(.system(size: 24))
                        .foregroundColor(colorFromString(skill.color))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(skill.name ?? "Unknown")
                        .font(.headline)
                        .foregroundColor(.primary)

                    HStack(spacing: 8) {
                        // Today's count
                        if todayCount > 0 {
                            Label("\(todayCount) today", systemImage: "calendar")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        // Last logged time
                        if let lastTime = lastLoggedTime {
                            Text(relativeTimeString(from: lastTime))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Spacer()

                // Streak indicator
                if skill.currentStreak > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .foregroundColor(.orange)
                        Text("\(skill.currentStreak)")
                            .font(.subheadline)
                            .bold()
                            .foregroundColor(.orange)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(PlainButtonStyle())
        .onLongPressGesture {
            onLongPress()
        }
        .onAppear {
            updateStats()
        }
        .onChange(of: skill.objectID) { _, _ in
            updateStats()
        }
    }

    private func updateStats() {
        // OPTIMIZATION: Use cached `lastActiveDay` from Skill entity to avoid a fetch.
        // We only fetch today's count if the last activity was actually today.

        lastLoggedTime = skill.lastActiveDay

        guard let lastDate = skill.lastActiveDay, Calendar.current.isDateInToday(lastDate) else {
            todayCount = 0
            return
        }

        // Perform fetch on background thread to prevent scrolling hitches
        let objectID = skill.objectID
        // Use the shared background context to avoid overhead of creating new contexts
        PersistenceController.shared.backgroundReadContext.perform {
            let context = PersistenceController.shared.backgroundReadContext
            let repository = AttemptRepository(context: context)

            // We must fetch the skill in the background context
            guard let backgroundSkill = try? context.existingObject(with: objectID) as? Skill else {
                return
            }

            let count = repository.getTodayAttemptCount(for: backgroundSkill)

            DispatchQueue.main.async {
                self.todayCount = count
            }
        }
    }

    private func colorFromString(_ colorString: String?) -> Color {
        guard let colorString = colorString else { return .blue }
        switch colorString.lowercased() {
        case "blue": return .blue
        case "green": return .green
        case "orange": return .orange
        case "purple": return .purple
        case "pink": return .pink
        case "red": return .red
        case "yellow": return .yellow
        case "cyan": return .cyan
        default: return .blue
        }
    }

    private func relativeTimeString(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

struct EmptySkillsView: View {
    @State private var showingCreateSkill = false

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "figure.run")
                .font(.system(size: 60))
                .foregroundColor(.secondary)

            Text("No Skills Yet")
                .font(.title2)
                .bold()

            Text("Create your first skill to start tracking your progress!")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Button(action: {
                showingCreateSkill = true
            }) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("Create Your First Skill")
                }
                .font(.headline)
                .foregroundColor(.white)
                .padding()
                .background(Color.blue)
                .cornerRadius(12)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showingCreateSkill) {
            CreateSkillView()
        }
    }
}

// Keep existing SkillDetailView and related views
struct SkillDetailView: View {
    @ObservedObject var skill: Skill
    @Environment(\.managedObjectContext) private var viewContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header Stats
                HStack {
                    StatCard(
                        title: "Current Streak", value: "\(skill.currentStreak)",
                        icon: "flame.fill", color: .orange)
                    StatCard(
                        title: "Best Streak", value: "\(skill.bestStreak)", icon: "trophy.fill",
                        color: .yellow)
                }
                .padding(.horizontal)

                // History List (grouped by day)
                Text("History")
                    .font(.headline)
                    .padding(.horizontal)

                SkillHistoryList(skill: skill)
            }
        }
        .navigationTitle(skill.name ?? "Skill Details")
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack {
            Image(systemName: icon)
                .font(.title)
                .foregroundColor(color)
            Text(value)
                .font(.largeTitle)
                .bold()
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(12)
    }
}

/// A lightweight model for displaying attempts in the UI without holding Managed Objects on non-view threads
struct AttemptDisplayModel: Identifiable {
    let id: UUID
    let date: Date
    let outcome: String
    let notes: String?
}

struct SkillHistoryList: View {
    @ObservedObject var skill: Skill
    @Environment(\.managedObjectContext) private var viewContext

    // Updated to use the display model
    @State private var groupedAttempts: [Date: [AttemptDisplayModel]] = [:]
    @State private var sortedDays: [Date] = []

    var body: some View {
        LazyVStack {
            ForEach(sortedDays, id: \.self) { day in
                VStack(alignment: .leading, spacing: 8) {
                    Text(day, style: .date)
                        .font(.headline)
                        .padding(.horizontal)

                    if let attempts = groupedAttempts[day] {
                        ForEach(attempts) { attempt in
                            HStack {
                                Text(attempt.date, style: .time)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(attempt.outcome)
                                    .bold()
                                    .foregroundColor(outcomeColor(attempt.outcome))
                                if let notes = attempt.notes, !notes.isEmpty {
                                    Image(systemName: "note.text")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }
                            .padding()
                            .background(Color.white)
                            .cornerRadius(8)
                            .shadow(radius: 1)
                            .padding(.horizontal)
                        }
                    }
                }
            }
        }
        .onAppear {
            loadHistory()
        }
    }

    private func loadHistory() {
        let objectID = skill.objectID

        // Perform fetch asynchronously on the background context to avoid blocking the main thread
        PersistenceController.shared.backgroundReadContext.perform {
            let context = PersistenceController.shared.backgroundReadContext
            let repository = AttemptRepository(context: context)

            // We must fetch the skill in the background context
            guard let backgroundSkill = try? context.existingObject(with: objectID) as? Skill else {
                return
            }

            // OPTIMIZATION: Limit to recent 500 attempts to prevent hanging on detail view while preserving reasonable history
            // Fetch attempts (these are managed objects in background context)
            let attemptsDict = repository.getAttemptsGroupedByDay(for: backgroundSkill, limit: 500)

            // Map to display models (thread-safe structs)
            var mappedGroups: [Date: [AttemptDisplayModel]] = [:]

            for (date, attempts) in attemptsDict {
                mappedGroups[date] = attempts.map { attempt in
                    AttemptDisplayModel(
                        id: attempt.id ?? UUID(),
                        date: attempt.date ?? Date(),
                        outcome: attempt.outcome ?? "-",
                        notes: attempt.notes
                    )
                }
            }

            // OPTIMIZATION: Sort keys on background thread to prevent blocking main thread
            let sortedKeys = mappedGroups.keys.sorted(by: >)

            // Update UI on main thread
            DispatchQueue.main.async {
                self.groupedAttempts = mappedGroups
                self.sortedDays = sortedKeys
            }
        }
    }

    func outcomeColor(_ outcome: String?) -> Color {
        switch outcome {
        case "Hit": return .green
        case "Bobble": return .yellow
        case "Athlete Fall", "Building Fall": return .red
        default: return .gray
        }
    }
}
