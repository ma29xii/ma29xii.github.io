import XCTest
@testable import Forma

final class Runde11HealthTests: XCTestCase {
    func testWeekLabelSpansSevenDays() {
        var components = DateComponents()
        components.year = 2026
        components.month = 11
        components.day = 19
        components.hour = 12
        let date = Calendar.forma.date(from: components) ?? .now
        XCTAssertEqual(BodyAgeText.week(ending: date), "13. Nov. – 19. Nov.")
    }

    func testDifferenceTextForWeeklyPoints() {
        XCTAssertEqual(BodyAgeText.difference(-2.96, decimals: 1, approximate: false), "3,0 Jahre jünger")
        XCTAssertEqual(BodyAgeText.difference(1.2, decimals: 0, approximate: true), "etwa 1 Jahr älter")
        XCTAssertEqual(BodyAgeText.difference(0.02, decimals: 1, approximate: false), "Etwa so alt wie du bist")
    }

    @MainActor
    func testParticlesAreDenserAtTheRim() {
        let particles = AgeOrb.particles
        XCTAssertEqual(particles.count, 3200)
        XCTAssertTrue(particles.allSatisfy { (0.43...0.99).contains($0.radius) })
        XCTAssertTrue(particles.allSatisfy { (0..<5).contains($0.tone) })
        let outer = particles.filter { $0.radius > 0.8 }.count
        XCTAssertGreaterThan(outer, particles.count / 2)
        // Feste Verteilung: gleiches Bild bei jedem Start.
        XCTAssertEqual(AgeOrb.particles.first?.angle, particles.first?.angle)
    }
}

final class OrbMotionTests: XCTestCase {
    private func settle(_ smoother: inout TiltSmoother, raw: Tilt, seconds: Double) {
        for _ in 0..<Int(seconds * 30) { smoother.step(raw: raw, dt: 1.0 / 30) }
    }

    func testStaysCalmInsideDeadzone() {
        var smoother = TiltSmoother()
        smoother.step(raw: Tilt(x: 0.5, y: -0.8), dt: 1.0 / 30)
        settle(&smoother, raw: Tilt(x: 0.51, y: -0.79), seconds: 1)
        XCTAssertEqual(smoother.position, Tilt())
    }

    func testFollowsTiltAndStaysClamped() {
        var smoother = TiltSmoother()
        smoother.step(raw: Tilt(), dt: 1.0 / 30)
        for _ in 0..<60 {
            smoother.step(raw: Tilt(x: 1, y: -1), dt: 1.0 / 30)
            XCTAssertTrue((-1.0...1.0).contains(smoother.position.x))
            XCTAssertTrue((-1.0...1.0).contains(smoother.position.y))
        }
        XCTAssertGreaterThan(smoother.position.x, 0.9)
        XCTAssertLessThan(smoother.position.y, -0.9)
    }

    func testReturnsToRestWhenHeldStill() {
        var smoother = TiltSmoother()
        smoother.step(raw: Tilt(), dt: 1.0 / 30)
        settle(&smoother, raw: Tilt(x: 0.3, y: 0), seconds: 40)
        XCTAssertEqual(smoother.position.x, 0, accuracy: 0.05)
    }

    func testHugeFrameGapDoesNotJump() {
        var smoother = TiltSmoother()
        smoother.step(raw: Tilt(), dt: 1.0 / 30)
        smoother.step(raw: Tilt(x: 1, y: 0), dt: 10)
        XCTAssertLessThan(smoother.position.x, 0.2)
    }
}
