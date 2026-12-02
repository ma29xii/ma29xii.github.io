import SwiftUI

/// Die Pille soll nur beim Runterscrollen erscheinen, nicht ganz oben.
enum CoachPillScroll {
    /// Ab dieser Tiefe (in Punkten unter dem oberen Rand) erscheint die Pille.
    static let revealOffset: CGFloat = 40

    static func isHidden(offset: CGFloat) -> Bool { offset < revealOffset }
}

private struct CoachPillShowsOnScrollDown: ViewModifier {
    @Environment(AppState.self) private var app

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
                app.coachPillVisible = !CoachPillScroll.isHidden(offset: offset)
            }
            // Verlässt man die Seite, gilt wieder der Normalfall: Pille sichtbar.
            .onDisappear { app.coachPillVisible = true }
    }
}

extension View {
    /// An die `ScrollView` einer Seite hängen: Die Pille „Frag den Coach“ bleibt oben versteckt und erscheint beim Runterscrollen.
    /// Seiten ohne diesen Modifier zeigen die Pille immer.
    func coachPillShowsOnScrollDown() -> some View { modifier(CoachPillShowsOnScrollDown()) }
}
