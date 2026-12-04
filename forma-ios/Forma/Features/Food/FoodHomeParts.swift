import SwiftUI

// Bausteine des Food-Tabs: Wasser-und-Fasten-Leiste und Fußzeile.
// Keine Rahmen, keine Pfeile, keine Erklärtexte – Schrift, Weißraum und eine Akzentfarbe.

// MARK: - Wasser und Fasten

/// Eine schmale Leiste: links Wasser (Tippen = +250 ml), rechts Fasten (zeigt die Restzeit).
struct FoodDayStrip: View {
    let waterMl: Double
    let waterTarget: Double
    let fast: (start: Date, hours: Double)?
    let canRemoveWater: Bool
    let addWater: () -> Void
    let removeWater: () -> Void
    let open: (FoodHomeRoute) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = FormaApp.isUITest

    private var show: Bool { revealed || reduceMotion }

    var body: some View {
        // Bei großer Schrift darf der Text umbrechen; eine Kapsel würde ihn abschneiden.
        let shape = RoundedRectangle(cornerRadius: typeSize.isAccessibilitySize ? 28 : 100, style: .continuous)
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    waterButton
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                    fastButton
                }
            } else {
                HStack(spacing: 0) {
                    waterButton
                    Rectangle().fill(Theme.hairline).frame(width: 1, height: 28)
                    fastButton
                }
            }
        }
        .background(Theme.card)
        .clipShape(shape)
        .task {
            await Task.yield()
            guard !Task.isCancelled else { return }
            revealed = true
        }
    }

    private func fill(_ fraction: Double) -> some View {
        let value = show ? min(1, max(0, fraction.isFinite ? fraction : 0)) : 0
        return GeometryReader { geo in
            Rectangle()
                .fill(Theme.accent.opacity(0.16))
                .frame(width: geo.size.width * CGFloat(value))
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.8), value: value)
    }

    /// Wert und Ziel nebeneinander, bei großer Schrift untereinander.
    private func waterTexts<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: Space.s2))
        return layout { content() }
    }

    private var waterButton: some View {
        let fraction = waterTarget > 0 ? waterMl / waterTarget : 0
        return Button(action: addWater) {
            HStack(spacing: Space.s2) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                waterTexts {
                    Text(FoodText.liters(waterMl))
                        .font(.formaValue)
                        .formaNumberTransition(waterMl)
                    Text("/ " + FoodText.liters(waterTarget))
                        .font(.formaCaption)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.7)
            .padding(.horizontal, Space.s3)
            .padding(.vertical, typeSize.isAccessibilitySize ? Space.s2 : 0)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(alignment: .leading) { fill(fraction) }
            .contentShape(Rectangle())
        }
        .buttonStyle(FormaPressStyle(scale: 0.97))
        .contextMenu {
            Button { open(.water) } label: { Label("Wasser öffnen", systemImage: "drop") }
            if canRemoveWater {
                Button(role: .destructive, action: removeWater) {
                    Label("Letztes Glas entfernen", systemImage: "minus.circle")
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wasser")
        .accessibilityValue("\(FoodText.liters(waterMl)) von \(FoodText.liters(waterTarget))")
        .accessibilityHint("Fügt 250 Milliliter hinzu")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text("Wasser öffnen")) { open(.water) }
        .accessibilityAction(named: Text("Letztes Glas entfernen")) { if canRemoveWater { removeWater() } }
        .accessibilityIdentifier("food.water")
    }

    private var fastButton: some View {
        TimelineView(.everyMinute) { tick in
            let state = fast.map { FoodTracking.fast(start: $0.start, end: nil, hours: $0.hours, now: tick.date) }
            let text = state.map { $0.reached ? "Ziel erreicht" : "noch " + FoodText.hours($0.remaining) } ?? "Fasten"
            Button { open(.fasting) } label: {
                HStack(spacing: Space.s2) {
                    Image(systemName: "timer")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(state == nil ? Theme.textTertiary : Theme.accent)
                        .accessibilityHidden(true)
                    Text(text)
                        .font(.formaValue)
                        .foregroundStyle(state == nil ? Theme.textSecondary : Theme.textPrimary)
                }
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.7)
                .padding(.horizontal, Space.s3)
                .padding(.vertical, typeSize.isAccessibilitySize ? Space.s2 : 0)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(alignment: .leading) { fill(state?.fraction ?? 0) }
                .contentShape(Rectangle())
            }
            .buttonStyle(FormaPressStyle(scale: 0.97))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Fasten")
            .accessibilityValue(spoken(state))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("food.fasting")
        }
    }

    private func spoken(_ state: FoodTracking.Fast?) -> String {
        guard let state else { return "Nicht aktiv" }
        if state.reached { return "Ziel erreicht" }
        let minutes = Int(state.remaining / 60)
        return "Noch \(minutes / 60) Stunden \(minutes % 60) Minuten"
    }
}

// MARK: - Fußzeile

/// Gewicht, Plan und Einkaufsliste: drei Symbole in einer ruhigen Zeile.
struct FoodDayFooter: View {
    let weightText: String?
    let open: (FoodHomeRoute) -> Void

    var body: some View {
        HStack(spacing: 0) {
            item("scalemass", weightText ?? "Gewicht", route: .weight, id: "food.weight")
            item("calendar", "Plan", route: .plan, id: "food.plan")
            item("cart", "Einkauf", route: .shopping, id: "food.shopping")
        }
    }

    private func item(_ symbol: String, _ title: String, route: FoodHomeRoute, id: String) -> some View {
        Button { open(route) } label: {
            VStack(spacing: Space.s1) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .regular))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.formaCaption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(Theme.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(FormaPressStyle(scale: 0.95))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(symbol == "scalemass" ? "Gewicht" : title)
        .accessibilityValue(symbol == "scalemass" ? (weightText ?? "Kein Eintrag") : "")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(id)
    }
}
