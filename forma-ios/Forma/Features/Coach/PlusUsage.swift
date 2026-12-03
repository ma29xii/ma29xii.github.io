import Foundation

/// Zählt, welche Schnellaktionen im „+“ benutzt werden (auch die aus dem Langdruck der Coach-Pille). Das Menü zeigt
/// immer 4 bis 5 Einträge: zuerst die benutzten, häufigste vorn, den Rest füllen die Vorschläge der Stunde auf.
enum PlusUsage {
    static let key = "forma.plus.usage"
    /// So viele Einträge zeigt das Menü, auch bei wenig oder keiner Nutzung.
    static let shownCount = 5
    /// Höchstens so viele davon sind benutzte; mindestens einer bleibt für einen Vorschlag.
    static let maxUsed = 4
    /// Ab so vielen Zählern in Summe werden alle halbiert, damit neue Gewohnheiten alte ablösen.
    static let decayThreshold = 200

    static func counts(defaults: UserDefaults = .standard) -> [String: Int] {
        (defaults.dictionary(forKey: key) as? [String: Int]) ?? [:]
    }

    static func record(_ action: QuickAction, defaults: UserDefaults = .standard) {
        defaults.set(recorded(action, in: counts(defaults: defaults)), forKey: key)
    }

    /// Rein, testbar: erhöht den Zähler und halbiert bei Bedarf alles.
    nonisolated static func recorded(_ action: QuickAction, in counts: [String: Int]) -> [String: Int] {
        var next = counts
        next[action.rawValue, default: 0] += 1
        if next.values.reduce(0, +) > decayThreshold { next = next.mapValues { $0 / 2 }.filter { $0.value > 0 } }
        return next
    }

    /// Benutzte Aktionen (höchstens `maxUsed`, häufigste zuerst), danach Vorschläge ohne Doppelte, zusammen `shownCount`.
    nonisolated static func shown(counts: [String: Int], fallback: [QuickAction]) -> [QuickAction] {
        let order = QuickAction.allCases
        let used = order.filter { (counts[$0.rawValue] ?? 0) > 0 }
            .sorted { (counts[$0.rawValue] ?? 0, -(order.firstIndex(of: $0) ?? 0)) > (counts[$1.rawValue] ?? 0, -(order.firstIndex(of: $1) ?? 0)) }
            .prefix(maxUsed)
        var result = Array(used)
        for action in fallback + order where result.count < shownCount && !result.contains(action) {
            result.append(action)
        }
        return result
    }

    /// Alles, was das Menü nicht direkt zeigt; steht hinter „Mehr“.
    nonisolated static func rest(excluding shown: [QuickAction]) -> [QuickAction] {
        (QuickAction.foodGroup + QuickAction.bodyGroup).filter { $0 != .training && !shown.contains($0) }
    }
}
