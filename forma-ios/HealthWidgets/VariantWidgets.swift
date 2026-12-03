import SwiftUI
import WidgetKit

/// Die 15 neuen Widget-Entwürfe, jeder als eigenes Widget in der Galerie (Home- und Sperrbildschirm).
/// Alle lesen dasselbe Tagesbild (`WidgetDay`) aus den Dateien der App Group.
struct VariantWidget<Marker: VariantMarker>: Widget {
    // Widget verlangt `init()` ohne Parameter: die Variante steckt deshalb im Typ.
    private var variant: WidgetVariant { Marker.variant }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: variant.widgetKind, provider: VariantWidgetProvider()) { entry in
            VariantWidgetView(variant: variant, entry: entry)
        }
        .configurationDisplayName(variant.galleryName)
        .description(variant.summary)
        .supportedFamilies([variant.slot.family])
    }
}

protocol VariantMarker { static var variant: WidgetVariant { get } }
enum V_smallRing: VariantMarker { static let variant = WidgetVariant.smallRing }
enum V_smallTriple: VariantMarker { static let variant = WidgetVariant.smallTriple }
enum V_smallBed: VariantMarker { static let variant = WidgetVariant.smallBed }
enum V_mediumStatus: VariantMarker { static let variant = WidgetVariant.mediumStatus }
enum V_mediumFood: VariantMarker { static let variant = WidgetVariant.mediumFood }
enum V_mediumMood: VariantMarker { static let variant = WidgetVariant.mediumMood }
enum V_largeOverview: VariantMarker { static let variant = WidgetVariant.largeOverview }
enum V_largeMuscles: VariantMarker { static let variant = WidgetVariant.largeMuscles }
enum V_largeFlow: VariantMarker { static let variant = WidgetVariant.largeFlow }
enum V_lockRing: VariantMarker { static let variant = WidgetVariant.lockRing }
enum V_lockTriple: VariantMarker { static let variant = WidgetVariant.lockTriple }
enum V_lockFood: VariantMarker { static let variant = WidgetVariant.lockFood }
enum V_lockBars: VariantMarker { static let variant = WidgetVariant.lockBars }
enum V_lockCoach: VariantMarker { static let variant = WidgetVariant.lockCoach }
enum V_lockEvening: VariantMarker { static let variant = WidgetVariant.lockEvening }

struct VariantWidgetEntry: TimelineEntry {
    let date: Date
    let day: WidgetDay
}

struct VariantWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> VariantWidgetEntry {
        VariantWidgetEntry(date: .now, day: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (VariantWidgetEntry) -> Void) {
        // Beispielwerte nur für die Galerie, nie für die echte Anzeige.
        completion(context.isPreview ? placeholder(in: context) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VariantWidgetEntry>) -> Void) {
        let now = Date.now
        // Einträge im 30-Minuten-Raster für zwei Stunden; die App stößt bei neuen Werten ohnehin einen Reload an.
        // Das schont das tägliche Widget-Budget der 15 Varianten.
        let entries = (0..<4).map { entry(at: now.addingTimeInterval(Double($0) * 30 * 60)) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(2 * 60 * 60))))
    }

    private func entry(at date: Date) -> VariantWidgetEntry {
        let calendar = Calendar.autoupdatingCurrent
        let water = try? WaterWidgetStore.shared.progress(at: min(date, .now), calendar: calendar)
        let day = WidgetDay.assemble(today: WidgetSnapshotStore.shared.read(), day: DayWidgetSnapshotStore.shared.read(),
                                     waterMl: water?.milliliters, waterGoalMl: water?.goalMilliliters,
                                     extras: WidgetDayExtrasStore.shared.read(), now: date, calendar: calendar)
        return VariantWidgetEntry(date: date, day: day)
    }
}

private struct VariantWidgetView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    let variant: WidgetVariant
    let entry: VariantWidgetEntry

    var body: some View {
        let slot = variant.slot
        let theme = WidgetVariantTheme(palette: .load(), scheme: scheme,
                                       mono: slot.isLock || renderingMode != .fullColor)
        Group {
            if entry.day.hasValues {
                WidgetVariantBody(variant: variant, day: entry.day, theme: theme)
            } else {
                Text(WidgetAvailability.emptyHint)
                    .font(.v(13, .medium))
                    .foregroundStyle(theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(theme.ink)
        .privacySensitive()
        .containerBackground(for: .widget) {
            if slot.isLock {
                Color.clear
            } else {
                theme.background(tint: theme.recovery(entry.day.recovery))
            }
        }
    }
}
