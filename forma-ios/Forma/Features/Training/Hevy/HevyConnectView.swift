import SwiftUI
import SwiftData

/// Einstellungsseite „Hevy verbinden“: Schlüssel eintragen, Verbindung prüfen, importieren, trennen.
struct HevyConnectView: View {
    @Environment(\.modelContext) private var context
    @State private var key = ""
    @State private var connected = HevySettings.isConnected
    @State private var lastImport = HevySettings.lastImport
    @State private var busy = false
    @State private var message: String?
    @State private var failed = false

    var body: some View {
        Form {
            if connected {
                Section {
                    LabeledContent("Letzter Import", value: lastImport.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Noch nie")
                        .frame(minHeight: 44)
                    Button("Jetzt importieren") { Task { await runImport() } }
                        .frame(minHeight: 44)
                        .disabled(busy)
                }
                Section {
                    Button("Trennen", role: .destructive) {
                        HevySettings.disconnect()
                        connected = false; lastImport = nil; message = nil
                    }
                    .frame(minHeight: 44)
                }
            } else {
                Section {
                    SecureField("API-Schlüssel", text: $key)
                        .textContentType(.password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(minHeight: 44)
                    Button("Verbinden") { Task { await connect() } }
                        .frame(minHeight: 44)
                        .disabled(busy || key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            if busy {
                Section { ProgressView().frame(maxWidth: .infinity, minHeight: 44).accessibilityLabel("Lädt") }
            }
            if let message {
                Section {
                    Text(message).foregroundStyle(failed ? Color.red : Theme.textSecondary)
                        .accessibilityLabel(failed ? "Fehler: \(message)" : message)
                }
            }
        }
        .navigationTitle("Hevy")
    }

    /// Test-Abruf mit dem Schlüssel; gespeichert wird er erst nach Erfolg.
    private func connect() async {
        busy = true; defer { busy = false }
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let count = try await HevyClient(apiKey: trimmed).workoutCount()
            HevySettings.connect(key: trimmed)
            key = ""; connected = true; failed = false
            message = "\(count) Trainings bei Hevy"
        } catch {
            failed = true
            message = (error as? HevyError)?.errorDescription ?? "Fehlgeschlagen."
        }
    }

    private func runImport() async {
        guard let apiKey = HevySettings.apiKey else { connected = false; return }
        busy = true; defer { busy = false }
        do {
            let report = try await HevyImporter.run(client: HevyClient(apiKey: apiKey), context: context)
            lastImport = HevySettings.lastImport
            failed = false
            message = report.summary
        } catch {
            failed = true
            message = (error as? HevyError)?.errorDescription ?? "Import fehlgeschlagen."
        }
    }
}
