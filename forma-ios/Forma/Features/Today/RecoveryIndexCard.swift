import SwiftUI

/// „Erholung“ über 4 Wochen (F18) mit Erklärung. Nicht „Resilienz“, keine Diagnose.
struct RecoveryIndexCard: View {
    @Environment(DataHub.self) private var hub

    var body: some View {
        let summary = hub.isSample ? nil : RecoveryIndex.summary(days: hub.longDays, endingAt: .now)
        DashboardCard {
            VStack(alignment: .leading, spacing: Space.s2) {
                DashboardHeading(title: "Erholung · 4 Wochen")
                if let summary {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Format.number(summary.current)).font(.formaBigNumber)
                        Text("50 = dein Normal").font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                    if let change = summary.change {
                        Text("Gegenüber den 4 Wochen davor: " + (change >= 0 ? "+" : "") + Format.number(change))
                            .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    if let days = summary.returnDays {
                        Text("Nach einer schwachen Nacht findet dein Körper meist in etwa \(Format.number(days)) Tagen zurück zu deinem Normal.")
                            .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                } else {
                    Text("Noch zu wenig Nächte (14 in 4 Wochen nötig)").font(.formaBody).foregroundStyle(Theme.textSecondary)
                }
            }
            .cardPadding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("today.recoveryindex")
    }
}
