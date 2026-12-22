import MACWidgetsCore
import Observation
import UserNotifications

/// Keeps the reminders at macOS in step with the switch, the moods and the day. macOS shows them, even while the app is closed.
@MainActor @Observable
final class MoodReminders {
    /// macOS does not let the app notify. Known after the switch was turned on or the page was opened.
    private(set) var isBlocked = false

    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let now: () -> Date
    /// Whether the app may notify. With true, macOS may ask the person first.
    @ObservationIgnored private let permission: @MainActor (_ mayAsk: Bool) async -> Bool
    /// Takes away every reminder but the ones for these days, and what is on the screen but for that day.
    @ObservationIgnored private let replace: @MainActor (_ days: [Day], _ shown: Day?) async -> Void
    @ObservationIgnored private var planned: Plan?
    @ObservationIgnored private var isPlanning = false
    /// macOS keeps nothing that is planned without its permission. False until somebody has looked.
    @ObservationIgnored private var wasAllowed = false

    private struct Plan: Equatable { let days: [Day], shown: Day? }

    init(model: AppModel, now: @escaping () -> Date = { .now },
         permission: @escaping @MainActor (_ mayAsk: Bool) async -> Bool = MoodReminders.isAllowed,
         replace: @escaping @MainActor (_ days: [Day], _ shown: Day?) async -> Void = MoodReminders.replaceAtSystem) {
        self.model = model
        self.now = now
        self.permission = permission
        self.replace = replace
    }

    /// Plans now, and again after every change of the switch, the moods or the day.
    func start() {
        withObservationTracking {
            _ = model.data
            _ = model.today
        } onChange: { [weak self] in
            Task { @MainActor in self?.start() }
        }
        plan()
    }

    func set(_ on: Bool) async {
        guard model.update({ $0.remindsOfMood = on }) else { return }
        isBlocked = false
        if on { await look(mayAsk: true) }
    }

    /// Somebody may come back from System Settings.
    func check() async {
        if model.data.remindsOfMood { await look(mayAsk: false) }
    }

    private func look(mayAsk: Bool) async {
        let isAllowed = await permission(mayAsk)
        guard model.data.remindsOfMood else { return }   // Turned off while macOS was asking.
        if isAllowed, mayAsk || !wasAllowed { plan(again: true) }
        wasAllowed = isAllowed
        isBlocked = !isAllowed
    }

    private func plan(again: Bool = false) {
        if again { planned = nil }
        guard !isPlanning else { return }   // The loop looks once more.
        isPlanning = true
        Task {
            while true {
                let data = model.data
                let plan = Plan(days: MoodReminder.days(isOn: data.remindsOfMood, moods: data.moodLog, now: now()),
                                shown: MoodReminder.shown(isOn: data.remindsOfMood, moods: data.moodLog, today: Day(now())))
                if plan == planned { break }
                planned = plan
                await replace(plan.days, plan.shown)
            }
            isPlanning = false
        }
    }

    // MARK: macOS

    static func isAllowed(_ mayAsk: Bool) async -> Bool {
        if mayAsk { return await UpdateNotice.isAllowed() }
        return await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
    }

    static func replaceAtSystem(_ days: [Day], _ shown: Day?) async {
        let center = UNUserNotificationCenter.current()
        let waiting = await center.pendingNotificationRequests().compactMap { MoodReminder.day(in: $0.identifier) }
        center.removePendingNotificationRequests(withIdentifiers: waiting.filter { !days.contains($0) }.map(MoodReminder.identifier))
        let delivered = await center.deliveredNotifications().compactMap { MoodReminder.day(in: $0.request.identifier) }
        center.removeDeliveredNotifications(withIdentifiers: delivered.filter { $0 != shown }.map(MoodReminder.identifier))
        for day in days {
            let content = UNMutableNotificationContent()
            content.title = "How is today?"
            content.body = "Choose a mood."
            let trigger = UNCalendarNotificationTrigger(dateMatching: MoodReminder.moment(day), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: MoodReminder.identifier(day), content: content, trigger: trigger))
        }
    }
}

/// What a click on one of the app's notifications opens.
enum NoticeTarget: Equatable {
    case page(AppPage), update

    init(_ identifier: String) {
        if MoodReminder.day(in: identifier) != nil { self = .page(.moods) }
        else if identifier.hasPrefix("focus-") { self = .page(.focus) }
        else { self = .update }
    }
}
