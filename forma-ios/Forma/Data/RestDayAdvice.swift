import Foundation

/// Ruhetag oder aktive Erholung vorschlagen (F15). Wellness-Hinweis, keine Verletzungsprognose, keine Diagnose.
/// HEURISTIK: Die Schwellen sind nicht an Daten geprüft. Hintergrund: Erholung und Belastung gemeinsam betrachten statt eines
/// einzelnen Werts (Kellmann et al. 2018, Int J Sports Physiol Perform 13:240–245, PMID 29345524); Belastungstrend siehe `LoadTrend`.
struct RestDayAdvice: Equatable, Sendable {
    enum Kind: Sendable {
        case rest, activeRecovery

        var title: String {
            switch self {
            case .rest: "Heute Ruhetag"
            case .activeRecovery: "Heute locker"
            }
        }
        var detail: String {
            switch self {
            case .rest: "Ruhe zuerst. Schlaf und Erholung gehen heute vor."
            case .activeRecovery: "Spaziergang, Dehnen oder Mobilität statt hartem Training."
            }
        }
        var systemImage: String { self == .rest ? "bed.double" : "figure.walk" }
    }

    let kind: Kind
    /// Die Gründe in Alltagssprache, höchstens drei.
    let reasons: [String]

    static let lowRecovery = 34
    static let moderateRecovery = 50
    static let trainingStreakDays = 4

    /// `nil`, wenn heute nichts gegen normales Training spricht.
    static func make(recovery: Int?, load: LoadTrend.Result?, illness: IllnessAssessment.Level?,
                     sickMode: Bool, trainingStreak: Int) -> RestDayAdvice? {
        var heavy: [String] = []   // sprechen für Ruhe
        var light: [String] = []   // sprechen für lockere Bewegung
        if sickMode { heavy.append("Krank-Modus ist an") }
        if illness == .clear { heavy.append("Werte weichen deutlich von deinem Normalbereich ab") }
        else if illness == .slight { light.append("Werte weichen leicht von deinem Normalbereich ab") }
        if let recovery {
            if recovery < lowRecovery { heavy.append("Erholung ist niedrig (\(recovery))") }
            else if recovery < moderateRecovery { light.append("Erholung ist mittel (\(recovery))") }
        }
        if let load {
            if load.zone == .high { heavy.append("Belastung der letzten Tage ist stark erhöht") }
            else if load.zone == .raised { light.append("Belastung der letzten Tage ist erhöht") }
        }
        if trainingStreak >= trainingStreakDays { light.append("\(trainingStreak) Trainingstage in Folge") }

        if sickMode || heavy.count >= 2 || (heavy.count == 1 && !light.isEmpty) || illness == .clear {
            return RestDayAdvice(kind: .rest, reasons: Array((heavy + light).prefix(3)))
        }
        if !heavy.isEmpty || light.count >= 2 || (light.count == 1 && recovery.map { $0 < moderateRecovery } == true) {
            return RestDayAdvice(kind: .activeRecovery, reasons: Array((heavy + light).prefix(3)))
        }
        return nil
    }

    /// Anzahl der Tage in Folge mit Training bis einschließlich `end` (ein leerer heutiger Tag bricht die Serie nicht ab).
    static func trainingStreak(days: [DayMetrics], endingAt end: Date, calendar: Calendar = .forma) -> Int {
        let byDay = Dictionary(days.map { (calendar.startOfDay(for: $0.date), !$0.workouts.isEmpty) }, uniquingKeysWith: { $0 || $1 })
        var day = calendar.startOfDay(for: end)
        if byDay[day] != true { day = day.adding(days: -1) }
        var count = 0
        while byDay[day] == true { count += 1; day = day.adding(days: -1) }
        return count
    }

    static let explanation = """
    Health schaut auf Erholung, Belastung der letzten Tage, Trainingstage in Folge und deine Körpersignale. \
    Sprechen mehrere dafür, schlägt es Ruhe oder lockere Bewegung vor. Die Schwellen sind nicht an Daten geprüft und gelten nur als Richtwert; \
    du entscheidest. Das ist keine Verletzungsprognose und keine medizinische Aussage.
    """
}
