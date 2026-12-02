import SwiftUI

// MARK: - Flächen und Zeilen

/// Ruhige, matte Inhaltskarte ohne Innenabstand (Zeilen rücken sich selbst ein). Leitet an `formaCard` weiter.
struct Plate<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }.formaCard(padded: false)
    }
}

/// Karte mit kleiner Kopfzeile (Symbol, Titel, optional rechts ein Hinweis).
/// Bei Bedienungshilfe-Textgrößen bricht der Titel um und der Hinweis rutscht darunter.
struct WidgetCard<Content: View>: View {
    let title: String
    let systemImage: String
    var accessory: String? = nil
    var accent: Color = Theme.textSecondary
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Plate {
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Space.s1) {
                        titleLabel
                        if let accessory { accessoryText(accessory) }
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                        titleLabel.layoutPriority(1)
                        Spacer(minLength: 0)
                        if let accessory { accessoryText(accessory) }
                    }
                }
            }
            .padding(.horizontal, Space.s4)
            .padding(.top, 14)
            .padding(.bottom, 2)
            content
        }
    }

    private var titleLabel: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(title)
                .formaLabelStyle()
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func accessoryText(_ text: String) -> some View {
        Text(text)
            .font(.formaCaption)
            .foregroundStyle(Theme.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Abschnitt mit kleinem Großbuchstaben-Titel auf der 16-pt-Kante.
struct FormaSection<Content: View>: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).formaLabelStyle()
                Spacer()
                if let actionTitle, let action {
                    Button(actionTitle, action: action)
                        .font(.formaBody)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(minHeight: 44)
                }
            }
            content
        }
        .padding(.top, Space.s5)
    }
}

/// Haarlinie zwischen Zeilen, eingerückt auf 16 pt.
struct RowDivider: View {
    var inset: CGFloat = Space.s4
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 0.5)
            .padding(.leading, inset)
    }
}

/// Standardzeile: Titel, Untertitel, Wert, optionales Element rechts.
struct MetricRow<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var unit: String? = nil
    var valueColor: Color = Theme.textPrimary
    /// Bleibt aus Kompatibilität, wird nicht mehr gezeichnet: keine Pfeile in Listen (Feedback A1). Antippen geht trotzdem.
    var showsChevron: Bool = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Space.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.formaRowTitle)
                if let subtitle {
                    Text(subtitle).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: Space.s2)
            if let value {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value).font(.formaValue).foregroundStyle(valueColor)
                    if let unit {
                        Text(unit).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            trailing
        }
        .padding(.horizontal, Space.s4)
        .padding(.vertical, 10)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

extension MetricRow where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, value: String? = nil, unit: String? = nil, valueColor: Color = Theme.textPrimary, showsChevron: Bool = false) {
        self.init(title: title, subtitle: subtitle, value: value, unit: unit, valueColor: valueColor, showsChevron: showsChevron) { EmptyView() }
    }
}

/// Kennzeichnung für Beispieldaten.
struct SampleDataBadge: View {
    var text = "Beispieldaten"
    var body: some View {
        Label(text, systemImage: "flask")
            .font(.formaMicro)
            .foregroundStyle(Theme.warning)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .frame(minHeight: 26)
            .glassEffect(.regular.tint(Theme.warning.opacity(0.18)), in: .capsule)
    }
}

// MARK: - Kleine Grafiken

/// Fortschrittsbalken ohne Beschriftung.
struct ProgressLine: View {
    let fraction: Double
    var color: Color = Theme.textPrimary
    var height: CGFloat = 3

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule().fill(color).frame(width: geo.size.width * CGFloat(Swift.min(1, Swift.max(0, fraction))))
            }
        }
        .frame(height: height)
    }
}

/// Primärer Knopf in der Inhaltsebene (hell, ruhig).
struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 52
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.callout, weight: .semibold))
            .foregroundStyle(Theme.onSelection)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .frame(minHeight: height)
            .background(Capsule().fill(Theme.selection))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

/// Kleiner heller Knopf in Zeilen.
struct SmallPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, weight: .semibold))
            .foregroundStyle(Theme.onSelection)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(minHeight: 34)
            .background(Capsule().fill(Theme.selection))
            .padding(.vertical, 5)               // 44 pt Trefferfläche
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Formatierung

enum Format {
    static func number(_ value: Double, decimals: Int = 0) -> String {
        value.formatted(.number.precision(.fractionLength(decimals)).locale(.german))
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        if m == 0 { return "\(h) h" }
        return "\(h) h \(m) min"
    }

    static func clock(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: .german))
    }

    static func timer(_ seconds: Int) -> String {
        let s = Swift.max(0, seconds)
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }

    static func dayTitle(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: .german).weekday(.wide).day().month(.wide))
    }

    static func shortDate(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: .german).day().month(.twoDigits))
    }

    static func shortWeekday(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: .german).weekday(.abbreviated))
            .replacingOccurrences(of: ".", with: "")
    }

    static func weight(_ kg: Double, unit: WeightUnit) -> String {
        let v = unit == .kg ? kg : kg * 2.20462
        let rounded = (v * 10).rounded() / 10
        return rounded.truncatingRemainder(dividingBy: 1) == 0 ? number(rounded) : number(rounded, decimals: 1)
    }
}

enum WeightUnit: String, CaseIterable, Identifiable, Sendable {
    case kg, lb
    var id: String { rawValue }
}
