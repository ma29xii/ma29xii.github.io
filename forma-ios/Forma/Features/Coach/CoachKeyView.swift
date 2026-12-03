import SwiftUI

/// Der eigene Coach-Schlüssel. Er liegt nur im Schlüsselbund dieses Geräts, nie im App-Paket. Alle Coach-Wege
/// (Chat, Foto-Mahlzeit, Essensplan) lesen ihn von dort (`CoachProviders.externalCredentials`).
enum CoachKeyStore {
    enum Provider: String, CaseIterable, Identifiable {
        case anthropic, openAI
        var id: String { rawValue }
        var title: String { self == .anthropic ? "Anthropic" : "OpenAI" }
        var account: String { self == .anthropic ? BundledKeys.anthropicAccount : BundledKeys.openAIAccount }
    }

    enum Status: Equatable { case none, saved, connected, failed }

    /// Gleiche Regel wie bei `coach-keys.json`: sichtbare ASCII-Zeichen, höchstens 2048 Bytes.
    static func cleaned(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.utf8.count <= 2048, value.utf8.allSatisfy({ (33...126).contains($0) }) else { return nil }
        return value
    }

    /// Eine Modellliste abfragen: prüft den Schlüssel, ohne Gesundheitsdaten zu senden.
    static func testRequest(_ provider: Provider, key: String) -> URLRequest {
        var request: URLRequest
        switch provider {
        case .anthropic:
            request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/models?limit=1")!)
            request.setValue(key, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        case .openAI:
            request = URLRequest(url: URL(string: "https://api.openai.com/v1/models")!)
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        return request
    }

    static func test(_ provider: Provider, key: String, send: @Sendable (URLRequest) async throws -> Int = { request in
        let config = URLSessionConfiguration.ephemeral
        let session = URLSession(configuration: config, delegate: CoachProviders.NoRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (_, response) = try await session.data(for: request)
        return (response as? HTTPURLResponse)?.statusCode ?? 0
    }) async -> Bool {
        guard let status = try? await send(testRequest(provider, key: key)) else { return false }
        return status == 200
    }
}

struct CoachKeyView: View {
    @State private var provider: CoachKeyStore.Provider = .anthropic
    @State private var input = ""
    @State private var status: CoachKeyStore.Status = .none
    @State private var isTesting = false
    @State private var invalid = false
    @AppStorage(CoachQuiet.key) private var todayComments = CoachQuiet.Level.normal.rawValue

    var body: some View {
        Form {
            Section {
                Picker("Anbieter", selection: $provider) {
                    ForEach(CoachKeyStore.Provider.allCases) { Text($0.title).tag($0) }
                }
                .accessibilityIdentifier("coachkey.provider")
                SecureField("Coach-Schlüssel", text: $input)
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("coachkey.field")
                if invalid { Text("Der Schlüssel enthält unerlaubte Zeichen.").foregroundStyle(Theme.warning) }
            }
            Section {
                Button("Speichern") { save() }
                    .disabled(input.isEmpty)
                    .accessibilityIdentifier("coachkey.save")
                Button(isTesting ? "Teste …" : "Testen") { Task { await runTest() } }
                    .disabled(isTesting || status == .none)
                    .accessibilityIdentifier("coachkey.test")
                if status != .none {
                    Button("Entfernen", role: .destructive) { remove() }
                        .accessibilityIdentifier("coachkey.remove")
                }
            }
            Section {
                Picker("Kommentare auf Today", selection: $todayComments) {
                    ForEach(CoachQuiet.Level.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .accessibilityIdentifier("coachkey.quiet")
            }
            Section {
                LabeledContent("Status", value: statusText)
                    .foregroundStyle(status == .failed ? Theme.warning : Theme.textPrimary)
                    .accessibilityIdentifier("coachkey.status")
            }
        }
        .navigationTitle("Coach")
        .onAppear(perform: refresh)
        .onChange(of: provider) { input = ""; invalid = false; refresh() }
    }

    private var statusText: String {
        switch status {
        case .none: "Kein Schlüssel"
        case .saved: "Gespeichert, nicht getestet"
        case .connected: "Verbunden"
        case .failed: "Nicht verbunden"
        }
    }

    private func refresh() {
        status = Keychain.get(provider.account)?.isEmpty == false ? .saved : .none
    }

    private func save() {
        guard let value = CoachKeyStore.cleaned(input) else { invalid = true; return }
        invalid = false
        guard Keychain.set(value, for: provider.account) == errSecSuccess else { status = .failed; return }
        input = ""
        status = .saved
        Task { await runTest() }
    }

    private func remove() {
        Keychain.set(nil, for: provider.account)
        status = .none
    }

    private func runTest() async {
        guard let key = Keychain.get(provider.account), !key.isEmpty else { status = .none; return }
        isTesting = true
        let current = provider
        let ok = await CoachKeyStore.test(current, key: key)
        isTesting = false
        guard current == provider else { return }
        status = ok ? .connected : .failed
    }
}
