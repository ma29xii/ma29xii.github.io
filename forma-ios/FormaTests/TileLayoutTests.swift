import SwiftUI
import UIKit
import XCTest
@testable import Forma

/// Nichts abgeschnitten: die neuen Kacheln müssen bei schmaler Breite (kleines iPhone) und sehr großer Schrift
/// in die vorgegebene Breite passen und eine endliche Höhe haben.
@MainActor
final class TileLayoutTests: XCTestCase {
    private let narrow: CGFloat = 320
    private let sizes: [DynamicTypeSize] = [.large, .xxxLarge, .accessibility3]

    private func fit<Content: View>(_ view: Content, size: DynamicTypeSize) -> CGSize {
        let host = UIHostingController(rootView: view.dynamicTypeSize(size).frame(width: narrow))
        return host.sizeThatFits(in: CGSize(width: narrow, height: .greatestFiniteMagnitude))
    }

    private func assertFits<Content: View>(_ name: String, _ view: @autoclosure () -> Content,
                                           file: StaticString = #filePath, line: UInt = #line) {
        for size in sizes {
            let result = fit(view(), size: size)
            XCTAssertLessThanOrEqual(result.width, narrow + 0.5, "\(name) breiter als \(narrow) bei \(size)", file: file, line: line)
            XCTAssertGreaterThan(result.height, 0, "\(name) ohne Höhe bei \(size)", file: file, line: line)
            XCTAssertTrue(result.height.isFinite, "\(name) mit unendlicher Höhe bei \(size)", file: file, line: line)
        }
    }

    func testEnergyRingMeterFitsNarrowWidthAndLargeText() {
        assertFits("Energie", EnergyRingMeter(energy: 100, changes: (gained: 128, spent: 2300)))
    }

    func testSleepPlanCountdownFitsNarrowWidthAndLargeText() {
        let bed = Date.now.addingTimeInterval(3 * 3600 + 10 * 60)
        let window = SleepPlanner.Window(bed: bed, wake: bed.addingTimeInterval(8 * 3600))
        assertFits("Schlafplan", SleepPlanCountdown(window: window, wake: window.wake, badge: "Vorschlag", now: .now))
    }

    func testChipRowFitsNarrowWidthAndLargeText() {
        assertFits("Kapseln", ViewThatFits(in: .horizontal) {
            HStack { TileChip(text: "Recovery 92", tint: Theme.accent); TileChip(text: "Schlaf 88", tint: Theme.sleep)
                TileChip(text: "Strain 41", tint: Theme.strain) }
            VStack(alignment: .leading) { TileChip(text: "Recovery 92", tint: Theme.accent)
                TileChip(text: "Schlaf 88", tint: Theme.sleep); TileChip(text: "Strain 41", tint: Theme.strain) }
        })
    }

    func testCalmDayBandFitsNarrowWidthAndLargeText() {
        assertFits("Tagesband", CalmDayBand(slots: [], dayStart: Date.now.startOfDay))
    }
}
