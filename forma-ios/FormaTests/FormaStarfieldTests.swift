import SwiftUI
import XCTest
@testable import Forma

@MainActor
private final class FakeTiltSource: TiltSource {
    var starts = 0
    var stops = 0
    func start(_ onSample: @escaping @MainActor (Tilt) -> Void) { starts += 1 }
    func stop() { stops += 1 }
}

/// Sternenhimmel: feste Sterne, Grenzen für Deckkraft und Parallax, Aus-Zweige, eine gemeinsame Neige-Quelle.
final class FormaStarfieldTests: XCTestCase {
    func testStarsAreDeterministicAndBounded() {
        let stars = FormaStarfield.stars
        XCTAssertEqual(stars.count, FormaStarfield.count)
        XCTAssertLessThanOrEqual(stars.count, 60)
        XCTAssertEqual(stars, FormaStarfield.makeStars(count: FormaStarfield.count, seed: 0xF0A1))
        XCTAssertNotEqual(stars, FormaStarfield.makeStars(count: FormaStarfield.count, seed: 1))
        for star in stars {
            XCTAssertTrue((0...1).contains(star.x) && (0...1).contains(star.y))
            XCTAssertTrue((0.08...FormaStarfield.maxOpacity).contains(star.opacity))
            XCTAssertTrue((0.3...1).contains(star.depth))
            XCTAssertGreaterThan(star.period, 0)
        }
    }

    func testTwinkleStaysBelowBaseOpacityAndUnder35Percent() {
        for star in FormaStarfield.stars {
            for time in stride(from: 0.0, to: 20.0, by: 0.37) {
                let value = FormaStarfield.opacity(of: star, at: time)
                XCTAssertLessThanOrEqual(value, star.opacity + 1e-12)
                XCTAssertGreaterThanOrEqual(value, star.opacity * 0.4 - 1e-12)
                XCTAssertLessThan(value, 0.35)
            }
        }
    }

    func testParallaxStaysUnderSixPoints() {
        for tilt in [Tilt(x: 1, y: 1), Tilt(x: -1, y: -1), Tilt(x: 5, y: -9), Tilt()] {
            for depth in [0.0, 0.3, 1, 7] {
                let shift = FormaStarfield.shift(tilt: tilt, depth: depth)
                XCTAssertLessThan(abs(shift.width), 6)
                XCTAssertLessThan(abs(shift.height), 6)
            }
        }
        XCTAssertEqual(FormaStarfield.shift(tilt: Tilt(), depth: 1), .zero)
        XCTAssertLessThan(FormaStarfield.shift(tilt: Tilt(x: 1, y: 0), depth: 1).width, 0, "gegen die Neigung")
    }

    func testAnimatingOffBranches() {
        func moving(enabled: Bool = true, reduce: Bool = false, low: Bool = false, active: Bool = true, visible: Bool = true) -> Bool {
            FormaStarfield.isAnimating(enabled: enabled, reduceMotion: reduce, lowPower: low, sceneActive: active, visible: visible)
        }
        XCTAssertTrue(moving())
        XCTAssertFalse(moving(enabled: false))
        XCTAssertFalse(moving(reduce: true), "Bewegung reduzieren")
        XCTAssertFalse(moving(low: true), "Stromsparmodus")
        XCTAssertFalse(moving(active: false), "Hintergrund")
        XCTAssertFalse(moving(visible: false), "Bildschirm nicht sichtbar")
    }

    func testTiltHubRunsSourceOnlyWhileSomeoneNeedsIt() async {
        await MainActor.run {
            let source = FakeTiltSource()
            let hub = FormaTiltHub(source: source)
            hub.release()
            XCTAssertEqual(hub.users, 0)
            hub.acquire(); hub.acquire()
            XCTAssertEqual(source.starts, 1, "ein Manager für alle")
            hub.release()
            XCTAssertEqual(source.stops, 0)
            hub.release()
            XCTAssertEqual(source.stops, 1)
            XCTAssertEqual(hub.users, 0)
        }
    }
}
