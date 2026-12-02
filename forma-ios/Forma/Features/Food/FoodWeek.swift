import Foundation

/// Die sieben Tage bis einschließlich `day`, je mit der Summe der erfassten kcal.
enum FoodWeek {
    struct Day: Identifiable, Equatable, Sendable {
        let date: Date
        let kcal: Double
        var id: Date { date }
    }

    static func days(endingAt day: Date, entries: [(date: Date, kcal: Double?)], calendar: Calendar = .forma) -> [Day] {
        let end = calendar.startOfDay(for: day)
        return (0..<7).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: end) else { return nil }
            let sum = entries.filter { calendar.isDate($0.date, inSameDayAs: date) }
                .reduce(0) { $0 + ($1.kcal.flatMap { $0.isFinite ? $0 : nil } ?? 0) }
            return Day(date: date, kcal: sum)
        }
    }
}
