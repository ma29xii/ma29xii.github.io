import SwiftData
import SwiftUI

/// Tagesfluss: Rechnung hinter dem 24-Stunden-Band (Schlaf, Training, Stress, Mahlzeiten, Jetzt). Alles als Anteil am Tag, 0…1.
struct DayRiverModel: Equatable {
    enum Kind: String, Equatable, Sendable { case sleep, workout, stress, meal }

    struct Mark: Equatable, Identifiable {
        let kind: Kind
        let start: Double
        let end: Double
        var id: String { "\(kind.rawValue)-\(start)" }
        /// Mahlzeiten sind Punkte, alles andere Blöcke.
        var isPoint: Bool { kind == .meal }
    }

    let marks: [Mark]
    /// Anteil des Tages bis jetzt; `nil`, wenn `now` nicht auf diesem Tag liegt.
    let now: Double?

    /// Kinds in fester Reihenfolge, nur die mit Marken.
    var kinds: [Kind] { [Kind.sleep, .workout, .stress, .meal].filter { kind in marks.contains { $0.kind == kind } } }

    /// Welche Marke ist bei `fraction` (0…1) am nächsten? Nur innerhalb von `tolerance`; Punkte gewinnen bei Gleichstand.
    func kind(at fraction: Double, tolerance: Double = 0.04) -> Kind? {
        func distance(_ mark: Mark) -> Double {
            fraction < mark.start ? mark.start - fraction : fraction > mark.end ? fraction - mark.end : 0
        }
        return marks.filter { distance($0) <= tolerance }
            .min { (distance($0), $0.isPoint ? 0 : 1) < (distance($1), $1.isPoint ? 0 : 1) }?.kind
    }

    static func make(day: Date, now: Date, sleep: DateInterval?, workouts: [DateInterval], stress: [DateInterval],
                     meals: [Date], calendar: Calendar = .forma) -> DayRiverModel {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start), end > start else {
            return DayRiverModel(marks: [], now: nil)
        }
        let span = end.timeIntervalSince(start)
        func fraction(_ date: Date) -> Double { min(max(date.timeIntervalSince(start) / span, 0), 1) }
        func blocks(_ kind: Kind, _ intervals: [DateInterval]) -> [Mark] {
            intervals.filter { $0.end > start && $0.start < end }
                .map { Mark(kind: kind, start: fraction($0.start), end: fraction($0.end)) }
        }
        // Benachbarte Stundenfelder zu einem Block verbinden.
        var mergedStress: [DateInterval] = []
        for interval in stress.sorted(by: { $0.start < $1.start }) {
            if let last = mergedStress.last, interval.start <= last.end {
                mergedStress[mergedStress.count - 1] = DateInterval(start: last.start, end: max(last.end, interval.end))
            } else {
                mergedStress.append(interval)
            }
        }
        let meals = meals.filter { $0 >= start && $0 < end }.map { Mark(kind: .meal, start: fraction($0), end: fraction($0)) }
        let marks = blocks(.sleep, sleep.map { [$0] } ?? []) + blocks(.workout, workouts) + blocks(.stress, mergedStress) + meals
        return DayRiverModel(marks: marks, now: now >= start && now < end ? fraction(now) : nil)
    }
}

/// Tagesfluss auf Today: ein ruhiges 24-Stunden-Band, das den Tag erzählt. Mahlzeiten kommen aus Food, der Rest aus den Tagesdaten.
struct DayRiver: View {
    @Query private var meals: [FoodEntry]
    @State private var width: CGFloat = 0
    @State private var showsWheel = false
    @State private var wheelMinute = 0
    let signals: DaySignals
    let now: Date
    /// Antippen einer Marke (Band oder Legende) öffnet das passende Detail.
    let onSelect: (DayRiverModel.Kind) -> Void

    init(signals: DaySignals, now: Date, onSelect: @escaping (DayRiverModel.Kind) -> Void) {
        self.signals = signals
        self.now = now
        self.onSelect = onSelect
        let start = signals.day.date.startOfDay
        let end = start.adding(days: 1)
        _meals = Query(filter: #Predicate<FoodEntry> { $0.date >= start && $0.date < end })
    }

    private var model: DayRiverModel {
        DayRiverModel.make(
            day: signals.day.date, now: now, sleep: signals.sleepInterval,
            workouts: signals.activities.map { DateInterval(start: $0.start, end: $0.end) },
            stress: signals.stressSlots.filter { $0.value.map { StressZone(value: $0) == .high } == true }
                .map { DateInterval(start: $0.start, end: $0.end) },
            meals: meals.map(\.date))
    }

    private func color(_ kind: DayRiverModel.Kind) -> Color {
        switch kind {
        case .sleep: Theme.sleep
        case .workout: Theme.strain
        case .stress: Theme.older
        case .meal: Theme.younger
        }
    }

    var body: some View {
        let model = model
        VStack(alignment: .leading, spacing: Space.s2) {
            Canvas { context, size in
                let height: CGFloat = 14
                let top = (size.height - height) / 2
                let track = Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: height), cornerRadius: height / 2)
                context.fill(track, with: .color(Theme.track))
                context.clip(to: track)
                for mark in model.marks where !mark.isPoint {
                    let rect = CGRect(x: mark.start * size.width, y: top,
                                      width: max(4, (mark.end - mark.start) * size.width), height: height)
                    context.fill(Path(rect), with: .color(color(mark.kind).opacity(0.85)))
                }
                for mark in model.marks where mark.isPoint {
                    let dot = CGRect(x: mark.start * size.width - 3, y: top + height / 2 - 3, width: 6, height: 6)
                    context.fill(Path(ellipseIn: dot), with: .color(color(mark.kind)))
                }
                if let now = model.now {
                    context.fill(Path(CGRect(x: now * size.width - 1, y: top - 3, width: 2, height: height + 6)),
                                 with: .color(Theme.textPrimary))
                }
            }
            .frame(height: 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .contentShape(Rectangle())
            .onTapGesture { location in
                if width > 0, let kind = model.kind(at: location.x / width) { onSelect(kind) }
            }
            HStack {
                ForEach(["0", "6", "12", "18", "24"], id: \.self) { hour in
                    Text(hour).font(.formaMicro).foregroundStyle(Theme.textQuaternary)
                    if hour != "24" { Spacer(minLength: 0) }
                }
            }
            .accessibilityHidden(true)
            legend(model)
        }
        .padding(.horizontal, Space.s1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tagesfluss")
        .accessibilityValue(Self.spoken(model))
        .accessibilityIdentifier("today.dayRiver")
    }

    /// Eine Taste je vorhandener Art: 44-pt-Ziel für Finger und VoiceOver, gleiche Farben wie das Band.
    private func legend(_ model: DayRiverModel) -> some View {
        HStack(spacing: Space.s4) {
            ForEach(model.kinds, id: \.self) { kind in
                Button { onSelect(kind) } label: {
                    HStack(spacing: Space.s1) {
                        Circle().fill(color(kind)).frame(width: 8, height: 8)
                        Text(Self.name(kind)).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.dayRiver." + kind.rawValue)
            }
            Spacer(minLength: 0)
            Button {
                let cal = Calendar.forma
                wheelMinute = Int(now.timeIntervalSince(cal.startOfDay(for: now)) / 60) / TimeWheel.schritt * TimeWheel.schritt
                showsWheel = true
            } label: {
                Label("Zeitrad", systemImage: "clock")
                    .font(.formaCaption)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("today.dayRiver.wheel")
        }
        .sheet(isPresented: $showsWheel) {
            VStack(spacing: Space.s5) {
                TimeWheelView(minute: $wheelMinute, beschriftung: wheelLabel(model))
                    .padding(.top, Space.s5)
                Button("Fertig") { showsWheel = false }
                    .buttonStyle(.glass)
                    .frame(minHeight: 44)
            }
            .frame(maxWidth: .infinity)
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }

    /// Was zur gewählten Uhrzeit im Tagesfluss steht („Schlaf“, „Training“ …); sonst leer.
    private func wheelLabel(_ model: DayRiverModel) -> String {
        model.kind(at: Double(wheelMinute) / 1440).map(Self.name) ?? ""
    }

    nonisolated static func name(_ kind: DayRiverModel.Kind) -> String {
        switch kind {
        case .sleep: "Schlaf"
        case .workout: "Training"
        case .stress: "Stress"
        case .meal: "Essen"
        }
    }

    nonisolated static func spoken(_ model: DayRiverModel) -> String {
        let names: [(DayRiverModel.Kind, String)] = [(.sleep, "Schlaf"), (.workout, "Training"), (.stress, "Stressphasen"), (.meal, "Mahlzeiten")]
        let parts = names.compactMap { kind, name -> String? in
            let count = model.marks.filter { $0.kind == kind }.count
            return count > 0 ? "\(name): \(count)" : nil
        }
        return parts.isEmpty ? "Noch keine Marken" : parts.joined(separator: ", ")
    }
}
