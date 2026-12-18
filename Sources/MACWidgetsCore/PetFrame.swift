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
        look.extra == .lightning || (look.extra == .snow && rig.showsParticles) || rig.confetti > 0.001 || rig.heart > 0.001 || rig.sparkles > 0.001 || rig.dizzy > 0.001
    }

    /// Nearby poses in a repeated step or keystroke can share a rendered picture.
    /// The tolerances follow the travel of each part in NimbusNode, scaled to the displayed size.
    public func matchesPicture(_ other: PetFrame) -> Bool {
        let a = rig, b = other.rig
        guard look == other.look, shape == other.shape, size == other.size, abs(blink - other.blink) < 0.02,
              a.form == b.form, a.formProgress == 1, b.formProgress == 1 else { return false }
        let unit = 1.25 / max(size, 1)
        guard abs(a.tilt - b.tilt) <= unit, abs(a.turn - b.turn) <= unit,
              abs(a.bob - b.bob) <= unit * 0.55, abs(a.squash - b.squash) <= unit * 0.6,
              abs(a.handLeft - b.handLeft) <= unit * 1.6, abs(a.handRight - b.handRight) <= unit * 1.6,
              abs(a.footLeft - b.footLeft) <= unit * 6, abs(a.footRight - b.footRight) <= unit * 6,
              abs(a.armAngleLeft - b.armAngleLeft) <= unit, abs(a.armAngleRight - b.armAngleRight) <= unit,
              abs(a.lookX - b.lookX) <= 0.12, abs(a.lookY - b.lookY) <= 0.12 else { return false }
        // Allow subpixel changes in expression, while keeping the mouth visibility cutoffs exact.
        guard abs(a.eyeOpen - b.eyeOpen) <= unit, abs(a.brows - b.brows) <= unit * 2,
              abs(a.mouthOpen - b.mouthOpen) <= unit * 0.6, abs(a.mouthRound - b.mouthRound) <= unit * 0.6,
              abs(a.blush - b.blush) <= 0.01, abs(a.glow - b.glow) <= 0.01 else { return false }
        // All other fields, including new props, use the regular redraw threshold.
        var aligned = other
        guard !mouthVisibilityChanged(from: other) else { return false }
        aligned.rig.eyeOpen = a.eyeOpen; aligned.rig.brows = a.brows
        aligned.rig.mouthOpen = a.mouthOpen; aligned.rig.mouthRound = a.mouthRound
        aligned.rig.blush = a.blush; aligned.rig.glow = a.glow
        aligned.rig.tilt = a.tilt; aligned.rig.turn = a.turn
        aligned.rig.bob = a.bob; aligned.rig.squash = a.squash
        aligned.rig.handLeft = a.handLeft; aligned.rig.handRight = a.handRight
        aligned.rig.footLeft = a.footLeft; aligned.rig.footRight = a.footRight
        // At full reach an arm sweeps a radius of 0.75 body units. Keep the hand within half a point.
        aligned.rig.armAngleLeft = a.armAngleLeft; aligned.rig.armAngleRight = a.armAngleRight
        aligned.rig.lookX = a.lookX; aligned.rig.lookY = a.lookY
        return !needsDraw(after: aligned)
    }

    private func mouthVisibilityChanged(from last: PetFrame) -> Bool {
        (rig.mouthOpen > 0.05) != (last.rig.mouthOpen > 0.05) ||
            (rig.mouthRound > 0.05) != (last.rig.mouthRound > 0.05)
    }

    /// True when the change from `last` can be seen.
    public func needsDraw(after last: PetFrame?) -> Bool {
        guard let last else { return true }
        if rig.showsParticles != last.rig.showsParticles || mouthVisibilityChanged(from: last) { return true }
        if look != last.look || shape != last.shape || size != last.size || abs(blink - last.blink) > 0.02 { return true }
        if rig.form != last.rig.form || rig.formFrom != last.rig.formFrom || abs(rig.formProgress - last.rig.formProgress) > 0.002 { return true }
        return PetRig.fields.contains { abs(rig[keyPath: $0] - last.rig[keyPath: $0]) > 0.002 }
    }
}
