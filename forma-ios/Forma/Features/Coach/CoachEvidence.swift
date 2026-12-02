import SwiftUI

/// Der Beleg zu einer Antwort: genau die Tageswerte, auf die sie sich stützt (dieselben, die der Dialog vor dem Senden nennt).
enum CoachEvidence {
    struct Line: Equatable, Identifiable {
        let name: String
        let value: String
        var id: String { name }
    }

    /// Zerlegt die Zeilen „Feld: Wert“ der Tageswerte. Zeilen ohne Doppelpunkt fallen weg.
    static func lines(from summary: String) -> [Line] {
        summary.split(whereSeparator: \.isNewline).compactMap { line in
            guard let separator = line.firstIndex(of: ":") else { return nil }
            let name = line[..<separator].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
            return name.isEmpty || value.isEmpty ? nil : Line(name: name, value: value)
        }
    }
}

/// „Beleg“-Chip unter einer Antwort. Antippen zeigt die Rohwerte; nichts davon ist erfunden.
struct CoachEvidenceChip: View {
    let lines: [CoachEvidence.Line]
    @State private var open = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Button { open.toggle() } label: {
                Label("Beleg", systemImage: open ? "doc.text.fill" : "doc.text")
                    .font(.formaCaptionStrong)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, Space.s3)
                    .frame(minHeight: 44)
                    .formaGlass(in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.evidence")
            .accessibilityValue(open ? "geöffnet" : "geschlossen")
            if open {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(lines) { line in
                        HStack(alignment: .firstTextBaseline) {
                            Text(line.name).foregroundStyle(Theme.textSecondary)
                            Spacer(minLength: Space.s3)
                            Text(line.value).foregroundStyle(Theme.textPrimary).multilineTextAlignment(.trailing)
                        }
                        .font(.formaCaption)
                    }
                }
                .padding(Space.s3)
                .formaCard(padded: false)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .topLeading)))
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: open)
    }
}
