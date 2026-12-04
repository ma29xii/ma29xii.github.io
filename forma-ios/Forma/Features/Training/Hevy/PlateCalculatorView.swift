import SwiftUI

/// Scheibenrechner mit wählbarer Stange und Hinweis auf das nächste ladbare Gewicht.
enum PlateCalculator {
    static let bars: [Double] = [20, 15, 10]

    /// Das nächste Gesamtgewicht (±10 kg in 0,25-kg-Schritten), das mit den Standardscheiben aufgeht; nil, wenn keins.
    static func nearestLoadable(total: Double, bar: Double) -> Double? {
        guard total.isFinite, total >= bar else { return nil }
        for step in 0...40 {
            let delta = Double(step) * 0.25
            for candidate in [total - delta, total + delta] where candidate >= bar {
                if PlateMath.perSide(total: candidate, bar: bar) != nil { return candidate }
            }
        }
        return nil
    }
}

struct PlateCalculatorView: View {
    @State private var totalText: String
    @State private var bar = 20.0

    /// `total` in kg, z. B. das Gewicht des aktuellen Satzes.
    init(total: Double = 100) { _totalText = State(initialValue: SetEntryParsing.text(total)) }

    private var total: Double { SetEntryParsing.number(totalText) ?? 0 }
    private var plates: [Double]? { PlateMath.perSide(total: total, bar: bar) }

    var body: some View {
        Form {
            Section {
                TextField("Gesamtgewicht", text: $totalText).keyboardType(.decimalPad).frame(minHeight: 44)
                Picker("Stange", selection: $bar) {
                    ForEach(PlateCalculator.bars, id: \.self) { Text("\(Int($0)) kg").tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(minHeight: 44)
            }
            Section("Pro Seite") {
                if let plates {
                    Text(plates.isEmpty ? "Nur die Stange" : plates.map { SetEntryParsing.text($0) }.joined(separator: " · "))
                        .font(.formaValue)
                        .accessibilityLabel("Pro Seite: " + (plates.isEmpty ? "nur die Stange" : plates.map { SetEntryParsing.text($0) + " Kilo" }.joined(separator: ", ")))
                } else if let near = PlateCalculator.nearestLoadable(total: total, bar: bar) {
                    Text("Nächstes: \(SetEntryParsing.text(near)) kg").foregroundStyle(Theme.textSecondary)
                } else {
                    Text("Unter der Stange").foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .navigationTitle("Scheiben")
    }
}
