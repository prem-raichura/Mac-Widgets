import Foundation
import Observation

/// Ends the screen saver's process. macOS starts it, but never stops a saver or ends its process, so every lock
/// of the Mac would leave one more copy running.
@MainActor @Observable
public final class SaverRun {
    /// The Mac was locked during this run. The widgets stay away then: at the unlock they would come back for the moment
    /// in which macOS fades the picture out.
    public private(set) var wasLocked = false
    @ObservationIgnored private let delay: Duration
    @ObservationIgnored private let end: () -> Void
    /// One for each display.
    @ObservationIgnored private var stops: [ObjectIdentifier: () -> Void] = [:]
    @ObservationIgnored private var ending: Task<Void, Never>?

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

    public func join(_ display: AnyObject, isLocked: Bool = false, stop: @escaping () -> Void) {
        ending?.cancel()
        ending = nil
        if stops.isEmpty { wasLocked = isLocked }   // A new run.
        stops[ObjectIdentifier(display)] = stop
    }

    /// The preview in System Settings never joins, so a lock does not take its widgets away for good.
    public func lockChanged(_ isLocked: Bool) {
        if isLocked, !stops.isEmpty { wasLocked = true }
    }

    /// macOS may take a view away without any of the messages above.
    public func leave(_ display: AnyObject) {
        guard stops.removeValue(forKey: ObjectIdentifier(display)) != nil, stops.isEmpty else { return }
        endSoon()
    }

    func stop() {
        guard !stops.isEmpty else { return }
        let running = stops.values
        stops = [:]
        running.forEach { $0() }
        endSoon()
    }

    private func endSoon() {
        ending?.cancel()
        ending = Task {
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { end() }
        }
    }
}

/// What a view of the screen saver still needs when macOS starts it. The same view can be started again after a stop.
public enum SaverStart: Hashable, Sendable {
    case screen, timer, join

    public static func needs(hasScreen: Bool, hasTimer: Bool, isJoined: Bool) -> [SaverStart] {
        [hasScreen ? nil : .screen, hasTimer ? nil : .timer, isJoined ? nil : .join].compactMap(\.self)
    }
}
