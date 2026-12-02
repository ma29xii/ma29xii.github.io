import Foundation

/// Tagesbilder für den Tageswähler aus dem gesamten gespeicherten Verlauf des `DataHub` (Archiv und letzte Monate).
/// Erfüllt `DayImageSource`; später kann ein gespeicherter `DaySnapshot` pro Tag dieselbe Schnittstelle bedienen.
struct SnapshotDayImages: DayImageSource {
    private let source: HubDayImages

    @MainActor
    init(hub: DataHub, calendar: Calendar = .forma) {
        source = HubDayImages(days: hub.imageDays, calendar: calendar)
    }

    func metrics(on day: Date) -> DayMetrics? { source.metrics(on: day) }
    var oldest: Date? { source.oldest }
}
