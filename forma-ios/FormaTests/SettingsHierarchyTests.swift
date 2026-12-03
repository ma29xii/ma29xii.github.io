import XCTest
@testable import Forma

final class SettingsHierarchyTests: XCTestCase {
    func testIndexCoversEverySectionWithUniqueIDs() {
        let ids = SettingsIndex.entries.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        for section in SettingsSection.allCases {
            XCTAssertFalse(SettingsIndex.entries(in: section).isEmpty, section.title)
        }
        let expected: [String] = [
            SettingsID.design, SettingsID.colors, SettingsID.reset, SettingsID.google, SettingsID.refresh,
            SettingsID.backgroundRefresh, SettingsID.permission, SettingsID.morning, SettingsID.bedtime,
            SettingsID.values, SettingsID.weekStart, SettingsID.consentChat, SettingsID.consentChatPhotos,
            SettingsID.consentFoodPhotos, SettingsID.background, SettingsID.foodGoals, SettingsID.sleepPlan,
            SettingsID.captions, SettingsID.meals, SettingsID.fasting, SettingsID.todayFocus, SettingsID.vitalsLayout,
            SettingsID.ringLayout, SettingsID.dayMode, SettingsID.lastUpdate, SettingsID.hevy
        ]
        XCTAssertEqual(SettingsSection.allCases.count, 8)
        XCTAssertEqual(Set(ids), Set(expected))
    }

    func testSearchFindsByTitleKeywordAndSectionIgnoringCaseAndUmlauts() {
        XCTAssertEqual(Set(SettingsIndex.search("bettzeit").map(\.id)), [SettingsID.bedtime, SettingsID.sleepPlan])
        XCTAssertEqual(SettingsIndex.search("sternenhimmel").map(\.id), [SettingsID.background])
        XCTAssertEqual(SettingsIndex.entries.first { $0.id == SettingsID.values }?.section, .coach)
        XCTAssertTrue(SettingsIndex.search("AKZENT").contains { $0.id == SettingsID.colors })
        XCTAssertTrue(SettingsIndex.search("Verläuf").contains { $0.id == SettingsID.design })
        XCTAssertEqual(SettingsIndex.search("datenschutz").count, SettingsIndex.entries(in: .privacy).count)
        XCTAssertEqual(SettingsIndex.search("mitteilung werte").map(\.id), [SettingsID.values])
    }

    func testSearchWithoutMatchOrEmptyQueryReturnsNothing() {
        XCTAssertTrue(SettingsIndex.search("").isEmpty)
        XCTAssertTrue(SettingsIndex.search("   ").isEmpty)
        XCTAssertTrue(SettingsIndex.search("xyzzy").isEmpty)
    }

    func testDisclosureStateIsRememberedPerID() throws {
        let suite = "SettingsHierarchyTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertTrue(FormaDisclosureState.isExpanded("a", default: true, in: defaults))
        XCTAssertFalse(FormaDisclosureState.isExpanded("b", default: false, in: defaults))
        FormaDisclosureState.set(false, id: "a", in: defaults)
        FormaDisclosureState.set(true, id: "b", in: defaults)
        XCTAssertFalse(FormaDisclosureState.isExpanded("a", default: true, in: defaults))
        XCTAssertTrue(FormaDisclosureState.isExpanded("b", default: false, in: defaults))
        XCTAssertNotEqual(FormaDisclosureState.key("a"), FormaDisclosureState.key("b"))
    }

    func testEveryThemeBelongsToExactlyOneGroup() {
        XCTAssertEqual(AppTheme.grouped.count, AppTheme.allCases.count)
        XCTAssertEqual(Set(AppTheme.grouped), Set(AppTheme.allCases))
        XCTAssertEqual(AppTheme.grouped.first, .standard)
        XCTAssertEqual(AppTheme.allCases.filter { $0.group == .classic }.count, 6)
    }

    func testCollapsedGridShowsEightAndKeepsTheSelectionVisible() {
        let collapsed = ThemeGridLayout.visible(selected: .standard, expanded: false)
        XCTAssertEqual(collapsed.count, 8)
        XCTAssertEqual(collapsed, Array(AppTheme.grouped.prefix(8)))

        let hidden = AppTheme.grouped.last!
        let withSelection = ThemeGridLayout.visible(selected: hidden, expanded: false)
        XCTAssertEqual(withSelection.count, 8)
        XCTAssertEqual(withSelection.last, hidden)
        XCTAssertEqual(ThemeGridLayout.visible(selected: hidden, expanded: true).count, AppTheme.allCases.count)
    }

    func testStarfieldIsOnByDefaultAndCanBeSwitchedOff() throws {
        let suite = "SettingsHierarchyTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertTrue(BackgroundSettings.isStarfieldOn(in: defaults))
        defaults.set(false, forKey: BackgroundSettings.starfieldKey)
        XCTAssertFalse(BackgroundSettings.isStarfieldOn(in: defaults))
    }

    func testColorRolesWriteOnlyTheirOwnOverride() {
        var overrides = ThemeOverrides()
        SettingsColorRole.strain.apply(0x123456, to: &overrides)
        XCTAssertEqual(overrides.strain, 0x123456)
        XCTAssertNil(overrides.sleep)
        SettingsColorRole.strain.apply(nil, to: &overrides)
        SettingsColorRole.recovery.apply(0x111111, to: &overrides)
        XCTAssertTrue(overrides.isEmpty)
        XCTAssertNil(SettingsColorRole.recovery.fallback(theme: .standard))
        XCTAssertEqual(SettingsColorRole.sleep.fallback(theme: .standard), ThemeOverrides.defaultSleep)
    }

    func testRowPreviewTexts() {
        XCTAssertEqual(ProfileText.consentSummary(count: 0), "Keine Freigaben")
        XCTAssertEqual(ProfileText.consentSummary(count: 1), "1 Freigabe")
        XCTAssertEqual(ProfileText.consentSummary(count: 3), "3 Freigaben")
        XCTAssertEqual(ProfileText.sourceSummary(.connected(lastSync: nil)), "Verbunden")
        XCTAssertEqual(ProfileText.sourceSummary(.failed("x")), "Unterbrochen")
    }
}
