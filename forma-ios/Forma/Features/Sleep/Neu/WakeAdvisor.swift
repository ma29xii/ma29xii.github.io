import SwiftUI

/// „Rückwärtsplan vom ersten Termin“: Aus Weckzeit des Schlafplans, erstem Kalendertermin, Vorlauf (Aufstehen, Weg) und
/// Schlafbedarf folgt, wann du spätestens wecken lassen musst und wann du dafür ins Bett solltest.
/// Reiner Rechenkern ohne Kalenderzugriff: die Termine liefert der Aufrufer (zum Beispiel `CalendarBusy`).
/// Annahmen (HEURISTIK): 15 min Einschlafzeit, Zeiten auf 5 min gerundet. Wellness-Hinweis, keine medizinische Aussage.
enum WakeAdvisor {
    static let fallAsleepMinutes = 15
    static let defaultRoutineMinutes = 60
    static let routineRange = 10...240

    enum Verdict: Sendable, Equatable {
        /// Der Plan reicht: Weckzeit bleibt, Bettzeit für den Bedarf.
        case planFits
        /// Der Termin zwingt zu früherem Wecken; `shift` = Minuten früher als geplant.
        case earlier(shift: Int)
        /// Bis zur nötigen Weckzeit reicht der Schlaf nicht mehr; `shortfall` = fehlende Minuten gegenüber dem Bedarf.
        case short(shortfall: Int)
    }

    struct Advice: Sendable, Equatable {
        let wake: Date
        let bed: Date
        let verdict: Verdict
        let event: Date?
        let routineMinutes: Int
    }

    /// `now` bestimmt, ob die Bettzeit noch vor dir liegt. `need` ist der Bedarf für heute Nacht (`SleepPlanner.Need.tonight`).
    static func advise(plannedWake: Date, firstEvent: Date?, routineMinutes: Int = defaultRoutineMinutes,
                       need: TimeInterval, now: Date) -> Advice? {
        guard need.isFinite, need > 0, plannedWake > now else { return nil }
        let routine = min(max(routineMinutes, routineRange.lowerBound), routineRange.upperBound)
        var wake = plannedWake
        var shift = 0
        // Termine, die nach der geplanten Weckzeit beginnen, ändern nichts; Termine vor `now` zählen nicht.
        if let event = firstEvent, event > now {
            let latest = roundDown(event.addingTimeInterval(-Double(routine) * 60))
            if latest < plannedWake {
                wake = latest
                shift = Int((plannedWake.timeIntervalSince(latest) / 60).rounded())
            }
        }
        guard wake > now else { return nil }
        let bed = roundDown(wake.addingTimeInterval(-need - Double(fallAsleepMinutes) * 60))
        let available = wake.timeIntervalSince(max(bed, now)) - Double(fallAsleepMinutes) * 60
        let shortfall = Int(((need - available) / 60).rounded(.up))
        let verdict: Verdict
        if bed < now, shortfall >= 5 { verdict = .short(shortfall: shortfall) }
        else if shift > 0 { verdict = .earlier(shift: shift) }
        else { verdict = .planFits }
        return Advice(wake: wake, bed: bed, verdict: verdict, event: firstEvent, routineMinutes: routine)
    }

    private static func roundDown(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 300).rounded(.down) * 300)
    }
}

/// Karte mit der Empfehlung: erst die Weckzeit, dann die Bettzeit, in einem Satz der Grund. Liquid Glass, ohne Rahmen.
struct WakeAdvisorCard: View {
    let advice: WakeAdvisor.Advice

    static func clock(_ date: Date) -> String {
        date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(.german))
    }

    /// Ein Satz mit Grund und nächstem Schritt.
    static func sentence(_ advice: WakeAdvisor.Advice) -> String {
        let event = advice.event.map(clock) ?? ""
        switch advice.verdict {
        case .planFits:
            return "Dein Plan reicht. Geh um \(clock(advice.bed)) ins Bett."
        case .earlier(let shift):
            return "Termin um \(event), \(advice.routineMinutes) min Vorlauf: \(shift) min früher wecken. Bett um \(clock(advice.bed))."
        case .short(let shortfall):
            return "Heute reicht es nicht ganz: \(shortfall) min weniger als dein Bedarf. Geh jetzt ins Bett."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Wecken", systemImage: "alarm").font(.subheadline).foregroundStyle(.secondary)
            Text(Self.clock(advice.wake))
                .font(.largeTitle.weight(.semibold).monospacedDigit())
            Text(Self.sentence(advice))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wecken")
        .accessibilityValue("\(Self.clock(advice.wake)). \(Self.sentence(advice))")
        .accessibilityIdentifier("sleep.wakeAdvisor")
    }
}
