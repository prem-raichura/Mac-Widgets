import CoreGraphics
import Foundation

/// A place on a Surface worth stopping at: an edge to sit on, a corner, the gap between two Widgets,
/// the Ceiling under the menu bar, or a favourite.
public struct PetSpot: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case edge(Side), corner, gap, underMenuBar, favourite, dockIcon }

    public var point: CGPoint
    public var kind: Kind
    public var surface: PetSurface

    public init(point: CGPoint, kind: Kind, surface: PetSurface) {
        self.point = point; self.kind = kind; self.surface = surface
    }
}
