import SwiftUI

/// Folien der Wochen-Story aus den Tagesbildern des Hubs. Läuft einmal je Aufruf, nie im Body.
enum WeekStoryData {
    @MainActor
    static func slides(hub: DataHub, start: Date, count: Int) -> [StorySlide] {
        let today = Date.now.startOfDay
        let days = (0..<count).compactMap { offset -> StoryDay? in
            let date = start.adding(days: offset)
            guard date <= today else { return nil }
            let snapshot = hub.dashboardDay(on: date, today: today)
            return StoryDay(date: date, sleepHours: snapshot.day.sleep.map { $0.asleep / 3600 },
                            steps: snapshot.day.steps.map { Int($0) }, trained: !snapshot.day.workouts.isEmpty,
                            recovery: snapshot.recovery.map(Double.init))
        }
        return WeekStory.slides(tage: days, calendar: .forma)
    }
}

/// „Als Story ansehen“: kleiner Knopf, der nur erscheint, wenn es mindestens eine Folie gibt.
/// Die Folien entstehen in `.task` und neu, wenn sich der Zeitraum oder die Zahl der Tage ändert.
struct WeekStoryButton: View {
    @Environment(DataHub.self) private var hub
    let start: Date
    let count: Int
    @State private var slides: [StorySlide] = []
    @State private var open = false

    var body: some View {
        Group {
            if !slides.isEmpty {
                Button { open = true } label: {
                    Label("Als Story ansehen", systemImage: "play.rectangle")
                        .font(.formaCaptionStrong)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.weekly.story")
            }
        }
        .task(id: "\(start.timeIntervalSinceReferenceDate)-\(count)-\(hub.days.count)") {
            slides = WeekStoryData.slides(hub: hub, start: start, count: count)
        }
        .fullScreenCover(isPresented: $open) {
            WeekStoryView(slides: slides) { open = false }
        }
    }
}

/// „Meine Woche“: die letzten sieben Tage als Vollbild-Story, für das Plus-Menü (coach) oder andere Einstiege.
struct MeineWocheStory: View {
    @Environment(DataHub.self) private var hub
    var onClose: () -> Void
    @State private var slides: [StorySlide]?

    var body: some View {
        Group {
            if let slides, !slides.isEmpty {
                WeekStoryView(slides: slides, onClose: onClose)
            } else if slides != nil {
                ContentUnavailableView("Noch zu wenig Tage", systemImage: "calendar",
                                       description: Text("Für die Story braucht es mindestens drei Tage mit Werten."))
                    .overlay(alignment: .topTrailing) {
                        Button("Schließen", systemImage: "xmark", action: onClose)
                            .labelStyle(.iconOnly).buttonStyle(.glass).padding()
                    }
            } else {
                ProgressView()
            }
        }
        .task {
            slides = WeekStoryData.slides(hub: hub, start: Date.now.startOfDay.adding(days: -6), count: 7)
        }
        .accessibilityIdentifier("meinewoche.story")
    }
}
