import SwiftData
import SwiftUI

/// Was jetzt naheliegt, aus Uhrzeit und Tageszustand statt aus einem festen Raster. Reine Regeln, damit sie testbar sind.
enum NextActionRules {
    struct Day: Equatable {
        var hour: Int
        var hasWeight = false
        var hasMeal = false
        var waterMilliliters = 0.0
        var trainedToday = false
    }

    static let maxActions = 3
    static let waterGoalForNudge = 1000.0

    /// Höchstens drei Aktionen, wichtigste zuerst.
    static func actions(for day: Day) -> [QuickAction] {
        var result: [QuickAction] = []
        if (5..<11).contains(day.hour), !day.hasWeight { result.append(.weight) }
        if day.hour >= 11, !day.hasMeal { result.append(.track) }
        if day.trainedToday, day.hasMeal || day.hour >= 14 { result.append(.track) }
        if (10..<20).contains(day.hour), day.waterMilliliters < waterGoalForNudge { result.append(.water) }
        if day.hour >= 21 || day.hour < 4 { result.append(.breathe) }
        var seen = Set<QuickAction>()
        return result.filter { seen.insert($0).inserted }.prefix(maxActions).map { $0 }
    }

    /// Kurzer Text für den Chip. Weicht vom Menütitel ab, wenn die Lage mehr sagt.
    static func title(for action: QuickAction, day: Day) -> String {
        switch action {
        case .weight: "Gewicht wiegen"
        case .track: day.trainedToday && day.hasMeal ? "Eiweiß nach dem Training" : "Essen eintragen"
        case .water: "Wasser trinken"
        case .breathe: "Zur Ruhe kommen"
        default: action.title
        }
    }
}

/// Der „Jetzt“-Streifen auf Today: bis zu drei Glas-Chips, horizontal wischbar. Ohne passende Aktion bleibt er weg.
struct NextActionStrip: View {
    @Environment(AppState.self) private var app
    @Query private var weights: [FoodWeightEntry]
    @Query private var meals: [FoodEntry]
    @Query private var waters: [FoodWaterEntry]
    @Query private var sessions: [WorkoutSession]

    init() {
        let start = Calendar.forma.startOfDay(for: .now)
        _weights = Query(filter: #Predicate<FoodWeightEntry> { $0.date >= start })
        _meals = Query(filter: #Predicate<FoodEntry> { $0.date >= start })
        _waters = Query(filter: #Predicate<FoodWaterEntry> { $0.date >= start })
        _sessions = Query(filter: #Predicate<WorkoutSession> { $0.start >= start })
    }

    private var day: NextActionRules.Day {
        NextActionRules.Day(
            hour: Calendar.forma.component(.hour, from: .now), hasWeight: !weights.isEmpty, hasMeal: !meals.isEmpty,
            waterMilliliters: waters.reduce(0) { $0 + $1.milliliters }, trainedToday: !sessions.isEmpty)
    }

    var body: some View {
        let day = day
        let actions = NextActionRules.actions(for: day)
        if !actions.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                FormaGlassGroup(spacing: Space.s2) {
                    HStack(spacing: Space.s2) {
                        ForEach(actions) { action in
                            Button { app.requestedAction = action } label: {
                                Label(NextActionRules.title(for: action, day: day), systemImage: action.systemImage)
                                    .font(.formaCaptionStrong)
                                    .foregroundStyle(Theme.textPrimary)
                                    .padding(.horizontal, Space.s4)
                                    .frame(minHeight: 44)
                                    .formaGlass(in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("now." + action.rawValue)
                        }
                    }
                    .padding(.horizontal, Space.page)
                }
            }
            // Bis zum Rand scrollen, obwohl der Inhalt links eingerückt ist.
            .padding(.horizontal, -Space.page)
            .formaHaptic(.selection, trigger: app.requestedAction)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Jetzt")
        }
    }
}
