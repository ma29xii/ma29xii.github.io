import Foundation

/// Fehler der Hevy-Anbindung mit deutschen Meldungen.
enum HevyError: Error, Equatable, LocalizedError {
    case missingKey
    case invalidKey          // 401/403
    case rateLimited         // 429 nach allen Wiederholungen
    case badRequest(Int)     // übrige 4xx
    case server(Int)         // 5xx
    case decoding
    case network

    var errorDescription: String? {
        switch self {
        case .missingKey: "Kein Schlüssel eingetragen."
        case .invalidKey: "Schlüssel abgelehnt. Hevy Pro nötig."
        case .rateLimited: "Zu viele Anfragen. Später erneut."
        case .badRequest(let c): "Anfrage abgelehnt (\(c))."
        case .server(let c): "Hevy-Server-Fehler (\(c))."
        case .decoding: "Antwort nicht lesbar."
        case .network: "Keine Verbindung."
        }
    }
}

/// Schlanker Hevy-Client. Die Netzschicht ist austauschbar, damit Tests ohne Netz laufen.
struct HevyClient: Sendable {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias Sleeper = @Sendable (Double) async -> Void

    static let baseURL = URL(string: "https://api.hevyapp.com")!
    /// Hevy begrenzt Workouts, Routinen und Ereignisse auf 10 je Seite, Übungsvorlagen auf 100.
    static let pageSize = 10
    static let templatePageSize = 100
    /// Schutz vor Endlosschleifen bei fehlerhaftem page_count.
    static let maxPages = 300

    let apiKey: String
    var baseURL: URL = HevyClient.baseURL
    var maxRetries = 3
    var transport: Transport = { try await URLSession.shared.data(for: $0) }
    var sleep: Sleeper = { seconds in try? await Task.sleep(for: .seconds(seconds)) }

    init(apiKey: String) {
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Endpunkte

    func workoutCount() async throws -> Int {
        try await get("/v1/workouts/count", as: HevyWorkoutCount.self).workoutCount
    }

    func allWorkouts() async throws -> [HevyWorkout] {
        try await paged("/v1/workouts", size: Self.pageSize, as: HevyWorkoutsPage.self, items: \.workouts, count: \.pageCount)
    }

    func allRoutines() async throws -> [HevyRoutine] {
        try await paged("/v1/routines", size: Self.pageSize, as: HevyRoutinesPage.self, items: \.routines, count: \.pageCount)
    }

    func allFolders() async throws -> [HevyRoutineFolder] {
        try await paged("/v1/routine_folders", size: Self.pageSize, as: HevyFoldersPage.self, items: \.routineFolders, count: \.pageCount)
    }

    func allTemplates() async throws -> [HevyExerciseTemplate] {
        try await paged("/v1/exercise_templates", size: Self.templatePageSize, as: HevyTemplatesPage.self,
                        items: \.exerciseTemplates, count: \.pageCount)
    }

    func events(since: Date) async throws -> [HevyWorkoutEvent] {
        try await paged("/v1/workouts/events", size: Self.pageSize, as: HevyEventsPage.self, items: \.events, count: \.pageCount,
                        extra: [URLQueryItem(name: "since", value: HevyJSON.timestamp(since))])
    }

    // MARK: Grundlagen

    private func paged<P: Decodable & Sendable, T: Sendable>(_ path: String, size: Int, as: P.Type, items: KeyPath<P, [T]>,
                                                             count: KeyPath<P, Int>, extra: [URLQueryItem] = []) async throws -> [T] {
        var result: [T] = []
        var page = 1
        while page <= Self.maxPages {
            let query = [URLQueryItem(name: "page", value: "\(page)"), URLQueryItem(name: "pageSize", value: "\(size)")] + extra
            let body: P = try await get(path, query: query, as: P.self)
            result += body[keyPath: items]
            if page >= body[keyPath: count] { break }
            page += 1
        }
        return result
    }

    func request(_ path: String, query: [URLQueryItem] = []) throws -> URLRequest {
        guard !apiKey.isEmpty else { throw HevyError.missingKey }
        var comps = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        if !query.isEmpty { comps?.queryItems = query }
        guard let url = comps?.url else { throw HevyError.badRequest(0) }
        var req = URLRequest(url: url)
        req.setValue(apiKey, forHTTPHeaderField: "api-key")
        req.setValue("application/json", forHTTPHeaderField: "accept")
        req.timeoutInterval = 30
        return req
    }

    func get<T: Decodable>(_ path: String, query: [URLQueryItem] = [], as: T.Type) async throws -> T {
        let req = try request(path, query: query)
        var attempt = 0
        while true {
            let data: Data
            let response: URLResponse
            do { (data, response) = try await transport(req) } catch { throw HevyError.network }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch status {
            case 200..<300:
                do { return try HevyJSON.decoder().decode(T.self, from: data) } catch { throw HevyError.decoding }
            case 401, 403: throw HevyError.invalidKey
            case 429:
                guard attempt < maxRetries else { throw HevyError.rateLimited }
                attempt += 1
                let header = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init)
                await sleep(min(header ?? Double(attempt * 2), 30))
            case 500...: throw HevyError.server(status)
            default: throw HevyError.badRequest(status)
            }
        }
    }
}
