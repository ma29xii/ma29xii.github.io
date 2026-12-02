import SwiftData
import SwiftUI

struct FoodRepeatSuggestions {
    let yesterday: [FoodEntry]
    let frequent: [FoodEntry]
    /// Mahlzeit, zu der die Stammessen gerade passen (nach Uhrzeit).
    let meal: FoodMeal

    static func historyStart(for day: Date) -> Date { day.adding(days: -14) }

    init(entries: [FoodEntry], day: Date, meal: FoodMeal = .current()) {
        self.meal = meal
        let start = Self.historyStart(for: day)
        let yesterdayStart = day.adding(days: -1)
        let history = entries.filter { $0.date >= start && $0.date < day }
        yesterday = history.filter { $0.date >= yesterdayStart }.sorted { $0.date < $1.date }
        frequent = FoodTracking.frequent(history, for: meal, limit: 4)
    }
}

struct FoodRepeatChips: View {
    let day: Date
    /// Zweiter Wert: Mahlzeit, in die der Eintrag soll (`nil` behält die alte).
    let log: (FoodEntry, FoodMeal?) -> Void
    @Query private var entries: [FoodEntry]
    @Environment(\.dynamicTypeSize) private var typeSize

    init(day: Date, log: @escaping (FoodEntry, FoodMeal?) -> Void) {
        self.day = day
        self.log = log
        let start = FoodRepeatSuggestions.historyStart(for: day)
        _entries = Query(filter: #Predicate<FoodEntry> { $0.date >= start && $0.date < day })
    }

    var body: some View {
        let suggestions = FoodRepeatSuggestions(entries: entries, day: day)
        if !suggestions.yesterday.isEmpty || !suggestions.frequent.isEmpty {
            VStack(alignment: .leading, spacing: Space.s4) {
                group("Wie gestern", entries: suggestions.yesterday)
                frequentGrid(suggestions)
            }
            .padding(.bottom, Space.s4)
        }
    }

    @ViewBuilder private func group(_ title: String, entries: [FoodEntry]) -> some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: Space.s2) {
                DashboardHeading(title: title)
                    .accessibilityAddTraits(.isHeader)
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Space.s2) { chips(entries) }
                } else {
                    ScrollView(.horizontal) {
                        HStack(spacing: Space.s2) { chips(entries) }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
    }

    /// Stammessen als 2-Spalten-Raster: ein Tipp trägt sie in die Mahlzeit der Tageszeit ein.
    @ViewBuilder private func frequentGrid(_ suggestions: FoodRepeatSuggestions) -> some View {
        if !suggestions.frequent.isEmpty {
            VStack(alignment: .leading, spacing: Space.s2) {
                DashboardHeading(title: "Häufig · \(suggestions.meal.title)")
                    .accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.s2),
                                         count: typeSize.isAccessibilitySize ? 1 : 2), spacing: Space.s2) {
                    ForEach(suggestions.frequent, id: \.persistentModelID) { entry in
                        Button { log(entry, suggestions.meal) } label: {
                            VStack(alignment: .leading, spacing: Space.s1) {
                                Text(entry.name).font(.formaCaptionStrong).foregroundStyle(Theme.textPrimary).lineLimit(2)
                                Text(entry.energy.map { "\(FoodText.number($0)) kcal" } ?? "–")
                                    .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.horizontal, Space.s3)
                            .padding(.vertical, Space.s2)
                            .background(Theme.plate, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(FormaPressStyle(scale: 0.97))
                        .accessibilityLabel(entry.name)
                        .accessibilityHint("Trägt es bei \(suggestions.meal.title) ein")
                    }
                }
            }
        }
    }

    private func chips(_ entries: [FoodEntry]) -> some View {
        ForEach(entries, id: \.persistentModelID) { entry in
            let amount = "\(FoodText.number(entry.amount, digits: 1)) \(entry.unit)"
            let details = [entry.brand, amount].compactMap { $0 }.joined(separator: " · ")
            Button { log(entry, nil) } label: {
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text(entry.name).font(.formaCaptionStrong).foregroundStyle(Theme.textPrimary)
                    Text(details).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 240, alignment: .leading)
                .padding(.horizontal, Space.s3)
                .padding(.vertical, Space.s2)
                .frame(minHeight: 44)
                .background(Theme.plate, in: RoundedRectangle(cornerRadius: Radius.plate))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.name)
            .accessibilityValue([entry.brand, amount, entry.meal.title].compactMap { $0 }.joined(separator: ", "))
            .accessibilityHint("Erneut eintragen")
        }
    }
}
