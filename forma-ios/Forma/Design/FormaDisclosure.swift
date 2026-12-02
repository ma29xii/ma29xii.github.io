import SwiftUI

/// Gemerkter Zustand der einklappbaren Bereiche (pro Kennung ein Wert in den UserDefaults).
enum FormaDisclosureState {
    static func key(_ id: String) -> String { "forma.disclosure.\(id)" }

    static func isExpanded(_ id: String, default fallback: Bool, in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: key(id)) as? Bool ?? fallback
    }

    static func set(_ expanded: Bool, id: String, in defaults: UserDefaults = .standard) {
        defaults.set(expanded, forKey: key(id))
    }
}

/// Einklappbarer Bereich ohne Chevron: Titel, Kurzwert rechts (nur eingeklappt) und Plus/Minus.
struct FormaDisclosure<Summary: View, Content: View>: View {
    let title: String
    @AppStorage private var expanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let summary: Summary
    private let content: Content

    init(_ title: String, id: String, defaultExpanded: Bool = false, store: UserDefaults = .standard,
         @ViewBuilder summary: () -> Summary, @ViewBuilder content: () -> Content) {
        self.title = title
        _expanded = AppStorage(wrappedValue: defaultExpanded, FormaDisclosureState.key(id), store: store)
        self.summary = summary()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                expanded.toggle()
            } label: {
                HStack(spacing: Space.s3) {
                    Text(title)
                        .font(.formaRowTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Space.s2)
                    if !expanded { summary }
                    Image(systemName: expanded ? "minus" : "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textQuaternary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(expanded ? "Ausgeklappt" : "Eingeklappt")
            .accessibilityHint(expanded ? "Klappt ein" : "Klappt aus")
            if expanded {
                content
                    .padding(.bottom, Space.s2)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: expanded)
        .sensoryFeedback(.selection, trigger: expanded)
    }
}

extension FormaDisclosure where Summary == EmptyView {
    init(_ title: String, id: String, defaultExpanded: Bool = false, store: UserDefaults = .standard,
         @ViewBuilder content: () -> Content) {
        self.init(title, id: id, defaultExpanded: defaultExpanded, store: store, summary: { EmptyView() }, content: content)
    }
}
