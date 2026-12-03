import SwiftData
import SwiftUI

/// Essen per Text im Coach: beschreiben, Schätzung ansehen, direkt speichern. Gesendet wird nur der Mahlzeittext,
/// und erst nach „Schätzen“. Die Zahlen heißen ehrlich „Schätzung“.
enum MealEstimate {
    /// Mahlzeit nach Uhrzeit, wie die Tagesreihenfolge im Food-Tab.
    static func meal(hour: Int) -> FoodMeal {
        switch hour {
        case 4..<10: .breakfast
        case 10..<15: .lunch
        case 15..<21: .dinner
        default: .snack
        }
    }

    static func totalKcal(_ guesses: [FoodGuess]) -> Int { Int(guesses.reduce(0) { $0 + $1.kcal }.rounded()) }

    /// Nur vollständige Schätzungen werden Einträge; eine unbrauchbare Zeile verwirft die ganze Antwort statt halb zu speichern.
    static func portions(from guesses: [FoodGuess]) -> [FoodPhotoPortion]? {
        let portions = guesses.compactMap(FoodPhotoPortion.init(guess:))
        return !portions.isEmpty && portions.count == guesses.count ? portions : nil
    }

    static func message(for error: any Error) -> String {
        switch error as? CoachProviders.ReplyError {
        case .missingCredentials: "Für die Schätzung fehlt ein Coach-Schlüssel."
        case .invalidResponse: "Die Schätzung war unbrauchbar. Beschreib das Essen genauer."
        default: "Die Schätzung hat nicht geklappt. Versuch es erneut."
        }
    }
}

struct MealEstimateCard: View {
    let text: String
    let onTracker: () -> Void
    let onSaved: (String) -> Void
    let onDiscard: () -> Void

    @Environment(\.modelContext) private var context

    private enum Phase { case idle, loading, result([FoodGuess]), failed(String) }
    @State private var phase: Phase = .idle

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Label(text, systemImage: "fork.knife")
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            content
            HStack(spacing: Space.s2) {
                actions
                Spacer(minLength: 0)
                Button(action: onDiscard) {
                    Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.textSecondary)
                .accessibilityLabel("Verwerfen")
            }
        }
        .padding(Space.s4)
        .formaCard(padded: false)
        .accessibilityIdentifier("coach.mealestimate")
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .idle: EmptyView()
        case .loading: ProgressView().accessibilityLabel("Schätze")
        case .failed(let message): Text(message).font(.formaBody).foregroundStyle(Theme.warning)
        case .result(let guesses):
            VStack(alignment: .leading, spacing: Space.s1) {
                ForEach(Array(guesses.enumerated()), id: \.offset) { _, guess in
                    HStack {
                        Text("\(guess.name), \(Int(guess.grams.rounded())) g")
                        Spacer(minLength: Space.s2)
                        Text("\(Int(guess.kcal.rounded())) kcal").foregroundStyle(Theme.textSecondary)
                    }
                    .font(.formaBody)
                }
                Text("Schätzung, zusammen etwa \(MealEstimate.totalKcal(guesses)) kcal")
                    .font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
            }
            .accessibilityIdentifier("coach.mealestimate.result")
        }
    }

    @ViewBuilder private var actions: some View {
        switch phase {
        case .result(let guesses):
            Button { save(guesses) } label: { Text("Speichern").fontWeight(.semibold).foregroundStyle(Theme.onSelection) }
                .buttonStyle(.glassProminent).accessibilityIdentifier("coach.mealestimate.save")
            Button("Im Tracker", action: onTracker).buttonStyle(.glass)
        case .loading:
            EmptyView()
        default:
            Button { Task { await estimate() } } label: { Text("Schätzen").fontWeight(.semibold).foregroundStyle(Theme.onSelection) }
                .buttonStyle(.glassProminent).accessibilityIdentifier("coach.mealestimate.estimate")
            Button("Im Tracker", action: onTracker).buttonStyle(.glass)
        }
    }

    private func estimate() async {
        phase = .loading
        do {
            let guesses = try await FoodVision.estimate(text: text)
            phase = MealEstimate.portions(from: guesses) == nil ? .failed(MealEstimate.message(for: CoachProviders.ReplyError.invalidResponse)) : .result(guesses)
        } catch is CancellationError {
            phase = .idle
        } catch {
            phase = .failed(MealEstimate.message(for: error))
        }
    }

    private func save(_ guesses: [FoodGuess]) {
        guard let portions = MealEstimate.portions(from: guesses) else { return }
        let meal = MealEstimate.meal(hour: Calendar.forma.component(.hour, from: .now))
        let entries = portions.compactMap { portion in
            portion.nutrients.map {
                FoodEntry(date: .now, meal: meal, product: portion.product, amount: portion.grams, in: .base, nutrients: $0)
            }
        }
        guard entries.count == portions.count else { phase = .failed("Das Speichern hat nicht geklappt."); return }
        do {
            try FoodEntry.saveChange(in: context) { entries.forEach { context.insert($0) } }
            onSaved("Eingetragen: \(text), etwa \(MealEstimate.totalKcal(guesses)) kcal (Schätzung).")
        } catch {
            phase = .failed("Das Speichern hat nicht geklappt.")
        }
    }
}
