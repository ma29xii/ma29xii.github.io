import XCTest
import SwiftData
@testable import Forma

final class HevyTests: XCTestCase {
    static let workoutJSON = """
    {"page":1,"page_count":1,"workouts":[{"id":"b459cba5-cd6d-463c-abd6-54f8eafcadcb","title":"Push","description":"",
    "start_time":"2026-11-20T17:00:00+00:00","end_time":"2026-11-20T18:05:30.123+00:00","updated_at":"2026-11-20T18:06:00Z","created_at":"2026-11-20T18:06:00Z",
    "exercises":[{"index":0,"title":"Bench Press (Barbell)","notes":"","exercise_template_id":"T1","supersets_id":null,"sets":[
    {"index":0,"type":"warmup","weight_kg":40,"reps":10,"distance_meters":null,"duration_seconds":null,"rpe":null,"custom_metric":null},
    {"index":1,"type":"normal","weight_kg":72.5,"reps":8,"rpe":8.5},
    {"index":2,"type":"normal","weight_kg":72.5,"reps":7,"rpe":10}]},
    {"index":1,"title":"Laufband","exercise_template_id":"T2","sets":[{"index":0,"type":"normal","distance_meters":3000,"duration_seconds":900}]}]}]}
    """

    private static func response(_ status: Int, _ body: String, headers: [String: String] = [:]) -> (Data, URLResponse) {
        (Data(body.utf8), HTTPURLResponse(url: HevyClient.baseURL, statusCode: status, httpVersion: nil, headerFields: headers)!)
    }

    func testDecodesWorkoutFixture() throws {
        let page = try HevyJSON.decoder().decode(HevyWorkoutsPage.self, from: Data(Self.workoutJSON.utf8))
        XCTAssertEqual(page.workouts.first?.exercises.count, 2)
        XCTAssertEqual(page.workouts.first?.exercises.first?.sets[1].weightKg, 72.5)
        XCTAssertNotNil(page.workouts.first?.endTime)
    }

    func testMapperKeepsStrengthSetsAndConvertsRPE() throws {
        let w = try HevyJSON.decoder().decode(HevyWorkoutsPage.self, from: Data(Self.workoutJSON.utf8)).workouts[0]
        let d = try XCTUnwrap(HevyMapper.session(from: w, templateGroups: ["T1": "Brust"]))
        XCTAssertEqual(d.sets.count, 3)                       // Laufband-Satz entfällt
        XCTAssertTrue(d.sets[0].isWarmup)
        XCTAssertEqual(d.sets[1].rir, 2)                      // RPE 8,5 → 1,5 → 2
        XCTAssertEqual(d.sets[2].rir, 0)
        XCTAssertEqual(d.sets[0].rir, -1)
        XCTAssertEqual(d.muscles["Bench Press (Barbell)"], "Brust")
        XCTAssertEqual(d.draftID, UUID(uuidString: "b459cba5-cd6d-463c-abd6-54f8eafcadcb"))
    }

    func testNonUUIDIdsGetStableDraftID() {
        XCTAssertEqual(HevyMapper.uuid(for: "abc"), HevyMapper.uuid(for: "abc"))
        XCTAssertNotEqual(HevyMapper.uuid(for: "abc"), HevyMapper.uuid(for: "abd"))
    }

    func testClientPagesAndSendsKeyHeader() async throws {
        let box = LockedBox<[URLRequest]>([])
        var client = HevyClient(apiKey: " k123 ")
        client.transport = { req in
            box.mutate { $0.append(req) }
            let page = req.url?.query?.contains("page=2") == true ? 2 : 1
            return HevyTests.response(200, "{\"page\":\(page),\"page_count\":2,\"routines\":[]}")
        }
        _ = try await client.allRoutines()
        let reqs = box.value
        XCTAssertEqual(reqs.count, 2)
        XCTAssertEqual(reqs[0].value(forHTTPHeaderField: "api-key"), "k123")
        XCTAssertTrue(reqs[0].url?.query?.contains("pageSize=10") == true)
    }

    func testClientRetriesRateLimitThenSucceeds() async throws {
        let calls = LockedBox(0)
        var client = HevyClient(apiKey: "k")
        client.sleep = { _ in }
        client.transport = { _ in
            let n = calls.mutate { $0 += 1; return $0 }
            return n < 3 ? HevyTests.response(429, "", headers: ["Retry-After": "1"]) : HevyTests.response(200, "{\"workout_count\":42}")
        }
        let count = try await client.workoutCount()
        XCTAssertEqual(count, 42)
        XCTAssertEqual(calls.value, 3)
    }

    func testClientErrorMapping() async {
        func fail(_ status: Int) async -> HevyError? {
            var c = HevyClient(apiKey: "k"); c.sleep = { _ in }; c.maxRetries = 1
            c.transport = { _ in HevyTests.response(status, "{}") }
            do { _ = try await c.workoutCount(); return nil } catch { return error as? HevyError }
        }
        let invalid = await fail(401), limited = await fail(429), server = await fail(503), bad = await fail(400)
        XCTAssertEqual(invalid, .invalidKey)
        XCTAssertEqual(limited, .rateLimited)
        XCTAssertEqual(server, .server(503))
        XCTAssertEqual(bad, .badRequest(400))
        var empty = HevyClient(apiKey: "  ")
        empty.transport = { _ in HevyTests.response(200, "{}") }
        do { _ = try await empty.workoutCount(); XCTFail() } catch { XCTAssertEqual(error as? HevyError, .missingKey) }
    }

    @MainActor
    func testImportSkipsDuplicatesAndReplacesOnUpdate() throws {
        let container = try ModelContainer(for: WorkoutSession.self, SetRecord.self, Routine.self, RoutineItem.self, Exercise.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let ctx = container.mainContext
        let w = try HevyJSON.decoder().decode(HevyWorkoutsPage.self, from: Data(Self.workoutJSON.utf8)).workouts[0]
        let draft = try XCTUnwrap(HevyMapper.session(from: w, templateGroups: [:]))
        var r1 = HevyImportReport()
        HevyImporter.apply([draft], in: ctx, replaceExisting: false, report: &r1)
        XCTAssertEqual(r1.workoutsAdded, 1)
        var r2 = HevyImportReport()
        HevyImporter.apply([draft], in: ctx, replaceExisting: false, report: &r2)
        XCTAssertEqual(r2.duplicates, 1)
        var r3 = HevyImportReport()
        HevyImporter.apply([draft], in: ctx, replaceExisting: true, report: &r3)
        XCTAssertEqual(r3.workoutsUpdated, 1)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<WorkoutSession>()).count, 1)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<SetRecord>()).count, 3)
    }

    func testNearbyExistingWorkoutCountsAsDuplicate() throws {
        let w = try HevyJSON.decoder().decode(HevyWorkoutsPage.self, from: Data(Self.workoutJSON.utf8)).workouts[0]
        let d = try XCTUnwrap(HevyMapper.session(from: w, templateGroups: [:]))
        XCTAssertTrue(HevyMapper.isDuplicate(d, existing: [(nil, d.start.addingTimeInterval(60))]))
        XCTAssertFalse(HevyMapper.isDuplicate(d, existing: [(nil, d.start.addingTimeInterval(3600))]))
    }

    func testRoutineMappingUsesFolderAndRestAndSupersets() {
        let r = HevyRoutine(id: "r", title: "Push A", folderId: 7, notes: nil, exercises: [
            HevyExercise(index: 0, title: "Bankdrücken", notes: nil, exerciseTemplateId: "T1", supersetsId: 1, restSeconds: 120,
                         sets: [HevySet(type: "warmup", weightKg: 40, reps: 10), HevySet(type: "normal", weightKg: 70, reps: 8),
                                HevySet(type: "normal", weightKg: 70, reps: 8)])])
        let d = HevyMapper.routine(from: r, folders: [7: "Kraft"], templateGroups: ["T1": "Brust"])
        XCTAssertEqual(d?.folder, "Kraft")
        XCTAssertEqual(d?.items.first?.sets, 2)
        XCTAssertEqual(d?.items.first?.weight, 70)
        XCTAssertEqual(d?.items.first?.restSeconds, 120)
        XCTAssertEqual(d?.items.first?.superset, 1)
    }
}

/// Kleine Sperre für Zustände, die Sendable-Closures der Tests teilen.
final class LockedBox<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: T
    init(_ v: T) { stored = v }
    var value: T { lock.lock(); defer { lock.unlock() }; return stored }
    @discardableResult func mutate<R>(_ body: (inout T) -> R) -> R { lock.lock(); defer { lock.unlock() }; return body(&stored) }
}
