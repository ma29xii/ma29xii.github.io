import SwiftUI

/// Gruppen der Designs in der Darstellung. Die Reihenfolge ist die der Anzeige.
enum ThemeGroup: CaseIterable, Identifiable, Sendable {
    case classic, colorful, gradients

    var id: Self { self }

    var title: String {
        switch self {
        case .classic: "Klassisch"
        case .colorful: "Farbig"
        case .gradients: "Verläufe"
        }
    }
}

extension AppTheme {
    var group: ThemeGroup {
        switch self {
        case .standard, .black, .graphite, .slate, .blue, .bordeaux: .classic
        case .neonLime, .electric, .blaze, .synthwave, .toxic, .coral, .gold, .magenta, .ice: .colorful
        default: .gradients
        }
    }

    /// Alle Designs, nach Gruppen geordnet.
    static let grouped: [AppTheme] = ThemeGroup.allCases.flatMap { group in allCases.filter { $0.group == group } }
}

enum ThemeGridLayout {
    static let collapsedCount = 8

    /// Eingeklappt die ersten acht; ist das gewählte Design nicht darunter, ersetzt es das letzte.
    static func visible(selected: AppTheme, expanded: Bool) -> [AppTheme] {
        guard !expanded else { return AppTheme.grouped }
        var shown = Array(AppTheme.grouped.prefix(collapsedCount))
        if !shown.contains(selected), !shown.isEmpty { shown[shown.count - 1] = selected }
        return shown
    }
}

/// Einstellungen zum Hintergrund. Hier liegt nur der Schalter; die Darstellung des Sternenhimmels baut forma-farben
/// und liest `starfieldKey` (Standard: an).
enum BackgroundSettings {
    static let starfieldKey = FormaStarfield.enabledKey
    static let starfieldDefault = true

    static func isStarfieldOn(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: starfieldKey) as? Bool ?? starfieldDefault
    }
}

/// Seite „Darstellung“: fester Vorschaukopf, darunter einklappbare Bereiche Design und Farben.
struct SettingsAppearancePage: View {
    var focus: String?
    private let store = ThemeStore.shared
    @AppStorage(BackgroundSettings.starfieldKey) private var starfield = BackgroundSettings.starfieldDefault

    var body: some View {
        let roles = store.roles
        ScrollViewReader { proxy in
            Form {
                Section {
                    FormaDisclosure("Design", id: SettingsID.design, defaultExpanded: true, summary: {
                        Text(store.current.title).font(.formaBody).foregroundStyle(Theme.textSecondary)
                    }) {
                        SettingsThemeGrid()
                    }
                    .id(SettingsID.design)
                }
                .listRowBackground(Theme.card)

                Section {
                    FormaDisclosure("Farben", id: SettingsID.colors, summary: {
                        HStack(spacing: 4) {
                            let colors = [roles.accent, roles.strain, roles.recovery(level: 0), roles.sleep]
                            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                                Circle().fill(color).frame(width: 14, height: 14)
                            }
                        }
                        .accessibilityHidden(true)
                    }) {
                        SettingsColorRows()
                    }
                    .id(SettingsID.colors)
                }
                .listRowBackground(Theme.card)

                Section {
                    FormaDisclosure("Hintergrund", id: SettingsID.background, summary: {
                        Text(starfield ? "Sternenhimmel an" : "Aus")
                            .font(.formaBody).foregroundStyle(Theme.textSecondary)
                    }) {
                        Toggle("Sternenhimmel", isOn: $starfield)
                            .accessibilityIdentifier("settings.background.starfield")
                            .frame(minHeight: 44)
                    }
                    .id(SettingsID.background)
                }
                .listRowBackground(Theme.card)

                Section {
                    let isDefault = store.current == .standard && store.overrides.isEmpty
                    Button("Zurücksetzen") {
                        store.select(.standard)
                        store.resetColors()
                    }
                    .font(.formaRowTitle)
                    .foregroundStyle(isDefault ? Theme.textQuaternary : Theme.accent)
                    .frame(minHeight: 44, alignment: .leading)
                    .disabled(isDefault)
                    .accessibilityIdentifier("settings.appearance.reset")
                    .id(SettingsID.reset)
                }
                .listRowBackground(Theme.card)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                SettingsAppearancePreview()
                    .padding(.horizontal, Space.page)
                    .padding(.vertical, Space.s2)
                    .frame(maxWidth: .infinity)
                    .background(.regularMaterial)
            }
            .onAppear {
                if let focus { proxy.scrollTo(focus, anchor: .center) }
            }
        }
        .formaScreen()
        .navigationTitle("Darstellung")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Miniatur von Today: drei Ringe in den Rollenfarben und das Dock im Akzent. Liest den Store, zeichnet also live neu.
struct SettingsAppearancePreview: View {
    private let store = ThemeStore.shared

    var body: some View {
        let roles = store.roles
        VStack(spacing: Space.s3) {
            HStack(spacing: Space.s5) {
                ring("Recovery", fraction: 0.82, color: roles.recovery(level: 0))
                ring("Strain", fraction: 0.58, color: roles.strain)
                ring("Sleep", fraction: 0.7, color: roles.sleep)
            }
            Capsule()
                .fill(Theme.card)
                .frame(height: 22)
                .overlay(alignment: .leading) {
                    Circle().fill(roles.accent).frame(width: 12, height: 12).padding(.leading, 8)
                }
        }
        .padding(Space.s3)
        .frame(maxWidth: .infinity)
        .background {
            ThemeGradient().clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.75)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vorschau")
        .accessibilityValue("Design \(store.current.title)")
    }

    private func ring(_ title: String, fraction: Double, color: Color) -> some View {
        VStack(spacing: Space.s1) {
            ZStack {
                Circle().stroke(Theme.track, lineWidth: 5)
                Circle().trim(from: 0, to: fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 44, height: 44)
            Text(title).font(.formaMicro).foregroundStyle(Theme.textSecondary)
        }
    }
}

/// Raster mit vier Spalten (bei großer Schrift zwei). Zuerst acht Designs, „Alle 28“ zeigt alle nach Gruppen.
struct SettingsThemeGrid: View {
    @State private var showAll = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let store = ThemeStore.shared

    var body: some View {
        let selected = store.current
        let columns = Array(repeating: GridItem(.flexible(), spacing: Space.s3), count: typeSize.isAccessibilitySize ? 2 : 4)
        VStack(alignment: .leading, spacing: Space.s3) {
            if showAll {
                ForEach(ThemeGroup.allCases) { group in
                    Text(group.title).formaLabelStyle()
                    LazyVGrid(columns: columns, spacing: Space.s3) {
                        ForEach(AppTheme.grouped.filter { $0.group == group }) { tile($0, selected: selected) }
                    }
                }
            } else {
                LazyVGrid(columns: columns, spacing: Space.s3) {
                    ForEach(ThemeGridLayout.visible(selected: selected, expanded: false)) { tile($0, selected: selected) }
                }
            }
            Button(showAll ? "Weniger" : "Alle \(AppTheme.allCases.count)") { showAll.toggle() }
                .font(.formaRowTitle)
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44, alignment: .leading)
                .accessibilityIdentifier("settings.theme.showAll")
        }
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func tile(_ theme: AppTheme, selected: AppTheme) -> some View {
        let isSelected = theme == selected
        return Button {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { store.select(theme) }
        } label: {
            VStack(spacing: Space.s1) {
                ZStack(alignment: .top) {
                    theme.gradient
                    if let glow = theme.glows.first {
                        RadialGradient(colors: [glow.opacity(min(0.9, theme.glowStrength * 2)), .clear],
                                       center: .top, startRadius: 0, endRadius: 44)
                    }
                    VStack(spacing: 4) {
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 4, style: .continuous).fill(theme.card).frame(height: 10)
                        Circle().fill(theme.accent).frame(width: 8, height: 8)
                    }
                    .padding(6)
                }
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(isSelected ? theme.accent : Color.white.opacity(0.14), lineWidth: isSelected ? 2 : 0.75)
                )
                Text(theme.title)
                    .font(.formaMicro)
                    .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("theme." + theme.rawValue)
    }
}
