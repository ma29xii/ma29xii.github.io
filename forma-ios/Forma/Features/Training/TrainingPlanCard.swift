import SwiftUI
import SwiftData

/// Kompakte Karte fürs Food-Tab: nächste geplante Einheit oder „Noch kein Plan“. Tippen öffnet den Trainingsplan
/// (braucht einen umgebenden NavigationStack).
struct TrainingPlanCard: View {
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @State private var plan = TrainingPlan.load()

    private var next: (offset: Int, name: String)? { plan.next(from: .now, existing: Set(routines.map(TrainingPlan.token))) }

    private var title: String {
        guard let next, let name = routines.first(where: { TrainingPlan.token($0) == next.name })?.name else { return "Noch kein Plan" }
        switch next.offset {
        case 0: return "Heute: \(name)"
        case 1: return "Morgen: \(name)"
        default:
            let day = (TrainingPlan.weekday(of: .now) - 1 + next.offset) % 7
            return "\(TrainingPlan.weekdayNames[day]): \(name)"
        }
    }

    var body: some View {
        NavigationLink { TrainingPlanView() } label: {
            Label(title, systemImage: "dumbbell")
                .font(.formaBody)
                .foregroundStyle(next == nil ? Theme.textSecondary : Theme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .padding(.horizontal, Space.s4)
        }
        .buttonStyle(.plain)
        .onAppear {
            var loaded = TrainingPlan.load()
            loaded.migrateLegacyNames(Dictionary(routines.map { ($0.name, TrainingPlan.token($0)) }, uniquingKeysWith: { a, _ in a }))
            if loaded != plan { loaded.save() }
            plan = loaded
        }
        .accessibilityLabel("Trainingsplan: \(title)")
        .accessibilityIdentifier("training.plancard")
    }
}
