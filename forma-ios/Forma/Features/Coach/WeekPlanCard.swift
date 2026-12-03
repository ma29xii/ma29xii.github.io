import SwiftUI

/// Die Karte „Wochenplan“: sieben Zeilen, ehrlich als „Basis“ oder „Genau“ gekennzeichnet.
/// Sie kennt Today nicht; Today legt sie hinein (siehe coach-stand.md).
struct WeekPlanCard: View {
    let plan: WeekPlan
    /// `nil`, wenn der Kalender schon einbezogen ist.
    var onConnectCalendar: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack {
                Text("Wochenplan").font(.formaSection).foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(plan.quality.rawValue).font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("weekplan.quality")
            }
            ForEach(plan.days) { day in
                HStack(spacing: Space.s3) {
                    Text(day.date.formatted(.dateTime.weekday(.abbreviated).locale(.german)))
                        .font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary).frame(width: 32, alignment: .leading)
                    Label(Self.title(day.kind), systemImage: Self.icon(day.kind))
                        .font(.formaBody).foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 0)
                    if day.bedtimeEarlierMinutes > 0 {
                        Label("\(day.bedtimeEarlierMinutes) min früher", systemImage: "moon.zzz")
                            .font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if let onConnectCalendar {
                Button("Kalender einbeziehen", action: onConnectCalendar)
                    .font(.formaCaptionStrong).frame(minHeight: 44).accessibilityIdentifier("weekplan.calendar")
            }
        }
        .formaCard()
        .accessibilityIdentifier("weekplan.card")
    }

    nonisolated static func title(_ kind: WeekPlan.Kind) -> String {
        switch kind {
        case .train(let hard): hard ? "Training, fordernd" : "Training, locker"
        case .rest: "Frei"
        }
    }

    nonisolated static func icon(_ kind: WeekPlan.Kind) -> String {
        switch kind {
        case .train(let hard): hard ? "figure.strengthtraining.traditional" : "figure.walk"
        case .rest: "bed.double"
        }
    }
}
