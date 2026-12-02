import Foundation

/// Abend-Landebahn: Schritte rückwärts von der Bettzeit (letzte Mahlzeit, Wind-down, Licht aus).
/// Reiner Rechenkern ohne Oberfläche; der Abstand der letzten Mahlzeit lernt aus Food-Log und Schlafqualität.
struct EveningLanding: Equatable, Sendable {
    enum Step: String, CaseIterable, Sendable {
        case lastMeal, windDown, lightsOut

        var title: String {
            switch self {
            case .lastMeal: "Letzte Mahlzeit"
            case .windDown: "Wind-down"
            case .lightsOut: "Licht aus"
            }
        }

        var systemImage: String {
            switch self {
            case .lastMeal: "fork.knife"
            case .windDown: "moon.stars"
            case .lightsOut: "lightbulb.slash"
            }
        }
    }

    struct Item: Equatable, Identifiable, Sendable {
        let step: Step
        let time: Date
        var id: Step { step }
    }

    /// Eine Nacht: Abstand zwischen letzter Mahlzeit und Bettzeit und der Schlafwert danach.
    struct Sample: Equatable, Sendable {
        let lead: TimeInterval
        let sleepScore: Int
    }

    static let defaultMealLead: TimeInterval = 3 * 3600
    static let mealLeadRange: ClosedRange<TimeInterval> = (2 * 3600)...(4 * 3600)
    static let windDownLead: TimeInterval = 45 * 60
    static let minimumSamples = 5
    static let mealLeadKey = "forma.sleep.mealLeadMinutes"

    let items: [Item]

    init(bed: Date, mealLead: TimeInterval = EveningLanding.defaultMealLead) {
        let lead = Self.mealLeadRange.contains(mealLead) ? mealLead : Self.defaultMealLead
        items = [Item(step: .lastMeal, time: bed.addingTimeInterval(-lead)),
                 Item(step: .windDown, time: bed.addingTimeInterval(-Self.windDownLead)),
                 Item(step: .lightsOut, time: bed)]
    }

    func time(of step: Step) -> Date? { items.first { $0.step == step }?.time }

    /// Mittel der Abstände aus der besseren Hälfte der Nächte, auf 15 Minuten gerundet und begrenzt.
    /// Unter fünf Nächten gilt der Standard von drei Stunden.
    static func learnedMealLead(from samples: [Sample]) -> TimeInterval {
        let valid = samples.filter { $0.sleepScore > 0 && $0.lead.isFinite && $0.lead > 0 }
        guard valid.count >= minimumSamples else { return defaultMealLead }
        let best = valid.sorted { $0.sleepScore > $1.sleepScore }.prefix((valid.count + 1) / 2)
        let mean = best.reduce(0) { $0 + $1.lead } / Double(best.count)
        let rounded = (mean / 900).rounded() * 900
        return min(mealLeadRange.upperBound, max(mealLeadRange.lowerBound, rounded))
    }

    /// Je Nacht die letzte Mahlzeit im Fenster von acht Stunden vor der Bettzeit; Mahlzeiten nach dem Zubettgehen zählen nicht.
    static func samples(meals: [Date], nights: [(bed: Date, score: Int)]) -> [Sample] {
        nights.compactMap { night in
            guard night.score > 0 else { return nil }
            let window = night.bed.addingTimeInterval(-8 * 3600)...night.bed
            guard let last = meals.filter(window.contains).max() else { return nil }
            return Sample(lead: night.bed.timeIntervalSince(last), sleepScore: night.score)
        }
    }
}
