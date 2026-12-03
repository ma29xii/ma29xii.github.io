import SwiftUI
import XCTest
@testable import Forma

/// Rendert jede Widget-Variante mit Beispieldaten als PNG (hell und dunkel) und je Größe ein Übersichtsblatt.
/// Die Bilder liegen in `FORMA_WIDGET_OUT` (CI: Artifact „Widget-Varianten“), sonst im Temp-Ordner, und hängen am Testergebnis.
@MainActor
final class WidgetVariantSnapshotTests: XCTestCase {
    private func outputFolder() throws -> URL {
        let path = ProcessInfo.processInfo.environment["FORMA_WIDGET_OUT"]
        let url = path.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("forma-widget-varianten", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func png<Content: View>(_ view: Content, scale: CGFloat = 3) throws -> Data {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        return try XCTUnwrap(renderer.uiImage?.pngData(), "Rendern fehlgeschlagen")
    }

    private func save(_ data: Data, as name: String, in folder: URL) throws {
        try data.write(to: folder.appendingPathComponent(name + ".png"), options: .atomic)
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testEverySlotOffersTwoToThreeVariants() {
        for slot in WidgetSlot.allCases {
            let count = WidgetVariant.variants(in: slot).count
            XCTAssertTrue((2...3).contains(count), "\(slot) hat \(count) Varianten")
        }
    }

    func testRendersEveryVariantLightAndDark() throws {
        let folder = try outputFolder()
        for variant in WidgetVariant.allCases {
            for (scheme, label) in [(ColorScheme.light, "hell"), (.dark, "dunkel")] {
                let data = try png(WidgetVariantCanvas(variant: variant, day: .sample, scheme: scheme))
                XCTAssertGreaterThan(data.count, 1_000, "\(variant.rawValue) \(label) wirkt leer")
                try save(data, as: "\(variant.rawValue)-\(label)", in: folder)
            }
        }
    }

    func testRendersOverviewSheetPerSlot() throws {
        let folder = try outputFolder()
        for (index, slot) in WidgetSlot.allCases.enumerated() {
            let data = try png(WidgetVariantSheet(slot: slot, day: .sample), scale: 2)
            try save(data, as: "00-uebersicht-\(index + 1)-\(slot.rawValue)", in: folder)
        }
    }

    func testGalleryNamesKindsAndFamiliesAreUnique() {
        XCTAssertEqual(Set(WidgetVariant.allCases.map(\.widgetKind)).count, WidgetVariant.allCases.count)
        XCTAssertEqual(Set(WidgetVariant.allCases.map(\.galleryName)).count, WidgetVariant.allCases.count)
        XCTAssertEqual(WidgetVariant.smallRing.galleryName, "Klein · Ring")
        XCTAssertEqual(WidgetVariant.lockEvening.slot.family, .accessoryRectangular)
        XCTAssertEqual(WidgetVariant.largeFlow.slot.family, .systemLarge)
        XCTAssertTrue(WidgetVariant.allCases.allSatisfy { !$0.summary.isEmpty })
    }

    func testAssembleUsesOnlyTodaysValuesAndFillsGaps() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let day = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 3)))
        let now = day.addingTimeInterval(19 * 3600 + 35 * 60)
        let scores = try XCTUnwrap(WidgetSnapshot(recovery: 78, strain: 54, sleep: 86, updatedAt: now.addingTimeInterval(-600),
                                                  day: day, calendar: calendar))
        let values = DayWidgetSnapshot(updatedAt: now, day: day, sleepMinutes: 442, sleepNeedMinutes: 480,
                                       bedtime: day.addingTimeInterval(22 * 3600 + 45 * 60))
        let extras = WidgetDayExtras(day: day, coach: "Gut erholt.", kcalEaten: 1_180)
        let result = WidgetDay.assemble(today: scores, day: values, waterMl: 1_500, waterGoalMl: 2_500, extras: extras,
                                        now: now, calendar: calendar)
        XCTAssertEqual(result.recovery, 78)
        XCTAssertEqual(result.sleepMinutes, 442)
        XCTAssertEqual(result.bedtimeText, "22:45")
        XCTAssertEqual(result.minutesUntilBed, 190)
        XCTAssertEqual(result.waterText, "1,5 l")
        XCTAssertEqual(result.kcalLeft, 1_020)
        XCTAssertEqual(result.coach, "Gut erholt.")
        XCTAssertTrue(result.hasValues)
        XCTAssertEqual(try XCTUnwrap(result.nowFraction), 19.0 / 24 + 35.0 / 1440, accuracy: 0.0001)

        // Ein anderer Tag liefert nichts: Werte von gestern wären heute falsch.
        let tomorrow = now.addingTimeInterval(24 * 3600)
        let stale = WidgetDay.assemble(today: scores, day: values, waterMl: nil, waterGoalMl: nil, extras: extras,
                                       now: tomorrow, calendar: calendar)
        XCTAssertNil(stale.recovery)
        XCTAssertNil(stale.coach)
        XCTAssertNil(stale.bedtimeMinute)
        XCTAssertFalse(stale.hasValues)
    }

    func testSampleDayDerivedValues() {
        let day = WidgetDay.sample
        XCTAssertEqual(day.kcalLeft, 1_020)
        XCTAssertEqual(day.kcalLeftText, "1.020")
        XCTAssertEqual(day.waterText, "1,5 l")
        XCTAssertEqual(day.bedtimeText, "22:45")
        XCTAssertEqual(day.untilBedText, "in 3 Std 10 Min")
        XCTAssertEqual(day.sleepText, "7:22")
        XCTAssertEqual(day.recoveryWord, "Erholt")
        XCTAssertEqual(WidgetDay().recoveryWord, "Keine Daten")
        XCTAssertNil(WidgetDay().kcalLeft)
    }
}
