import SwiftUI
import WidgetKit

struct TodayHealthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshotStore.widgetKind, provider: TodayWidgetProvider()) { entry in
            TodayWidgetView(snapshot: entry.snapshot, date: entry.date)
        }
        .configurationDisplayName("Today")
        .description("Recovery, Strain und Sleep auf einen Blick.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct TodayWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

private struct TodayWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayWidgetEntry {
        TodayWidgetEntry(date: .now, snapshot: Self.preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayWidgetEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : currentEntry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayWidgetEntry>) -> Void) {
        let calendar = Calendar.autoupdatingCurrent
        let entry = currentEntry(at: .now)
        guard let snapshot = entry.snapshot else {
            // Noch nichts für heute: bald wieder nachsehen, die App lädt die Zeitleiste beim Speichern ohnehin neu.
            completion(Timeline(entries: [entry], policy: .after(entry.date.addingTimeInterval(15 * 60))))
            return
        }
        let expiry = snapshot.expiry(in: calendar)
        let rollover = expiry > entry.date ? [TodayWidgetEntry(date: expiry, snapshot: snapshot)] : []
        completion(Timeline(entries: [entry] + rollover, policy: .after(entry.date.addingTimeInterval(30 * 60))))
    }

    private func currentEntry(at date: Date) -> TodayWidgetEntry {
        let snapshot = WidgetSnapshotStore.shared.read().flatMap { $0.updatedAt <= date ? $0 : nil }
        return TodayWidgetEntry(date: date, snapshot: snapshot)
    }

    /// Beispielwerte nur für die Widget-Galerie, nie für echte Anzeige.
    private static var preview: WidgetSnapshot? {
        WidgetSnapshot(recovery: 78, strain: 54, sleep: 86, updatedAt: .now, day: .now, calendar: .autoupdatingCurrent)
    }
}

private struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    let snapshot: WidgetSnapshot?
    let date: Date

    private var style: WidgetStyle { WidgetStyle(renderingMode: renderingMode, showsBackground: showsBackground) }
    private var usesAppColors: Bool { style.usesAppColors }
    private var ink: Color { style.ink }

    private var recovery: Metric { Metric(name: "Recovery", short: "R", value: snapshot?.recovery, tint: style.recovery(snapshot?.recovery)) }
    private var strain: Metric { Metric(name: "Strain", short: "St", value: snapshot?.strain, tint: style.strain) }
    private var sleep: Metric {
        // Ohne Score (braucht Aktivität des Vortags) zeigt der Ring die gemessene Dauer statt „–“.
        let duration = snapshot?.sleep == nil ? snapshot?.sleepMinutes.map { String(format: "%d:%02d", $0 / 60, $0 % 60) } : nil
        return Metric(name: "Sleep", short: "S", value: snapshot?.sleep, tint: style.sleep, duration: duration)
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            circular.containerBackground(for: .widget) { Color.clear }
        case .accessoryRectangular:
            rectangular.containerBackground(for: .widget) { Color.clear }
        case .accessoryInline:
            inline.containerBackground(for: .widget) { Color.clear }
        case .systemMedium:
            overview(compact: false).containerBackground(for: .widget) { style.background() }
        default:
            overview(compact: true).containerBackground(for: .widget) { style.background() }
        }
    }

    // MARK: Home-Bildschirm

    private var dateLabel: String? {
        guard let snapshot else { return WidgetAvailability.emptyHint }
        guard !snapshot.isCurrent(at: date) else { return nil }
        return snapshot.updatedAt.formatted(.dateTime.day().month(.abbreviated))
    }

    private func overview(compact: Bool) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: compact ? 4 : 12) {
                column(strain, compact: compact)
                labeledRing(recovery, line: compact ? 4 : 7, font: .widgetNumber(compact ? 23 : 34))
                    .frame(minWidth: compact ? 46 : 76)
                column(sleep, compact: compact)
            }
            if let dateLabel { Text(dateLabel).font(.caption2).foregroundStyle(style.muted) }
        }
        .foregroundStyle(ink)
    }

    private func column(_ metric: Metric, compact: Bool) -> some View {
        VStack(spacing: 4) {
            GeometryReader { geometry in
                ZStack(alignment: .bottom) {
                    Capsule().fill(style.track)
                    if let value = metric.value {
                        Capsule().fill(usesAppColors ? metric.tint : ink)
                            .frame(height: geometry.size.height * CGFloat(value) / 100)
                    }
                }
            }
            .frame(width: compact ? 12 : 22, height: compact ? 35 : 54)
            .accessibilityHidden(true)
            stat(metric)
        }
        .frame(maxWidth: compact ? 38 : 72)
    }

    private func labeledRing(_ metric: Metric, line: CGFloat, font: Font) -> some View {
        VStack(spacing: 8) {
            ring(metric, line: line, font: font)
            Text(metric.name)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(style.muted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func stat(_ metric: Metric) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: metric.display)
                .font(.widgetNumber(20))
                .foregroundStyle(usesAppColors ? metric.tint : ink)
            Text(metric.name)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(style.muted)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metric.name)
        .accessibilityValue(metric.spoken)
        .privacySensitive()
    }

    private func ring(_ metric: Metric, line: CGFloat, font: Font) -> some View {
        ZStack {
            WidgetGauge(fraction: Double(metric.value ?? 0) / 100, tint: usesAppColors ? metric.tint : ink,
                        track: style.track, line: line)
            Text(verbatim: metric.display)
                .font(font)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(line + 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metric.name)
        .accessibilityValue(metric.spoken)
        .privacySensitive()
    }

    // MARK: Sperrbildschirm

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            ring(snapshot?.isCurrent(at: date) == true ? recovery : Metric(name: "Recovery", short: "R", value: nil, tint: style.muted),
                 line: 5, font: .system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                .padding(4)
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 8) {
            ring(recovery, line: 5, font: .system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                row(strain)
                row(sleep)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          if let dateLabel { Text(dateLabel).font(.caption2) }
        }
    }

    private func row(_ metric: Metric) -> some View {
        HStack {
            Text(metric.name).font(.caption)
            Spacer(minLength: 4)
            Text(verbatim: metric.display).font(.system(.headline, design: .rounded, weight: .semibold)).monospacedDigit()
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metric.name)
        .accessibilityValue(metric.spoken)
        .privacySensitive()
    }

    private var inline: some View {
        Text(verbatim: dateLabel ?? [recovery, sleep, strain].map { "\($0.short) \($0.display)" }.joined(separator: " · "))
            .accessibilityLabel([recovery, sleep, strain].map { "\($0.name): \($0.spoken)" }.joined(separator: ", "))
            .privacySensitive()
    }

    private struct Metric {
        let name: String
        let short: String
        let value: Int?
        let tint: Color
        /// Geschlafene Zeit „7:12“, wenn der Score fehlt.
        var duration: String? = nil

        var display: String { value.map { $0.formatted() } ?? duration ?? "–" }
        var spoken: String {
            value.map { "\($0.formatted()) von 100" }
                ?? duration.map { "\($0) Stunden geschlafen, Score braucht Aktivität des Vortags" } ?? "Keine Messung"
        }
    }
}
