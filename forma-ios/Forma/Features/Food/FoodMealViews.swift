import SwiftUI
import UIKit

/// Kopfzeile einer Mahlzeit: Name, getrennt „erfasst“ und „geplant“, und ein „+“ direkt an der Mahlzeit.
struct FoodMealHeader<MenuContent: View>: View {
    let section: FoodMealSection
    let add: () -> Void
    /// Weitere Aktionen der Mahlzeit (von gestern übernehmen, Vorlagen), sichtbar als „…“-Knopf statt nur per Langdruck.
    @ViewBuilder let menu: () -> MenuContent
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let logged = section.logged
        let planned = section.planned
        let hasPlan = section.rows.contains(where: \.isPlanned)
        // Bei sehr großer Schrift rutschen die Knöpfe unter den Namen, statt den Text zu quetschen.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s3))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Space.s3))
        layout {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(section.title)
                    .font(.formaHeadline)
                    .accessibilityAddTraits(.isHeader)
                // Kalorien sind Nebensache: nur zeigen, wenn es etwas zu zeigen gibt.
                if logged.known > 0 || hasPlan {
                    HStack(spacing: Space.s2) {
                        if logged.known > 0 {
                            Text("\(FoodDayHero.text(logged, shown: logged.known)) kcal")
                                .foregroundStyle(Theme.textSecondary)
                        }
                        if hasPlan {
                            Text("\(FoodDayHero.text(planned, shown: planned.known)) kcal geplant")
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                    .font(.formaCaption.monospacedDigit())
                    .lineLimit(2)
                }
            }
            Spacer(minLength: Space.s2)
            HStack(spacing: Space.s2) {
            Menu {
                menu()
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Weitere Aktionen für \(section.title)")
            .accessibilityIdentifier("food.more." + section.meal.rawValue)
            Button(action: add) {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Zu \(section.title) hinzufügen")
            .accessibilityIdentifier("food.add." + section.meal.rawValue)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Eine Zeile unter der Mahlzeit. Mit Foto eine Bildkarte, Geplantes eine gestrichelte Geisterkarte
/// (ein Tipp trägt es ein), sonst eine ruhige Textzeile.
struct FoodMealRowView: View {
    let row: FoodMealRow

    var body: some View {
        if row.isPlanned {
            line.padding(Space.s3)
                .overlay(RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .strokeBorder(Theme.textQuaternary, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
        } else if row.photoFile != nil {
            FoodPhotoCard(row: row)
        } else {
            line
        }
    }

    private var line: some View {
        HStack(spacing: Space.s3) {
            Image(systemName: row.isPlanned ? "circle.dashed" : "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(row.isPlanned ? Theme.textTertiary : Theme.accent)
                .accessibilityHidden(true)
            Text(row.title)
                .font(.formaRowTitle)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(row.kcal.map { FoodText.number($0) } ?? "–")
                    .font(.formaValue)
                Text("kcal")
                    .font(.formaCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .foregroundStyle(row.isPlanned ? Theme.textSecondary : Theme.textPrimary)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

/// Foto der Mahlzeit als Karte: Titel und kcal liegen auf einem dunklen Verlauf am unteren Rand.
struct FoodPhotoCard: View {
    let row: FoodMealRow
    @State private var image: UIImage?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: Radius.plate, style: .continuous).fill(Theme.card)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .accessibilityHidden(true)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .center, endPoint: .bottom)
            HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                Text(row.title)
                    .font(.formaSection)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(row.kcal.map { "\(FoodText.number($0)) kcal" } ?? "–")
                    .font(.formaValue)
            }
            .foregroundStyle(.white)
            .padding(Space.s4)
        }
        .frame(height: 168)
        .clipShape(RoundedRectangle(cornerRadius: Radius.plate, style: .continuous))
        .task(id: row.photoFile) {
            let file = row.photoFile
            image = await Task.detached { FoodPhotoStore.thumbnail(file) }.value
        }
    }
}
