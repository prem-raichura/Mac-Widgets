import Foundation

/// Decides when Nimbus gets a new picture. Each picture costs the Mac about a millisecond.
public struct PetDrawGate: Sendable {
    /// Shaders finish in the background, so the first seconds that Nimbus is actually seen are drawn in full.
    public static let warmUp = 4.0
    /// A change of look or shape blends over this long.
    public static let blend = 1.5
    /// At most this many pictures a second once warmed up: each costs the Mac a millisecond or more, and 30 look smooth
    /// while the place on the screen keeps moving 60 times a second.
    public static let mostPerSecond = 30.0

    private var drawn: PetFrame?
    private var seen = 0.0
    private var fullUntil = PetDrawGate.warmUp
    private var lastPicture = -1.0
    /// Only settled pictures can be shared. Entrances request a fresh surface every frame.
    public private(set) var canReusePicture = false

    public init() {}

    /// True when a new picture is needed. `surfaceChanged`: the picture's size or screen scale no longer fits.
    public mutating func shouldDraw(_ frame: PetFrame, dt: Double, visible: Bool, surfaceChanged: Bool) -> Bool {
        canReusePicture = false
        guard visible else { return false }
        seen += dt
        if let drawn, frame.look != drawn.look || frame.shape != drawn.shape { fullUntil = max(fullUntil, seen + Self.blend) }
        let full = seen <= fullUntil || surfaceChanged
        canReusePicture = !full && !frame.movesOnItsOwn && frame.rig.formProgress == 1
        let wanted = full || frame.movesOnItsOwn || frame.needsDraw(after: drawn)
        // Within a thirtieth of a second of the last picture, wait for the next frame (a little slack for clock jitter).
        let immediate = surfaceChanged || seen <= Self.warmUp
        let draw = wanted && (immediate || seen - lastPicture >= 1 / Self.mostPerSecond - 0.004)
        if draw { drawn = frame; lastPicture = seen }
        return draw
    }
}
