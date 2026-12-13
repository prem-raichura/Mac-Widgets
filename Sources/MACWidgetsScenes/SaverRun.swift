import Foundation

/// Ends the screen saver's process. macOS starts it, but never stops a saver or ends its process, so every lock
/// of the Mac would leave one more copy running.
@MainActor
public final class SaverRun {
    private let delay: Duration
    private let end: () -> Void
    /// One for each display.
    private var stops: [ObjectIdentifier: () -> Void] = [:]
    private var ending: Task<Void, Never>?

    /// The delay leaves macOS time to fade out, and time for a new start.
    public init(delay: Duration = .seconds(1), end: @escaping () -> Void = { exit(0) }) {
        self.delay = delay
        self.end = end
    }

    /// Any of these means that nobody looks at the saver any more.
    public func follow() {
        for name in ["com.apple.screensaver.willstop", "com.apple.screensaver.didstop", "com.apple.screenIsUnlocked"] {
            Task { [weak self] in
                let notes = DistributedNotificationCenter.default().notifications(named: Notification.Name(name))
                for await _ in notes.map({ _ in }) { self?.stop() }
            }
        }
    }

    public func join(_ display: AnyObject, stop: @escaping () -> Void) {
        ending?.cancel()
        ending = nil
        stops[ObjectIdentifier(display)] = stop
    }

    public func leave(_ display: AnyObject) { stops[ObjectIdentifier(display)] = nil }

    func stop() {
        guard !stops.isEmpty else { return }
        let running = stops.values
        stops = [:]
        running.forEach { $0() }
        ending = Task {
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { end() }
        }
    }
}
