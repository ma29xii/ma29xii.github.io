import SwiftData
import SwiftUI

/// Morgen-Regler auf Today. Baut seine Eingabe mit derselben Funktion wie das Blatt aus dem Plus-Menü
/// (`MorgenReglerDaten.eingabe`), öffnet dieses Blatt und zeigt dieselbe Zahl.
/// Vor 17 Uhr steht keine Zahl: Der Tag ist noch nicht gelaufen, die Belastung bis jetzt wäre zu klein.
struct MorningDialTile: View {
    @Environment(DataHub.self) private var hub
    @Query private var foods: [FoodEntry]
    @Query private var caffeine: [CaffeineEntry]
    @State private var ergebnis: MorgenReglerBerechnung.Ergebnis?
    @State private var showsSheet = false

    static let eveningHour = 17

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

    /// Text der Zeile je nach Tageszeit und Datenlage.
    nonisolated static func line(hour: Int, result: (wert: Int, von: Int, bis: Int, isEstimate: Bool)?) -> String {
        guard hour >= eveningHour else { return "Abends planen" }
        guard let result else { return "Wird berechnet" }
        if result.isEstimate { return "Grobe Schätzung: morgen etwa \(result.wert)" }
        return "Morgen etwa \(result.wert) (\(result.von) bis \(result.bis))"
    }

    var body: some View {
        let input = eingabe
        if let input {
            let hour = Calendar.forma.component(.hour, from: .now)
            let result = ergebnis.map { e -> (wert: Int, von: Int, bis: Int, isEstimate: Bool) in
                let p = e.modell.prognose(e.start)
                return (p.wert, p.von, p.bis, e.modell.istSchaetzung)
            }
            let text = Self.line(hour: hour, result: result)
            DashboardCard {
                Button { showsSheet = true } label: {
                    VStack(alignment: .leading, spacing: Space.s1) {
                        Label("Morgen-Regler", systemImage: "moon.stars")
                            .font(.formaCaptionStrong)
                            .foregroundStyle(Theme.textSecondary)
                        Text(text)
                            .font(.formaHeadline)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.formaCard)
                .cardPadding()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Morgen-Regler")
            .accessibilityValue(ergebnis == nil && hour >= Self.eveningHour ? "Prognose wird berechnet" : text)
            .accessibilityHint("Öffnet den Regler")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("today.morningdial")
            .task(id: "\(input.historie.count)-\(hour >= Self.eveningHour)") {
                guard hour >= Self.eveningHour else { return }
                ergebnis = await MorgenReglerBerechnung.laden(input)
            }
            .sheet(isPresented: $showsSheet) { MorgenReglerSheet() }
        }
    }
}
