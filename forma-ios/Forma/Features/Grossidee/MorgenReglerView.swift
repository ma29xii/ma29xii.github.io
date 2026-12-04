import SwiftUI

/// Lädt Modell und Startstellung abseits des Hauptthreads. Gemeinsam für Bildschirm und Kachel.
enum MorgenReglerBerechnung {
    struct Ergebnis: Sendable {
        let modell: ReglerModell
        let start: ReglerFaktoren
    }

    static func laden(_ e: MorgenReglerEingabe) async -> Ergebnis {
        await Task.detached(priority: .userInitiated) {
            let paare = MorgenReglerDaten.paare(historie: e.historie, alkoholGramm: e.alkoholGramm,
                                                spaetKoffeinTage: e.spaetKoffeinTage)
            let start = MorgenReglerDaten.start(heute: e.heute, historie: e.historie, alkoholGramm: e.alkoholGramm,
                                                spaetKoffeinTage: e.spaetKoffeinTage)
            return Ergebnis(modell: ReglerModell.lerne(paare), start: start)
        }.value
    }
}

private func zahl(_ wert: Double) -> String {
    wert.formatted(.number.precision(.fractionLength(0...1)).locale(.german))
}

/// Der Morgen-Regler. Texte liegen direkt auf dem Hintergrund, Glas nur für Bedienelemente.
struct MorgenReglerView: View {
    let eingabe: MorgenReglerEingabe
    var konto = ReglerTrefferKonto()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var modell = ReglerModell.leer
    @State private var faktoren = ReglerFaktoren(schlafStunden: 7.5, belastung: 30, drinks: 0, spaetKoffein: false)
    @State private var geladen = false
    @State private var zielWert = 75
    @State private var treffer: [ReglerTreffer] = []
    @State private var gemerkt = false
    /// Prognose aus den echten Werten des Abends (ohne verschobene Regler).
    @State private var echtePrognose = 60

    private var prognose: ReglerPrognose { modell.prognose(faktoren) }
    private var farbe: Color { ColorRoles.current.recovery(value: prognose.wert) }
    private var hebel: [ReglerHebel] { modell.hebel(faktoren) }
    private var ziel: ReglerZiel { modell.ziel(zielWert, von: faktoren) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s6) {
                kopf
                regler
                hebelListe
                zielRechner
                morgenBelastung
                trefferKonto
                hinweis
            }
            .padding(.horizontal, Space.s5)
            .padding(.vertical, Space.s5)
        }
        .scrollIndicators(.hidden)
        .background { Theme.screenGradient.ignoresSafeArea() }
        .navigationTitle("Morgen-Regler")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: eingabe.historie.count) {
            let e = await MorgenReglerBerechnung.laden(eingabe)
            modell = e.modell
            if !geladen { faktoren = e.start; geladen = true }
            echtePrognose = e.modell.prognose(e.start).wert
            treffer = konto.gleicheAb(echt: eingabe.echteErholung)
            // Abends die Prognose aus den echten Werten des Tages automatisch merken (der Plan wird separat geführt).
            let kalender = Calendar.forma
            if kalender.component(.hour, from: .now) >= MorgenReglerDaten.merkStunde {
                konto.speichere(prognose: echtePrognose, fuer: kalender.startOfDay(for: .now).adding(days: 1))
                treffer = konto.laden()
            }
        }
    }

    // MARK: Kopf

    private var kopf: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Erholung morgen früh")
                .font(.formaCaptionStrong)
                .foregroundStyle(Theme.textSecondary)
            Text("\(prognose.wert)")
                .font(.formaHero)
                .foregroundStyle(farbe)
                .contentTransition(.numericText(value: Double(prognose.wert)))
                .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: prognose.wert)
            Text("80-%-Bereich \(prognose.von) bis \(prognose.bis)")
                .font(.formaBody)
                .foregroundStyle(Theme.textSecondary)
            Text(datenbasis)
                .font(.formaCaption)
                .foregroundStyle(Theme.textTertiary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Erholung morgen früh \(prognose.wert), 80-Prozent-Bereich \(prognose.von) bis \(prognose.bis). \(datenbasis)")
    }

    private var datenbasis: String {
        if modell.anzahl == 0 { return "Noch keine eigenen Daten: Richtwerte, nur grobe Schätzung." }
        let anteil = Int((modell.eigenerAnteil * 100).rounded())
        // Das Ziel ist dein Erholungswert; er enthält den Schlafwert selbst, der Schlaf-Zusammenhang ist daher teils die Formel.
        let basis = "Prognose deines Erholungswerts, aus \(modell.anzahl) Tagen, \(anteil) % deine Daten."
        return modell.istSchaetzung ? basis + " Noch Richtwerte." : basis
    }

    // MARK: Regler

    private var regler: some View {
        VStack(alignment: .leading, spacing: Space.s5) {
            reglerZeile("Schlaf", wert: "\(zahl(faktoren.schlafStunden)) h", gewicht: modell.gewichte[0], einheit: "pro Stunde") {
                Slider(value: $faktoren.schlafStunden, in: 4...10, step: 0.5)
            }
            reglerZeile("Belastung heute", wert: belastungText, gewicht: modell.gewichte[1] * 2, einheit: "pro 20 Strain") {
                Slider(value: $faktoren.belastung, in: 0...100, step: 5)
            }
            alkoholZeile
            Toggle(isOn: $faktoren.spaetKoffein) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Koffein nach 15 Uhr").font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                    Text("\(vorzeichen(modell.gewichte[3])) Punkte, wenn ja")
                        .font(.formaCaption).foregroundStyle(Theme.textTertiary)
                }
            }
            .tint(Theme.accent)
        }
        .sensoryFeedback(.selection, trigger: faktoren)
    }

    private var belastungText: String {
        switch faktoren.belastung {
        case ..<15: "Ruhetag"
        case ..<40: "Locker"
        case ..<65: "Mittel"
        default: "Hart"
        }
    }

    private func reglerZeile<C: View>(_ titel: String, wert: String, gewicht: Double, einheit: String,
                                      @ViewBuilder regler: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text(titel).font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(wert).font(.formaValue).foregroundStyle(Theme.textPrimary)
            }
            regler().tint(Theme.accent)
            Text("\(vorzeichen(gewicht)) Punkte \(einheit), \(modell.istSchaetzung ? "Richtwert" : "bei dir gelernt")")
                .font(.formaCaption).foregroundStyle(Theme.textTertiary)
        }
    }

    private var alkoholZeile: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Alkohol").font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                Text("\(vorzeichen(modell.gewichte[2])) Punkte pro Getränk")
                    .font(.formaCaption).foregroundStyle(Theme.textTertiary)
            }
            Spacer()
            FormaGlassGroup(spacing: Space.s2) {
                HStack(spacing: Space.s2) {
                    schritt("minus", "Ein Getränk weniger") { faktoren.drinks = max(0, faktoren.drinks - 1) }
                    Text(zahl(faktoren.drinks)).font(.formaNumber).frame(minWidth: 28)
                        .foregroundStyle(Theme.textPrimary)
                    schritt("plus", "Ein Getränk mehr") { faktoren.drinks = min(12, faktoren.drinks + 1) }
                }
            }
        }
    }

    private func schritt(_ symbol: String, _ label: String, _ aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            Image(systemName: symbol).font(.body.weight(.semibold)).frame(width: 40, height: 40)
        }
        .buttonStyle(.plain)
        .formaGlass(in: Circle())
        .accessibilityLabel(label)
    }

    private func vorzeichen(_ w: Double) -> String {
        (w >= 0 ? "+" : "−") + zahl(abs(w))
    }

    // MARK: Hebel

    @ViewBuilder private var hebelListe: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("Was am meisten bringt").font(.formaSection).foregroundStyle(Theme.textPrimary)
            if hebel.isEmpty {
                Text("Mit dieser Einstellung ist nichts mehr zu holen. Gut so.")
                    .font(.formaBody).foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(hebel) { h in
                    Button {
                        faktoren = h.danach
                    } label: {
                        HStack {
                            Text(h.titel).font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                            Spacer()
                            Text("+\(zahl(h.gewinn))").font(.formaValue).foregroundStyle(Theme.accent)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Übernimmt den Schritt")
                }
            }
        }
    }

    // MARK: Zielrechner

    private var zielRechner: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack {
                Text("Ich will morgen").font(.formaSection).foregroundStyle(Theme.textPrimary)
                Spacer()
                FormaGlassGroup(spacing: Space.s2) {
                    HStack(spacing: Space.s2) {
                        schritt("minus", "Ziel senken") { zielWert = max(40, zielWert - 5) }
                        Text("\(zielWert)").font(.formaNumber).frame(minWidth: 36).foregroundStyle(Theme.textPrimary)
                        schritt("plus", "Ziel erhöhen") { zielWert = min(95, zielWert + 5) }
                    }
                }
            }
            if prognose.wert >= zielWert {
                Text("Schon erreicht mit deiner Einstellung.").font(.formaBody).foregroundStyle(Theme.textSecondary)
            } else if ziel.schritte.isEmpty {
                Text("Dafür gibt es hier keinen Hebel.").font(.formaBody).foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(Array(ziel.schritte.enumerated()), id: \.offset) { i, h in
                    Text("\(i + 1). \(h.titel) (+\(zahl(h.gewinn)))")
                        .font(.formaBody).foregroundStyle(Theme.textPrimary)
                }
                Text(ziel.erreicht ? "Damit landest du bei \(ziel.ergebnis.wert)."
                     : "So kommst du auf \(ziel.ergebnis.wert), mehr gibt dein Abend nicht her.")
                    .font(.formaCaption).foregroundStyle(Theme.textTertiary)
                Button("Schritte übernehmen") { if let letzter = ziel.schritte.last { faktoren = letzter.danach } }
                    .buttonStyle(.glass)
            }
        }
    }

    // MARK: Morgen, Konto, Hinweis

    private var morgenBelastung: some View {
        let b = ReglerModell.belastungsbereich(erholung: prognose.wert)
        return VStack(alignment: .leading, spacing: Space.s2) {
            Text("Morgen passt").font(.formaSection).foregroundStyle(Theme.textPrimary)
            Text("Belastung \(b.lowerBound) bis \(b.upperBound)")
                .font(.formaBodyLarge).foregroundStyle(Theme.textSecondary)
            Button(gemerkt ? "Plan gemerkt" : "Plan merken") {
                // „Morgen“ hängt am heutigen Datum, nicht am letzten Datensatz.
                let morgen = Calendar.forma.startOfDay(for: .now).adding(days: 1)
                konto.merkePlan(prognose.wert, prognose: echtePrognose, fuer: morgen)
                treffer = konto.laden()
                gemerkt = true
            }
            .buttonStyle(.glassProminent)
            .disabled(gemerkt)
        }
    }

    @ViewBuilder private var trefferKonto: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Wie gut stimmt es?").font(.formaSection).foregroundStyle(Theme.textPrimary)
            if let t = ReglerTrefferKonto.mittlereAbweichung(treffer) {
                Text("Letzte \(t.anzahl) Prognosen: im Schnitt \(zahl(t.punkte)) Punkte daneben.")
                    .font(.formaBody).foregroundStyle(Theme.textSecondary)
            } else {
                Text("Merke dir abends die Prognose. Am Morgen danach wird sie gegen deine echte Erholung geprüft, ab 3 Prüfungen steht hier die Trefferquote.")
                    .font(.formaBody).foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private var hinweis: some View {
        Text("Rechnung aus deinen eigenen Tagen, Beobachtung und keine Ursache. Die Startwerte sind Richtwerte, keine Studienwerte, und weichen sich auf, je mehr Daten du hast.")
            .font(.formaCaption).foregroundStyle(Theme.textTertiary)
    }
}

/// Zeile für Today: Text auf dem Hintergrund, ohne Kasten. Tipp ruft `action` auf (Bildschirm öffnen).
struct MorgenReglerKachel: View {
    let eingabe: MorgenReglerEingabe
    let action: () -> Void
    @State private var ergebnis: MorgenReglerBerechnung.Ergebnis?

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Morgen-Regler").font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                    Text(zeile).font(.formaHeadline).foregroundStyle(Theme.textPrimary)
                    Text("Abend planen, Erholung schätzen").font(.formaCaption).foregroundStyle(Theme.textTertiary)
                }
                Spacer()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .task(id: eingabe.historie.count) { ergebnis = await MorgenReglerBerechnung.laden(eingabe) }
    }

    private var zeile: String {
        guard let e = ergebnis else { return "Rechnet …" }
        // Vor dem Abend ist die Belastung des Tages noch offen, eine Zahl wäre zu optimistisch.
        guard Calendar.forma.component(.hour, from: .now) >= MorgenReglerDaten.abendStunde else { return "Abends planen" }
        if e.modell.istSchaetzung { return "Noch zu wenig Daten, grobe Schätzung" }
        let p = e.modell.prognose(e.start)
        return "Morgen etwa \(p.wert) (\(p.von) bis \(p.bis))"
    }
}
