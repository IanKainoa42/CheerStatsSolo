import CoreData
import SwiftUI

// MARK: - Attempt Edit Sheet

/// Sheet for viewing, deleting, and reclassifying attempts of a specific outcome type
struct AttemptEditSheet: View {
    @ObservedObject var skill: Skill
    let outcomeFilter: String

    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    @State private var showingReclassifyPicker = false
    @State private var attemptToReclassify: Attempt?
    @State private var showingDeleteConfirmation = false
    @State private var attemptToDelete: Attempt?

    private var filteredAttempts: [Attempt] {
        guard let attempts = skill.attempts?.allObjects as? [Attempt] else { return [] }
        return
            attempts
            .filter { $0.outcome == outcomeFilter }
            .sorted { ($0.date ?? Date.distantPast) > ($1.date ?? Date.distantPast) }
    }

    private let outcomeOptions = ["Hit", "Bobble", "No-Throw", "Athlete Fall", "Building Fall"]

    var body: some View {
        NavigationView {
            ZStack {
                // Dark background
                Color(red: 0.1, green: 0.1, blue: 0.12)
                    .ignoresSafeArea()

                if filteredAttempts.isEmpty {
                    emptyState
                } else {
                    attemptsList
                }
            }
            .navigationTitle("\(outcomeFilter)s")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundColor(.yellow)
                }
            }
            .confirmationDialog(
                "Delete this attempt?",
                isPresented: $showingDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let attempt = attemptToDelete {
                        deleteAttempt(attempt)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This action cannot be undone.")
            }
            .sheet(isPresented: $showingReclassifyPicker) {
                reclassifyPicker
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: outcomeIcon(for: outcomeFilter))
                .font(.system(size: 60))
                .foregroundColor(.gray.opacity(0.5))

            Text("No \(outcomeFilter)s")
                .font(.title2)
                .foregroundColor(.gray)

            Text("Great job keeping this stat low!")
                .font(.subheadline)
                .foregroundColor(.gray.opacity(0.7))
        }
    }

    // MARK: - Attempts List

    private var attemptsList: some View {
        List {
            ForEach(filteredAttempts) { attempt in
                attemptRow(attempt)
                    .listRowBackground(Color.white.opacity(0.05))
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            attemptToDelete = attempt
                            showingDeleteConfirmation = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }

                        Button {
                            attemptToReclassify = attempt
                            showingReclassifyPicker = true
                        } label: {
                            Label("Reclassify", systemImage: "arrow.triangle.swap")
                        }
                        .tint(.blue)
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func attemptRow(_ attempt: Attempt) -> some View {
        HStack {
            // Outcome icon
            Image(systemName: outcomeIcon(for: attempt.outcome ?? ""))
                .font(.title2)
                .foregroundColor(outcomeColor(for: attempt.outcome ?? ""))
                .frame(width: 40)

            VStack(alignment: .leading, spacing: 4) {
                // Date
                Text(attempt.date ?? Date(), style: .date)
                    .font(.subheadline)
                    .foregroundColor(.white)

                // Time
                Text(attempt.date ?? Date(), style: .time)
                    .font(.caption)
                    .foregroundColor(.gray)

                // Notes (if any)
                if let notes = attempt.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundColor(.gray.opacity(0.8))
                        .lineLimit(1)
                }
            }

            Spacer()

            // Swipe hint
            Image(systemName: "chevron.left")
                .font(.caption)
                .foregroundColor(.gray.opacity(0.4))
        }
        .padding(.vertical, 4)
    }

    // MARK: - Reclassify Picker

    private var reclassifyPicker: some View {
        NavigationView {
            ZStack {
                Color(red: 0.1, green: 0.1, blue: 0.12)
                    .ignoresSafeArea()

                List {
                    ForEach(outcomeOptions.filter { $0 != outcomeFilter }, id: \.self) { outcome in
                        Button {
                            if let attempt = attemptToReclassify {
                                reclassifyAttempt(attempt, to: outcome)
                            }
                            showingReclassifyPicker = false
                        } label: {
                            HStack {
                                Image(systemName: outcomeIcon(for: outcome))
                                    .foregroundColor(outcomeColor(for: outcome))
                                    .frame(width: 30)

                                Text(outcome)
                                    .foregroundColor(.white)

                                Spacer()
                            }
                        }
                        .listRowBackground(Color.white.opacity(0.05))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Reclassify To")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        showingReclassifyPicker = false
                    }
                    .foregroundColor(.gray)
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Actions

    private func deleteAttempt(_ attempt: Attempt) {
        // Update streak if deleting a hit
        if attempt.outcome == "Hit" && skill.currentStreak > 0 {
            // Recalculate streak from remaining attempts
            recalculateStreak()
        }

        viewContext.delete(attempt)

        do {
            try viewContext.save()
        } catch {
            print("Error deleting attempt: \(error)")
        }
    }

    private func reclassifyAttempt(_ attempt: Attempt, to newOutcome: String) {
        let oldOutcome = attempt.outcome
        attempt.outcome = newOutcome

        // Update streaks if changing to/from Hit
        if oldOutcome == "Hit" || newOutcome == "Hit" {
            recalculateStreak()
        }

        do {
            try viewContext.save()
        } catch {
            print("Error reclassifying attempt: \(error)")
        }
    }

    private func recalculateStreak() {
        guard let attempts = skill.attempts?.allObjects as? [Attempt] else {
            skill.currentStreak = 0
            return
        }

        // Sort by date descending (most recent first)
        let sorted = attempts.sorted {
            ($0.date ?? Date.distantPast) > ($1.date ?? Date.distantPast)
        }

        // Count consecutive hits from most recent
        var streak: Int16 = 0
        for attempt in sorted {
            if attempt.outcome == "Hit" {
                streak += 1
            } else if attempt.outcome != "No-Throw" {
                // Falls and bobbles break the streak
                break
            }
            // No-Throws don't break streak, just skip
        }

        skill.currentStreak = streak
        if streak > skill.bestStreak {
            skill.bestStreak = streak
        }
    }

    // MARK: - Helpers

    private func outcomeIcon(for outcome: String) -> String {
        switch outcome {
        case "Hit": return "checkmark.circle.fill"
        case "Bobble": return "exclamationmark.triangle.fill"
        case "No-Throw": return "nosign"
        case "Athlete Fall": return "figure.fall"
        case "Building Fall": return "building.2.fill"
        default: return "questionmark.circle"
        }
    }

    private func outcomeColor(for outcome: String) -> Color {
        switch outcome {
        case "Hit": return .green
        case "Bobble": return .yellow
        case "No-Throw": return .gray
        case "Athlete Fall": return .orange
        case "Building Fall": return .red
        default: return .gray
        }
    }
}
