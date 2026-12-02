import CoreMotion
import Foundation

/// Atemfrequenz aus der Beschleunigung eines Handys, das flach auf der Brust liegt.
/// Bandpass 0,1 bis 0,5 Hz (gleitende Mittel), danach Nulldurchgänge mit Hysterese.
/// Nur als Übung gedacht, nicht als Messwert für die Scores.
enum BreathRateEstimator {
    /// Plausible Atemzüge pro Minute; alles andere ist Rauschen.
    static let plausible = 4.0...30.0
    /// Mindestausschlag in g; darunter liegt das Handy nicht auf der Brust.
    static let minimumAmplitude = 0.0005
    static let minimumCycles = 3

    static func rate(samples: [Double], sampleRate: Double) -> Double? {
        guard sampleRate > 0, samples.count >= Int(10 * sampleRate) else { return nil }
        let smooth = movingAverage(samples, window: max(1, Int(sampleRate)))
        let trend = movingAverage(samples, window: Int(10 * sampleRate))
        let signal = zip(smooth, trend).map { $0 - $1 }
        let deviation = (signal.reduce(0) { $0 + $1 * $1 } / Double(signal.count)).squareRoot()
        guard deviation >= minimumAmplitude else { return nil }
        let level = deviation / 2
        var armed = false
        var crossings: [Int] = []
        for (index, value) in signal.enumerated() {
            if value < -level {
                armed = true
            } else if value > level, armed {
                armed = false
                crossings.append(index)
            }
        }
        guard crossings.count >= minimumCycles, let first = crossings.first, let last = crossings.last else { return nil }
        let perMinute = Double(crossings.count - 1) / (Double(last - first) / sampleRate) * 60
        return plausible.contains(perMinute) ? perMinute : nil
    }

    static func movingAverage(_ values: [Double], window: Int) -> [Double] {
        var prefix = [0.0]
        prefix.reserveCapacity(values.count + 1)
        for value in values { prefix.append(prefix[prefix.count - 1] + value) }
        let half = window / 2
        return values.indices.map { index in
            let low = max(0, index - half)
            let high = min(values.count, index + half + 1)
            return (prefix[high] - prefix[low]) / Double(high - low)
        }
    }
}

/// Quelle der Beschleunigung senkrecht zum Display (g, ohne Schwerkraft). Im Test ein Fake.
@MainActor
protocol ChestSource: AnyObject {
    func start(_ onSample: @escaping @MainActor (Double) -> Void)
    func stop()
}

@MainActor
final class DeviceChestSource: ChestSource {
    static let sampleRate = 20.0
    private let manager = CMMotionManager()

    func start(_ onSample: @escaping @MainActor (Double) -> Void) {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1 / Self.sampleRate
        manager.startDeviceMotionUpdates(to: .main) { motion, _ in
            guard let z = motion?.userAcceleration.z else { return }
            MainActor.assumeIsolated { onSample(z) }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }
}
