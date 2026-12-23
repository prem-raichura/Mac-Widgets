import AppKit
import IOKit.ps
import Observation

/// Keeps track of everything that stops movement on this Mac, except whether one window is visible.
@MainActor @Observable
public final class MotionWatcher {
    public private(set) var rules = MotionRules()
    @ObservationIgnored private(set) var powerSource: CFRunLoopSource?

    public init() {}

    public func start() {
        update()
        // The app can also start while the Mac is locked.
        readLock()
        let workspace = NSWorkspace.shared.notificationCenter
        follow(workspace, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification) { $0.update() }
        follow(workspace, NSWorkspace.screensDidSleepNotification) { $0.rules.isAsleep = true }
        follow(workspace, NSWorkspace.screensDidWakeNotification) { $0.rules.isAsleep = false }
        follow(.default, .NSProcessInfoPowerStateDidChange) { $0.update() }
        let system = DistributedNotificationCenter.default()
        follow(system, Notification.Name("com.apple.screenIsLocked")) { $0.rules.isLocked = true }
        follow(system, Notification.Name("com.apple.screenIsUnlocked")) { $0.rules.isLocked = false }

        let me = Unmanaged.passUnretained(self).toOpaque()   // Valid until deinit takes the source away.
        powerSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let watcher = Unmanaged<MotionWatcher>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { watcher.update() }
        }, me)?.takeRetainedValue()
        if let powerSource { CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .defaultMode) }
    }

    /// A lock in the moment before the messages are followed is not heard. Who must not miss it asks again.
    public func readLock() {
        let isLocked = (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
        if rules.isLocked != isLocked { rules.isLocked = isLocked }
    }

    isolated deinit {
        if let powerSource { CFRunLoopSourceInvalidate(powerSource) }
    }

    private func update() {
        rules.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        rules.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        rules.onBattery = Self.isOnBattery
    }

    private static var isOnBattery: Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let kind = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return false }
        return kind as String == kIOPSBatteryPowerValue
    }

    private func follow(_ center: NotificationCenter, _ name: Notification.Name, _ change: @escaping @MainActor (MotionWatcher) -> Void) {
        Task { [weak self] in
            for await _ in center.notifications(named: name).map({ _ in }) {
                guard let self else { return }
                change(self)
            }
        }
    }
}
