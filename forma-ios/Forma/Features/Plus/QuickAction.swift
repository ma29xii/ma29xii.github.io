import SwiftUI

/// Schnellaktionen: Es gibt kein Plus-Menü mehr. Sie stehen im Kontextmenü der Coach-Pille, im „Jetzt“-Streifen auf Today
/// und in der Eingabe des Coach.
enum QuickAction: String, CaseIterable, Identifiable, Sendable {
    case track, plan, training, water, fasting, weight, mood, caffeine, breathe, sleepPlan
    /// Scanner direkt öffnen und Training sofort starten (auch für Siri und Steuerelemente).
    case scan, quickTraining
    /// Morgen-Regler: heute Abend Regler bewegen, sehen, wie erholt man morgen aufwacht.
    case morning

    var id: String { rawValue }
    var accessibilityID: String { "quick." + rawValue }

    /// Das Kontextmenü der Coach-Pille, in zwei Gruppen.
    static let foodGroup: [QuickAction] = [.scan, .track, .plan, .water, .fasting, .weight]
    static let bodyGroup: [QuickAction] = [.quickTraining, .training, .mood, .caffeine, .breathe, .sleepPlan, .morning]

    var title: String {
        switch self {
        case .track: "Nährwerte tracken"
        case .plan: "Essen planen"
        case .training: "Fitness"
        case .water: "Wasser"
        case .fasting: "Fasten"
        case .weight: "Gewicht"
        case .mood: "Stimmung"
        case .caffeine: "Koffein"
        case .breathe: "Atmen"
        case .sleepPlan: "Schlafplan"
        case .scan: "Essen scannen"
        case .quickTraining: "Training starten"
        case .morning: "Morgen planen"
        }
    }

    var systemImage: String {
        switch self {
        case .track: "fork.knife"
        case .plan: "calendar"
        case .training, .quickTraining: "dumbbell"
        case .water: "drop"
        case .fasting: "timer"
        case .weight: "scalemass"
        case .mood: "face.smiling"
        case .caffeine: "cup.and.saucer"
        case .breathe: "wind"
        case .sleepPlan: "bed.double"
        case .scan: "barcode.viewfinder"
        case .morning: "moon.stars"
        }
    }

    /// Kennfarbe der Kachel: etwas Farbe, ohne bunt zu werden.
    var tint: Color {
        switch self {
        case .track, .scan: Theme.younger
        case .plan: Theme.sleep
        case .training, .quickTraining: Theme.recoveryHigh
        case .water: Theme.strain
        case .fasting: Theme.warning
        case .weight: Theme.older
        case .mood: Theme.recoveryMid
        case .caffeine: Theme.warning
        case .breathe: Theme.strain
        case .sleepPlan, .morning: Theme.sleep
        }
    }
}

enum PlusLogic {
    /// Welche Routine als Nächstes dran ist: nie benutzte zuerst, sonst die am längsten nicht benutzte.
    /// Bei Gleichstand die frühere in der Liste. Ohne Routinen `nil`.
    static func nextRoutineIndex(lastUsed: [Date?]) -> Int? {
        lastUsed.indices.min { (lastUsed[$0] ?? .distantPast) < (lastUsed[$1] ?? .distantPast) }
    }
}
