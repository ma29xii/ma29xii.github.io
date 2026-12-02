import SwiftUI
import XCTest
@testable import Forma

/// Fläche, Bewegung, Haptik: Token-Werte und Rückfall-Logik als reine Funktionen.
final class FormaSurfaceTests: XCTestCase {
    // MARK: Glas-Rückfall

    func testGlassModeFollowsReduceTransparencyAndNesting() {
        XCTAssertEqual(FormaSurface.glassMode(reduceTransparency: false, onGlass: false), .glass)
        XCTAssertEqual(FormaSurface.glassMode(reduceTransparency: true, onGlass: false), .raised)
        XCTAssertEqual(FormaSurface.glassMode(reduceTransparency: false, onGlass: true), .none, "Glas nie auf Glas")
        XCTAssertEqual(FormaSurface.glassMode(reduceTransparency: true, onGlass: true), .none)
    }

    func testOutlineOpacityPerMode() {
        XCTAssertNil(FormaSurface.outlineOpacity(mode: .glass, increasedContrast: false))
        XCTAssertEqual(FormaSurface.outlineOpacity(mode: .raised, increasedContrast: false), 0.16)
        XCTAssertEqual(FormaSurface.outlineOpacity(mode: .glass, increasedContrast: true), 0.40)
        XCTAssertEqual(FormaSurface.outlineOpacity(mode: .raised, increasedContrast: true), 0.40)
        XCTAssertNil(FormaSurface.outlineOpacity(mode: .none, increasedContrast: true), "keine zweite Kontur auf Glas")
    }

    func testSurfaceTokens() {
        XCTAssertEqual(Radius.plate, 24)
        XCTAssertEqual(Space.card, 20)
        XCTAssertEqual(FormaSurface.shadowY, 12)
        XCTAssertEqual(FormaSurface.shadowRadius, 32)
        XCTAssertEqual(FormaSurface.shadowOpacity, 0.35)
        XCTAssertEqual(FormaSurface.outlineWidth, 1)
    }

    // MARK: Bewegung

    func testMotionTokens() {
        XCTAssertEqual(FormaMotion.pressScale, 0.97)
        XCTAssertEqual(FormaMotion.pressDuration, 0.12)
        XCTAssertEqual(FormaMotion.moveResponse, 0.4)
        XCTAssertEqual(FormaMotion.moveDamping, 1.0)
        XCTAssertEqual(FormaMotion.sheetResponse, 0.3)
        XCTAssertEqual(FormaMotion.sheetDamping, 0.8)
        XCTAssertEqual(FormaMotion.flowDuration, 0.45)
    }

    func testReducedMotionOnlyCrossfades() {
        for animation in [FormaMotion.press, FormaMotion.move, FormaMotion.sheet, FormaMotion.flow] {
            XCTAssertEqual(FormaMotion.resolved(animation, reduceMotion: true), FormaMotion.calm)
            XCTAssertEqual(FormaMotion.resolved(animation, reduceMotion: false), animation)
        }
    }

    // MARK: Haptik

    func testHapticTableIsCompleteAndWired() {
        XCTAssertEqual(FormaHaptic.allCases.count, 8)
        for haptic in FormaHaptic.allCases { _ = haptic.feedback }
    }
}
