import SwiftUI

/// Was vor der ersten Frage im Chat steht: Tageskarte, Fragevorschläge und der Trainingsvorschlag.
struct CoachStartPanel: View {
    let context: CoachEngine.Context
    let isSample: Bool
    let onAsk: (String) -> Void
    let onMealPlan: () -> Void

    @State private var adjustment: TrainingAdjustment? = TrainingAdjustment.today
    @State private var dismissed = TrainingAdjustment.dismissedToday

    /// Jede Frage hat eine lokale Antwort in `CoachEngine.localAnswer`; „Wann soll ich …“ bleibt für den UI-Rundgang.
    private var suggestions: [String] {
        let base = ["Wie war mein Schlaf?", "Soll ich heute trainieren?", "Wann soll ich ins Bett?", "Wie viel Belastung ist heute gut?"]
        // Abends kommt der Rückblick dazu.
        return context.hour >= 18 ? base + ["Wie war mein Tag?"] : base
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            if isSample { SampleDataBadge().padding(.top, Space.s1) }
            dayCard
            chips
            suggestionCard
        }
    }

    // MARK: Tageskarte

    private var dayCard: some View {
        Plate {
            VStack(alignment: .leading, spacing: Space.s3) {
                HStack(alignment: .top, spacing: Space.s2) {
                    dayValue("Recovery", context.recoveryAvailable ? "\(context.scores.recovery)" : nil,
                             tint: context.recoveryAvailable ? Theme.recovery(context.scores.recovery) : Theme.textSecondary,
                             spoken: context.recoveryAvailable ? "\(context.scores.recovery) Prozent" : nil)
                    dayValue("Strain-Ziel",
                             context.recoveryAvailable ? "\(context.scores.target.lowerBound)–\(context.scores.target.upperBound)" : nil,
                             tint: Theme.strain,
                             spoken: context.recoveryAvailable ? "\(context.scores.target.lowerBound) bis \(context.scores.target.upperBound)" : nil)
                    dayValue("Schlafbedarf", context.sleepNeed.map(Format.duration), tint: Theme.sleep,
                             spoken: context.sleepNeed.map(Format.duration))
                }
                Text(CoachEngine.dailyLine(context))
                    .font(.system(.callout, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Space.s4)
        }
        .padding(.top, Space.s1)
    }

    private func dayValue(_ title: String, _ value: String?, tint: Color, spoken: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.formaMicro).tracking(Tracking.micro).textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(value ?? "–")
                .font(.formaNumber)
                .foregroundStyle(value == nil ? Theme.textTertiary : tint)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(spoken ?? "keine Messung")")
    }

    // MARK: Vorschlags-Chips

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s2) {
                ForEach(suggestions, id: \.self) { question in
                    chip(question) { onAsk(question) }
                }
                chip("Essensplan für morgen", action: onMealPlan).accessibilityIdentifier("coach.mealplan")
                reviewMenu
            }
            .padding(.horizontal, Space.page)
        }
        // Bis zum Rand scrollen, obwohl der Inhalt links eingerückt ist.
        .padding(.horizontal, -Space.page)
    }

    /// Einstieg in die Rückblicke ohne Tippen: Woche, Monat oder Jahr („Wrapped“). Die Karte kommt wie bei der Frage im Chat.
    private var reviewMenu: some View {
        Menu {
            ForEach(PeriodReview.Span.allCases, id: \.self) { span in
                Button(span.menuTitle) { onAsk(span.question) }
                    .accessibilityIdentifier("coach.review.\(span.rawValue)")
            }
        } label: {
            Label("Rückblick", systemImage: "calendar")
                .font(.formaCaptionStrong)
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, Space.s4)
                .frame(minHeight: 44)
                .background(Capsule().fill(Theme.card))
                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.75))
                .contentShape(Capsule())
        }
        .accessibilityIdentifier("coach.review")
    }

    private func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.formaCaptionStrong)
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, Space.s4)
                .frame(minHeight: 44)
                .background(Capsule().fill(Theme.card))
                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.75))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: Vorschlag (nur mit Bestätigung)

    @ViewBuilder private var suggestionCard: some View {
        if !isSample, let suggested = CoachEngine.suggestion(context), !dismissed {
            Plate {
                VStack(alignment: .leading, spacing: Space.s3) {
                    Label("Vorschlag für heute", systemImage: "sparkles")
                        .formaLabelStyle()
                    Text(suggested.title).font(.system(.headline))
                    Text(CoachEngine.suggestionReason(suggested, context)).font(.formaCaption).foregroundStyle(Theme.textSecondary)
                    if adjustment == suggested {
                        Label("Übernommen für das nächste Training heute", systemImage: "checkmark")
                            .font(.formaCaptionStrong)
                        Button("Rückgängig") {
                            TrainingAdjustment.today = nil
                            adjustment = nil
                        }
                        .buttonStyle(.glass)
                    } else {
                        HStack(spacing: Space.s2) {
                            Button {
                                TrainingAdjustment.today = suggested
                                adjustment = suggested
                            } label: {
                                Text("Übernehmen").fontWeight(.semibold).foregroundStyle(Theme.onSelection)
                            }
                            .buttonStyle(.glassProminent)
                            Button("Nein, danke") {
                                TrainingAdjustment.dismissedToday = true
                                dismissed = true
                            }
                            .buttonStyle(.glass)
                        }
                    }
                }
                .padding(Space.s4)
            }
        }
    }
}
