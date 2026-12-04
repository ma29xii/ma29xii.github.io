import SwiftUI

/// Ein Tag der Woche. Eigener Typ, damit die Datei allein steht.
struct StoryDay: Sendable, Equatable {
    let date: Date
    var sleepHours: Double?
    var steps: Int?
    var trained: Bool = false
    /// Erholung 0 bis 100.
    var recovery: Double?
}

struct StorySlide: Sendable, Equatable, Identifiable {
    let id: Int
    let symbol: String
    let titel: String
    /// Die große Zahl oder das große Wort.
    let gross: String
    let unterzeile: String
    let wetter: BodyWeather
}

/// Wochen-Story zum Durchtippen (wie Instagram-Stories): bis zu 5 Folien aus den letzten 7 Tagen.
enum WeekStory {
    static let mindestTage = 3

    static func slides(tage: [StoryDay], calendar: Calendar) -> [StorySlide] {
        guard tage.count >= mindestTage else { return [] }
        var out: [StorySlide] = []
        func stunden(_ h: Double) -> String { h.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "de_DE"))) }
        func wochentag(_ d: Date) -> String { d.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "de_DE"))) }
        func neu(_ symbol: String, _ titel: String, _ gross: String, _ unter: String, _ w: BodyWeather) {
            out.append(StorySlide(id: out.count, symbol: symbol, titel: titel, gross: gross, unterzeile: unter, wetter: w))
        }

        let schlaf = tage.compactMap { t in t.sleepHours.map { (t.date, $0) } }
        if schlaf.count >= 2, let beste = schlaf.max(by: { $0.1 < $1.1 }) {
            let schnitt = schlaf.map(\.1).reduce(0, +) / Double(schlaf.count)
            neu("bed.double.fill", "Schlaf", "\(stunden(schnitt)) h",
                "im Schnitt. Beste Nacht: \(wochentag(beste.0)) mit \(stunden(beste.1)) h.",
                schnitt >= 7.5 ? .klar : (schnitt >= 6.5 ? .heiter : .wolkig))
        }
        let schritte = tage.compactMap { t in t.steps.map { (t.date, $0) } }
        if let bester = schritte.max(by: { $0.1 < $1.1 }) {
            let summe = schritte.reduce(0) { $0 + $1.1 }
            neu("figure.walk", "Schritte", summe.formatted(.number.locale(Locale(identifier: "de_DE"))),
                "insgesamt. Meiste: \(wochentag(bester.0)) mit \(bester.1.formatted(.number.locale(Locale(identifier: "de_DE")))).", .heiter)
        }
        let trainiert = tage.filter(\.trained).count
        if trainiert > 0 {
            neu("dumbbell.fill", "Training", "\(trainiert)×", trainiert == 1 ? "Tag mit Training." : "Tage mit Training.", trainiert >= 3 ? .klar : .heiter)
        }
        let erholung = tage.compactMap { t in t.recovery.map { (t.date, $0) } }
        if let top = erholung.max(by: { $0.1 < $1.1 }) {
            let w = YearPixels.wetter(score: top.1)
            neu(w.symbol, "Bester Tag", wochentag(top.0), "mit Erholung \(Int(top.1.rounded())).", w)
        }
        if !erholung.isEmpty {
            let schnitt = erholung.map(\.1).reduce(0, +) / Double(erholung.count)
            let w = YearPixels.wetter(score: schnitt)
            neu("sparkles", "Die Woche", w.titel, w.satz, w)
        }
        return out
    }

    /// Nächste Folie, `nil` am Ende (Story schließen).
    static func weiter(_ i: Int, anzahl: Int) -> Int? { i + 1 < anzahl ? i + 1 : nil }
    static func zurueck(_ i: Int) -> Int { max(0, i - 1) }
}

struct WeekStoryView: View {
    let slides: [StorySlide]
    let onClose: () -> Void
    static let dauer: Double = 5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var index = 0
    @State private var pausiert = false
    @State private var start = Date.now
    @State private var verbraucht = 0.0

    var body: some View {
        if let slide = slides[safe: index] {
            ZStack {
                LinearGradient(colors: [slide.wetter.farben[0], slide.wetter.farben[4]], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                // Abgedunkelt, damit weiße Schrift auch auf den hellen Wetterfarben (klar, Nebel) mindestens 4,5:1 hat.
                LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                VStack(spacing: 18) {
                    balken
                    Spacer()
                    Image(systemName: slide.symbol).font(.system(size: 54)).symbolRenderingMode(.hierarchical)
                    Text(slide.titel).font(.title3).foregroundStyle(.white.opacity(0.8))
                    Text(slide.gross).font(.system(size: 60, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.5).lineLimit(1)
                    Text(slide.unterzeile).font(.body).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.85))
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(24)
                .id(index)
                .transition(.opacity)
                HStack(spacing: 0) {
                    Color.clear.contentShape(Rectangle()).onTapGesture { gehe(WeekStory.zurueck(index)) }
                    Color.clear.contentShape(Rectangle()).onTapGesture { vor() }
                }
            }
            .onLongPressGesture(minimumDuration: 0.2, perform: {}, onPressingChanged: { pausiert = $0; if !$0 { start = .now } else { verbraucht += Date.now.timeIntervalSince(start) } })
            .task(id: index) { await laufen() }
            .sensoryFeedback(.selection, trigger: index)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(slide.titel): \(slide.gross). \(slide.unterzeile)")
            .accessibilityAdjustableAction { d in
                if d == .increment { vor() } else if d == .decrement { gehe(WeekStory.zurueck(index)) }
            }
            // Nach den Bedienungshilfen, sonst verschwindet „Schließen“ im zusammengefassten Element.
            .overlay(alignment: .topTrailing) {
                Button("Schließen", systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly).buttonStyle(.glass).padding()
            }
        }
    }

    private var balken: some View {
        HStack(spacing: 4) {
            ForEach(slides.indices, id: \.self) { i in
                Capsule().fill(.white.opacity(i <= index ? 0.95 : 0.3)).frame(height: 3)
            }
        }
    }

    private func gehe(_ i: Int) {
        withAnimation(.smooth(duration: 0.25)) { index = i }
        verbraucht = 0; start = .now
    }

    private func vor() {
        if let n = WeekStory.weiter(index, anzahl: slides.count) { gehe(n) } else { onClose() }
    }

    /// Weiterschalten nach `dauer` Sekunden, ohne Pause. Bei „Bewegung reduzieren“ nur per Tippen.
    private func laufen() async {
        guard !reduceMotion, !voiceOver else { return }
        verbraucht = 0; start = .now
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            if pausiert { continue }
            if verbraucht + Date.now.timeIntervalSince(start) >= Self.dauer { vor(); return }
        }
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
