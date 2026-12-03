import CoreMotion
import Foundation

/// Neigung des Geräts als Schwerkraftanteil je Achse, -1 bis 1.
struct Tilt: Equatable, Sendable {
    var x = 0.0
    var y = 0.0
}

/// Quelle der Neigung. Echt per CoreMotion, im Test ein Fake.
@MainActor
protocol TiltSource: AnyObject {
    func start(_ onSample: @escaping @MainActor (Tilt) -> Void)
    func stop()
}

@MainActor
final class DeviceTiltSource: TiltSource {
    private let manager = CMMotionManager()

    func start(_ onSample: @escaping @MainActor (Tilt) -> Void) {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 20
        manager.startDeviceMotionUpdates(to: .main) { motion, _ in
            guard let gravity = motion?.gravity else { return }
            let tilt = Tilt(x: gravity.x, y: gravity.y)
            MainActor.assumeIsolated { onSample(tilt) }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }
}

/// Glättet die Neigung: Ruhelage wandert langsam mit, kleine Ausschläge werden geschluckt,
/// eine gedämpfte Feder verhindert Ruckeln. Ergebnis liegt immer in -1...1.
struct TiltSmoother: Sendable {
    static let deadzone = 0.02
    static let range = 0.35
    static let baselineSeconds = 5.0
    static let stiffness = 60.0
    static let damping = 14.0

    private(set) var position = Tilt()
    private var velocity = Tilt()
    private var baseline: Tilt?

    mutating func step(raw: Tilt, dt: Double) {
        let dt = min(max(dt, 0), 1.0 / 20)
        let rest = baseline ?? raw
        let follow = 1 - exp(-dt / Self.baselineSeconds)
        baseline = Tilt(x: rest.x + (raw.x - rest.x) * follow, y: rest.y + (raw.y - rest.y) * follow)
        let targetX = Self.target(raw.x - rest.x)
        let targetY = Self.target(raw.y - rest.y)
        velocity.x += (Self.stiffness * (targetX - position.x) - Self.damping * velocity.x) * dt
        velocity.y += (Self.stiffness * (targetY - position.y) - Self.damping * velocity.y) * dt
        position.x = min(max(position.x + velocity.x * dt, -1), 1)
        position.y = min(max(position.y + velocity.y * dt, -1), 1)
    }

    private static func target(_ delta: Double) -> Double {
        guard abs(delta) > deadzone else { return 0 }
        return min(max((delta - (delta < 0 ? -deadzone : deadzone)) / range, -1), 1)
    }
}

/// Hält Quelle und Glättung; die Ansicht holt sich pro Bild den aktuellen Versatz.
@MainActor
final class OrbMotion {
    private let source: TiltSource
    private var smoother = TiltSmoother()
    private var latest = Tilt()
    private var lastStep: Date?

    init(source: TiltSource = DeviceTiltSource()) {
        self.source = source
    }

    func setActive(_ active: Bool) {
        if active {
            source.start { [weak self] in self?.latest = $0 }
        } else {
            source.stop()
            lastStep = nil
        }
    }

    func offset(at date: Date) -> Tilt {
        let dt = lastStep.map { date.timeIntervalSince($0) } ?? 0
        lastStep = date
        smoother.step(raw: latest, dt: dt)
        return smoother.position
    }
}
