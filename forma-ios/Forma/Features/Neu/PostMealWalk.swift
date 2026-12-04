import SwiftUI
import UserNotifications

/// „Nach-dem-Essen-Gang“: 10 Minuten gehen nach der Mahlzeit. Erinnert, zählt mit, wertet aus.
enum PostMealWalk {
    /// So lange nach dem Essen kommt die Erinnerung.
    static let wartezeit: TimeInterval = 10 * 60
    /// So lange nach dem Essen zählt ein Gang.
    static let fenster: TimeInterval = 45 * 60
    /// Schritte im Fenster, ab denen der Gang als erledigt gilt (10 Minuten Gehen sind rund 1000).
    static let zielSchritte = 600
    static let kennung = "forma.postmeal"

    struct Schritte: Sendable, Equatable {
        let von: Date
        let anzahl: Int
    }

    enum Ergebnis: Sendable, Equatable {
        case erledigt(Int), zuWenig(Int)
        var schritte: Int { switch self { case .erledigt(let n), .zuWenig(let n): n } }
    }

    /// Schritte, die zwischen Essensende und Ende des Fensters lagen.
    static func auswerten(mealEnd: Date, schritte: [Schritte]) -> Ergebnis {
        let ende = mealEnd.addingTimeInterval(fenster)
        let n = schritte.filter { $0.von >= mealEnd && $0.von < ende }.reduce(0) { $0 + $1.anzahl }
        return n >= zielSchritte ? .erledigt(n) : .zuWenig(n)
    }

    /// Anteil der Erinnerungen, nach denen wirklich gegangen wurde (0 bis 1).
    static func quote(_ ergebnisse: [Ergebnis]) -> Double {
        guard !ergebnisse.isEmpty else { return 0 }
        let ok = ergebnisse.filter { if case .erledigt = $0 { true } else { false } }.count
        return Double(ok) / Double(ergebnisse.count)
    }

    /// Verbleibende Sekunden bis zur Erinnerung, nie negativ.
    static func rest(mealEnd: Date, jetzt: Date) -> TimeInterval {
        max(0, mealEnd.addingTimeInterval(wartezeit).timeIntervalSince(jetzt))
    }

    /// Die Mitteilung. Liegt der Zeitpunkt schon hinter uns, kommt sie in einer Sekunde.
    static func anfrage(mealEnd: Date, jetzt: Date, mahlzeit: String) -> UNNotificationRequest {
        let inhalt = UNMutableNotificationContent()
        inhalt.title = "Kurz gehen?"
        inhalt.body = "\(mahlzeit) ist 10 Minuten her. Ein kleiner Spaziergang hält die Energie oben."
        inhalt.sound = .default
        let warten = max(1, rest(mealEnd: mealEnd, jetzt: jetzt))
        return UNNotificationRequest(identifier: kennung, content: inhalt,
                                     trigger: UNTimeIntervalNotificationTrigger(timeInterval: warten, repeats: false))
    }

    /// Fragt bei Bedarf nach der Erlaubnis und plant dann. `false`, wenn nicht erlaubt oder Fehler:
    /// dann den Schalter in der Oberfläche zurückstellen.
    static func planen(mealEnd: Date, mahlzeit: String) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        do {
            try await center.add(anfrage(mealEnd: mealEnd, jetzt: .now, mahlzeit: mahlzeit))
            return true
        } catch { return false }
    }
}

/// Karte mit Countdown. `onPlanen` startet die Planung, die Ansicht selbst fasst nichts an.
struct PostMealWalkCard: View {
    let mealEnd: Date
    var mahlzeit: String = "Essen"
    let onPlanen: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let rest = PostMealWalk.rest(mealEnd: mealEnd, jetzt: ctx.date)
            let anteil = 1 - rest / PostMealWalk.wartezeit
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(.secondary.opacity(0.2), lineWidth: 6)
                    Circle().trim(from: 0, to: anteil)
                        .stroke(.green, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "figure.walk").font(.title3)
                }
                .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(rest > 0 ? "Gang in \(Int(rest) / 60):\(String(format: "%02d", Int(rest) % 60))" : "Jetzt 10 Minuten gehen")
                        .font(.headline.monospacedDigit())
                    Text("Nach \(mahlzeit) hält ein kurzer Gang die Energie oben.").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button("Erinnern", action: onPlanen).buttonStyle(.glass)
            }
            .padding(16)
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
        }
    }
}
