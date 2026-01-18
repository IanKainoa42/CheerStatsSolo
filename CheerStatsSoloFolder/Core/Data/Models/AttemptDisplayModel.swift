import Foundation

/// A lightweight model for displaying attempts in the UI without holding Managed Objects on non-view threads
struct AttemptDisplayModel: Identifiable {
    let id: UUID
    let date: Date
    let outcome: String
    let notes: String?
}
