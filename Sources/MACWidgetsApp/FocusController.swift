import AppKit
import MACWidgetsCore
import Observation
import UserNotifications

/// Runs the focus timer of the app's data: buttons, the ends of rounds and the messages about them.
@MainActor @Observable
final class FocusController {
    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let notify: @MainActor (FocusTimer.Event, FocusSettings) -> Void
    @ObservationIgnored private let sleep: @MainActor (Date) async throws -> Void
    @ObservationIgnored private let askToNotify: @MainActor () -> Void
    @ObservationIgnored private var waiting: Task<Void, Never>?

    init(model: AppModel, now: @escaping @MainActor () -> Date = { .now },
         notify: @escaping @MainActor (FocusTimer.Event, FocusSettings) -> Void = FocusController.tell,
         sleep: @escaping @MainActor (Date) async throws -> Void = { try await Task.sleep(for: .seconds(max(0, $0.timeIntervalSinceNow))) },
         askToNotify: @escaping @MainActor () -> Void = {
             Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
         }) {
        self.model = model
        self.now = now
        self.notify = notify
        self.sleep = sleep
        self.askToNotify = askToNotify
    }

    /// Rounds that ended while the app was closed count now.
    func start() {
        settle()
        Task { [weak self] in
            for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification).map({ _ in }) {
                self?.settle()
            }
        }
    }

    func perform(_ action: FocusAction) {
        settle()
        let date = now(), isFirstStart = model.data.focusTimer.phase == .idle && action == .toggle
        model.update { data in
            switch action {
            case .toggle:
                if data.focusTimer.phase == .idle {
                    data.focusTimer.start(at: date, settings: data.focusSettings)
                } else if data.focusTimer.isPaused {
                    data.focusTimer.resume(at: date)
                } else {
                    data.focusTimer.pause(at: date)
                }
            case .skip: data.focusTimer.skip(at: date, settings: data.focusSettings)
            case .stop: data.focusTimer.stop()
            }
        }
        if isFirstStart, model.data.focusSettings.notifies { askToNotify() }
        schedule()
    }

    func settle() {
        var events: [FocusTimer.Event] = []
        let date = now()
        // Only what was saved happened. Otherwise the same end would be told again and again.
        let saved = model.update(quietly: true) { events = $0.settleFocus(at: date) }
        if saved { events.forEach { notify($0, model.data.focusSettings) } }
        schedule(isRetry: !saved)
    }

    private func schedule(isRetry: Bool = false) {
        waiting?.cancel()
        guard let end = model.data.focusTimer.endsAt else { return }
        // An end that could not be saved is tried again in a minute, not at once.
        let wake = isRetry ? max(end, now().addingTimeInterval(60)) : end
        waiting = Task { [weak self] in
            do { try await self?.sleep(wake) } catch { return }
            guard !Task.isCancelled else { return }
            self?.settle()
        }
    }

    static func tell(_ event: FocusTimer.Event, settings: FocusSettings) {
        guard settings.notifies else { return }
        let content = UNMutableNotificationContent()
        switch event {
        case .focusDone:
            content.title = "Session done"
            content.body = "Time for a \(settings.restMinutes) min break."
        case .restDone:
            content.title = "Break over"
            content.body = "Start the next session when you are ready."
        }
        content.sound = .default
        Task { try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "focus-\(UUID())", content: content, trigger: nil)) }
    }
}
