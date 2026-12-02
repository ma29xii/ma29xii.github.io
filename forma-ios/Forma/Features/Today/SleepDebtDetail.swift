import SwiftUI

/// Schlafschuld: die Schätzung verständlich erklärt. Heuristik, keine medizinische Größe.
struct SleepDebtDetail: View {
    let info: SleepDebtInfo?
    let store: UserDefaults

    var body: some View {
        InsightPage(title: "Schlafschuld") {
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s2) {
                    DashboardHeading(title: "Schätzung der letzten 14 Nächte")
                    if let info {
                        Text(SleepDebtTile.debtText(info.debt)).font(.formaDisplay).foregroundStyle(Theme.textPrimary)
                        if info.hasExtra {
                            Text(SleepDebtTile.earlierText(info)).font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                        }
                    } else {
                        Text("Noch zu wenig Nächte (10 in 14 Tagen nötig)").font(.formaBody).foregroundStyle(Theme.textSecondary)
                    }
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s2) {
                    DashboardHeading(title: "Wie wird das berechnet?")
                    Text(SleepDebtInfo.explanation).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            NavigationLink {
                SleepPlanView(store: store)
            } label: {
                Label("Schlafplan", systemImage: "bed.double").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.glass)
        }
    }
}
