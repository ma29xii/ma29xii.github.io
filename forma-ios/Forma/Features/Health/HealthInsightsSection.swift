import SwiftUI

/// Leerer Zustand ohne Daten: sagt in einem ruhigen Satz, was fehlt und wohin es führt (Erststart, keine Verbindung).
struct HealthEmptyNote: View {
    @Environment(DataHub.self) private var hub
    @Environment(AppState.self) private var app

    var body: some View {
        let hasData = hub.longDays.contains { day in MetricSeries.allCases.contains { day.hasMeasurement(for: $0) } }
        if !hub.isSample, !hasData {
            VStack(alignment: .leading, spacing: Space.s2) {
                Text(message).font(.formaBody).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button { app.showProfile = true } label: {
                    Text("Datenquellen öffnen").font(.formaRowTitle).frame(minHeight: 44)
                }
                .accessibilityIdentifier("health.empty.sources")
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("health.empty")
        }
    }

    private var message: String {
        switch hub.google {
        case .connected:
            "Verbunden, aber noch ohne Messwerte. Sie erscheinen nach dem nächsten Abruf; ziehe die Seite nach unten, um sofort zu laden."
        case .connecting:
            "Verbindung wird aufgebaut. Gleich lädt Health deine Werte."
        default:
            "Noch keine Gesundheitsdaten. Verbinde Google Health oder übernimm Apple Health per Kurzbefehl, dann füllt sich diese Seite."
        }
    }
}

/// Zwei ruhige Abschnitte unter den Messwerten: „Dein Tag-Zwilling“ (ähnlichster früherer Morgen) und „Zeitkapsel“
/// (heute gegen vor 1 Monat, 3 Monaten, 1 Jahr). Rechnung aus `DayTwinFinder` und `TimeCapsule`; ohne Glaskasten.
/// Erscheint nur mit echten Daten und mindestens 14 Tagen Historie (Tag-Zwilling) beziehungsweise passendem Vergleichstag.
struct HealthInsightsSection: View {
    @Environment(DataHub.self) private var hub
    @State private var journal: [String: Set<JournalTag>] = [:]
    @State private var pickedPixel: YearPixels.Zelle?
    @State private var pixels: [YearPixels.Zelle] = []
    @State private var twins: [DayTwinFinder.Treffer] = []
    @State private var lines: [TimeCapsule.Zeile] = []
    @State private var helps: [HelpAnalysis.Befund] = []

    var body: some View {
        Group {
            if !hub.isSample {
                if !twins.isEmpty || !lines.isEmpty || !pixels.isEmpty || !helps.isEmpty {
                    VStack(alignment: .leading, spacing: Space.s5) {
                        if !helps.isEmpty { help(helps) }
                        if let best = twins.first { twin(best, all: twins) }
                        if !lines.isEmpty { capsule(lines) }
                        if !pixels.isEmpty { year(pixels) }
                    }
                    .accessibilityIdentifier("health.insights")
                }
            }
        }
        // Rechnung (rund 740 Snapshot-Lesungen) nur bei neuen Daten, nicht bei jedem Render.
        .task(id: hub.longDays.count) {
            journal = JournalStore.standard.load()
            guard !hub.isSample else { twins = []; lines = []; helps = []; pixels = []; return }
            let calendar = Calendar.forma
            let today = calendar.startOfDay(for: .now)
            let days = hub.longDays
            twins = twinMatches(days: days, today: today)
            lines = capsuleLines(days: days, today: today, calendar: calendar)
            helps = helpFindings(days: days, calendar: calendar)
            pixels = yearPixels(today: today, calendar: calendar)
        }
    }

    // MARK: Jahr in Pixeln, Was hat geholfen

    /// Je Tag der Mittelwert aus eingefrorenem Erholungs- und Schlafwert. Erst ab 7 Tagen mit Wert sichtbar.
    private func yearPixels(today: Date, calendar: Calendar) -> [YearPixels.Zelle] {
        var scored = 0
        let pixelDays: [PixelDay] = (0..<371).map { offset in
            let date = today.adding(days: -offset)
            let parts = hub.snapshot(on: date).map { [$0.recovery, $0.sleepScore].compactMap { $0.map(Double.init) } } ?? []
            let score = parts.isEmpty ? nil : parts.reduce(0, +) / Double(parts.count)
            if score != nil { scored += 1 }
            return PixelDay(date: date, score: score)
        }
        guard scored >= 7 else { return [] }
        return YearPixels.zellen(tage: pixelDays, ende: today, calendar: calendar)
    }

    /// Eigene Tags (Journal) gegen die HRV am Folgetag. Nur klare Befunde und „unklar“; „zu wenig“ bleibt unsichtbar.
    private func helpFindings(days: [DayMetrics], calendar: Calendar) -> [HelpAnalysis.Befund] {
        guard !journal.isEmpty else { return [] }
        let hrvByDay = Dictionary(days.compactMap { day in day.hrv.map { (day.date, $0) } }, uniquingKeysWith: { _, last in last })
        let helpDays = days.map { day in
            HelpDay(date: day.date,
                    tags: Set((journal[DaySnapshotStore.key(day.date, calendar: calendar)] ?? []).map(\.title)),
                    outcome: hrvByDay[day.date.adding(days: 1)])
        }
        return HelpAnalysis.auswerten(tage: helpDays).filter { $0.urteil != .zuWenig }
    }

    private func year(_ cells: [YearPixels.Zelle]) -> some View {
        let columns = 53
        return VStack(alignment: .leading, spacing: Space.s2) {
            DashboardHeading(title: "Dein Jahr")
            Canvas { context, size in
                let width = size.width / CGFloat(columns), height = size.height / 7
                for cell in cells {
                    let rect = CGRect(x: CGFloat(cell.spalte) * width + 1, y: CGFloat(cell.zeile) * height + 1,
                                      width: max(1, width - 2), height: max(1, height - 2))
                    context.fill(Path(roundedRect: rect, cornerRadius: 2),
                                 with: .color(YearPixels.farbe(cell.score.map(YearPixels.wetter))))
                }
                if let picked = pickedPixel {
                    let rect = CGRect(x: CGFloat(picked.spalte) * width, y: CGFloat(picked.zeile) * height, width: width, height: height)
                    context.stroke(Path(roundedRect: rect, cornerRadius: 2), with: .color(Theme.textPrimary), lineWidth: 1.5)
                }
            }
            .aspectRatio(CGFloat(columns) / 7, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .local) { point in
                            guard let hit = YearPixels.zelle(at: point, size: proxy.size, wochen: columns) else { return }
                            pickedPixel = cells.first { $0.spalte == hit.spalte && $0.zeile == hit.zeile }
                        }
                }
            }
            .sensoryFeedback(.selection, trigger: pickedPixel?.date)
            Group {
                if let picked = pickedPixel {
                    Text("\(picked.date.formatted(.dateTime.weekday(.wide).day().month(.wide))): \(picked.score.map { YearPixels.wetter(score: $0).titel } ?? "keine Daten")")
                } else {
                    Text("Tippe auf einen Tag.").foregroundStyle(Theme.textSecondary)
                }
            }
            .font(.formaCaption)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dein Jahr in Pixeln: \(YearPixels.verteilung(cells).map { "\($0.value) Tage \($0.key.titel)" }.sorted().joined(separator: ", "))")
        .accessibilityIdentifier("health.year")
    }

    private func help(_ findings: [HelpAnalysis.Befund]) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            DashboardHeading(title: "Was hat wirklich geholfen?")
            ForEach(findings.prefix(5)) { finding in
                HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                    Image(systemName: helpSymbol(finding.urteil))
                        .foregroundStyle(helpTint(finding.urteil))
                        .frame(width: 22)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(finding.tag).font(.formaRowTitle)
                        Text(helpLine(finding)).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
            Text("HRV am Folgetag, aus deinen eigenen Tagen. Ein Hinweis, kein Beweis.")
                .font(.formaMicro)
                .foregroundStyle(Theme.textTertiary)
        }
        .accessibilityIdentifier("health.help")
    }

    private func helpSymbol(_ verdict: HelpAnalysis.Urteil) -> String {
        switch verdict {
        case .hilft: "arrow.up.circle"
        case .schadet: "arrow.down.circle"
        case .unklar, .zuWenig: "questionmark.circle"
        }
    }

    private func helpTint(_ verdict: HelpAnalysis.Urteil) -> Color {
        switch verdict {
        case .hilft: Theme.younger
        case .schadet: Theme.older
        case .unklar, .zuWenig: Theme.textSecondary
        }
    }

    private func helpLine(_ finding: HelpAnalysis.Befund) -> String {
        switch finding.urteil {
        case .unklar, .zuWenig: "Kein erkennbarer Unterschied (\(finding.mit) Tage)."
        case .hilft, .schadet:
            "\(finding.differenz >= 0 ? "+" : "−")\(Format.number(abs(finding.differenz), decimals: 1)) ms gegenüber Tagen ohne (\(finding.mit) Tage)."
        }
    }

    // MARK: Rechnung

    private func twinMatches(days: [DayMetrics], today: Date) -> [DayTwinFinder.Treffer] {
        guard let now = days.last(where: { $0.date == today }) else { return [] }
        let target = TwinDay(date: now.date, hrv: now.hrv, restingHR: now.restingHR,
                             sleepHours: now.sleep.map { $0.asleep / 3600 })
        let history = days.filter { $0.date < today }.map { day in
            TwinDay(date: day.date, hrv: day.hrv, restingHR: day.restingHR, sleepHours: day.sleep.map { $0.asleep / 3600 },
                    nextDayRecovery: hub.snapshot(on: day.date.adding(days: 1))?.recovery.map(Double.init))
        }
        return DayTwinFinder.finde(heute: target, historie: history)
    }

    private func capsuleLines(days: [DayMetrics], today: Date, calendar: Calendar) -> [TimeCapsule.Zeile] {
        guard let now = days.last(where: { $0.date == today }) else { return [] }
        func capsule(_ day: DayMetrics) -> CapsuleDay { CapsuleDay(date: day.date, restingHR: day.restingHR, hrv: day.hrv) }
        return TimeCapsule.zeilen(heute: capsule(now), historie: days.filter { $0.date < today }.map(capsule), calendar: calendar)
    }

    // MARK: Anzeige

    private func twin(_ best: DayTwinFinder.Treffer, all: [DayTwinFinder.Treffer]) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(alignment: .firstTextBaseline) {
                DashboardHeading(title: "Dein Tag-Zwilling")
                Spacer(minLength: Space.s2)
                Text("\(best.aehnlichkeit) % ähnlich")
                    .font(.formaCaptionStrong.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }
            Text("Am \(best.tag.date.formatted(.dateTime.day().month(.wide))) warst du fast gleich drauf: HRV \(Int(best.tag.hrv ?? 0)), Ruhepuls \(Int(best.tag.restingHR ?? 0)), Schlaf \(Format.number(best.tag.sleepHours ?? 0, decimals: 1)) h.")
                .font(.formaBody)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let recovery = DayTwinFinder.erwarteteErholung(all) {
                Text("Danach lag deine Erholung im Schnitt bei \(Int(recovery.rounded())).")
                    .font(.formaRowTitle)
            }
            let tips = DayTwinFinder.empfehlung(all).prefix(3)
            if !tips.isEmpty {
                Text("Das lief an den besten Tagen: \(tips.joined(separator: ", ")).")
                    .font(.formaCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Text("Ähnlichkeit, kein Beweis für Ursache und Wirkung.")
                .font(.formaMicro)
                .foregroundStyle(Theme.textTertiary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("health.twin")
    }

    private func capsule(_ lines: [TimeCapsule.Zeile]) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            DashboardHeading(title: "Zeitkapsel")
            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline) {
                    Text("\(line.name), \(line.vergleich)")
                        .font(.formaBody)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Space.s2)
                    Text(signed(line.diff, unit: line.einheit))
                        .font(.formaValue)
                        .foregroundStyle(tint(line.besser))
                }
                .frame(minHeight: 28)
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("health.capsule")
    }

    private func signed(_ value: Double, unit: String) -> String {
        let rounded = (value * 10).rounded() / 10
        let sign = rounded == 0 ? "" : (rounded < 0 ? "−" : "+")
        return sign + Format.number(abs(rounded), decimals: 1) + " " + unit
    }

    private func tint(_ better: Bool?) -> Color {
        guard let better else { return Theme.textSecondary }
        return better ? Theme.younger : Theme.older
    }
}
