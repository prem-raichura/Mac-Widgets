import CoreGraphics
import Foundation

/// What a Surface belongs to.
public enum SurfaceKind: Equatable, Sendable { case floor, window, widget, dock, ceiling }

/// Who a Surface or Wall belongs to, so Nimbus can ride it and notice when it goes.
public enum SurfaceOwner: Hashable, Sendable { case display(UInt32), window(Int), widget(Int), dock, none }

public enum Side: Equatable, Sendable { case left, right }

/// A flat line Nimbus can be on: a Ledge to stand on (the floor above the Dock, a Window or Widget top), or a Ceiling to hang from.
/// Two Surfaces are the same line when they lie in the same place, whoever owns them.
public struct PetSurface: Equatable, Sendable {
    public var y, minX, maxX: CGFloat
    public var kind: SurfaceKind
    public var owner: SurfaceOwner

    public init(y: CGFloat, minX: CGFloat, maxX: CGFloat, kind: SurfaceKind = .window, owner: SurfaceOwner = .none) {
        self.y = y; self.minX = minX; self.maxX = maxX; self.kind = kind; self.owner = owner
    }
    public var width: CGFloat { maxX - minX }
    func holds(_ x: CGFloat) -> Bool { x >= minX && x <= maxX }

    public static func == (a: PetSurface, b: PetSurface) -> Bool { a.y == b.y && a.minX == b.minX && a.maxX == b.maxX }
}

/// An upright edge Nimbus can cling to or climb: a Display side, or the exposed side of a Window.
public struct PetWall: Equatable, Sendable {
    public var x, minY, maxY: CGFloat
    /// Which side of its owner the Wall is.
    public var side: Side
    public var owner: SurfaceOwner

    public init(x: CGFloat, minY: CGFloat, maxY: CGFloat, side: Side, owner: SurfaceOwner) {
        self.x = x; self.minY = minY; self.maxY = maxY; self.side = side; self.owner = owner
    }
    public var height: CGFloat { maxY - minY }
}

/// The Room as Nimbus sees it, in AppKit coordinates (origin at the bottom left of the main Display).
public struct PetWorld: Sendable {
    public static let narrowest: CGFloat = 40
    /// Shorter Window sides are no Walls.
    public static let lowestWall: CGFloat = 60
    /// Widgets closer than this leave a gap to rest in.
    public static let widestGap: CGFloat = 40

    public let display: UInt32
    /// The visible frame: its bottom is the top of the Dock, its top the bottom of the menu bar.
    public let screen: CGRect
    /// The Ledges, the floor first.
    public let surfaces: [PetSurface]
    public let walls: [PetWall]
    public let ceilings: [PetSurface]
    public let spots: [PetSpot]

    public var ledges: [PetSurface] { surfaces }

    /// The Room of one Display, built from a scan (Windows and Widgets front first).
    public init(scan: DesktopScan, display id: UInt32) {
        let shown = scan.displays.first { $0.id == id } ?? scan.displays.first
        let screen = shown?.visible ?? .zero
        display = shown?.id ?? id
        self.screen = screen
        let windows = scan.visible.filter { $0.frame.intersects(screen) }
        // The floor: on the Dock when the Dock is at the bottom.
        let docked = (shown.map { $0.visible.minY > $0.frame.minY }) ?? false
        var found = [PetSurface(y: screen.minY, minX: screen.minX, maxX: screen.maxX, kind: docked ? .dock : .floor,
                                owner: docked ? .dock : .display(display))]
        for (index, window) in windows.enumerated() {
            let frame = window.frame, y = frame.maxY
            // A top at the very top of the screen leaves no room to stand.
            guard y > screen.minY, y < screen.maxY - Self.narrowest else { continue }
            let parts = Self.cut((max(frame.minX, screen.minX), min(frame.maxX, screen.maxX)), by: windows[..<index].map(\.frame),
                                 at: y, across: { ($0.minX, $0.maxX) }, along: { ($0.minY, $0.maxY) })
            let kind: SurfaceKind = window.kind == .widget ? .widget : .window
            let owner: SurfaceOwner = window.kind == .widget ? .widget(window.id) : .window(window.id)
            found += parts.filter { $0.1 - $0.0 >= Self.narrowest }.map { PetSurface(y: y, minX: $0.0, maxX: $0.1, kind: kind, owner: owner) }
        }
        surfaces = found
        // Walls: the Display's sides, and the exposed parts of Window sides.
        var walls = [PetWall(x: screen.minX, minY: screen.minY, maxY: screen.maxY, side: .left, owner: .display(display)),
                     PetWall(x: screen.maxX, minY: screen.minY, maxY: screen.maxY, side: .right, owner: .display(display))]
        for (index, window) in windows.enumerated() where window.kind == .app {
            let frame = window.frame
            for (x, side) in [(frame.minX, Side.left), (frame.maxX, Side.right)] where x > screen.minX && x < screen.maxX {
                let parts = Self.cut((max(frame.minY, screen.minY), min(frame.maxY, screen.maxY)), by: windows[..<index].map(\.frame),
                                     at: x, across: { ($0.minY, $0.maxY) }, along: { ($0.minX, $0.maxX) })
                walls += parts.filter { $0.1 - $0.0 >= Self.lowestWall }
                    .map { PetWall(x: x, minY: $0.0, maxY: $0.1, side: side, owner: .window(window.id)) }
            }
        }
        self.walls = walls
        // The Ceiling under the menu bar, split around the notch.
        var ceiling = [(screen.minX, screen.maxX)]
        if let notch = shown?.notch {
            ceiling = ceiling.flatMap { [($0.0, notch.minX), (notch.maxX, $0.1)].filter { $0.0 < $0.1 } }
        }
        let room = display
        let pieces = ceiling.map { PetSurface(y: screen.maxY, minX: $0.0, maxX: $0.1, kind: .ceiling, owner: .display(room)) }
        ceilings = pieces
        spots = Self.spots(ledges: found, walls: walls, ceilings: pieces)
    }

    /// `screen` is the visible frame (its bottom is the top of the Dock); `windows` are front to back.
    public init(screen: CGRect, windows: [CGRect]) {
        let display = DesktopScan.Display(id: 0, frame: screen, visible: screen, notch: nil)
        let list = windows.enumerated().map { DesktopScan.Window(id: $0.offset, frame: $0.element, kind: .app, order: $0.offset, onScreen: true) }
        self.init(scan: DesktopScan(displays: [display], windows: list), display: 0)
    }

    /// The highest surface at `x` that is not above `y`; the floor if nothing else.
    public func landing(x: CGFloat, below y: CGFloat) -> PetSurface {
        surfaces.filter { $0.y <= y && $0.holds(x) }.max { $0.y < $1.y } ?? surfaces[0]
    }

    /// The parts of `span` (from, to) along a line at `at` that no rectangle in `front` covers.
    private static func cut(_ span: (CGFloat, CGFloat), by front: [CGRect], at: CGFloat,
                            across: (CGRect) -> (CGFloat, CGFloat), along: (CGRect) -> (CGFloat, CGFloat)) -> [(CGFloat, CGFloat)] {
        var parts = [span].filter { $0.0 < $0.1 }
        for rect in front {
            let (from, to) = along(rect)
            guard from <= at, at <= to else { continue }
            let (low, high) = across(rect)
            parts = parts.flatMap { part -> [(CGFloat, CGFloat)] in
                guard high > part.0, low < part.1 else { return [part] }
                return [(part.0, low), (high, part.1)].filter { $0.0 < $0.1 }
            }
        }
        return parts
    }

    private static func spots(ledges: [PetSurface], walls: [PetWall], ceilings: [PetSurface]) -> [PetSpot] {
        var spots: [PetSpot] = []
        for ledge in ledges {
            for (x, side) in [(ledge.minX, Side.left), (ledge.maxX, Side.right)] {
                // Where a Wall rises above a Ledge's end is a corner; elsewhere the end is an edge to sit on, legs hanging.
                let corner = walls.contains { abs($0.x - x) < 1 && $0.minY <= ledge.y + 1 && $0.maxY > ledge.y + 1 }
                spots.append(PetSpot(point: CGPoint(x: x, y: ledge.y), kind: corner ? .corner : .edge(side), surface: ledge))
            }
        }
        let widgets = ledges.filter { $0.kind == .widget }.sorted { $0.minX < $1.minX }
        for (left, right) in zip(widgets, widgets.dropFirst()) where abs(left.y - right.y) <= 2 {
            let gap = right.minX - left.maxX
            if gap > 0, gap < widestGap { spots.append(PetSpot(point: CGPoint(x: (left.maxX + right.minX) / 2, y: left.y), kind: .gap, surface: left)) }
        }
        if let ceiling = ceilings.max(by: { $0.width < $1.width }) {
            spots.append(PetSpot(point: CGPoint(x: (ceiling.minX + ceiling.maxX) / 2, y: ceiling.y), kind: .underMenuBar, surface: ceiling))
        }
        return spots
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
