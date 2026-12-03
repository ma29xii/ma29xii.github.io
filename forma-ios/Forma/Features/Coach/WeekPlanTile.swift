import SwiftUI

/// Die Today-Kachel „Wochenplan“: rechnet den Plan und holt auf Wunsch die Kalenderauslastung.
/// Today muss nur `WeekPlanTile(recovery:sleepDebtHours:historyDays:)` einsetzen, mehr ist nicht zu verdrahten.
struct WeekPlanTile: View {
    /// Erholung heute, falls bekannt.
    let recovery: Int?
    let sleepDebtHours: Double
    let historyDays: Int

    @State private var busy: [Double]?
    @State private var isLoading = false
    @AppStorage("forma.weekplan.calendar") private var calendarOn = false

    private var plan: WeekPlan {
        let start = WeekPlanner.weekStart(for: .now)
        // Der Coach hat gelernt, wie oft und an welchen Tagen du trainierst; der Plan richtet sich danach.
        let learned = CoachLearning.load()
        let base = WeekPlanner.plan(.init(weekStart: start, recovery: recovery, sleepDebtHours: sleepDebtHours,
                                          historyDays: historyDays, busyMinutes: busy,
                                          sessionsPerWeek: learned.sessionsPerWeek ?? 3,
                                          preferredWeekdays: learned.preferredWeekdays))
        return WeekPlanner.moveIfBadNight(base, today: .now, recovery: recovery)
    }

    var body: some View {
        WeekPlanColumns(plan: plan, onConnectCalendar: busy == nil && !isLoading ? { Task { await load(ask: true) } } : nil)
            .task { if calendarOn { await load(ask: false) } }
    }

    private func load(ask: Bool) async {
        isLoading = true
        defer { isLoading = false }
        let start = WeekPlanner.weekStart(for: .now)
        busy = await CalendarBusy.busyMinutes(weekStart: start)
        calendarOn = busy != nil
    }
}
