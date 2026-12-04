import Foundation
import SwiftData

/// Koppelt Essensplan und Trainingsplan: Am Trainingstag steigt das Eiweiß-Ziel, die Mahlzeit nach dem Training
/// wird markiert. Der Trainingsplan gehört dem Training (`TrainingPlan`); hier wird er nur gelesen.
enum FoodTrainingLink {
    /// Aufschlag aufs Eiweiß-Ziel am Trainingstag (15 %, innerhalb der üblichen 10 bis 20 %).
    static let trainingBoost = 0.15
    /// Ohne bekannte Trainingszeit gehen wir von einer Einheit am späten Nachmittag aus.
    static let defaultTrainingHour = 17

    /// Name der geplanten Einheit an diesem Tag, `nil` an freien Tagen oder wenn die Routine nicht mehr existiert.
    nonisolated static func routineName(on day: Date, plan: TrainingPlan, nameByToken: [String: String],
                                        calendar: Calendar = .current) -> String? {
        guard let token = plan.routineToken(on: day, calendar: calendar),
              let name = nameByToken[token]?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        return name
    }

    /// Eiweiß-Ziel für den Tag: am Trainingstag mit Aufschlag, am Ruhetag unverändert
    /// (Eiweiß hilft der Erholung, deshalb sinkt es nicht).
    nonisolated static func protein(base: Double, isTrainingDay: Bool) -> Double {
        guard base.isFinite, base > 0 else { return base }
        return isTrainingDay ? (base * (1 + trainingBoost)).rounded() : base
    }

    /// Erste Mahlzeit, die nach dem Training liegt; ist keine mehr übrig, die letzte des Tages.
    nonisolated static func postTrainingMeal(meals: Int, trainingHour: Int = defaultTrainingHour) -> FoodMeal {
        let slots = MealPlanLogic.slots(meals).map(\.meal)
        let clock: [FoodMeal: Double] = [.breakfast: 8, .lunch: 12.5, .dinner: 18.5, .snack: 15]
        return slots.first { (clock[$0] ?? 0) > Double(trainingHour) } ?? slots.last ?? .dinner
    }

    /// Überschrift für Plan-Kopf und Tage, z. B. „Trainingstag: Beine“.
    nonisolated static func title(routine: String) -> String { "Trainingstag: " + routine }
}

/// Trainingsplan und Routinennamen, einmal geladen statt bei jedem Neuzeichnen. Die Ansichten laden bei
/// `onAppear` und wenn sich die Routinen ändern neu (der Plan selbst wird im Training-Tab bearbeitet).
struct FoodTrainingContext: Equatable, Sendable {
    var plan = TrainingPlan()
    var names: [String: String] = [:]

    /// Mehr Routinen braucht der Plan nicht: höchstens eine je Wochentag, dazu etwas Luft.
    @MainActor
    static var routineDescriptor: FetchDescriptor<Routine> {
        var descriptor = FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])
        descriptor.fetchLimit = 60
        return descriptor
    }

    @MainActor
    static func load(routines: [Routine]) -> FoodTrainingContext {
        FoodTrainingContext(plan: TrainingPlan.load(),
                            names: Dictionary(routines.map { (TrainingPlan.token($0), $0.name) },
                                              uniquingKeysWith: { first, _ in first }))
    }

    func routineName(on day: Date) -> String? {
        FoodTrainingLink.routineName(on: day, plan: plan, nameByToken: names)
    }
}
