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

    public var isPaused: Bool { reduceMotion || lowPower || onBattery || isLocked || isAsleep || isHidden }
}
