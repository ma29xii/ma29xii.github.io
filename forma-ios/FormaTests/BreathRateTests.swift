import XCTest
@testable import Forma

final class BreathRateTests: XCTestCase {
    private func wave(perMinute: Double, seconds: Double, amplitude: Double = 0.004, rate: Double = 20) -> [Double] {
        let frequency = perMinute / 60
        return (0..<Int(seconds * rate)).map { index in
            let t = Double(index) / rate
            return amplitude * sin(2 * .pi * frequency * t) + 0.0005 * sin(2 * .pi * 3 * t)
        }
    }

    func testFindsBreathRateAcrossRange() {
        for perMinute in [8.0, 12.0, 15.0, 20.0] {
            let rate = BreathRateEstimator.rate(samples: wave(perMinute: perMinute, seconds: 60), sampleRate: 20)
            XCTAssertEqual(rate ?? 0, perMinute, accuracy: 2, "\(perMinute)")
        }
    }

    func testRejectsFlatShortAndImplausibleSignals() {
        XCTAssertNil(BreathRateEstimator.rate(samples: Array(repeating: 0, count: 1200), sampleRate: 20))
        XCTAssertNil(BreathRateEstimator.rate(samples: wave(perMinute: 12, seconds: 5), sampleRate: 20))
        XCTAssertNil(BreathRateEstimator.rate(samples: wave(perMinute: 12, seconds: 60, amplitude: 0.0001), sampleRate: 20))
    }

    func testRateLine() {
        XCTAssertEqual(BreathingSession.rateLine(before: 14.2, after: 9.4), "14 → 9 Atemzüge pro Minute")
        XCTAssertEqual(BreathingSession.rateLine(before: nil, after: 9), "– → 9 Atemzüge pro Minute")
        XCTAssertNil(BreathingSession.rateLine(before: nil, after: nil))
    }
}
