import SwiftUI
import UserNotifications

/// Morgen-Briefing des Coaches: drei Sätze (Erholung, Plan heute, ein Tipp aus dem Gedächtnis).
/// Alles lokal, ohne Schlüssel. Nur gemessene oder gelernte Werte; ohne Daten steht das so im Text.
enum CoachBriefing {
    static let enabledKey = "forma.coach.briefing"
    static let notificationID = "forma.coach.briefing"
    /// Die Mitteilung kommt kurz nach der Weckzeit, nicht genau darauf.
    static let delayMinutes = 5

    struct Input: Equatable, Sendable {
        var recovery: Int?
        var sleep: TimeInterval?
        /// Prognose-Satz aus dem Morgen-Regler (nur mit genug eigenen Daten).
        var forecast: String?
        /// 0 = Montag … 6 = Sonntag.
        var weekday: Int
        var preferredWeekdays: [Int] = []
        var trainedToday = false
        var routine: String?
        var facts: [String] = []
        var learnedLines: [String] = []
        /// Wechselt den Tipp von Tag zu Tag.
        var dayNumber = 0
    }

    static var enabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    nonisolated static func sentences(_ i: Input) -> [String] {
        [recoverySentence(i), planSentence(i), tipSentence(i)]
    }

    nonisolated static func text(_ i: Input) -> String { sentences(i).joined(separator: " ") }

    nonisolated static func recoverySentence(_ i: Input) -> String {
        if let r = i.recovery {
            let slept = (i.sleep ?? 0) > 0 ? " nach \(Format.duration(i.sleep ?? 0)) Schlaf" : ""
            return "Guten Morgen, deine Erholung liegt bei \(r) von 100\(slept)."
        }
        if let forecast = i.forecast, !forecast.isEmpty {
            return "Guten Morgen. " + (forecast.hasSuffix(".") ? forecast : forecast + ".")
        }
        return "Guten Morgen. Deine Erholung zeige ich dir, sobald die Nacht synchronisiert ist."
    }

    nonisolated static func planSentence(_ i: Input) -> String {
        if i.trainedToday { return "Heute hast du schon trainiert, jetzt zählt Erholung." }
        if let r = i.recovery, r < 34 { return "Heute lieber locker: Spaziergang statt hartes Training." }
        if i.preferredWeekdays.contains(i.weekday) {
            if let routine = i.routine, !routine.isEmpty { return "Heute ist einer deiner üblichen Trainingstage, dran wäre \(routine)." }
            return "Heute ist einer deiner üblichen Trainingstage."
        }
        return "Heute steht kein fester Trainingstag an, Bewegung nach Gefühl reicht."
    }

    nonisolated static func tipSentence(_ i: Input) -> String {
        if !i.facts.isEmpty {
            let fact = i.facts[abs(i.dayNumber) % i.facts.count]
            return "Du hast mir gesagt: \(fact.trimmingCharacters(in: CharacterSet(charactersIn: " .")))."
        }
        if !i.learnedLines.isEmpty {
            let line = i.learnedLines[abs(i.dayNumber) % i.learnedLines.count]
            return "Mir ist aufgefallen: \(line.trimmingCharacters(in: CharacterSet(charactersIn: " .")))."
        }
        return "Ich lerne deine Gewohnheiten noch, mit jedem Tag wird das Briefing genauer."
    }

    /// Nächster Zeitpunkt (nach `now`) für die Mitteilung: Weckzeit + 5 Minuten, an freien Tagen die freie Weckzeit.
    nonisolated static func nextFire(now: Date, workdayWake: Int, freeDayWake: Int, calendar: Calendar = .forma) -> Date? {
        for offset in 0...2 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { continue }
            let weekday = (calendar.component(.weekday, from: day) + 5) % 7
            let wake = weekday >= 5 ? freeDayWake : workdayWake
            if let fire = calendar.date(byAdding: .minute, value: wake + delayMinutes, to: day), fire > now { return fire }
        }
        return nil
    }

    nonisolated static func input(personal: CoachMemory.Personal, for date: Date, calendar: Calendar = .forma,
                                  recovery: Int? = nil, sleep: TimeInterval? = nil,
                                  trainedToday: Bool = false, routine: String? = nil) -> Input {
        Input(recovery: recovery, sleep: sleep, forecast: recovery == nil ? personal.tomorrow : nil,
              weekday: (calendar.component(.weekday, from: date) + 5) % 7,
              preferredWeekdays: personal.learned.preferredWeekdays, trainedToday: trainedToday, routine: routine,
              facts: personal.facts, learnedLines: CoachLearning.lines(personal.learned),
              dayNumber: calendar.ordinality(of: .day, in: .era, for: date) ?? 0)
    }

    /// Plant die nächste Mitteilung; nur mit bereits erteilter Erlaubnis (fragt nie selbst).
    static func schedule(personal: CoachMemory.Personal, now: Date = .now) async {
        let center = UNUserNotificationCenter.current()
        guard !FormaApp.isUITest, enabled, !personal.isBlankForBriefing,
              await CoachNotifier.authorizationStatus() == .authorized else {
            center.removePendingNotificationRequests(withIdentifiers: [notificationID])
            return
        }
        let plan = SleepPlanner.load(in: .standard)
        guard let fire = nextFire(now: now, workdayWake: plan.workdayWake, freeDayWake: plan.freeDayWake) else { return }
        let content = UNMutableNotificationContent()
        content.title = "Dein Morgen-Briefing"
        content.body = text(input(personal: personal, for: fire))
        content.threadIdentifier = "coach"
        content.sound = .default
        let parts = Calendar.forma.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        try? await center.add(UNNotificationRequest(
            identifier: notificationID, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
    }
}

private extension CoachMemory.Personal {
    /// Ohne Profil-Daten, Fakten und Gelerntes gibt es nichts Eigenes zu sagen.
    var isBlankForBriefing: Bool { facts.isEmpty && learned.days == 0 && tomorrow == nil && trends == nil }
}

/// Karte im Coach: das Briefing von heute, mit Vorlesen.
struct CoachBriefingCard: View {
    let sentences: [String]
    let onSpeak: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Label("Morgen-Briefing", systemImage: "sun.max")
                .font(.headline)
            ForEach(Array(sentences.enumerated()), id: \.offset) { _, line in
                Text(line).font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
            Button("Vorlesen", systemImage: "speaker.wave.2", action: onSpeak)
                .buttonStyle(.glass)
                .frame(minHeight: 44)
                .accessibilityIdentifier("coach.briefing.speak")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.s4)
        .background(Theme.plate, in: RoundedRectangle(cornerRadius: Radius.plate))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coach.briefing")
    }
}
