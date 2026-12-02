import SwiftData
import SwiftUI

/// Sieben Balken: kcal je Tag gegen das Tagesziel. Tippen wählt den Tag.
struct FoodWeekStrip: View {
    let day: Date
    let target: Double
    let pick: (Date) -> Void
    @Query private var entries: [FoodEntry]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(day: Date, target: Double, pick: @escaping (Date) -> Void) {
        self.day = day
        self.target = target
        self.pick = pick
        let start = Calendar.forma.date(byAdding: .day, value: -6, to: day) ?? day
        let end = Calendar.forma.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
        _entries = Query(filter: #Predicate<FoodEntry> { $0.date >= start && $0.date < end })
    }

    var body: some View {
        let week = FoodWeek.days(endingAt: day, entries: entries.map { (date: $0.date, kcal: $0.energy) })
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("Woche").font(.formaHeadline).accessibilityAddTraits(.isHeader)
            HStack(alignment: .bottom, spacing: Space.s2) {
                ForEach(week) { item in column(item) }
            }
        }
    }

    private func column(_ item: FoodWeek.Day) -> some View {
        let fraction = FoodMealDay.fraction(item.kcal, of: target)
        let selected = Calendar.forma.isDate(item.date, inSameDayAs: day)
        let over = target > 0 && item.kcal > target
        return Button { pick(item.date) } label: {
            VStack(spacing: Space.s2) {
                ZStack(alignment: .bottom) {
                    Capsule().fill(Theme.track)
                    Capsule()
                        .fill((over ? Theme.older : Theme.accent).opacity(selected ? 1 : 0.45))
                        .frame(height: 64 * fraction)
                        .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: fraction)
                }
                .frame(height: 64)
                Text(item.date.formatted(.dateTime.weekday(.narrow).locale(.german)))
                    .font(.formaCaption)
                    .foregroundStyle(selected ? Theme.textPrimary : Theme.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(FormaPressStyle(scale: 0.95))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.date.formatted(.dateTime.weekday(.wide).day().month().locale(.german)))
        .accessibilityValue("\(FoodText.number(item.kcal)) Kilokalorien")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Zucker, Ballaststoffe, Salz und gesättigte Fette des Tages in einer ruhigen Zeile.
struct FoodDayNutrients: View {
    let entries: [FoodEntry]

    var body: some View {
        let list: [(String, FoodSum, String)] = [
            ("Zucker", FoodSum(entries.map(\.sugar)), "g"),
            ("Ballaststoffe", FoodSum(entries.map(\.fiber)), "g"),
            ("Salz", FoodSum(entries.map(\.salt)), "g"),
            ("Ges. Fett", FoodSum(entries.map(\.saturatedFat)), "g"),
            ("Alkohol", FoodSum([FoodAlcohol.grams(of: entries)]), "g")
        ]
        // Ohne Eintrag oder ganz ohne Angaben gibt es nichts zu zeigen.
        let shown = list.filter { $0.1.known > 0 }
        if !entries.isEmpty, !shown.isEmpty {
            HStack(alignment: .top, spacing: Space.s3) {
                ForEach(shown, id: \.0) { title, sum, unit in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(FoodDayHero.text(sum, shown: sum.known, digits: 1)) \(unit)")
                            .font(.formaValue)
                        Text(title).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}
