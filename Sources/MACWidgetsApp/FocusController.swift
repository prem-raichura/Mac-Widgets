import AppKit
import MACWidgetsCore
import Observation
import UserNotifications

/// Runs the focus timer of the app's data: buttons, the ends of rounds and the messages about them.
@MainActor @Observable
final class FocusController {
    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let notify: @MainActor (FocusTimer.Event, FocusSettings, _ toldWin: Bool) -> Void
    @ObservationIgnored private let sleep: @MainActor (Date) async throws -> Void
    @ObservationIgnored private let askToNotify: @MainActor () -> Void
    @ObservationIgnored private var waiting: Task<Void, Never>?

    init(model: AppModel, now: @escaping @MainActor () -> Date = { .now },
         notify: (@MainActor (FocusTimer.Event, FocusSettings, _ toldWin: Bool) -> Void)? = nil,
         sleep: @escaping @MainActor (Date) async throws -> Void = { try await Task.sleep(for: .seconds(max(0, $0.timeIntervalSinceNow))) },
         askToNotify: @escaping @MainActor () -> Void = {
             Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
         }) {
        self.model = model
        self.now = now
        self.notify = notify ?? { [weak model] event, settings, toldWin in if let model { Self.tell(event, settings: settings, model: model, toldWin: toldWin) } }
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
        if model.data.focusTimer.phase != .idle { model.clearNotices(.startFocus) }
        if isFirstStart, model.data.focusSettings.notifies { askToNotify() }
        schedule()
    }

    func settle() {
        var events: [FocusTimer.Event] = []
        let date = now(), before = model.notices.quick?.id
        // Only what was saved happened. Otherwise the same end would be told again and again.
        let saved = model.update(quietly: true) { events = $0.settleFocus(at: date) }
        // A goal reached or a finished round has just been celebrated. That says that the session is over.
        let toldWin = model.notices.quick.map { $0.id != before && $0.id == model.notice?.id } == true && model.noticeIsSeen
        if saved { events.forEach { notify($0, model.data.focusSettings, toldWin) } }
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

    /// Nimbus says it, or the window. macOS does when neither can be seen, so that nothing is told twice (D-035).
    static func tell(_ event: FocusTimer.Event, settings: FocusSettings, model: AppModel, toldWin: Bool = false,
                     post: @MainActor (_ title: String, _ body: String) -> Void = FocusController.post, ring: @MainActor () -> Void = { NSSound(named: "Glass")?.play() }) {
        // The break is over as well when the Mac slept through both.
        guard settings.notifies, event == .restDone || model.data.focusTimer.phase == .rest else { return }
        func words(_ event: FocusTimer.Event) -> String { let (what, next) = FocusLines.ending(event, settings); return "\(what). \(next)" }
        let notice = Notice(text: words(event), action: event == .restDone ? .startFocus : nil, stays: event == .restDone)
        // A sheet covers what the window would say.
        let isSeen = NoticePlace.of(notice, nimbusSpeaks: model.nimbusSays(notice), windowIsSeen: model.windowIsSeen && !model.isEditing) != .menuBar
        if isSeen { ring() } else { let (what, next) = FocusLines.ending(event, settings); post(what, next) }
        // Nobody saw the end of the session while the display was off. By now it is old news.
        if event == .restDone, let old = model.notices.quick, old.text == words(.focusDone) { model.endNotice(old.id) }
        if event == .restDone || isSeen && !toldWin { model.say(notice) }
    }

    private static func post(_ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        Task { try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "focus-\(UUID())", content: content, trigger: nil)) }
    }
}
