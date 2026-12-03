import SwiftUI
import UserNotifications

// Auffälligkeits-Hinweis 2.0 (G11) sichtbar machen: Zeile für die Körpersignale-Kachel, Detailkarte und Mitteilung.
// Wellness-Sprache: „weicht von deinem Normalbereich ab“, nie eine Krankheit nennen.

extension IllnessAssessment.Level {
    var tint: Color {
        switch self {
        case .normal: Theme.younger
        case .slight: Theme.warning
        case .clear: Theme.older
        }
    }
}

extension IllnessAssessment.Metric {
    var title: String {
        switch self {
        case .restingHR: "Ruhepuls"
        case .hrv: "HRV"
        case .respiratoryRate: "Atemfrequenz"
        case .skinTemperature: "Hauttemperatur"
        }
    }

    var unit: String {
        switch self {
        case .restingHR: "bpm"
        case .hrv: "ms"
        case .respiratoryRate: "/min"
        case .skinTemperature: "°C"
        }
    }

    var decimals: Int { self == .restingHR || self == .hrv ? 0 : 1 }
}

extension IllnessAssessment.Reading {
    /// HRV wird als ln gerechnet und hier zurück in ms gezeigt.
    private func shown(_ x: Double) -> Double { metric == .hrv ? exp(x) : x }
    var valueText: String { Format.number(shown(value), decimals: metric.decimals) + " " + metric.unit }
    var normalText: String { Format.number(shown(median), decimals: metric.decimals) + " " + metric.unit }
}

extension IllnessAssessment {
    /// Eine ruhige Zeile für die Kachel; `nil` bei unauffälligen Werten.
    var tileLine: String? {
        switch level {
        case .normal: nil
        case .slight: "Weicht leicht von deinem Normalbereich ab"
        case .clear: "Weicht deutlich von deinem Normalbereich ab"
        }
    }

    /// Ort für Auswertung mit den bekannten Tageswerten.
    static func current(day: DayMetrics, history: [DayMetrics]) -> IllnessAssessment? {
        evaluate(day: day, history: history)
    }
}

/// Zeile in der Körpersignale-Kachel.
struct IllnessAssessmentLine: View {
    let assessment: IllnessAssessment?

    var body: some View {
        if let assessment, let line = assessment.tileLine {
            Label(line, systemImage: "waveform.path.ecg")
                .font(.formaCaptionStrong)
                .foregroundStyle(assessment.level.tint)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("today.illness.line")
        }
    }
}

/// Detailkarte: Stufe, Messwerte gegen Normalbereich, Konfidenz, mögliche harmlose Gründe, Quellen, Krank-Modus.
struct IllnessAssessmentSection: View {
    let assessment: IllnessAssessment?
    @AppStorage(DayModeStore.key) private var storedMode = ""
    @State private var showsExplanation = false

    private var isSick: Bool { DayModeLog(encoded: storedMode).mode(on: .now) == .sick }

    var body: some View {
        DashboardCard {
            VStack(alignment: .leading, spacing: Space.s3) {
                DashboardHeading(title: "Abweichung vom Normalbereich")
                if let a = assessment {
                    Text(a.level.title).font(.formaHeadline).foregroundStyle(a.level.tint)
                    ForEach(a.readings, id: \.metric) { r in
                        HStack(alignment: .firstTextBaseline) {
                            Text(r.metric.title).font(.formaBody)
                            Spacer(minLength: Space.s2)
                            Text("\(r.valueText) · normal \(r.normalText)")
                                .font(.formaCaption.monospacedDigit())
                                .foregroundStyle(r.isHigh ? a.level.tint : Theme.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(r.isHigh ? "weicht ab" : "im Normalbereich")
                    }
                    Text("Sicherheit: \(a.confidence.title)").font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    if !a.confounders.isEmpty {
                        Text("Mögliche harmlose Gründe: " + a.confounders.map(\.title).joined(separator: ", "))
                            .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    }
                    if a.level != .normal {
                        Button {
                            DayModeStore.set(isSick ? .active : .sick)
                        } label: {
                            Label(isSick ? "Krank-Modus beenden" : "Krank-Modus einschalten", systemImage: DayMode.sick.systemImage)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("today.illness.sickmode")
                    }
                } else {
                    Text("Noch zu wenig Daten").font(.formaBody).foregroundStyle(Theme.textSecondary)
                }
                DisclosureGroup("Wie wird das berechnet?", isExpanded: $showsExplanation) {
                    Text(IllnessAssessment.explanation + " " + HRVMetric.note)
                        .font(.formaCaption).foregroundStyle(Theme.textSecondary)
                        .padding(.top, Space.s1)
                }
                .font(.formaCaptionStrong)
                .frame(minHeight: 44)
            }
            .padding(Space.card)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Mitteilung, sobald der Hinweis deutlich ist (einmal pro Tag, ohne Werte). Nur mit Erlaubnis und eingeschalteter Einstellung.
@MainActor
enum IllnessHintNotifier {
    nonisolated static let enabledKey = "forma.coach.illnessHint"
    static var enabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    static func sendIfDue(day: DayMetrics, history: [DayMetrics], now: Date = .now,
                          defaults: UserDefaults = .standard) async {
        guard enabled, !FormaApp.isUITest,
              DayModeStore.load(in: defaults).mode(on: now) == .active,
              let result = IllnessAssessment.current(day: day, history: history),
              result.level == .clear, result.confidence >= .medium else { return }
        let stamp = GoogleHealthTime.day(now, calendar: .forma)
        let sentKey = "forma.coach.illnessSent." + stamp
        guard !defaults.bool(forKey: sentKey),
              await CoachNotifier.authorizationStatus() == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.threadIdentifier = "coach"
        content.title = "Dein Körper weicht von deinem Normalbereich ab"
        content.body = "Mehrere Werte der Nacht liegen außerhalb deiner Norm. Öffne Health für Details; Ruhe könnte gut tun."
        do {
            try await UNUserNotificationCenter.current()
                .add(UNNotificationRequest(identifier: "forma.illness." + stamp, content: content, trigger: nil))
            defaults.set(true, forKey: sentKey)
        } catch {}
    }
}
