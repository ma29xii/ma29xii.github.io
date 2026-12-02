import SwiftUI

/// Flächensprache: matte Karte, angehobene Karte, Glas. Alle Bildschirme bauen darauf auf.
/// Karten tragen Inhalt (matt, lesbar), Glas ist nur für Bedienung (Kapseln, Schalter) und liegt nie auf Glas.
enum FormaSurface {
    /// Wie eine Glasfläche gezeichnet wird.
    enum GlassMode: Equatable, Sendable {
        /// Echtes Liquid Glass.
        case glass
        /// Rückfall bei „Transparenz reduzieren“: angehobene, deckende Fläche mit Kontur.
        case raised
        /// Liegt schon auf Glas: keine zweite Glasschicht, nur der Inhalt.
        case none
    }

    static let shadowRadius: CGFloat = 32
    static let shadowY: CGFloat = 12
    static let shadowOpacity = 0.35
    /// Kontur des Rückfalls (1 pt, Weiß 16 %); bei „Kontrast erhöhen“ Weiß 40 %.
    static let outlineWidth: CGFloat = 1
    static let outlineOpacity = 0.16
    static let outlineOpacityIncreasedContrast = 0.40

    /// Reine Entscheidung ohne SwiftUI, damit sie testbar ist.
    static func glassMode(reduceTransparency: Bool, onGlass: Bool) -> GlassMode {
        if onGlass { return .none }
        return reduceTransparency ? .raised : .glass
    }

    /// Konturdeckkraft einer Glas- oder Rückfallfläche; `nil` heißt: keine Kontur.
    static func outlineOpacity(mode: GlassMode, increasedContrast: Bool) -> Double? {
        if mode == .none { return nil }
        if increasedContrast { return outlineOpacityIncreasedContrast }
        return mode == .raised ? outlineOpacity : nil
    }
}

extension EnvironmentValues {
    /// Wahr innerhalb einer Glasfläche, damit dort kein weiteres Glas entsteht.
    @Entry var formaOnGlass: Bool = false
}

// MARK: - Karte und angehobene Karte

private struct FormaCardSurface: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    let padded: Bool
    let hue: Color?
    let raised: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.plate, style: .continuous)
        content
            .padding(padded ? Space.card : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    raised ? Theme.cardRaised : Theme.card
                    if let hue, hue != .clear {
                        // Feiner Farbhauch: läuft aus, statt eine Kante zu zeichnen.
                        LinearGradient(colors: [hue.opacity(0.07), hue.opacity(0)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    }
                }
                .clipShape(shape)
            }
            // Lichtkante: 0,5 pt, nur oben, nach unten verschwindend.
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.06), .clear],
                                                  startPoint: .top, endPoint: .center), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .overlay {
                if contrast == .increased {
                    shape.strokeBorder(Color.white.opacity(FormaSurface.outlineOpacityIncreasedContrast),
                                       lineWidth: FormaSurface.outlineWidth)
                        .allowsHitTesting(false)
                }
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(raised ? FormaSurface.shadowOpacity : 0),
                    radius: raised ? FormaSurface.shadowRadius : 0, y: raised ? FormaSurface.shadowY : 0)
    }
}

// MARK: - Glas

private struct FormaGlassSurface<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.formaOnGlass) private var onGlass
    let shape: S
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        let mode = FormaSurface.glassMode(reduceTransparency: reduceTransparency, onGlass: onGlass)
        let outline = FormaSurface.outlineOpacity(mode: mode, increasedContrast: contrast == .increased)
        switch mode {
        case .none:
            content
        case .glass:
            content
                .glassEffect(interactive ? Glass.regular.interactive() : Glass.regular, in: shape)
                .overlay { outlineView(outline) }
                .environment(\.formaOnGlass, true)
        case .raised:
            content
                .background(shape.fill(Theme.cardRaised))
                .overlay { outlineView(outline) }
                .shadow(color: .black.opacity(FormaSurface.shadowOpacity),
                        radius: FormaSurface.shadowRadius, y: FormaSurface.shadowY)
                .environment(\.formaOnGlass, true)
        }
    }

    @ViewBuilder private func outlineView(_ opacity: Double?) -> some View {
        if let opacity {
            shape.stroke(Color.white.opacity(opacity), lineWidth: FormaSurface.outlineWidth).allowsHitTesting(false)
        }
    }
}

/// Mehrere Glasflächen nebeneinander: gemeinsamer Container, damit sie ineinander verschmelzen und sich nicht gegenseitig spiegeln.
struct FormaGlassGroup<Content: View>: View {
    var spacing: CGFloat = Space.s3
    @ViewBuilder var content: Content

    var body: some View {
        GlassEffectContainer(spacing: spacing) { content }
    }
}

extension View {
    /// Matte Inhaltskarte: Radius 24, Innenabstand 20, 0,5-pt-Lichtkante oben, kein Schatten.
    /// `padded: false` für Karten, deren Zeilen sich selbst einrücken. `tint` legt einen Farbhauch auf.
    func formaCard(padded: Bool = true, tint: Color? = nil) -> some View {
        modifier(FormaCardSurface(padded: padded, hue: tint, raised: false))
    }

    /// Angehobene Karte (Dock, Sheets, schwebende Inhalte): Schatten y 12, Unschärfe 32, Schwarz 35 %.
    func formaRaised(padded: Bool = true) -> some View {
        modifier(FormaCardSurface(padded: padded, hue: nil, raised: true))
    }

    /// Liquid-Glass-Fläche für Bedienung; `interactive` reagiert auf Berührung.
    /// Bei „Transparenz reduzieren“ wird sie zur angehobenen Fläche mit 1-pt-Kontur, bei „Kontrast erhöhen“ ist die Kontur Weiß 40 %.
    func formaGlass<S: Shape>(in shape: S = Capsule(), interactive: Bool = true) -> some View {
        modifier(FormaGlassSurface(shape: shape, interactive: interactive))
    }
}
