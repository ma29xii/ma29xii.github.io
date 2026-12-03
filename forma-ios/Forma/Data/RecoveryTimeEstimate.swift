import Foundation

/// Erholungszeit-Schätzung: in wie vielen Stunden du nach dem letzten Training wieder hart trainieren kannst.
/// HEURISTIK, nicht an Daten geprüft. Grundlage: Erholung nach Belastung hängt von Umfang und Intensität ab; für Krafttraining nennt die
/// Übersicht von Schoenfeld et al. 2016 (Sports Med 46) etwa 48 h je Muskelgruppe als Richtwert, der Rest sind Annahmen der App.
/// Wellness-Hinweis, keine Diagnose und keine Verletzungsprognose.
struct RecoveryTimeEstimate: Equatable, Sendable {
    let readyAt: Date
    /// Verbleibende Stunden, auf ganze Stunden aufgerundet; 0 = bereit.
    let hoursLeft: Int
    /// Die Gründe in Alltagssprache, höchstens drei.
    let reasons: [String]

    var isReady: Bool { hoursLeft == 0 }

    var title: String {
        if isReady { return "Bereit für hartes Training" }
        return hoursLeft >= 24 ? "Bereit in etwa \(Int((Double(hoursLeft) / 24).rounded())) Tagen" : "Bereit in etwa \(hoursLeft) h"
    }

    static let minimumHours = 12.0
    static let maximumHours = 72.0
    /// Unter 20 Minuten gilt ein Training als zu klein für eine Erholungszeit.
    static let minimumSession: TimeInterval = 20 * 60
    static let lookbackDays = 28

    /// Last einer Einheit: Energie plus 4 kcal je Minute (dieselbe Einheit wie `LoadTrend.dailyLoad`).
    static func sessionLoad(_ w: WorkoutSummary) -> Double {
        let kcal = w.energy.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 0
        return kcal + max(0, w.duration / 60) * 4
    }

    /// Letzte größere Einheit vor `now` und das übliche Maß der eigenen Einheiten (Median der letzten 28 Tage).
    static func make(days: [DayMetrics], recovery: Int?, illness: IllnessAssessment.Level?, sickMode: Bool,
                     now: Date = .now, calendar: Calendar = .forma) -> RecoveryTimeEstimate? {
        let from = calendar.startOfDay(for: now).adding(days: -lookbackDays)
        let all = days.filter { $0.date >= from.adding(days: -1) }.flatMap(\.workouts)
            .filter { $0.end <= now && $0.start >= from && $0.duration >= minimumSession }
        guard let last = all.max(by: { $0.end < $1.end }) else { return nil }
        let loads = all.map(sessionLoad).sorted()
        let typical = max(1, loads[loads.count / 2])
        let ratio = min(2.5, max(0.3, sessionLoad(last) / typical))

        var reasons: [String] = []
        var hours = 24 + 24 * (ratio - 1)
        if ratio >= 1.3 { reasons.append("Das Training war länger oder härter als dein Üblicher") }
        if last.isStrength { hours += 12; reasons.append("Krafttraining braucht etwas mehr Pause") }
        if let recovery {
            if recovery < RestDayAdvice.lowRecovery { hours += 12; reasons.append("Erholung ist niedrig (\(recovery))") }
            else if recovery < RestDayAdvice.moderateRecovery { hours += 6; reasons.append("Erholung ist mittel (\(recovery))") }
            else if recovery >= 70 { hours -= 6; reasons.append("Erholung ist gut (\(recovery))") }
        }
        if sickMode || illness == .clear { hours += 24; reasons.append("Werte weichen von deinem Normalbereich ab") }
        else if illness == .slight { hours += 6 }
        hours = min(maximumHours, max(minimumHours, hours))

        let ready = last.end.addingTimeInterval(hours * 3600)
        let left = max(0, ready.timeIntervalSince(now) / 3600)
        return RecoveryTimeEstimate(readyAt: ready, hoursLeft: Int(left.rounded(.up)), reasons: Array(reasons.prefix(3)))
    }

    static let explanation = """
    Health nimmt deine letzte größere Einheit (ab 20 Minuten) und vergleicht sie mit dem, was du sonst trainierst. \
    Ein üblicher Tag braucht etwa 24 Stunden, ein härterer oder längerer mehr (12 bis 72 Stunden). Krafttraining, niedrige Erholung \
    und Abweichungen deiner Körpersignale verlängern die Zeit, gute Erholung verkürzt sie. Die Werte sind Annahmen der App und nicht an \
    Daten geprüft; für Krafttraining gelten etwa 48 Stunden je Muskel als Richtwert (Schoenfeld et al. 2016). \
    Wellness-Hinweis, keine Diagnose und keine Verletzungsprognose.
    """
}
