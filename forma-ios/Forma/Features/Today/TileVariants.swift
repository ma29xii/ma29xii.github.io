import SwiftUI

// Neue Today-Kacheln nach Maxis Auswahl (03.12.): Bausteine und reine Rechenregeln.
// Farben kommen nur aus Theme/StressZone/DashboardRing, keine festen Hexwerte.

/// Reine Regeln der Kacheln, damit sie ohne Oberfläche testbar sind.
enum TileVariantRules {
    /// Gefüllte Tropfen von `count` (gerundet); ohne Ziel oder Menge keiner.
    nonisolated static func filledDrops(total: Double, goal: Double, count: Int = 8) -> Int {
        guard goal > 0, total.isFinite, total > 0 else { return 0 }
        return min(count, Int((total / goal * Double(count)).rounded()))
    }

    /// Countdown bis zur Bettzeit: leer ab `horizon` Minuten davor, voll bei Bettzeit.
    nonisolated static func countdownFraction(minutesUntilBed: Double, horizon: Double = 8 * 60) -> Double {
        guard minutesUntilBed.isFinite, horizon > 0 else { return 0 }
        return min(1, max(0, 1 - minutesUntilBed / horizon))
    }

    /// „3:10“ bis zur Bettzeit, „jetzt“ ab der Bettzeit.
    nonisolated static func countdownText(minutesUntilBed: Double) -> String {
        guard minutesUntilBed.isFinite, minutesUntilBed > 0 else { return "jetzt" }
        let total = Int(minutesUntilBed.rounded(.up))
        return "\(total / 60):" + String(format: "%02d", total % 60)
    }

    /// Stress 0 bis 3 als Anteil auf dem Halbkreis.
    nonisolated static func gaugeFraction(stress: Double) -> Double {
        stress.isFinite ? min(1, max(0, stress / 3)) : 0
    }

    /// Ruhige Phasen als Abschnitte des Tages (0 bis 1); aneinandergrenzende werden zusammengefasst.
    nonisolated static func calmSegments(slots: [StressSlot], dayStart: Date) -> [ClosedRange<Double>] {
        let day: TimeInterval = 24 * 3600
        var result: [ClosedRange<Double>] = []
        for slot in slots.sorted(by: { $0.start < $1.start }) {
            guard let value = slot.value, StressZone(value: value) == .low else { continue }
            let from = min(1, max(0, slot.start.timeIntervalSince(dayStart) / day))
            let to = min(1, max(0, slot.end.timeIntervalSince(dayStart) / day))
            guard to > from else { continue }
            if let last = result.last, from - last.upperBound < 0.002 {
                result[result.count - 1] = last.lowerBound...max(last.upperBound, to)
            } else {
                result.append(from...to)
            }
        }
        return result
    }

    /// Balkenhöhe für Wochentage: Anteil 0 bis 1 aus Recovery, fehlend bleibt leer.
    nonisolated static func barFraction(_ value: Int?) -> Double {
        value.map { min(1, max(0, Double($0) / 100)) } ?? 0
    }

    /// Mittelwert der vorhandenen Werte, ohne Werte `nil`.
    nonisolated static func average(_ values: [Int?]) -> Int? {
        let present = values.compactMap { $0 }
        return present.isEmpty ? nil : Int((Double(present.reduce(0, +)) / Double(present.count)).rounded())
    }
}

/// Kleine Kapsel mit Punkt und Text.
struct TileChip: View {
    let text: String
    var tint: Color?

    var body: some View {
        HStack(spacing: Space.s1) {
            if let tint { Circle().fill(tint).frame(width: 7, height: 7) }
            Text(text).font(.formaMicro).foregroundStyle(Theme.textPrimary).lineLimit(1)
        }
        .padding(.horizontal, Space.s2)
        .padding(.vertical, Space.s1)
        .background(Theme.track, in: Capsule())
        .fixedSize(horizontal: true, vertical: true)
    }
}

/// Recovery, Schlaf und Strain als drei Kapseln in den Ringfarben.
struct RingChips: View {
    let snapshot: DashboardDay

    var body: some View {
        // Schmale Breite oder große Schrift: Kapseln untereinander statt abgeschnitten nebeneinander.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s2) { chips }
            VStack(alignment: .leading, spacing: Space.s2) { chips }
        }
    }

    @ViewBuilder private var chips: some View {
        ForEach([RingKind.recovery, .sleep, .strain], id: \.self) { kind in
            if let value = snapshot.value(for: kind) {
                TileChip(text: "\(kind.title) \(value)", tint: DashboardRing.tint(kind: kind, value: value))
            }
        }
    }
}

/// Halbkreis von ruhig bis angespannt mit Zeiger (0 bis 3).
struct StressGaugeNeedle: View {
    let stress: Double

    var body: some View {
        let fraction = TileVariantRules.gaugeFraction(stress: stress)
        GeometryReader { proxy in
            let radius = min(proxy.size.width / 2, proxy.size.height)
            // Gerade Enden mit festem Abstand (4 pt) statt runder Kappen: so berühren sich Grün, Gelb und Rot nie.
            let gap = 2 / (2 * Double.pi * max(1, radius - 6))
            ZStack(alignment: .bottom) {
                ForEach(StressZone.allCases) { zone in
                    let from = Double(zone.rawValue) / 3
                    Circle()
                        .trim(from: from / 2 + gap, to: (from + 1 / 3) / 2 - gap)
                        .rotation(.degrees(180))
                        .stroke(zone.tint, style: StrokeStyle(lineWidth: 12, lineCap: .butt))
                        .frame(width: 2 * radius - 12, height: 2 * radius - 12)
                        .frame(height: radius, alignment: .top)
                        .offset(y: 6)
                }
                Capsule()
                    .fill(Theme.textPrimary)
                    .frame(width: 4, height: radius - 28)
                    .rotationEffect(.degrees((fraction - 0.5) * 180), anchor: .bottom)
                Circle().fill(Theme.textPrimary).frame(width: 12, height: 12)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// Ring mit Zahl in der Mitte.
struct TileRing: View {
    let fraction: Double
    let tint: Color
    var line: CGFloat = 9

    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: line)
            Circle()
                .trim(from: 0, to: CGFloat(min(1, max(0, fraction))))
                .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(line / 2)
    }
}

// MARK: Energie (C): Ring mit Aufgeladen und Verbraucht

struct EnergyRingMeter: View {
    let energy: Int?
    let changes: (gained: Int, spent: Int)?
    @ScaledMetric(relativeTo: .title3) private var ringSize = 84.0

    var body: some View {
        DashboardCard {
            VStack(alignment: .leading, spacing: Space.s3) {
                Label("Energie", systemImage: "bolt.fill")
                    .font(.formaCaptionStrong)
                    .foregroundStyle(Theme.textSecondary)
                if let energy {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Space.s4) {
                            ring(energy)
                            details(changes)
                            Spacer(minLength: 0)
                        }
                        VStack(alignment: .leading, spacing: Space.s3) {
                            ring(energy)
                            details(changes)
                        }
                    }
                } else {
                    Text("Keine Messung").font(.formaBody).foregroundStyle(Theme.textSecondary)
                }
            }
            .cardPadding()
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
    }

    private func ring(_ energy: Int) -> some View {
        TileRing(fraction: Double(energy) / 100, tint: Theme.strain)
            .frame(width: ringSize, height: ringSize)
            .overlay {
                Text("\(energy) %")
                    .font(.formaRowTitle.monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(.horizontal, Space.s3)
                    .formaNumberTransition(Double(energy))
            }
    }

    @ViewBuilder private func details(_ changes: (gained: Int, spent: Int)?) -> some View {
        if let changes {
            VStack(alignment: .leading, spacing: Space.s2) {
                Label("+\(changes.gained) aufgeladen", systemImage: "arrow.up")
                    .foregroundStyle(Theme.younger)
                Label("−\(changes.spent) verbraucht", systemImage: "arrow.down")
                    .foregroundStyle(Theme.textPrimary)
            }
            .font(.formaCaptionStrong.monospacedDigit())
        }
    }
}

// MARK: Schlafplan (C): Countdown-Ring

struct SleepPlanCountdown: View {
    let window: SleepPlanner.Window?
    let wake: Date?
    var badge: String?
    let now: Date
    @ScaledMetric(relativeTo: .title3) private var ringSize = 84.0

    var body: some View {
        DashboardCard {
            VStack(alignment: .leading, spacing: Space.s3) {
                HStack(spacing: Space.s2) {
                    DashboardHeading(title: "Schlafplan")
                    if let badge { Text(badge).font(.formaMicro).foregroundStyle(Theme.textSecondary) }
                }
                if let window {
                    let minutes = window.bed.timeIntervalSince(now) / 60
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Space.s4) {
                            ring(minutes)
                            times(window)
                            Spacer(minLength: 0)
                        }
                        VStack(alignment: .leading, spacing: Space.s3) {
                            ring(minutes)
                            times(window)
                        }
                    }
                } else {
                    Text("Kein Schlafplan").font(.formaBody).foregroundStyle(Theme.textSecondary)
                }
            }
            .cardPadding()
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
    }

    private func ring(_ minutes: Double) -> some View {
        TileRing(fraction: TileVariantRules.countdownFraction(minutesUntilBed: minutes), tint: Theme.sleep)
            .frame(width: ringSize, height: ringSize)
            .overlay {
                Text(TileVariantRules.countdownText(minutesUntilBed: minutes))
                    .font(.formaRowTitle.monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(.horizontal, Space.s3)
            }
    }

    private func times(_ window: SleepPlanner.Window) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text("Bett \(Format.clock(window.bed))")
                .font(.formaSection.monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
            if let wake {
                Text("Wecker \(Format.clock(wake))")
                    .font(.formaCaptionStrong.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

// MARK: Erholte Zeit (B): Tagesband

struct CalmDayBand: View {
    let slots: [StressSlot]
    let dayStart: Date

    var body: some View {
        let segments = TileVariantRules.calmSegments(slots: slots, dayStart: dayStart)
        VStack(spacing: Space.s1) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    ForEach(segments.indices, id: \.self) { index in
                        let range = segments[index]
                        Capsule()
                            .fill(StressZone.low.tint)
                            .frame(width: max(8, proxy.size.width * (range.upperBound - range.lowerBound)))
                            .offset(x: proxy.size.width * range.lowerBound)
                    }
                }
            }
            .frame(height: 14)
            HStack {
                ForEach(["0", "6", "12", "18", "24"], id: \.self) { hour in
                    Text(hour)
                    if hour != "24" { Spacer(minLength: 0) }
                }
            }
            .font(.formaMicro.monospacedDigit())
            .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityHidden(true)
    }
}

// MARK: Gewohnheit (A): vierzehn Tage als Leiste

struct ExperimentSegmentsTile: View {
    @Environment(DataHub.self) private var hub
    @State private var store = ExperimentStore()

    var body: some View {
        NavigationLink {
            ExperimentDetailView(store: $store, isSample: hub.isSample)
        } label: {
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s3) {
                    Label("Gewohnheit", systemImage: store.current?.habit.icon ?? "flask")
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                    Text(title).font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                    HStack(spacing: 3) {
                        ForEach(0..<HabitExperiment.length, id: \.self) { index in
                            Capsule()
                                .fill(index < elapsed ? Theme.sleep : Theme.track)
                                .frame(height: 10)
                        }
                    }
                    .accessibilityHidden(true)
                    Text(status).font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                }
                .cardPadding()
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.formaCard)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("health.experiment")
        .onAppear { store = ExperimentStore.load(isSample: hub.isSample) }
        .onChange(of: hub.isSample) { _, sample in store = ExperimentStore.load(isSample: sample) }
    }

    private var elapsed: Int {
        guard let current = store.current else { return 0 }
        return min(HabitExperiment.length, max(0, current.elapsedDays()))
    }

    private var title: String { store.current?.habit.title ?? "Starten" }

    private var status: String {
        guard let current = store.current else { return "Neues Experiment" }
        return current.isComplete() ? "Ergebnis bereit" : "Tag \(current.elapsedDays()) von \(HabitExperiment.length)"
    }
}

// MARK: Rückblick (Coach-Karte auf Today): Woche oder Monat

struct PeriodReviewTile: View {
    @State private var span = PeriodReview.Span.week

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Picker("Zeitraum", selection: $span) {
                Text("Woche").tag(PeriodReview.Span.week)
                Text("Monat").tag(PeriodReview.Span.month)
            }
            .pickerStyle(.segmented)
            .frame(minHeight: 44)
            .accessibilityIdentifier("today.review.span")
            PeriodReviewCard(span: span).id(span)
            // Immer erreichbar, nicht nur im Fenster Sonntagabend bis Montagmittag: die letzten sieben Tage.
            WeekStoryButton(start: Date.now.startOfDay.adding(days: -6), count: 7)
        }
        .accessibilityIdentifier("today.review")
    }
}

// MARK: Wochenplan (A): sieben Tage nebeneinander

struct WeekPlanColumns: View {
    let plan: WeekPlan
    var onConnectCalendar: (() -> Void)?

    var body: some View {
        DashboardCard {
            VStack(alignment: .leading, spacing: Space.s3) {
                HStack {
                    Label("Wochenplan", systemImage: "calendar")
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(plan.quality.rawValue)
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityIdentifier("weekplan.quality")
                }
                HStack(alignment: .top, spacing: Space.s1) {
                    ForEach(plan.days) { column($0) }
                }
                if let onConnectCalendar {
                    Button("Kalender einbeziehen", action: onConnectCalendar)
                        .font(.formaCaptionStrong)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("weekplan.calendar")
                }
            }
            .cardPadding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("weekplan.card")
    }

    private func column(_ day: WeekPlan.Day) -> some View {
        let today = Calendar.forma.isDateInToday(day.date)
        return VStack(spacing: Space.s1) {
            Text(String(day.date.formatted(.dateTime.weekday(.abbreviated).locale(.german)).prefix(2)))
                .font(.formaMicro)
                .foregroundStyle(today ? Theme.textPrimary : Theme.textSecondary)
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Self.tint(day.kind))
                .frame(height: Self.height(day.kind))
                .frame(maxHeight: 44, alignment: .bottom)
            Image(systemName: WeekPlanCard.icon(day.kind))
                .font(.system(.caption2))
                .foregroundStyle(Theme.textSecondary)
            if day.bedtimeEarlierMinutes > 0 {
                Image(systemName: "moon.zzz").font(.system(.caption2)).foregroundStyle(Theme.sleep)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.s1)
        .background(today ? Theme.track : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).locale(.german)))
        .accessibilityValue(WeekPlanCard.title(day.kind)
                            + (day.bedtimeEarlierMinutes > 0 ? ", \(day.bedtimeEarlierMinutes) min früher ins Bett" : ""))
    }

    nonisolated static func height(_ kind: WeekPlan.Kind) -> CGFloat {
        switch kind {
        case .train(let hard): hard ? 44 : 28
        case .rest: 8
        }
    }

    static func tint(_ kind: WeekPlan.Kind) -> Color {
        switch kind {
        case .train(let hard): hard ? Theme.accent : Theme.strain
        case .rest: Theme.track
        }
    }
}
