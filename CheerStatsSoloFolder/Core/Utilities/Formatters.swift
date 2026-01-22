import Foundation

struct Formatters {
    static let relativeDateTimeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    static let calendar: Calendar = {
        return Calendar.current
    }()
}
