/// Rendering limits. Keep the full motion and props that explain what Nimbus is doing.
public struct PetQuality {
    public enum Level: Sendable {
        case full, saving

        public var frameLimit: Double { self == .saving ? 30 : 60 }
        public var samples: Int { self == .saving ? 2 : 4 }

        public func pose(_ rig: PetRig) -> PetRig {
            guard self == .saving else { return rig }
            var result = rig
        result.showsParticles = false
            result.confetti = 0
            result.sparkles = 0
            result.dizzy = 0
            return result
        }
    }

    /// Thermal state 2 is serious. Battery level is a fraction, or nil on desktop Macs.
    public static func choose(thermal: Int, lowPower: Bool, battery: Double?, charging: Bool) -> Level {
        thermal >= 2 || lowPower || (!charging && (battery ?? 1) <= 0.20) ? .saving : .full
    }
}
