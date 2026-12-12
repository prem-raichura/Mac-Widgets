/// When a scene has to stand still. One reason is enough.
public struct MotionRules: Equatable, Sendable {
    public var reduceMotion = false
    public var lowPower = false
    public var onBattery = false
    public var isLocked = false
    public var isHidden = false

    public init() {}

    public var isPaused: Bool { reduceMotion || lowPower || onBattery || isLocked || isHidden }
}
