import Foundation

/// Decides when Nimbus gets a new picture. Each picture costs the Mac about a millisecond.
public struct PetDrawGate: Sendable {
    /// Shaders finish in the background, so the first seconds that Nimbus is actually seen are drawn in full.
    public static let warmUp = 4.0
    /// A change of look or shape blends over this long.
    public static let blend = 1.5

    private var drawn: PetFrame?
    private var seen = 0.0
    private var fullUntil = PetDrawGate.warmUp

    public init() {}

    /// True when a new picture is needed. `surfaceChanged`: the picture's size or screen scale no longer fits.
    public mutating func shouldDraw(_ frame: PetFrame, dt: Double, visible: Bool, surfaceChanged: Bool) -> Bool {
        guard visible else { return false }
        seen += dt
        if let drawn, frame.look != drawn.look || frame.shape != drawn.shape { fullUntil = max(fullUntil, seen + Self.blend) }
        let draw = seen <= fullUntil || surfaceChanged || frame.movesOnItsOwn || frame.needsDraw(after: drawn)
        if draw { drawn = frame }
        return draw
    }
}
