import SwiftUI

/// „Was der Coach über dich weiß“: die gemerkten Sätze (einzeln löschbar) und die gelernten Gewohnheiten, nichts versteckt.
struct CoachMemoryView: View {
    @State private var facts = CoachMemory.facts(in: .standard)
    @State private var learned = CoachLearning.load()
    @State private var confirmsReset = false

    var body: some View {
        List {
            Section {
                if facts.isEmpty {
                    Text("Noch nichts gemerkt. Sag dem Coach zum Beispiel „Merk dir, dass ich keine Laktose vertrage“.")
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    ForEach(facts) { fact in
                        Text(fact.text)
                            .swipeActions { Button("Löschen", role: .destructive) { remove(fact) } }
                            .accessibilityAction(named: "Löschen") { remove(fact) }
                    }
                    .onDelete { offsets in offsets.map { facts[$0] }.forEach(remove) }
                }
            } header: {
                Text("Gemerkte Sätze")
            } footer: {
                Text("Nach links wischen löscht einen Satz.")
            }
            .listRowBackground(Theme.card)

            Section {
                let lines = CoachLearning.lines(learned)
                if lines.isEmpty {
                    Text("Noch zu wenig Daten. Der Coach lernt aus den letzten 8 Wochen, ab etwa einer Woche mit Messwerten.")
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    ForEach(lines, id: \.self) { Text($0) }
                }
            } header: {
                Text("Gelernte Gewohnheiten")
            }
            .listRowBackground(Theme.card)

            Section {
                Button("Alles vergessen", role: .destructive) { confirmsReset = true }
                    .disabled(facts.isEmpty && learned.days == 0)
                    .accessibilityIdentifier("coach.memory.reset")
            } footer: {
                Text("Diese Angaben gehen mit deinen Fragen an den KI-Anbieter, solange du Coach-Antworten online nutzt.")
            }
            .listRowBackground(Theme.card)
        }
        .navigationTitle("Was der Coach weiß")
        .navigationBarTitleDisplayMode(.inline)
        .formaScreen()
        .onAppear { reload() }
        .confirmationDialog("Alles vergessen?", isPresented: $confirmsReset, titleVisibility: .visible) {
            Button("Vergessen", role: .destructive) { CoachLearning.forget(); reload() }
        } message: {
            Text("Gewohnheiten und gemerkte Sätze werden gelöscht. Das lässt sich nicht rückgängig machen.")
        }
        .accessibilityIdentifier("coach.memory")
    }

    private func remove(_ fact: CoachFact) {
        CoachMemory.forget(fact.id, in: .standard)
        reload()
    }

    private func reload() {
        facts = CoachMemory.facts(in: .standard)
        learned = CoachLearning.load()
    }
}
