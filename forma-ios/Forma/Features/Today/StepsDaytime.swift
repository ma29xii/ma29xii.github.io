import SwiftUI

/// Schritte nach Tageszeit: vier Abschnitte des Tages und Bewegungspausen (lange Zeit ohne Schritte tagsüber).
struct StepsByDaytime: Equatable {
    struct Block: Equatable, Identifiable {
        let name: String
        let steps: Int
        var id: String { name }
    }

    /// Eine Stunde gilt ab so vielen Schritten als bewegt.
    static let activeThreshold = 250.0
    /// Tagsüber zählen 8 bis 22 Uhr.
    static let wakingHours = 8..<22
    /// Ab so vielen Stunden ohne Bewegung am Stück ist es eine lange Pause.
    static let longStillHours = 3

    let blocks: [Block]
    let activeHours: Int
    let observedHours: Int
    /// Längste Folge unbewegter Tagesstunden, `nil` ohne Messung.
    let longestStill: Range<Int>?

    var hasLongStill: Bool { (longestStill?.count ?? 0) >= Self.longStillHours }

    static func make(hours: [HourlyMetrics], now: Date, calendar: Calendar = .forma) -> StepsByDaytime? {
        guard hours.contains(where: { ($0.steps ?? 0) > 0 }) else { return nil }
        var byHour: [Int: Double] = [:]
        for hour in hours { byHour[calendar.component(.hour, from: hour.start), default: 0] += hour.steps ?? 0 }
        func total(_ range: Range<Int>) -> Int { Int(range.reduce(0) { $0 + (byHour[$1] ?? 0) }.rounded()) }
        let blocks = [Block(name: "Nacht", steps: total(0..<6)), Block(name: "Morgen", steps: total(6..<12)),
                      Block(name: "Nachmittag", steps: total(12..<18)), Block(name: "Abend", steps: total(18..<24))]

        // Nur abgeschlossene Stunden; die laufende zählt noch nicht als Pause.
        let current = calendar.component(.hour, from: now)
        let observed = Array(wakingHours).filter { $0 < current }
        var best: Range<Int>?
        var runStart: Int?
        for hour in observed + [Int.max] {
            let still = hour != .max && (byHour[hour] ?? 0) < activeThreshold
            if still {
                runStart = runStart ?? hour
            } else if let start = runStart {
                let end = observed.last(where: { $0 < hour })! + 1
                if best == nil || end - start > best!.count { best = start..<end }
                runStart = nil
            }
        }
        let active = observed.filter { (byHour[$0] ?? 0) >= activeThreshold }.count
        return StepsByDaytime(blocks: blocks, activeHours: active, observedHours: observed.count, longestStill: best)
    }

    var summary: String {
        observedHours == 0 ? "Noch keine volle Tagesstunde." : "\(activeHours) von \(observedHours) Stunden bewegt"
    }

    var stillText: String? {
        guard let longestStill, longestStill.count >= 2 else { return nil }
        return "Längste Pause: \(longestStill.lowerBound)–\(longestStill.upperBound) Uhr (\(longestStill.count) Std.)"
    }
}

struct StepsDaytimeCard: View {
    let hours: [HourlyMetrics]
    let now: Date

    var body: some View {
        if let model = StepsByDaytime.make(hours: hours, now: now) {
            DashboardCard {
                VStack(alignment: .leading, spacing: Space.s3) {
                    DashboardHeading(title: "Nach Tageszeit")
                    HStack(alignment: .top, spacing: Space.s2) {
                        ForEach(model.blocks) { block in
                            VStack(alignment: .leading, spacing: Space.s1) {
                                Text(block.name).font(.formaMicro).foregroundStyle(Theme.textSecondary)
                                Text(Format.number(Double(block.steps))).font(.formaValue).foregroundStyle(Theme.strain)
                                    .lineLimit(1).minimumScaleFactor(0.6)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    Text(model.summary).font(.formaCaptionStrong).foregroundStyle(Theme.textSecondary)
                    if let still = model.stillText {
                        Label(still, systemImage: model.hasLongStill ? "figure.walk.motion" : "pause.circle")
                            .font(.formaCaptionStrong)
                            .foregroundStyle(model.hasLongStill ? Theme.textPrimary : Theme.textSecondary)
                    }
                }
                .padding(Space.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("steps.daytime")
        }
    }
}
