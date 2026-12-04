import SwiftData
import SwiftUI

/// Journal: Tags für heute setzen und sehen, wie deine Nächte danach aussehen (Ruhepuls, HRV, Schlaf).
struct JournalCard: View {
    @Environment(DataHub.self) private var hub
    @Query private var caffeine: [CaffeineEntry]
    @State private var entries: [String: Set<JournalTag>] = JournalStore.standard.load()

    init() {
        let since = Calendar.current.date(byAdding: .day, value: -120, to: .now) ?? .distantPast
        _caffeine = Query(filter: #Predicate<CaffeineEntry> { $0.date >= since }, sort: \CaffeineEntry.date)
    }

    var body: some View {
        let calendar = Calendar.forma
        let today = DaySnapshotStore.key(.now, calendar: calendar)
        let active = entries[today] ?? []
        let rows = results(calendar: calendar)
        VStack(alignment: .leading, spacing: Space.s3) {
            DashboardHeading(title: "Journal")
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s3) {
                    HStack(spacing: Space.s2) {
                        ForEach(JournalTag.allCases) { tag in chip(tag, isOn: active.contains(tag)) }
                    }
                    ForEach(rows, id: \.title) { row in
                        RowDivider()
                        VStack(alignment: .leading, spacing: Space.s1) {
                            Text(row.title).font(.formaCaptionStrong)
                            Text(row.detail).font(.formaBody.monospacedDigit())
                            Text("\(row.result.taggedNights) Nächte danach gegen \(row.result.otherNights) andere")
                                .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(Space.card)
            }
        }
        .accessibilityIdentifier("health.journal")
    }

    private func chip(_ tag: JournalTag, isOn: Bool) -> some View {
        Button {
            entries = JournalStore.toggled(tag, on: .now, in: entries)
            JournalStore.standard.save(entries)
        } label: {
            Label(tag.title, systemImage: tag.systemImage)
                .font(.formaCaptionStrong)
                .padding(.horizontal, Space.s3)
                .frame(minHeight: 44)
                .background(Capsule().fill(isOn ? Theme.selection : Color.clear))
                .overlay(Capsule().stroke(Theme.hairline))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private struct Row { let title: String; let detail: String; let result: JournalEffect.Result }

    private func results(calendar: Calendar) -> [Row] {
        var sets: [(String, Set<Date>)] = JournalTag.allCases.map {
            ($0.title, JournalStore.days(with: $0, in: entries, calendar: calendar))
        }
        sets.append(("Koffein nach 15 Uhr",
                     JournalEffect.lateCaffeineDays(caffeine.map { ($0.date, $0.milligrams) }, calendar: calendar)))
        return sets.compactMap { title, days in
            JournalEffect.evaluate(days: hub.longDays, taggedDays: days, calendar: calendar).map {
                Row(title: title, detail: Self.detail($0), result: $0)
            }
        }
    }

    static func detail(_ result: JournalEffect.Result) -> String {
        func signed(_ value: Double, _ unit: String, decimals: Int = 0) -> String {
            (value >= 0 ? "+" : "−") + Format.number(abs(value), decimals: decimals) + " " + unit
        }
        var parts: [String] = []
        if let hr = result.restingHRDelta { parts.append("Ruhepuls " + signed(hr, "bpm", decimals: 1)) }
        if let hrv = result.hrvChange { parts.append("HRV " + signed(hrv * 100, "%")) }
        if let sleep = result.sleepDeltaMinutes { parts.append("Schlaf " + signed(sleep, "min")) }
        return parts.joined(separator: " · ")
    }
}
