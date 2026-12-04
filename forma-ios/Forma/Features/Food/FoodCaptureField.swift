import SwiftUI

/// Wie das Essen erfasst wird. Ohne Angabe fragt das Blatt „Essen hinzufügen“ nach dem Weg.
enum FoodCaptureMethod: String, Identifiable {
    case scan, photo, search
    var id: String { rawValue }
}

/// Das eine Erfassen-Feld unten: Tippen auf den Text sucht, Kamera und Barcode sind je ein Symbol.
struct FoodCaptureField: View {
    let choose: (FoodCaptureMethod) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 0) {
            Button { choose(.search) } label: {
                Text("Was hast du gegessen?")
                    .font(.system(.body, design: .rounded, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.7)
                    .padding(.leading, Space.s4)
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("food.capture")
            symbol("camera.viewfinder", "Foto", .photo, id: "food.capture.photo")
            symbol("barcode.viewfinder", "Scannen", .scan, id: "food.capture.scan")
        }
        .glassEffect(.regular.interactive(), in: .capsule)
        .padding(.horizontal, Space.page)
        .padding(.bottom, Space.s2)
    }

    private func symbol(_ name: String, _ label: String, _ method: FoodCaptureMethod, id: String) -> some View {
        Button { choose(method) } label: {
            Image(systemName: name)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(width: 52, height: 56)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}
