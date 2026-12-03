import SwiftUI
import SwiftData

/// Trainingsplan der Woche: je Tag eine Routine wählen.
struct TrainingPlanView: View {
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @State private var plan = TrainingPlan.load()

    var body: some View {
        ScrollView {
            FormaSection(title: "Woche") {
                Plate {
                    ForEach(1...7, id: \.self) { day in
                        if day > 1 { RowDivider() }
                        HStack {
                            Text(TrainingPlan.weekdayNames[day - 1]).font(.formaBody)
                            Spacer()
                            Menu {
                                Button("Frei") { set(nil, day: day) }
                                ForEach(routines) { r in Button(r.name) { set(TrainingPlan.token(r), day: day) } }
                            } label: {
                                Text(name(for: day)).font(.formaBody).foregroundStyle(Theme.textSecondary)
                                    .frame(minHeight: 44, alignment: .trailing)
                            }
                            .accessibilityLabel("\(TrainingPlan.weekdayNames[day - 1]): \(name(for: day))")
                        }
                        .padding(.horizontal, Space.s4)
                        .frame(minHeight: 52)
                    }
                }
            }
            .padding(.horizontal, Space.page)
            .padding(.top, Space.s3)
        }
        .formaScreen()
        .navigationTitle("Trainingsplan")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func name(for day: Int) -> String {
        plan.days[day].flatMap { t in routines.first { TrainingPlan.token($0) == t }?.name } ?? "Frei"
    }

    private func set(_ name: String?, day: Int) {
        plan.days[day] = name
        plan.save()
    }
}
