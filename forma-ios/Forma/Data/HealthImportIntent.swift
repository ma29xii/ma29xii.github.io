import AppIntents
import Foundation

/// Aktion für die Kurzbefehle-App: übernimmt die Zeilen eines täglichen Kurzbefehls („Health-Beispiele finden“ →
/// Text `Typ;Start;Ende;Wert` pro Beispiel). So kommt Apple Health ohne HealthKit-Entitlement in die App.
struct ImportHealthDataIntent: AppIntent {
    static let title: LocalizedStringResource = "Health-Daten übernehmen"
    static let description = IntentDescription(
        "Übernimmt Schritte, Ruhepuls, HRV, Schlaf, Gewicht und Training, die ein Kurzbefehl aus Apple Health gesammelt hat.")
    static let supportedModes: IntentModes = [.background]

    @Parameter(title: "Werte", description: "Eine Zeile je Wert: Typ;Start;Ende;Wert",
               inputOptions: String.IntentInputOptions(multiline: true))
    var data: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let outcome = HealthImportStore.standard.importText(data, calendar: .forma, now: .now)
        guard !outcome.report.isEmpty else { throw HealthImportError.nothingRecognized }
        guard outcome.saved else { throw HealthImportError.notSaved }
        NotificationCenter.default.post(name: .formaHealthImported, object: nil)
        let skipped = outcome.report.rejected > 0 ? ", \(outcome.report.rejected) Zeilen ignoriert" : ""
        let message = "\(outcome.report.accepted) Werte übernommen\(skipped)."
        return .result(value: message, dialog: IntentDialog(stringLiteral: message))
    }
}
