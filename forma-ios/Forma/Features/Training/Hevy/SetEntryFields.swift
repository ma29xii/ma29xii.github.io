import SwiftUI

/// Reihenfolge der Felder in der Satz-Eingabe; „Weiter“ springt zum nächsten, das letzte Feld heißt „Fertig“.
enum SetEntryField: CaseIterable, Hashable, Sendable {
    case weight, reps, rir

    var next: SetEntryField? {
        let all = Self.allCases
        guard let i = all.firstIndex(of: self), i + 1 < all.count else { return nil }
        return all[i + 1]
    }
}

/// Zahlen aus Texteingaben, auch mit Komma („72,5“).
enum SetEntryParsing {
    static func number(_ text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(t), v.isFinite, v >= 0 else { return nil }
        return v
    }

    static func text(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value).replacingOccurrences(of: ".", with: ",")
    }
}

/// Gewicht, Wiederholungen und Reserve mit „Weiter“-Taste über der Tastatur (Hevy-Lücke aus den Rezensionen).
struct SetEntryFields: View {
    @Binding var weight: Double
    @Binding var reps: Int
    @Binding var rir: Int?
    var onDone: () -> Void = {}

    @FocusState private var focus: SetEntryField?
    @State private var weightText = ""
    @State private var repsText = ""
    @State private var rirText = ""

    var body: some View {
        HStack(spacing: 12) {
            field("Gewicht", text: $weightText, field: .weight, pad: .decimalPad)
            field("Wdh.", text: $repsText, field: .reps, pad: .numberPad)
            field("RIR", text: $rirText, field: .rir, pad: .numberPad)
        }
        .onAppear {
            weightText = SetEntryParsing.text(weight)
            repsText = reps > 0 ? "\(reps)" : ""
            rirText = rir.map(String.init) ?? ""
        }
        .onChange(of: weightText) { _, t in if let v = SetEntryParsing.number(t), abs(v - weight) > 0.0001 { weight = v } }
        .onChange(of: repsText) { _, t in if let v = Int(t), max(0, v) != reps { reps = max(0, v) } }
        .onChange(of: rirText) { _, t in let v = Int(t).map { max(0, min(9, $0)) }; if v != rir { rir = v } }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(focus?.next == nil ? "Fertig" : "Weiter") {
                    if let next = focus?.next { focus = next } else { focus = nil; onDone() }
                }
                .frame(minWidth: 44, minHeight: 44)
            }
        }
    }

    private func field(_ title: String, text: Binding<String>, field: SetEntryField, pad: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.formaCaption).foregroundStyle(Theme.textSecondary)
            TextField(title, text: text)
                .keyboardType(pad)
                .focused($focus, equals: field)
                .multilineTextAlignment(.leading)
                .frame(minHeight: 44)
                .accessibilityLabel(title)
        }
    }
}
