import SwiftUI

/// Kurze Tipps zu den Katalogübungen (Ergänzung zu Schritten und Fehlern in `ExerciseCatalog`). Allgemeine Hinweise, kein Bild.
enum ExerciseTips {
    static func tips(for name: String) -> [String] { table[name] ?? [] }

    private static let table: [String: [String]] = [
        "Bankdrücken": ["Spotter oder Sicherheitsarme nutzen, sobald es schwer wird.", "Beim Absenken die Unterarme senkrecht halten."],
        "Schrägbankdrücken Kurzhantel": ["Mit 30° anfangen, das schont die Schulter.", "Hanteln erst oben leicht nach innen führen."],
        "Dips": ["Zu schwer? Mit Gummiband oder Dip-Maschine anfangen.", "Nach vorn gebeugt trainiert mehr Brust, aufrecht mehr Trizeps."],
        "Fliegende am Kabel": ["Leichtes Gewicht, volle Dehnung ist wichtiger als Last.", "Höhe der Seilzüge ändert den Reiz: tiefer = obere Brust."],
        "Liegestütz": ["Zu leicht? Füße erhöhen oder Pause unten einlegen.", "Zu schwer? Hände auf eine Bank stellen."],
        "Schulterdrücken": ["Po fest, Rippen unten – so bleibt der Rücken ruhig.", "Stange knapp am Gesicht vorbeiführen."],
        "Seitheben": ["Leichter nehmen, als du denkst. Saubere Wiederholungen zählen.", "Nicht höher als bis zur Schulterhöhe heben."],
        "Face Pulls": ["Hohe Wiederholungen (12–20) passen am besten.", "Gut als Ausgleich zu viel Drücken."],
        "Arnold Press": ["Beim Hochdrücken die Handflächen aus der Drehung öffnen.", "Etwas leichter als normales Schulterdrücken wählen."],
        "Reverse Flys": ["Oberkörper vorbeugen, Rücken gerade, Nacken locker.", "Kleine Gewichte, die hinteren Schultern sind klein."],
        "Klimmzüge": ["Mit einem Band oder negativ (nur absenken) üben.", "Zuerst die Schulterblätter nach unten ziehen, dann beugen."],
        "Langhantelrudern": ["Rücken neutral, Hüfte zurück, Stange nahe am Körper.", "Zum Bauchnabel ziehen, nicht zur Brust."],
        "Latzug": ["Stange zur oberen Brust, nicht hinter den Nacken.", "Ellbogen nach unten führen, nicht die Hände."],
        "Rudern am Kabel": ["Aufrecht sitzen, kein Hin-und-her-Schwingen.", "Am Ende eine Sekunde die Schulterblätter halten."],
        "Kurzhantelrudern einarmig": ["Mit der freien Hand an der Bank abstützen.", "Hantel in einem Bogen zur Hüfte ziehen."],
        "Kreuzheben": ["Stange bleibt am Körper, vor dem Zug Spannung aufbauen.", "Gurte erst nutzen, wenn der Griff vor dem Rücken limitiert."],
        "Shrugs": ["Gerade hoch zu den Ohren, nicht kreisen.", "Oben zwei Sekunden halten."],
        "Hyperextensions": ["Nur bis zur geraden Linie hochgehen, nicht überstrecken.", "Gewicht erst nehmen, wenn das Körpergewicht leicht ist."],
        "Kniebeuge": ["Knie folgen der Fußrichtung, Fersen bleiben am Boden.", "Tiefe so weit, wie der Rücken neutral bleibt."],
        "Rumänisches Kreuzheben": ["Hüfte nach hinten schieben, Knie nur leicht gebeugt.", "Ende der Bewegung ist die Dehnung hinten, nicht der Boden."],
        "Beinpresse": ["Unteren Rücken immer am Polster lassen.", "Knie nicht ganz durchstrecken."],
        "Ausfallschritte": ["Großer Schritt, Oberkörper aufrecht.", "Vorderes Knie über dem Fuß halten."],
        "Beinstrecker": ["Langsam ablassen, oben kurz anspannen.", "Gut zum Aufwärmen der Knie vor Kniebeugen."],
        "Beinbeuger": ["Hüfte bleibt am Polster.", "Beim Zurückführen etwa 3 Sekunden Zeit lassen."],
        "Wadenheben": ["Unten voll dehnen, oben kurz halten.", "Wadenmuskeln mögen längere Spannung und viele Wiederholungen."],
        "Hip Thrust": ["Kinn zur Brust, Rippen unten – Po macht die Arbeit.", "Oben eine Sekunde fest zusammendrücken."],
        "Bulgarian Split Squat": ["Hinterer Fuß locker, vorderer trägt das Gewicht.", "Weiter vorn stehen = mehr Po, näher an der Bank = mehr Oberschenkel."],
        "Bizepscurls": ["Ellbogen am Körper lassen.", "Oben kurz anspannen, unten ganz strecken."],
        "Hammercurls": ["Daumen zeigt nach oben, trainiert auch den Unterarm.", "Abwechselnd oder beidarmig – beides geht."],
        "Langhantelcurls": ["SZ-Stange schont die Handgelenke.", "Nicht mit dem Rücken mitschwingen."],
        "Trizepsdrücken am Kabel": ["Ellbogen fest an den Rippen.", "Unten die Arme komplett strecken."],
        "Überkopf-Trizepsstrecken": ["Ellbogen zeigen nach vorn, nicht zur Seite.", "Dehnung oben bringt viel Muskelreiz."],
        "French Press": ["Mit leichter Stange anfangen, Ellbogen schmal.", "Zur Stirn oder knapp dahinter absenken."],
        "Unterarmcurls": ["Unterarme auf Bank oder Oberschenkel auflegen.", "Hohe Wiederholungen (15–25)."],
        "Plank": ["Rippen runter, Po leicht anspannen, nicht ins Hohlkreuz fallen.", "Lieber 30 saubere Sekunden als eine Minute schlampig."],
        "Seitstütz": ["Hüfte oben halten, Körper bildet eine Linie.", "Beide Seiten gleich lang halten."],
        "Hängendes Beinheben": ["Becken einrollen, nicht nur die Beine schwingen.", "Zu schwer? Mit gebeugten Knien."],
        "Cable Crunch": ["Rücken einrollen, die Hüfte bleibt ruhig.", "Seil am Kopf fixieren, Gewicht moderat."],
        "Ab Wheel": ["Becken eingerollt, Bauch fest – nur so weit rollen, wie du kontrollierst.", "Von den Knien aus beginnen."]
    ]
}

/// Tipps-Abschnitt im Übungsdetail.
struct ExerciseTipsSection: View {
    let name: String
    let equipment: String
    let group: String

    var body: some View {
        let tips = ExerciseTips.tips(for: name)
        if !tips.isEmpty {
            FormaSection(title: "Tipps") {
                Plate {
                    ForEach(Array(tips.enumerated()), id: \.offset) { i, tip in
                        if i > 0 { RowDivider() }
                        Label(tip, systemImage: "lightbulb")
                            .font(.formaBody)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, Space.s4)
                            .padding(.vertical, 14)
                            .accessibilityElement(children: .combine)
                    }
                }
                Text("Allgemeine Hinweise, kein Ersatz für einen Trainer.")
                    .font(.formaCaption).foregroundStyle(Theme.textTertiary).padding(.top, Space.s2)
            }
        }
    }
}

/// Zielmuskeln als Chips: Hauptmuskeln kräftig, Hilfsmuskeln gedämpft.
struct ExerciseTargetChips: View {
    let info: ExerciseInfo

    var body: some View {
        FormaSection(title: "Zielmuskeln") {
            ChipFlow(spacing: Space.s2) {
                ForEach(info.primary) { chip($0.name, strong: true) }
                ForEach(info.secondary) { chip($0.name, strong: false) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Hauptmuskeln: \(info.primary.map(\.name).joined(separator: ", "))." + (info.secondary.isEmpty ? "" : " Hilfsmuskeln: \(info.secondary.map(\.name).joined(separator: ", "))."))
        }
    }

    private func chip(_ text: String, strong: Bool) -> some View {
        Text(text).font(.formaCaptionStrong)
            .foregroundStyle(strong ? Theme.onSelection : Theme.textSecondary)
            .padding(.horizontal, Space.s3).padding(.vertical, 6)
            .background(Capsule().fill(strong ? Theme.selection : Color.white.opacity(0.08)))
    }
}

/// Einfacher Zeilenumbruch für Chips.
struct ChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? 320, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (i, origin) in result.origins.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        var origins: [CGPoint] = []
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (CGSize(width: maxX, height: y + rowHeight), origins)
    }
}
