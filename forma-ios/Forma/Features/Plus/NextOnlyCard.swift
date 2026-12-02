import SwiftUI

/// „Nur das Nächste“: genau eine Aktion, mit Zeitangabe und Belohnung. Reine Regeln, damit sie testbar sind.
enum NextOnlyRules {
    /// Die eine Aktion. Nimmt die wichtigste der „Jetzt“-Regeln.
    static func action(for day: NextActionRules.Day) -> QuickAction? {
        NextActionRules.actions(for: day).first
    }

    /// Geschätzte Dauer in Minuten. Alles hier ist in zwei Minuten getan, außer Atmen.
    static func minutes(for action: QuickAction) -> Int { action == .breathe ? 3 : 2 }

    /// Das Band „noch 40 Min bis Bettzeit“. Nur zwischen 3 h vor und der Bettzeit selbst, sonst nil.
    static func bedtimeBand(now: Date, bedtime: Date?) -> String? {
        guard let bedtime else { return nil }
        let minutes = Int(bedtime.timeIntervalSince(now) / 60)
        guard (1...180).contains(minutes) else { return nil }
        if minutes < 60 { return "Noch \(minutes) Min bis Bettzeit" }
        let (h, m) = (minutes / 60, minutes % 60)
        return m == 0 ? "Noch \(h) h bis Bettzeit" : "Noch \(h) h \(m) Min bis Bettzeit"
    }

    /// Ruhige Belohnung nach dem Erledigen. Nie ein Vorwurf, nie eine Zahl, die brechen kann.
    static func reward(streakDays: Int) -> String {
        streakDays >= 2 ? "Erledigt. \(streakDays) Tage am Stück, ein freier Tag ist eingeplant." : "Erledigt. Gut gemacht."
    }
}

/// Die eine Karte. Today bindet sie an (siehe coach-stand.md); sie kennt weder Today noch den Tab.
struct NextOnlyCard: View {
    let day: NextActionRules.Day
    var bedtime: Date?
    var streakDays = 0
    let onStart: (QuickAction) -> Void

    @State private var done = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            if let band = NextOnlyRules.bedtimeBand(now: .now, bedtime: bedtime) {
                Label(band, systemImage: "bed.double").font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("next.bedtime")
            }
            if done {
                Label(NextOnlyRules.reward(streakDays: streakDays), systemImage: "checkmark.circle")
                    .font(.formaBody).foregroundStyle(Theme.textPrimary).accessibilityIdentifier("next.reward")
            } else if let action = NextOnlyRules.action(for: day) {
                Button {
                    done = true
                    onStart(action)
                } label: {
                    VStack(alignment: .leading, spacing: Space.s2) {
                        Label(NextActionRules.title(for: action, day: day), systemImage: action.systemImage)
                            .font(.formaHeadline).foregroundStyle(Theme.textPrimary)
                        Text("\(NextOnlyRules.minutes(for: action)) Min").font(.formaCaptionStrong)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Space.s4)
                    .frame(minHeight: 44)
                    .formaGlass(in: RoundedRectangle(cornerRadius: Radius.plate))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("next.action")
            }
        }
        .accessibilityElement(children: .contain)
    }
}
