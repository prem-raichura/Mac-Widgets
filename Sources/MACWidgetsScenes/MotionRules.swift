/// When a scene has to stand still. One reason is enough.
public struct MotionRules: Equatable, Sendable {
    public var reduceMotion = false
    public var lowPower = false
    public var onBattery = false
    public var isLocked = false
    /// The display is off. It can wake up while the Mac stays locked.
    public var isAsleep = false
    public var isHidden = false

    public init() {}

    public func allowing(battery: Bool) -> MotionRules {
        var rules = self
        if battery { rules.onBattery = false }
        return rules
    }

    /// Why nothing moves, for a reason that a person can change. Such as "on battery".
    public var reason: String? {
        if reduceMotion { return "because Reduce Motion is on" }
        if lowPower { return "in Low Power Mode" }
        return onBattery ? "on battery" : nil
    }

    public var isPaused: Bool { reduceMotion || lowPower || onBattery || isLocked || isAsleep || isHidden }

    /// What happens on the lock screen is there because the Mac is locked.
    public var forLockScreen: MotionRules {
        var rules = self
        rules.isLocked = false
        return rules
    }
}
