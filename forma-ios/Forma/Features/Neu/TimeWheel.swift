import SwiftUI

/// „Zeitrad“: Glas-Drehrad, auf dem ein ganzer Tag (24 h) einen Kreis füllt. Oben = 00:00, rechts = 06:00.
/// Wer dreht, scrubbt durch den Tag; jede Viertelstunde tickt es.
enum TimeWheel {
    static let schritt = 15

    /// Winkel (0 bis 2π, im Uhrzeigersinn ab oben) → Minuten seit Mitternacht, auf `schritt` gerundet, 0..<1440.
    static func minute(punkt p: CGPoint, mitte c: CGPoint) -> Int {
        var w = atan2(Double(p.x - c.x), Double(-(p.y - c.y)))
        if w < 0 { w += 2 * .pi }
        let roh = w / (2 * .pi) * 1440
        let gerundet = Int((roh / Double(schritt)).rounded()) * schritt
        return gerundet % 1440
    }

    /// Umkehrung: Minuten → Winkel in Radiant ab oben im Uhrzeigersinn.
    static func winkel(minute m: Int) -> Double { Double(m % 1440) / 1440 * 2 * .pi }

    static func text(minute m: Int) -> String { String(format: "%02d:%02d", (m % 1440) / 60, m % 60) }

    /// Eine Stunde weiter oder zurück (für VoiceOver), über Mitternacht hinaus.
    static func verschoben(_ m: Int, stunden: Int) -> Int { ((m + stunden * 60) % 1440 + 1440) % 1440 }
}

struct TimeWheelView: View {
    @Binding var minute: Int
    /// Text unter der Uhrzeit, zum Beispiel „Mittagstief“. Kommt vom Aufrufer.
    var beschriftung: String = ""
    private let durchmesser: CGFloat = 240

    var body: some View {
        ZStack {
            Circle().strokeBorder(.secondary.opacity(0.25), lineWidth: 1)
            ForEach(0..<24, id: \.self) { h in
                Capsule()
                    .fill(h % 6 == 0 ? Color.primary : Color.secondary.opacity(0.5))
                    .frame(width: h % 6 == 0 ? 3 : 2, height: h % 6 == 0 ? 14 : 8)
                    .offset(y: -durchmesser / 2 + 14)
                    .rotationEffect(.degrees(Double(h) / 24 * 360))
            }
            VStack(spacing: 2) {
                Text(TimeWheel.text(minute: minute))
                    .font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText())
                if !beschriftung.isEmpty { Text(beschriftung).font(.subheadline).foregroundStyle(.secondary) }
            }
            // Griff
            Circle()
                .fill(.clear)
                .frame(width: 34, height: 34)
                .glassEffect(.regular.interactive(), in: .circle)
                .offset(y: -durchmesser / 2 + 17)
                .rotationEffect(.radians(TimeWheel.winkel(minute: minute)))
        }
        .frame(width: durchmesser, height: durchmesser)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0).onChanged { g in
                let neu = TimeWheel.minute(punkt: g.location, mitte: CGPoint(x: durchmesser / 2, y: durchmesser / 2))
                if neu != minute { withAnimation(.snappy(duration: 0.15)) { minute = neu } }
            }
        )
        .sensoryFeedback(.selection, trigger: minute)
        .accessibilityElement()
        .accessibilityLabel("Zeitrad")
        .accessibilityValue(TimeWheel.text(minute: minute))
        .accessibilityAdjustableAction { richtung in
            switch richtung {
            case .increment: minute = TimeWheel.verschoben(minute, stunden: 1)
            case .decrement: minute = TimeWheel.verschoben(minute, stunden: -1)
            @unknown default: break
            }
        }
    }
}
