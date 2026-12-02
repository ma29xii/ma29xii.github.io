import SwiftData
import SwiftUI

/// „Nur das Nächste“ auf Today: Schalter und Anbindung der Karte aus `Features/Plus/NextOnlyCard.swift` (Regeln dort).
enum TodayFocus {
    static let key = "forma.today.focus"
}

/// Liefert der Karte den Tageszustand aus den heutigen Einträgen und übernimmt den Start der Aktion.
struct TodayNextOnly: View {
    @Environment(AppState.self) private var app
    @Query private var weights: [FoodWeightEntry]
    @Query private var meals: [FoodEntry]
    @Query private var waters: [FoodWaterEntry]
    @Query private var sessions: [WorkoutSession]
    let bedtime: Date?
    let streakDays: Int

    init(bedtime: Date?, streakDays: Int) {
        self.bedtime = bedtime
        self.streakDays = streakDays
        let start = Calendar.forma.startOfDay(for: .now)
        _weights = Query(filter: #Predicate<FoodWeightEntry> { $0.date >= start })
        _meals = Query(filter: #Predicate<FoodEntry> { $0.date >= start })
        _waters = Query(filter: #Predicate<FoodWaterEntry> { $0.date >= start })
        _sessions = Query(filter: #Predicate<WorkoutSession> { $0.start >= start })
    }

    var body: some View {
        NextOnlyCard(
            day: NextActionRules.Day(
                hour: Calendar.forma.component(.hour, from: .now), hasWeight: !weights.isEmpty, hasMeal: !meals.isEmpty,
                waterMilliliters: waters.reduce(0) { $0 + $1.milliliters }, trainedToday: !sessions.isEmpty),
            bedtime: bedtime, streakDays: streakDays) { app.requestedAction = $0 }
    }
}
