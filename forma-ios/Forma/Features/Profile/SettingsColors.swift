import SwiftUI

/// Die vier Farbrollen in „Darstellung → Farben“. Wertet `ThemeOverrides` aus, schreibt aber nur über `ThemeStore.setColors`.
enum SettingsColorRole: String, CaseIterable, Identifiable, Sendable {
    case accent, strain, recovery, sleep

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accent: "Akzent"
        case .strain: "Strain"
        case .recovery: "Recovery"
        case .sleep: "Sleep"
        }
    }

    /// Standardfarbe der Rolle; `nil` bei Recovery (dort wählt man einen Satz).
    func fallback(theme: AppTheme) -> UInt32? {
        switch self {
        case .accent: theme.accentHex
        case .strain: ThemeOverrides.defaultStrain
        case .sleep: ThemeOverrides.defaultSleep
        case .recovery: nil
        }
    }

    func selected(_ roles: ColorRoles) -> UInt32? {
        switch self {
        case .accent: roles.accentHex
        case .strain: roles.strainHex
        case .sleep: roles.sleepHex
        case .recovery: nil
        }
    }

    /// Schreibt die Wahl; `nil` heißt Standard.
    func apply(_ hex: UInt32?, to overrides: inout ThemeOverrides) {
        switch self {
        case .accent: overrides.accent = hex
        case .strain: overrides.strain = hex
        case .sleep: overrides.sleep = hex
        case .recovery: break
        }
    }
}

/// Vier Zeilen mit Farbpunkt; Tippen öffnet eine kompakte Palette als Popover.
struct SettingsColorRows: View {
    private let store = ThemeStore.shared
    @State private var open: SettingsColorRole?
    @State private var rejected = false

    var body: some View {
        let roles = store.roles
        VStack(spacing: 0) {
            ForEach(SettingsColorRole.allCases) { role in
                // Der Farbwähler liegt bewusst NEBEN dem Popover: Öffnet er sich aus einem Popover, wird dieses geschlossen,
                // der Wähler mit ihm abgebaut und die gemischte Farbe nie übernommen.
                HStack(spacing: Space.s3) {
                    Button { open = role } label: {
                        HStack(spacing: Space.s3) {
                            Text(role.title).font(.formaRowTitle).foregroundStyle(Theme.textPrimary)
                            Spacer(minLength: Space.s2)
                            if role == .recovery { dots(role, roles) }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.color.\(role.rawValue)")
                    .popover(isPresented: isOpen(role)) {
                        Group {
                            if role == .recovery { SettingsRecoveryChooser(rejected: $rejected) } else { SettingsSwatches(role: role) }
                        }
                        .presentationCompactAdaptation(.popover)
                    }
                    if role != .recovery {
                        ColorPicker("\(role.title) eigene Farbe", selection: freeBinding(role), supportsOpacity: false)
                            .labelsHidden()
                            .frame(width: 44, height: 44)
                            .accessibilityIdentifier("settings.color.\(role.rawValue).free")
                    }
                }
                if role == .recovery, store.overrides.recoveryScheme == .custom { customRecovery }
            }
        }
    }

    /// Frei gemischte Farbe der Rolle; wirkt sofort und bleibt gespeichert.
    private func freeBinding(_ role: SettingsColorRole) -> Binding<Color> {
        Binding {
            Color(hex: role.selected(store.roles) ?? 0)
        } set: { color in
            store.setColors { role.apply(ThemeOverrides.hex(of: color), to: &$0) }
        }
    }

    @ViewBuilder private var customRecovery: some View {
        ColorPicker("Gut", selection: customBinding(\.high), supportsOpacity: false).frame(minHeight: 44)
        ColorPicker("Mittel", selection: customBinding(\.mid), supportsOpacity: false).frame(minHeight: 44)
        ColorPicker("Niedrig", selection: customBinding(\.low), supportsOpacity: false).frame(minHeight: 44)
        if rejected {
            Text("Zu ähnlich").font(.formaCaption).foregroundStyle(Theme.warning)
        } else if ColorRoles.hasLowContrast(store.overrides.recoveryCustom ?? .classic,
                                            on: ThemeOverrides.hex(of: store.current.card)) {
            Text("Schwer lesbar").font(.formaCaption).foregroundStyle(Theme.warning)
        }
    }

    private func customBinding(_ keyPath: WritableKeyPath<RecoveryPalette, UInt32>) -> Binding<Color> {
        Binding {
            Color(hex: (store.overrides.recoveryCustom ?? .classic)[keyPath: keyPath])
        } set: { color in
            var next = store.overrides.recoveryCustom ?? .classic
            next[keyPath: keyPath] = ThemeOverrides.hex(of: color)
            rejected = !ColorRoles.isAcceptable(next)
            guard !rejected else { return }
            store.setColors { $0.recoveryScheme = .custom; $0.recoveryCustom = next }
        }
    }

    private func isOpen(_ role: SettingsColorRole) -> Binding<Bool> {
        Binding { open == role } set: { if !$0, open == role { open = nil } }
    }

    @ViewBuilder private func dots(_ role: SettingsColorRole, _ roles: ColorRoles) -> some View {
        HStack(spacing: 4) {
            if role == .recovery {
                ForEach(0..<3, id: \.self) { Circle().fill(roles.recovery(level: $0)).frame(width: 16, height: 16) }
            } else {
                Circle().fill(Color(hex: role.selected(roles) ?? 0)).frame(width: 20, height: 20)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Zwölf Farben und „Eigene“ für Akzent, Strain und Sleep.
private struct SettingsSwatches: View {
    let role: SettingsColorRole
    private let store = ThemeStore.shared

    var body: some View {
        let selected = role.selected(store.roles) ?? 0
        let fallback = role.fallback(theme: store.current) ?? 0
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(44), spacing: 0), count: 6), spacing: 0) {
            ForEach(ThemeOverrides.palette, id: \.self) { hex in
                Button {
                    store.setColors { role.apply(hex == fallback ? nil : hex, to: &$0) }
                } label: {
                    Circle().fill(Color(hex: hex))
                        .frame(width: 30, height: 30)
                        .overlay(Circle().strokeBorder(Theme.textPrimary, lineWidth: selected == hex ? 2.5 : 0).padding(-4))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(role.title) \(String(format: "#%06X", hex))")
                .accessibilityAddTraits(selected == hex ? [.isSelected] : [])
                .accessibilityIdentifier("theme.\(role.rawValue).\(String(format: "%06X", hex))")
            }
        }
        .padding(Space.s3)
    }
}

/// Recovery-Ampel: Satz wählen, bei „Eigene“ drei Stufen. Zu ähnliche Stufen werden abgelehnt.
private struct SettingsRecoveryChooser: View {
    private let store = ThemeStore.shared
    @Binding var rejected: Bool

    var body: some View {
        let scheme = store.overrides.recoveryScheme ?? .classic
        let palette = store.roles.recoveryPalette
        VStack(alignment: .leading, spacing: Space.s2) {
            ForEach(RecoveryScheme.allCases, id: \.self) { option in
                let isSelected = scheme == option
                Button {
                    rejected = false
                    store.setColors { $0.recoveryScheme = option == .classic ? nil : option }
                } label: {
                    Text(option.title)
                        .font(.formaCaptionStrong)
                        .foregroundStyle(isSelected ? Theme.onSelection : Theme.textPrimary)
                        .padding(.horizontal, Space.s4)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .background(Capsule().fill(isSelected ? Theme.selection : Theme.plate))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                .accessibilityIdentifier("theme.recovery.scheme.\(option.rawValue)")
            }
            HStack(spacing: Space.s2) {
                ForEach(0..<3, id: \.self) { level in
                    Circle().fill(Color(hex: palette.hex(level: level))).frame(width: 20, height: 20)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(Space.s3)
        .frame(minWidth: 240)
    }
}
