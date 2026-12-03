import SwiftUI
import UIKit

/// Einrichtung der Kurzbefehle-Brücke für Apple Health (Weg ohne HealthKit-Entitlement, z. B. mit kostenloser Apple-ID).
struct HealthBridgeSetup: View {
    @Environment(DataHub.self) private var hub
    @State private var message: String?

    static let example = "Schritte;2026-12-03T08:00:00+01:00;2026-12-03T09:00:00+01:00;1200"

    private let steps: [(title: String, detail: String)] = [
        ("Kurzbefehle öffnen", "Neuen Kurzbefehl anlegen, Name zum Beispiel „Health an Forma“."),
        ("Werte holen", "Aktion „Health-Beispiele finden“: Typ Schritte, Start „letzte 2 Tage“. Dasselbe für Ruhepuls, Herzfrequenzvariabilität, Schlaf, Körpergewicht, Aktive Energie."),
        ("Je Beispiel eine Zeile", "„Für jedes Element wiederholen“ mit dem Text Typ;Start;Ende;Wert, Daten im ISO-Format. Typ ist Schritte, Ruhepuls, HRV, Schlaf, Gewicht oder Aktive Energie."),
        ("An Forma geben", "Aktion „Health-Daten übernehmen“ (von Forma) mit dem gesammelten Text."),
        ("Täglich laufen lassen", "Tab „Automation“: Tageszeit 7:00, täglich, Kurzbefehl ausführen, „Sofort ausführen“ an.")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s5) {
                VStack(alignment: .leading, spacing: Space.s2) {
                    DashboardHeading(title: "Status")
                    DashboardCard {
                        MetricRow(title: statusTitle, subtitle: statusDetail)
                            .accessibilityIdentifier("profile.bridge.status")
                    }
                }
                VStack(alignment: .leading, spacing: Space.s2) {
                    DashboardHeading(title: "Einrichten")
                    DashboardCard {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            if index > 0 { RowDivider() }
                            HStack(alignment: .top, spacing: Space.s3) {
                                Text("\(index + 1)")
                                    .font(.formaCaptionStrong.monospacedDigit())
                                    .foregroundStyle(Theme.textSecondary)
                                    .frame(width: 20, alignment: .center)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(step.title).font(.formaRowTitle)
                                    Text(step.detail).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(Space.s4)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: Space.s2) {
                    if let url = URL(string: "shortcuts://") {
                        Link(destination: url) {
                            Label("Kurzbefehle öffnen", systemImage: "square.2.layers.3d")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.glass)
                        .accessibilityIdentifier("profile.bridge.open")
                    }
                    Button {
                        UIPasteboard.general.string = Self.example
                        message = "Beispielzeile kopiert."
                    } label: {
                        Label("Beispielzeile kopieren", systemImage: "doc.on.doc").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    Button {
                        importFromClipboard()
                    } label: {
                        Label("Aus Zwischenablage übernehmen", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .accessibilityIdentifier("profile.bridge.paste")
                    if let message {
                        Text(message).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                            .accessibilityIdentifier("profile.bridge.message")
                    }
                }
                Text("Kurzbefehle fragt einmal nach dem Zugriff auf Health. Solange das iPhone gesperrt ist, sind Health-Daten nicht lesbar; dann holt der nächste Lauf nach.")
                    .font(.formaCaption).foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, Space.page)
            .padding(.vertical, Space.s4)
        }
        .dashboardScreen()
        .navigationTitle("Apple Health per Kurzbefehl")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var statusTitle: String {
        hub.bridge.lastImport.map { "Zuletzt übernommen · \(ProfileText.stamp($0, now: .now))" } ?? "Noch nichts übernommen"
    }

    private var statusDetail: String? {
        guard hub.bridge.lastImport != nil else { return nil }
        return "\(hub.bridge.lastCount) Werte im letzten Lauf, \(hub.bridge.days.count) Tage gespeichert"
    }

    private func importFromClipboard() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else {
            message = "Die Zwischenablage ist leer."
            return
        }
        let outcome = hub.importHealth(text)
        if outcome.report.isEmpty {
            message = "Keine Zeile erkannt. Jede Zeile braucht Typ;Start;Ende;Wert."
        } else if !outcome.saved {
            message = "Die Werte konnten nicht gespeichert werden."
        } else {
            let skipped = outcome.report.rejected > 0 ? ", \(outcome.report.rejected) Zeilen ignoriert" : ""
            message = "\(outcome.report.accepted) Werte übernommen\(skipped)."
        }
    }
}
