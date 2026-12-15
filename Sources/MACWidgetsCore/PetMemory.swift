import CoreGraphics

/// What Nimbus remembers when the Mac locks: where it was and how, so it wakes there after unlocking.
/// Kept in the saved settings, so it survives a restart too.
public struct PetMemory: Codable, Equatable, Sendable {
    /// How it was held: standing on something, hanging from the Ceiling, or hovering where the owner put it.
    public enum Hold: String, Codable, Sendable { case standing, upsideDown, hovering }

    public var display: UInt32
    /// Its feet, in screen points.
    public var spot: CGPoint
    public var hold: Hold
    public var mood: PetMood?

    public init(display: UInt32, spot: CGPoint, hold: Hold, mood: PetMood?) {
        self.display = display; self.spot = spot; self.hold = hold; self.mood = mood
    }
}
