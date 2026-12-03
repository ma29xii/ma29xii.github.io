import SwiftUI
import Charts

/// Ein Abschnitt auf der Zeitachse (z. B. eine Schlafphase) für Auswahl nach Segment statt nach Punkt.
struct ChartScrubSegment: Equatable, Sendable {
    let start: Date
    let end: Date
    let title: String
    var middle: Date { start.addingTimeInterval(end.timeIntervalSince(start) / 2) }
}

/// Reine Regeln, ohne UI testbar.
enum ChartScrubRules {
    /// Nächster Eintrag zur Fingerposition. `nil` bei leerer Liste oder wenn der Abstand über `maxDistance` (Sekunden) liegt.
    static func nearest<T>(to target: Date, in items: [T], maxDistance: TimeInterval = .infinity,
                                       at date: (T) -> Date) -> T? {
        guard let best = items.min(by: { abs(date($0).timeIntervalSince(target)) < abs(date($1).timeIntervalSince(target)) }),
              abs(date(best).timeIntervalSince(target)) <= maxDistance else { return nil }
        return best
    }

    /// Abschnitt, in dem der Finger liegt (Ende zählt nicht mehr dazu, außer beim letzten Abschnitt).
    static func segment(at target: Date, in segments: [ChartScrubSegment]) -> ChartScrubSegment? {
        segments.first { $0.start <= target && target < $0.end } ?? segments.last.flatMap { $0.end == target ? $0 : nil }
    }

    static func timeLabel(_ date: Date, _ value: String) -> String { "\(Format.clock(date)) · \(value)" }

    static func dayLabel(_ date: Date, _ value: String) -> String {
        "\(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))) · \(value)"
    }

    static func segmentLabel(_ segment: ChartScrubSegment) -> String {
        let minutes = Int((segment.end.timeIntervalSince(segment.start) / 60).rounded())
        let duration = minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
        return "\(segment.title) · \(duration) · \(Format.clock(segment.start))–\(Format.clock(segment.end))"
    }
}

private struct ChartScrubModifier: ViewModifier {
    @Binding var selection: Date?
    let snapped: Date?
    let text: String?
    let haptic: Bool

    func body(content: Content) -> some View {
        content
            .chartXSelection(value: $selection)
            .chartOverlay { proxy in
                GeometryReader { geo in
                    if let snapped, let frame = proxy.plotFrame, let x = proxy.position(forX: snapped) {
                        let plot = geo[frame]
                        Rectangle()
                            .fill(Theme.textTertiary)
                            .frame(width: 1, height: plot.height)
                            .position(x: x, y: plot.midY)
                        if let text {
                            Text(text)
                            .font(.formaCaptionStrong)
                            .foregroundStyle(Theme.textPrimary)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: Capsule())
                            .fixedSize()
                            .position(x: min(max(x, 70), max(70, geo.size.width - 70)), y: plot.minY + 12)
                        }
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .sensoryFeedback(.selection, trigger: snapped) { _, new in haptic && new != nil }
            .transaction { $0.animation = nil }
    }
}

extension View {
    /// Strich abfahren: Hilfslinie + Blase mit Wert und Zeit, Haptik nur beim Wechsel des Punkts.
    /// - `selection`: rohe Fingerposition (an `chartXSelection` gebunden).
    /// - `snapped`: Zeit des eingerasteten Punkts oder Abschnitts (aus `ChartScrubRules`), `nil` = nichts gewählt.
    /// - `text`: Blasentext, z. B. `ChartScrubRules.timeLabel(date, "72 bpm")`.
    func chartScrub(selection: Binding<Date?>, snapped: Date?, text: String?, haptic: Bool = true) -> some View {
        modifier(ChartScrubModifier(selection: selection, snapped: snapped, text: text, haptic: haptic))
    }
}
