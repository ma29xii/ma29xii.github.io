import SwiftUI

struct SleepPlanCard: View {
    @Environment(DataHub.self) private var hub

    var body: some View {
        SleepPlanLink(store: FoodSettings.store(isSample: hub.isSample),
                      sleepNeed: hub.measuredSleepNeed,
                      napCredit: ScoreEngine.napCredit(hub.today.napSeconds ?? 0))
            .id(hub.isSample)
    }
}

private struct SleepPlanLink: View {
    @AppStorage private var savedPlan: Data
    let store: UserDefaults
    let fallback: SleepPlanner
    let sleepNeed: TimeInterval?
    let napCredit: TimeInterval

    init(store: UserDefaults, sleepNeed: TimeInterval?, napCredit: TimeInterval = 0) {
        self.napCredit = napCredit
        _savedPlan = AppStorage(wrappedValue: Data(), SleepPlanner.storageKey, store: store)
        self.store = store
        fallback = SleepPlanner.fallback(in: store)
        self.sleepNeed = sleepNeed
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let plan = SleepPlanner.restore(savedPlan, fallback: fallback)
            let need = plan.need(measured: sleepNeed, napCredit: napCredit)
            let window = plan.nextWindow(after: context.date, sleepNeed: need.tonight)
            let wake = window?.wake ?? plan.nextWake(after: context.date)
            NavigationLink {
                SleepPlanView(store: store)
            } label: {
                SleepPlanCountdown(window: window, wake: wake, badge: need.tier.badge, now: context.date)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Schlafplan")
            .accessibilityValue(SleepPlanTimes.spoken(window, wake: wake, badge: need.tier.badge))
            .accessibilityIdentifier("sleepplan.card")
        }
    }
}
