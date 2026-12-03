import SwiftUI

extension View {
    func dashboardScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .foregroundStyle(Theme.textPrimary)
            .background { ThemeGradient().ignoresSafeArea() }
    }
}

/// Ruhige Inhaltskarte (Radius `Radius.plate`, Innenabstand `Space.card`) für Today und die Ring-Details.
/// Aufbau jeder Kachel: kleines Label oben, große Zahl, nichts dazwischen.
extension EnvironmentValues {
    /// Einheitlicher Farbhauch für Karten (Maxi F5-06/F6): eine Farbe aus dem gewählten Design, überall gleich.
    /// `.clear` schaltet ihn für einzelne Karten ab.
    @Entry var cardTint: Color? = nil
    /// Today zeigt Kacheln ohne Kasten und Kontur: der Inhalt steht direkt auf dem Hintergrund.
    @Entry var flatCards = false
    /// Innenabstand der Kachelinhalte. Standard 20 pt rundum; flache Kacheln haben seitlich 0 und oben/unten 12 pt.
    @Entry var cardInset = EdgeInsets(top: Space.card, leading: Space.card, bottom: Space.card, trailing: Space.card)
}

extension EnvironmentValues {
    /// Innenabstand für flache Kacheln: bündig mit dem Seitenrand der Seite.
    static let flatCardInset = EdgeInsets(top: Space.s3, leading: 0, bottom: Space.s3, trailing: 0)
}

private struct CardPadding: ViewModifier {
    @Environment(\.cardInset) private var inset
    func body(content: Content) -> some View { content.padding(inset) }
}

extension View {
    /// Innenabstand einer Kachel; folgt `\.cardInset`, statt fest 20 pt zu setzen.
    func cardPadding() -> some View { modifier(CardPadding()) }
}

struct DashboardCard<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cardTint) private var tint
    @Environment(\.flatCards) private var flat
    @ViewBuilder var content: Content

    var body: some View {
        let calm = reduceMotion
        VStack(spacing: 0) { content }
            .modifier(CardSurface(flat: flat, tint: tint ?? Theme.accent))
            .scrollTransition(.interactive, axis: .vertical) { card, phase in
                card.opacity(calm || phase != .bottomTrailing ? 1 : 0.90)
            }
            .formaAppear()
    }
}

/// Karte mit Fläche oder, flach, nur der Inhalt mit einer feinen Trennlinie darunter. Den Innenabstand
/// bestimmt `\.cardInset`; die Kacheln setzen ihn mit `cardPadding()`.
private struct CardSurface: ViewModifier {
    let flat: Bool
    let tint: Color

    @ViewBuilder func body(content: Content) -> some View {
        if flat {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Theme.hairline).frame(height: 0.5).allowsHitTesting(false)
                }
        } else {
            content.formaCard(padded: false, tint: tint)
        }
    }
}

struct DashboardHeading: View {
    let title: String

    var body: some View {
        Text(title).formaLabelStyle()
    }
}

struct DashboardEmpty: View {
    var title = "Keine Messung"

    var body: some View {
        Text(title)
            .font(.formaBody)
            .foregroundStyle(Theme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.s4)
    }
}

/// Zeile „Symbol · TITEL · Wert ▲▼“: heute gegen die vorherigen 30 Tage.
struct ComparisonRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let icon: String
    let value: Double?
    let baseline: Double?
    let format: (Double) -> String
    /// Bleibt aus Kompatibilität, wird nicht mehr gezeichnet (Feedback A1).
    var showsChevron = false

    /// +1 über, −1 unter dem Vergleich, 0 wenn gleich (nach Rundung) oder ohne Vergleich.
    static func direction(value: Double?, baseline: Double?, format: (Double) -> String) -> Int {
        guard let value, let baseline, value.isFinite, baseline.isFinite, format(value) != format(baseline) else { return 0 }
        return value > baseline ? 1 : -1
    }

    var body: some View {
        let delta = Self.direction(value: value, baseline: baseline, format: format)
        HStack(spacing: Space.s3) {
            Image(systemName: icon)
                .font(.system(.subheadline, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(minWidth: 20)
                .accessibilityHidden(true)
            Text(title)
                .font(.formaLabel)
                .tracking(Tracking.micro)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
                .layoutPriority(1)
            Spacer(minLength: Space.s1)
            Text(value.map(format) ?? "Keine Messung")
                .font(value == nil ? .formaCaption : .formaValue)
                .foregroundStyle(value == nil ? Theme.textTertiary : Theme.textPrimary)
                .multilineTextAlignment(.trailing)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: value ?? 0))
                .animation(reduceMotion ? nil : .snappy, value: value)
            Image(systemName: delta > 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                .font(.system(size: 8))
                .foregroundStyle(Theme.textSecondary)
                .opacity(delta == 0 ? 0 : 1)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Space.s4)
        .padding(.vertical, Space.s2)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue([value.map(format) ?? "Keine Messung",
                             delta > 0 ? "über deinem 30-Tage-Schnitt" : delta < 0 ? "unter deinem 30-Tage-Schnitt" : nil]
            .compactMap { $0 }.joined(separator: ", "))
    }
}

/// Anzeige eines Tageswerts in der eigenen Form-Sprache: Recovery als offener Bogen, Strain und Sleep als Kapseln.
/// Zählt beim Erscheinen vom letzten Wert hoch; bei Reduce Motion springt sie sofort.
struct DashboardRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayed = 0.0

    let kind: RingKind
    let value: Int?
    /// Bogen: Durchmesser. Kapsel: Höhe.
    let size: CGFloat
    var expanded = false
    var band: ClosedRange<Int>? = nil
    var delay: Double = 0

    nonisolated static func tint(kind: RingKind, value: Int?) -> Color {
        let roles = ColorRoles.current
        switch kind {
        case .sleep: return roles.sleep
        case .recovery: return value.map { roles.recovery(value: $0) } ?? Theme.textSecondary
        case .strain: return roles.strain
        }
    }

    static func spokenValue(kind: RingKind, value: Int?) -> String {
        value.map { kind == .strain ? "\($0) von 100" : "\($0) Prozent" } ?? "Keine Messung"
    }

    private var name: String {
        guard expanded else { return kind.title }
        return kind == .sleep ? "Schlafleistung" : kind.title
    }

    var body: some View {
        let tint = Self.tint(kind: kind, value: value)
        Group {
            if kind == .recovery {
                RecoveryArc(value: displayed, color: tint, size: size, lineWidth: expanded ? 16 : 14,
                            missing: value == nil, word: value.map(Theme.recoveryWord))
            } else {
                VStack(spacing: Space.s2) {
                    LevelCapsule(value: displayed, color: tint, height: size, missing: value == nil,
                                 band: band.map { Double($0.lowerBound)...Double($0.upperBound) },
                                 suffix: kind == .sleep ? "%" : "", numberSize: expanded ? 44 : 28,
                                 ticks: expanded ? 10 : 4)
                    if expanded { Text(name).formaLabelStyle() }
                }
            }
        }
        .onChange(of: value, initial: true) { _, latest in
            let motion: Animation = .spring(response: kind == .recovery ? 0.9 : 0.75, dampingFraction: 0.85).delay(delay)
            withAnimation(reduceMotion || latest == nil ? nil : motion) {
                displayed = Double(latest ?? 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(Self.spokenValue(kind: kind, value: value))
    }
}
