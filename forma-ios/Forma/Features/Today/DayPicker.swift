import SwiftUI

/// Woher Today das Tagesbild eines Tages nimmt. Heute liefert der `DataHub` die letzten Tage;
/// das gespeicherte Tagesbild (`DaySnapshot`, forma-healthage) kann dieses Protokoll später ersetzen.
protocol DayImageSource {
    /// Werte des Tages, `nil` wenn für ihn nichts gespeichert ist.
    func metrics(on day: Date) -> DayMetrics?
    /// Ältester Tag, den man wählen kann.
    var oldest: Date? { get }
}

struct HubDayImages: DayImageSource {
    let days: [DayMetrics]
    var calendar: Calendar = .forma

    func metrics(on day: Date) -> DayMetrics? {
        let start = calendar.startOfDay(for: day)
        return days.last { calendar.startOfDay(for: $0.date) == start }
    }

    var oldest: Date? { days.map { calendar.startOfDay(for: $0.date) }.min() }
}

/// Auswahlregeln des Tageswählers: ein Tag zwischen dem ältesten Bild und heute. `nil` heißt „heute“.
enum DayPickerRules {
    /// Der gezeigte Tag, begrenzt auf `oldest...today`.
    static func shown(_ selection: Date?, today: Date, oldest: Date, calendar: Calendar = .forma) -> Date {
        let today = calendar.startOfDay(for: today)
        guard let selection else { return today }
        let low = min(calendar.startOfDay(for: oldest), today)
        return min(max(calendar.startOfDay(for: selection), low), today)
    }

    /// Einen Tag zurück oder vor; `nil`, wenn das Ergebnis heute ist.
    static func step(_ selection: Date?, by days: Int, today: Date, oldest: Date, calendar: Calendar = .forma) -> Date? {
        let current = shown(selection, today: today, oldest: oldest, calendar: calendar)
        let next = calendar.date(byAdding: .day, value: days, to: current) ?? current
        return normalized(next, today: today, oldest: oldest, calendar: calendar)
    }

    /// Gewählter Tag als Auswahl: heute wird zu `nil`.
    static func normalized(_ day: Date, today: Date, oldest: Date, calendar: Calendar = .forma) -> Date? {
        let value = shown(day, today: today, oldest: oldest, calendar: calendar)
        return value == calendar.startOfDay(for: today) ? nil : value
    }

    static func canGoBack(_ selection: Date?, today: Date, oldest: Date, calendar: Calendar = .forma) -> Bool {
        shown(selection, today: today, oldest: oldest, calendar: calendar) > calendar.startOfDay(for: oldest)
    }

    static func title(for day: Date, today: Date, calendar: Calendar = .forma) -> String {
        let start = calendar.startOfDay(for: day)
        let current = calendar.startOfDay(for: today)
        if start == current { return "Heute" }
        if calendar.date(byAdding: .day, value: -1, to: current) == start { return "Gestern" }
        return start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }
}

/// Tageswähler oben links auf Today: Pfeile, Tag (öffnet den Kalender) und „Heute“.
struct DayPicker: View {
    @Binding var selection: Date?
    let today: Date
    let oldest: Date
    @State private var showsCalendar = false

    private var shown: Date { DayPickerRules.shown(selection, today: today, oldest: oldest) }

    var body: some View {
        HStack(spacing: 0) {
            Button {
                selection = DayPickerRules.step(selection, by: -1, today: today, oldest: oldest)
            } label: {
                Image(systemName: "arrow.left").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .disabled(!DayPickerRules.canGoBack(selection, today: today, oldest: oldest))
            .accessibilityLabel("Vorheriger Tag")
            .accessibilityIdentifier("today.day.previous")

            Button { showsCalendar = true } label: {
                Text(DayPickerRules.title(for: shown, today: today))
                    .font(.formaCaptionStrong)
                    .lineLimit(1)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Tag wählen")
            .accessibilityValue(DayPickerRules.title(for: shown, today: today))
            .accessibilityIdentifier("today.day.title")
            .popover(isPresented: $showsCalendar) {
                DatePicker("Tag", selection: Binding(get: { shown }, set: {
                    selection = DayPickerRules.normalized($0, today: today, oldest: oldest)
                    showsCalendar = false
                }), in: min(oldest, today)...today, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding(Space.s3)
                    .frame(minWidth: 320)
                    .presentationCompactAdaptation(.popover)
            }

            Button {
                selection = DayPickerRules.step(selection, by: 1, today: today, oldest: oldest)
            } label: {
                Image(systemName: "arrow.right").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .disabled(selection == nil)
            .accessibilityLabel("Nächster Tag")
            .accessibilityIdentifier("today.day.next")

            if selection != nil {
                Button("Heute") { selection = nil }
                    .font(.formaCaptionStrong)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("today.day.today")
            }
        }
        .foregroundStyle(Theme.textPrimary)
    }
}
