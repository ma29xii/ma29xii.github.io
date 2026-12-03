import SwiftUI

/// Dreißig Sekunden Atemfrequenz messen: Handy flach auf die Brust, normal atmen.
struct BreathMeasureView: View {
    let title: String
    let onDone: (Double?) -> Void
    /// Sensor erst beim Start anlegen (ein `@State`-Anfangswert würde bei jedem `init` einen neuen Manager bauen).
    @State private var source: ChestSource?
    /// Keine Ansichtszustände: 20 Proben pro Sekunde sollen die Ansicht nicht neu aufbauen.
    @State private var samples = SampleBox()
    @State private var start = Date.now

    @MainActor final class SampleBox {
        var values: [Double] = []
    }

    nonisolated static let duration = 30.0

    var body: some View {
        TimelineView(.periodic(from: start, by: 1)) { tick in
            let remaining = max(0, Self.duration - tick.date.timeIntervalSince(start))
            VStack(spacing: Space.s4) {
                Spacer()
                Image(systemName: "iphone.gen3")
                    .font(.system(size: 56, weight: .light))
                    .foregroundStyle(Theme.sleep)
                Text(title)
                    .font(.formaTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                Text("Handy flach auf die Brust, normal atmen.")
                    .font(.formaHeadline)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                Text(Format.clock(remaining: remaining))
                    .font(.formaNumber.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.top, Space.s2)
                Spacer()
                Button("Überspringen") { finish(measured: false) }
                    .buttonStyle(.plain)
                    .font(.formaRowTitle)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("breathing.measure.skip")
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.s5)
        }
        .task {
            start = .now
            let box = samples
            let chest = source ?? DeviceChestSource()
            source = chest
            chest.start { box.values.append($0) }
            do { try await Task.sleep(for: .seconds(Self.duration)) } catch { return }
            finish(measured: true)
        }
        .onDisappear { source?.stop() }
    }

    private func finish(measured: Bool) {
        source?.stop()
        let values = samples.values
        let rate = measured
            ? BreathRateEstimator.rate(samples: values, sampleRate: Double(values.count) / Self.duration)
            : nil
        onDone(rate)
    }
}
