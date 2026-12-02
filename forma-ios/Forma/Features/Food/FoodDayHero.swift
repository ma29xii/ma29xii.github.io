import SwiftUI

/// „Wie stehe ich heute?“: großer Kalorienring mit der Zahl „kcal übrig“, darunter drei Makro-Ringe.
/// Das Geplante liegt als blasser Bogen hinter dem Gegessenen.
struct FoodDayHero: View {
    let energy: FoodSum
    let plannedKcal: Double
    let protein: FoodSum
    let carbs: FoodSum
    let fat: FoodSum
    let target: Double
    let goals: FoodMacroGoals

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 188
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 52
    @ScaledMetric(relativeTo: .body) private var miniSize: CGFloat = 60
    @State private var revealed = FormaApp.isUITest

    private var show: Bool { revealed || reduceMotion }

    var body: some View {
        let left = energy.remaining(of: target)
        let over = (left ?? 0) < 0
        let figure = left.map { abs($0) } ?? energy.known
        let shown = show ? figure : 0
        VStack(spacing: Space.s5) {
            ZStack {
                FoodDayRing(eaten: show ? FoodMealDay.fraction(energy.known, of: target) : 0,
                         planned: show ? FoodMealDay.fraction(plannedKcal, of: target) : 0,
                         color: Theme.accent, lineWidth: 16, over: over)
                VStack(spacing: 0) {
                    Text(left == nil ? Self.text(energy, shown: shown) : FoodText.number(shown))
                        .font(.system(size: numberSize, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(over ? Theme.older : Theme.textPrimary)
                        .contentTransition(reduceMotion ? .identity : .numericText(value: shown))
                        .animation(reduceMotion ? nil : .smooth(duration: 0.9), value: shown)
                    Text(caption(left: left, over: over))
                        .font(.formaBody)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.horizontal, Space.s6)
            }
            .frame(width: ringSize, height: ringSize)
            HStack(alignment: .top, spacing: Space.s2) {
                mini("Protein", protein, goal: goals.protein, color: Theme.strain)
                mini("Kohlenhydrate", carbs, goal: goals.carbs, color: Theme.warning)
                mini("Fett", fat, goal: goals.fat, color: Theme.sleep)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .task {
            await Task.yield()
            guard !Task.isCancelled else { return }
            revealed = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heute")
        .accessibilityValue(spoken(left: left, over: over))
    }

    private func mini(_ title: String, _ sum: FoodSum, goal: Double, color: Color) -> some View {
        VStack(spacing: Space.s2) {
            ZStack {
                FoodDayRing(eaten: show ? FoodMealDay.fraction(sum.known, of: goal) : 0, planned: 0,
                         color: color, lineWidth: 6)
                Text(Self.text(sum, shown: show ? sum.known : 0))
                    .font(.formaValue)
                    .formaNumberTransition(show ? sum.known : 0)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(Space.s2)
            }
            .frame(width: miniSize, height: miniSize)
            Text(title)
                .font(.formaCaption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    /// Ohne bekannten Wert „–“, mit Lücken „≥ n“.
    static func text(_ sum: FoodSum, shown: Double, digits: Int = 0) -> String {
        if sum.known == 0 && !sum.complete { return "–" }
        return (sum.complete ? "" : "≥ ") + FoodText.number(shown, digits: digits)
    }

    private func caption(left: Double?, over: Bool) -> String {
        guard left != nil else { return "kcal erfasst" }
        return over ? "kcal zu viel" : "kcal übrig"
    }

    private func spoken(left: Double?, over: Bool) -> String {
        var parts: [String] = []
        if let left {
            parts.append("\(FoodText.number(abs(left))) Kilokalorien \(over ? "zu viel" : "übrig")")
        } else {
            parts.append("\(energy.complete ? "" : "mindestens ")\(FoodText.number(energy.known)) Kilokalorien erfasst")
        }
        if plannedKcal > 0 { parts.append("\(FoodText.number(plannedKcal)) Kilokalorien geplant") }
        let list: [(String, FoodSum, Double)] = [("Protein", protein, goals.protein),
                                                 ("Kohlenhydrate", carbs, goals.carbs), ("Fett", fat, goals.fat)]
        for (title, sum, goal) in list {
            parts.append("\(title) \(sum.complete ? "" : "mindestens ")\(FoodText.number(sum.known)) von \(FoodText.number(goal)) Gramm")
        }
        return parts.joined(separator: ", ")
    }
}
