import Foundation

/// Anzeigebild eines Tages für die neuen Widget-Varianten. Alle Varianten lesen nur dieses Bild,
/// so lassen sie sich mit Beispieldaten rendern und später aus den Widget-Dateien füllen.
struct WidgetDay: Equatable, Sendable {
    struct MuscleRest: Equatable, Sendable {
        let name: String
        /// 1 = voll erholt.
        let fraction: Double
    }

    struct FlowMark: Equatable, Sendable {
        enum Kind: Sendable { case sleep, workout, meal }
        let kind: Kind
        /// Anteile des Tages 0…1.
        let start: Double
        let end: Double
    }

    var recovery: Int?
    var sleep: Int?
    var strain: Int?
    var sleepMinutes: Int?
    var sleepNeedMinutes = 480
    /// Geplante Bettzeit (Minuten ab Mitternacht) und Minuten bis dahin.
    var bedtimeMinute: Int?
    var minutesUntilBed: Int?
    var kcalGoal = 2_200
    var kcalEaten: Int?
    var waterMl: Int?
    var waterGoalMl = 2_500
    var training: String?
    var trainingDetail: String?
    var muscles: [MuscleRest] = []
    var flow: [FlowMark] = []
    var nowFraction: Double?
    var coach: String?
    /// 1 (schwer) bis 5 (stark); `nil`, solange heute nichts gewählt ist.
    var mood: Int?

    // MARK: Abgeleitet

    private static let german = Locale(identifier: "de_DE")

    var recoveryWord: String {
        guard let recovery else { return "Keine Daten" }
        return recovery >= 67 ? "Erholt" : recovery >= 34 ? "Mittel" : "Angeschlagen"
    }

    var kcalLeft: Int? { kcalEaten.map { max(0, kcalGoal - $0) } }
    var kcalFraction: Double { kcalEaten.map { min(1, Double($0) / Double(max(1, kcalGoal))) } ?? 0 }
    var waterFraction: Double { waterMl.map { min(1, Double($0) / Double(max(1, waterGoalMl))) } ?? 0 }
    var sleepFraction: Double { sleepMinutes.map { min(1, Double($0) / Double(max(1, sleepNeedMinutes))) } ?? 0 }

    var kcalLeftText: String { kcalLeft.map { $0.formatted(.number.locale(Self.german)) } ?? "–" }
    var sleepText: String { sleepMinutes.map { Self.clock(minutes: $0) } ?? "–" }
    var bedtimeText: String { bedtimeMinute.map { Self.clock(minutes: $0 % 1_440) } ?? "–" }

    /// „in 3 Std 10 Min“, „in 40 Min“ oder „jetzt“.
    var untilBedText: String {
        guard let minutes = minutesUntilBed else { return "Kein Schlafplan" }
        if minutes <= 0 { return "jetzt" }
        return minutes >= 60 ? "in \(minutes / 60) Std \(minutes % 60) Min" : "in \(minutes) Min"
    }

    var waterText: String { Self.liters(waterMl) }
    var waterGoalText: String { Self.liters(waterGoalMl) }

    static func clock(minutes: Int) -> String { "\(minutes / 60):" + String(format: "%02d", minutes % 60) }

    private static func liters(_ ml: Int?) -> String {
        guard let ml else { return "–" }
        return (Double(ml) / 1_000).formatted(.number.precision(.fractionLength(1)).locale(german)) + " l"
    }

    // MARK: Beispieldaten für die Schnappschüsse

    static let sample = WidgetDay(
        recovery: 78, sleep: 86, strain: 54, sleepMinutes: 442, bedtimeMinute: 22 * 60 + 45, minutesUntilBed: 190,
        kcalEaten: 1_180, waterMl: 1_500, training: "Oberkörper", trainingDetail: "18:00 · 55 Min",
        muscles: [
            MuscleRest(name: "Brust", fraction: 0.9), MuscleRest(name: "Rücken", fraction: 0.55),
            MuscleRest(name: "Schultern", fraction: 0.35), MuscleRest(name: "Arme", fraction: 0.7),
            MuscleRest(name: "Beine", fraction: 1), MuscleRest(name: "Core", fraction: 0.8)
        ],
        flow: [
            FlowMark(kind: .sleep, start: 0, end: 0.30), FlowMark(kind: .meal, start: 0.34, end: 0.34),
            FlowMark(kind: .meal, start: 0.52, end: 0.52), FlowMark(kind: .workout, start: 0.75, end: 0.79)
        ],
        nowFraction: 0.64, coach: "Gut erholt. Heute ist Platz für ein hartes Training.")
}
