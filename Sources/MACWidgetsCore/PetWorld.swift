import CoreGraphics
import Foundation

/// A line Nimbus can stand on: the floor above the Dock, or a visible part of a window's top edge.
public struct PetSurface: Equatable, Sendable {
    public var y, minX, maxX: CGFloat
    public init(y: CGFloat, minX: CGFloat, maxX: CGFloat) { self.y = y; self.minX = minX; self.maxX = maxX }
    public var width: CGFloat { maxX - minX }
    func holds(_ x: CGFloat) -> Bool { x >= minX && x <= maxX }
}

/// The screen as Nimbus sees it, in AppKit coordinates (origin at the bottom left).
public struct PetWorld: Sendable {
    public static let narrowest: CGFloat = 40
    public let screen: CGRect
    public let surfaces: [PetSurface]

    /// `screen` is the visible frame (its bottom is the top of the Dock); `windows` are front to back.
    public init(screen: CGRect, windows: [CGRect]) {
        self.screen = screen
        var found = [PetSurface(y: screen.minY, minX: screen.minX, maxX: screen.maxX)]
        for (index, window) in windows.enumerated() {
            let y = window.maxY
            // A top at the very top of the screen leaves no room to stand.
            guard y > screen.minY, y < screen.maxY - Self.narrowest else { continue }
            var parts = [(max(window.minX, screen.minX), min(window.maxX, screen.maxX))].filter { $0.0 < $0.1 }
            for front in windows[..<index] where front.minY <= y && y <= front.maxY {
                parts = parts.flatMap { part -> [(CGFloat, CGFloat)] in
                    guard front.maxX > part.0, front.minX < part.1 else { return [part] }
                    return [(part.0, front.minX), (front.maxX, part.1)].filter { $0.0 < $0.1 }
                }
            }
            found += parts.filter { $0.1 - $0.0 >= Self.narrowest }.map { PetSurface(y: y, minX: $0.0, maxX: $0.1) }
        }
        surfaces = found
    }

    /// The highest surface at `x` that is not above `y`; the floor if nothing else.
    public func landing(x: CGFloat, below y: CGFloat) -> PetSurface {
        surfaces.filter { $0.y <= y && $0.holds(x) }.max { $0.y < $1.y } ?? surfaces[0]
    }
}

/// Where Nimbus is and how it moves: walking along a surface, falling, jumping on arcs, or floating.
public struct PetBody: Sendable {
    /// The middle of its feet.
    public var position: CGPoint
    public var velocity = CGPoint.zero
    public var support: PetSurface?
    public var floating = false

    public init(position: CGPoint) { self.position = position }

    /// Long pauses are split into short steps, so Nimbus never passes through a support.
    public mutating func step(_ dt: Double, world: PetWorld, gravity: CGFloat = 2400) {
        var left = dt
        while left > 0 {
            let h = min(left, 1.0 / 60)
            left -= h
            substep(CGFloat(h), world: world, gravity: gravity)
        }
    }

    private mutating func substep(_ h: CGFloat, world: PetWorld, gravity: CGFloat) {
        let screen = world.screen
        if floating {
            velocity.x *= exp(-0.5 * h); velocity.y *= exp(-0.5 * h)
            position.x += velocity.x * h; position.y += velocity.y * h
            if position.x < screen.minX { position.x = screen.minX; velocity.x = abs(velocity.x) }
            if position.x > screen.maxX { position.x = screen.maxX; velocity.x = -abs(velocity.x) }
            if position.y < screen.minY { position.y = screen.minY; velocity.y = abs(velocity.y) }
            if position.y > screen.maxY { position.y = screen.maxY; velocity.y = -abs(velocity.y) }
            return
        }
        if let ground = support {
            if velocity.y > 0 {
                support = nil
            } else {
                velocity.y = 0
                position.y = ground.y
                position.x = min(max(position.x + velocity.x * h, screen.minX), screen.maxX)
                if !ground.holds(position.x) { support = nil }      // Walked off the edge.
                return
            }
        }
        // Below the floor (dropped over the Dock, or the Dock grew): back up onto it.
        let floor = world.surfaces[0]
        if position.y < floor.y {
            position = CGPoint(x: min(max(position.x, screen.minX), screen.maxX), y: floor.y)
            velocity = .zero
            support = floor
            return
        }
        // Exact for constant gravity, so arcs land where they were aimed.
        let start = position, rise = velocity.y
        position.y += rise * h - gravity * h * h / 2
        velocity.y -= gravity * h
        let x = position.x + velocity.x * h
        position.x = min(max(x, screen.minX), screen.maxX)
        if position.x != x { velocity.x = 0 }
        guard velocity.y <= 0 else { return }
        let crossed = world.surfaces.filter { $0.y <= start.y + 0.001 && $0.y >= position.y }
        for ground in crossed.sorted(by: { $0.y > $1.y }) {
            // Where the path met this line within the step.
            let part = start.y == position.y ? 1 : (start.y - ground.y) / (start.y - position.y)
            let meetX = min(max(start.x + (position.x - start.x) * part, screen.minX), screen.maxX)
            guard ground.holds(meetX) else { continue }
            position = CGPoint(x: meetX, y: ground.y)
            velocity = .zero
            support = ground
            return
        }
    }

    /// The windows moved or changed: stay on the support that is still under Nimbus, ride along with it, or fall.
    public mutating func follow(_ world: PetWorld) {
        guard let old = support else { return }
        let near = world.surfaces.filter { abs($0.y - old.y) <= 30 && $0.holds(position.x) }.min { abs($0.y - old.y) < abs($1.y - old.y) }
        guard let new = near else { support = nil; return }
        if abs(new.width - old.width) <= 1 { position.x += new.minX - old.minX }
        position.y = new.y
        support = new
    }

    /// The start speed for a jump from `from` to `to` that rises `apex` points above the higher of the two.
    public static func jumpVelocity(from: CGPoint, to: CGPoint, apex: CGFloat, gravity: CGFloat) -> CGPoint {
        let peak = max(from.y, to.y) + apex
        let up = sqrt(2 * gravity * (peak - from.y)), rising = up / gravity, falling = sqrt(2 * (peak - to.y) / gravity)
        return CGPoint(x: (to.x - from.x) / (rising + falling), y: up)
    }
}
