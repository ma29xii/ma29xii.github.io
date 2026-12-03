import Foundation

/// Messgrößen, für die du den Vorrang der Quelle einzeln wählst.
enum MetricGroup: String, CaseIterable, Codable, Identifiable, Sendable {
    case sleep, heart, activity, body

    var id: String { rawValue }
    var title: String {
        switch self {
        case .sleep: "Schlaf"
        case .heart: "Herz und Atmung"
        case .activity: "Aktivität und Training"
        case .body: "Körper"
        }
    }
}

/// Vorrang je Messgröße: Standard ist Google Health; Apple Health liefert dann nur, was fehlt.
enum SourcePriority {
    static let key = "forma.sources.appleFirst"

    static func load(_ defaults: UserDefaults = .standard) -> Set<MetricGroup> {
        Set((defaults.stringArray(forKey: key) ?? []).compactMap(MetricGroup.init(rawValue:)))
    }

    static func save(_ groups: Set<MetricGroup>, _ defaults: UserDefaults = .standard) {
        defaults.set(groups.map(\.rawValue).sorted(), forKey: key)
    }
}
