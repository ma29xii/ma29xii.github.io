import SwiftUI

/// Ring mit zwei Bögen: Gegessenes in Farbe, Geplantes blass dahinter. Beide Anteile von 0 bis 1.
struct FoodDayRing: View {
    let eaten: Double
    let planned: Double
    let color: Color
    let lineWidth: CGFloat
    var over = false

    var body: some View {
        // Das Geplante endet nie hinter einer vollen Runde.
        let ahead = min(1, eaten + planned)
        ZStack {
            Circle().stroke(Theme.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: ahead)
                .stroke(color.opacity(0.28), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            Circle()
                .trim(from: 0, to: eaten)
                .stroke(over ? Theme.older : color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .shadow(color: color.opacity(0.3), radius: lineWidth / 2)
        }
        .padding(lineWidth / 2)
        .rotationEffect(.degrees(-90))
    }
}
