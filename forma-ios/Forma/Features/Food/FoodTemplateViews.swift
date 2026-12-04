import SwiftData
import SwiftUI

/// Mahlzeit-Vorlagen: eine Vorlage trägt alle Zutaten mit einem Tipp in die gewählte Mahlzeit ein.
struct FoodTemplateSheet: View {
    let meal: FoodMeal
    let day: Date
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \FoodLibraryItem.createdAt, order: .reverse) private var library: [FoodLibraryItem]
    @State private var saveError = false

    private var templates: [FoodLibraryItem] { library.filter { $0.kind == .template } }

    var body: some View {
        NavigationStack {
            List {
                if templates.isEmpty {
                    Text("Tippe bei einer Mahlzeit auf „…“ und wähle „Als Vorlage sichern“.")
                        .font(.formaBody)
                        .foregroundStyle(Theme.textSecondary)
                        .listRowBackground(Theme.card)
                }
                ForEach(templates) { item in
                    Button { log(item) } label: {
                        FoodProductLabel(name: item.name, detail: detail(item), trailing: kcal(item))
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button(role: .destructive) { delete(item) } label: { Label("Löschen", systemImage: "trash") }
                    }
                    .accessibilityAction(named: Text("Löschen")) { delete(item) }
                    .listRowBackground(Theme.card)
                }
            }
            .formaScreen()
            .navigationTitle("Vorlagen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Schließen")
                }
            }
            .alert("Das hat nicht geklappt", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Die Änderung konnte nicht gespeichert werden. Versuch es noch einmal.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func detail(_ item: FoodLibraryItem) -> String {
        let count = item.ingredients.count
        return "\(count) \(count == 1 ? "Zutat" : "Zutaten") · \(meal.title)"
    }

    private func kcal(_ item: FoodLibraryItem) -> String? {
        item.product?.perServing.values[.energy].map { "\(FoodText.number($0)) kcal" }
    }

    private func log(_ item: FoodLibraryItem) {
        let entries = FoodTemplate.entries(of: item, meal: meal, at: FoodLogDate.timestamp(day: day))
        guard !entries.isEmpty else { return }
        do {
            try FoodEntry.saveChange(in: context) { entries.forEach { context.insert($0) } }
            dismiss()
        } catch {
            saveError = true
        }
    }

    private func delete(_ item: FoodLibraryItem) {
        do { try FoodEntry.saveChange(in: context) { context.delete(item) } } catch { saveError = true }
    }
}

/// Eigene Lebensmittel bearbeiten, Rezepte und Vorlagen löschen.
struct FoodLibraryManageView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \FoodLibraryItem.createdAt, order: .reverse) private var library: [FoodLibraryItem]
    @State private var saveError = false

    var body: some View {
        List {
            group("Eigene Lebensmittel", library.filter { $0.kind == .custom }, editable: true)
            group("Rezepte", library.filter { $0.kind == .recipe }, editable: false)
            group("Vorlagen", library.filter { $0.kind == .template }, editable: false)
        }
        .formaScreen()
        .navigationTitle("Meine Lebensmittel")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Konnte nicht gelöscht werden", isPresented: $saveError) {
            Button("OK", role: .cancel) {}
        }
    }

    @ViewBuilder private func group(_ title: String, _ items: [FoodLibraryItem], editable: Bool) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { item in
                    Group {
                        if editable {
                            NavigationLink { FoodCustomFoodView(editing: item) } label: { label(item) }
                        } else {
                            label(item)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { delete(item) } label: { Label("Löschen", systemImage: "trash") }
                    }
                    .accessibilityAction(named: Text("Löschen")) { delete(item) }
                }
            } header: {
                Text(title).formaLabelStyle()
            }
            .listRowBackground(Theme.card)
        }
    }

    private func label(_ item: FoodLibraryItem) -> some View {
        FoodProductLabel(name: item.name, trailing: item.product.flatMap { FoodMineSections.energyText($0) })
    }

    private func delete(_ item: FoodLibraryItem) {
        do { try FoodEntry.saveChange(in: context) { context.delete(item) } } catch { saveError = true }
    }
}
