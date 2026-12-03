import SwiftUI
import WidgetKit

/// Platz, den ein Widget belegt (Punkte, iPhone 17 Pro).
enum WidgetSlot: String, CaseIterable, Sendable {
    case small, medium, large, lockCircular, lockRectangular

    var size: CGSize {
        switch self {
        case .small: CGSize(width: 170, height: 170)
        case .medium: CGSize(width: 364, height: 170)
        case .large: CGSize(width: 364, height: 382)
        case .lockCircular: CGSize(width: 76, height: 76)
        case .lockRectangular: CGSize(width: 172, height: 76)
        }
    }

    var title: String {
        switch self {
        case .small: "Klein"
        case .medium: "Mittel"
        case .large: "Groß"
        case .lockCircular: "Sperrbildschirm rund"
        case .lockRectangular: "Sperrbildschirm rechteckig"
        }
    }

    var isLock: Bool { self == .lockCircular || self == .lockRectangular }

    var family: WidgetFamily {
        switch self {
        case .small: .systemSmall
        case .medium: .systemMedium
        case .large: .systemLarge
        case .lockCircular: .accessoryCircular
        case .lockRectangular: .accessoryRectangular
        }
    }
}

/// Die Entwürfe. Der Rohwert ist der Schlüssel für die spätere Wahl (Widget-Konfigurator oder Einstellung).
enum WidgetVariant: String, CaseIterable, Identifiable, Sendable {
    case smallRing, smallTriple, smallBed
    case mediumStatus, mediumFood, mediumMood
    case largeOverview, largeMuscles, largeFlow
    case lockRing, lockTriple, lockFood
    case lockBars, lockCoach, lockEvening

    var id: String { rawValue }

    var slot: WidgetSlot {
        switch self {
        case .smallRing, .smallTriple, .smallBed: .small
        case .mediumStatus, .mediumFood, .mediumMood: .medium
        case .largeOverview, .largeMuscles, .largeFlow: .large
        case .lockRing, .lockTriple, .lockFood: .lockCircular
        case .lockBars, .lockCoach, .lockEvening: .lockRectangular
        }
    }

    var title: String {
        switch self {
        case .smallRing: "A · Ring"
        case .smallTriple: "B · Drei Ringe"
        case .smallBed: "C · Bettzeit"
        case .mediumStatus: "A · Tagesstatus"
        case .mediumFood: "B · Essen und Wasser"
        case .mediumMood: "C · Stimmung"
        case .largeOverview: "A · Tagesbild"
        case .largeMuscles: "B · Muskeln und Training"
        case .largeFlow: "C · Tagesfluss"
        case .lockRing: "A · Recovery"
        case .lockTriple: "B · Drei Ringe"
        case .lockFood: "C · Essen"
        case .lockBars: "A · Drei Balken"
        case .lockCoach: "B · Coach"
        case .lockEvening: "C · Abend"
        }
    }

    /// Schlüssel des Widgets (App und Widget brauchen ihn gleich, zum Neuladen).
    var widgetKind: String { "com.ma29xii.forma.variant.\(rawValue)" }

    /// Ein Satz für die Widget-Galerie.
    var summary: String {
        switch self {
        case .smallRing: "Recovery als Ring mit Zahl und Wort."
        case .smallTriple: "Recovery, Schlaf und Strain als drei Ringe."
        case .smallBed: "Bettzeit, Restzeit und Schlaf der letzten Nacht."
        case .mediumStatus: "Drei Ringe, Zahlen und die Coach-Zeile."
        case .mediumFood: "Kalorien übrig und Wasser."
        case .mediumMood: "Stimmung in fünf Stufen."
        case .largeOverview: "Das ganze Tagesbild auf einen Blick."
        case .largeMuscles: "Muskelerholung und das heutige Training."
        case .largeFlow: "Der Tag als Zeitleiste mit den drei Werten."
        case .lockRing: "Recovery als Ring."
        case .lockTriple: "Drei Ringe, einfarbig."
        case .lockFood: "Kalorien-Rest als Ring."
        case .lockBars: "Recovery, Schlaf und Strain als Balken."
        case .lockCoach: "Die Coach-Zeile."
        case .lockEvening: "Bettzeit, Kalorien und Wasser am Abend."
        }
    }

    /// Anzeigename in der Widget-Galerie, z. B. „Klein · Ring“.
    var galleryName: String { "\(slot.title) · \(title.dropFirst(4))" }

    static func variants(in slot: WidgetSlot) -> [WidgetVariant] { allCases.filter { $0.slot == slot } }
}

/// Der Inhalt einer Variante ohne Rahmen und Grund; das echte Widget setzt beides selbst (`containerBackground`).
struct WidgetVariantBody: View {
    let variant: WidgetVariant
    let day: WidgetDay
    let theme: WidgetVariantTheme

    var body: some View {
        switch variant {
        case .smallRing: SmallRingVariant(day: day, theme: theme)
        case .smallTriple: SmallTripleVariant(day: day, theme: theme)
        case .smallBed: SmallBedVariant(day: day, theme: theme)
        case .mediumStatus: MediumStatusVariant(day: day, theme: theme)
        case .mediumFood: MediumFoodVariant(day: day, theme: theme)
        case .mediumMood: MediumMoodVariant(day: day, theme: theme)
        case .largeOverview: LargeOverviewVariant(day: day, theme: theme)
        case .largeMuscles: LargeMusclesVariant(day: day, theme: theme)
        case .largeFlow: LargeFlowVariant(day: day, theme: theme)
        case .lockRing: LockRingVariant(day: day, theme: theme)
        case .lockTriple: LockTripleVariant(day: day, theme: theme)
        case .lockFood: LockFoodVariant(day: day, theme: theme)
        case .lockBars: LockBarsVariant(day: day, theme: theme)
        case .lockCoach: LockCoachVariant(day: day, theme: theme)
        case .lockEvening: LockEveningVariant(day: day, theme: theme)
        }
    }
}

/// Eine Variante in ihrer Widget-Größe samt Grund (für Schnappschüsse und Vorschau).
struct WidgetVariantCanvas: View {
    let variant: WidgetVariant
    let day: WidgetDay
    let scheme: ColorScheme
    var palette: WidgetPalette = .standard

    var body: some View {
        let slot = variant.slot
        let theme = WidgetVariantTheme(palette: palette, scheme: scheme, mono: slot.isLock)
        WidgetVariantBody(variant: variant, day: day, theme: theme)
            .foregroundStyle(theme.ink)
            .padding(slot.isLock ? 8 : 16)
            .frame(width: slot.size.width, height: slot.size.height)
            .background {
                if slot.isLock {
                    theme.ink.opacity(0.10)
                } else {
                    theme.background(tint: theme.recovery(day.recovery))
                }
            }
            .clipShape(slot.isLock ? AnyShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    : AnyShape(RoundedRectangle(cornerRadius: 24, style: .continuous)))
    }
}

/// Übersichtsblatt einer Größe: jede Variante hell und dunkel nebeneinander, mit Titel.
struct WidgetVariantSheet: View {
    let slot: WidgetSlot
    let day: WidgetDay

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(slot.title).font(.system(size: 28, weight: .bold, design: .rounded))
            ForEach(WidgetVariant.variants(in: slot)) { variant in
                VStack(alignment: .leading, spacing: 8) {
                    Text(variant.title).font(.system(size: 17, weight: .semibold, design: .rounded))
                    HStack(spacing: 20) {
                        WidgetVariantCanvas(variant: variant, day: day, scheme: .light)
                            .background(Color(sharedHex: 0xE5E7EB), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        WidgetVariantCanvas(variant: variant, day: day, scheme: .dark)
                            .background(Color(sharedHex: 0x2B2D31), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                }
            }
        }
        .foregroundStyle(Color(sharedHex: 0x15171A))
        .padding(32)
        .background(Color.white)
    }
}
