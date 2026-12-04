import SwiftData
import SwiftUI

/// Einstieg „Morgen planen“ aus dem „+“-Menü: baut die Eingabe des Morgen-Reglers aus den App-Daten und zeigt ihn als Blatt.
/// Alkohol kommt aus den Essenseinträgen, spätes Koffein aus den Koffein-Einträgen, die echte Erholung aus dem Verlauf.
struct MorgenReglerSheet: View {
    @Environment(DataHub.self) private var hub
    @Environment(\.dismiss) private var dismiss
    @Query private var foods: [FoodEntry]
    @Query private var caffeine: [CaffeineEntry]

    init(now: Date = .now) {
        let start = Calendar.forma.date(byAdding: .day, value: -MorgenReglerDaten.maxPaare - 2, to: now) ?? now
        _foods = Query(filter: #Predicate<FoodEntry> { $0.date >= start && ($0.alcoholGrams ?? 0) > 0 })
        _caffeine = Query(filter: #Predicate<CaffeineEntry> { $0.date >= start })
    }

    private var eingabe: MorgenReglerEingabe? {
        MorgenReglerDaten.eingabe(tage: hub.longDays, isSample: hub.isSample,
                                  alkoholGrammProEintrag: foods.map { (date: $0.date, gramm: $0.alcoholGrams ?? 0) },
                                  koffein: caffeine.map { (date: $0.date, milligrams: $0.milligrams) })
    }

    /// Wie `MorgenReglerDaten.echteErholung` (die Rechnung liegt dort, damit Today dieselbe nutzt).
    static func echteErholung(_ days: [DayMetrics], calendar: Calendar = .forma) -> [Date: Double] {
        MorgenReglerDaten.echteErholung(days, calendar: calendar)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let eingabe {
                    MorgenReglerView(eingabe: eingabe)
                } else {
                    ContentUnavailableView("Noch keine Daten", systemImage: "moon.stars",
                                           description: Text(hub.isSample ? "Mit Beispieldaten gibt es keine Prognose."
                                                                          : "Sobald Schlaf und Erholung da sind, rechnet der Morgen-Regler."))
                }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .accessibilityIdentifier("morgenregler.sheet")
    }
}

extension CoachMemory {
    /// Ein Satz „So wird morgen“ für den Coach: Prognose der Erholung für morgen früh. Nur mit eigenen Daten
    /// (mindestens 7 Lernpaare), sonst gäbe es nur Richtwerte und keinen ehrlichen Satz. Alkohol und Koffein fehlen hier,
    /// darum zählt er nur Schlaf und Belastung.
    nonisolated static func tomorrowLine(days: [DayMetrics]) -> String? {
        guard let today = days.last else { return nil }
        let pairs = MorgenReglerDaten.paare(historie: days, alkoholGramm: [:], spaetKoffeinTage: [])
        let model = ReglerModell.lerne(pairs)
        guard model.anzahl >= 7 else { return nil }
        let start = MorgenReglerDaten.start(heute: today, historie: days, alkoholGramm: [:], spaetKoffeinTage: [])
        let forecast = model.prognose(start)
        return "So wird morgen: Erholung etwa \(forecast.wert) (80-%-Bereich \(forecast.von) bis \(forecast.bis)), geschätzt aus \(model.anzahl) Tagen, wenn du etwa \(Format.number(start.schlafStunden, decimals: 1)) Stunden schläfst. Eine Schätzung, keine Diagnose."
    }
}
