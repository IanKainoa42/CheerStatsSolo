import Foundation

/// Result of streak calculation for a skill
struct StreakResult {
    /// Current active streak length (days with at least one Hit)
    let currentStreak: Int
    
    /// Longest streak ever achieved
    let bestStreak: Int
    
    /// The last day (start of day) that had a positive log (Hit)
    let lastActiveDay: Date?
    
    /// All streak periods found (for potential future use)
    let allStreaks: [StreakPeriod]
}

/// Represents a continuous streak period
struct StreakPeriod {
    let startDate: Date
    let endDate: Date
    let length: Int // in days
}

