import Foundation

/// What one picture of Nimbus shows. Each new picture costs the Mac about a millisecond,
/// so a new one is drawn only when something visible has changed.
public struct PetFrame: Equatable, Sendable {
    /// Breathing while still is done by the view's layer, not by drawing.
    public enum Breathing: Equatable, Sendable {
        case calm, slow, quick

        /// Seconds for one breath in and out.
        public var period: Double {
            switch self {
            case .calm: 3.0
            case .slow: 5.2
            case .quick: 2.0
            }
        }
    }

    public var rig: PetRig
    public var blink: Double
    public var look: PetLook
    public var shape: PetShape
    public var size: Double
    /// Nil while Nimbus moves: then the breathing is part of the pose.
    public let breathing: Breathing?

    public init(rig: PetRig, blink: Double, look: PetLook, shape: PetShape, size: Double, still: Bool, feeling: PetFeeling? = nil) {
        var rig = rig
        if still { rig.bob = 0 }
        self.rig = rig; self.blink = blink; self.look = look; self.shape = shape; self.size = size
        // Asleep or tired, slow breaths; excited, quick ones.
        breathing = still ? (rig.eyeOpen < 0.05 || feeling == .tired ? .slow : (feeling == .excited ? .quick : .calm)) : nil
    }

    /// Lightning flickers, snow falls, confetti spins, the heart floats and sparkles turn, even in a still pose.
    public var movesOnItsOwn: Bool {
        look.extra == .lightning || look.extra == .snow || rig.confetti > 0.001 || rig.heart > 0.001 || rig.sparkles > 0.001 || rig.dizzy > 0.001
    }

    /// True when the change from `last` can be seen.
    public func needsDraw(after last: PetFrame?) -> Bool {
        guard let last else { return true }
        if look != last.look || shape != last.shape || size != last.size || abs(blink - last.blink) > 0.02 { return true }
        if rig.form != last.rig.form || rig.formFrom != last.rig.formFrom || abs(rig.formProgress - last.rig.formProgress) > 0.002 { return true }
        return PetRig.fields.contains { abs(rig[keyPath: $0] - last.rig[keyPath: $0]) > 0.002 }
    }
}
