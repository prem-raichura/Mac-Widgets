import CoreGraphics
import Foundation

/// What riding a moving Window did to Nimbus.
public enum RideOutcome: Equatable, Sendable { case steady, wobble(Double), lost }

/// How Nimbus is on its Support.
public enum PetHold: Equatable, Sendable {
    case standing, edgeSitting(Side), lying
    /// Hands on a Ledge, body below it.
    case hanging
    /// Against an upright Wall.
    case clinging(PetWall)
    /// Under the Ceiling, feet up.
    case upsideDown
    case floating, falling
    /// In the owner's hands (kept by the controller).
    case held
}

extension PetWall {
    /// Which way Nimbus hangs off this Wall: into the Room for a Display side, out of the Window for a Window side.
    public var outward: CGFloat {
        switch (owner, side) {
        case (.display, .left): 1
        case (.display, .right): -1
        case (_, .left): -1
        case (_, .right): 1
        }
    }
}

/// Where Nimbus is and how it moves: walking, falling and jumping on exact arcs, floating, and holding on to edges and Walls.
public struct PetBody: Sendable {
    /// Hands reach this far (times its size) to grab an edge or a Wall.
    public static let reach: CGFloat = 0.35
    /// How far beside a Wall its middle is while it holds on, times its size.
    public static let wallGap: CGFloat = 0.56
    /// The nearest it can be to a Wall and still take hold, before its reach, times its size.
    static let nearest: CGFloat = 0.3
    /// How far from the edge it stands after climbing onto a top, times its size.
    static let topInset: CGFloat = 0.3
    /// Climbing and walking under the Ceiling, times its size per second.
    public static let climbSpeed: CGFloat = 0.5, ceilingSpeed: CGFloat = 0.4
    /// Hanging, the feet are this far (times its size) below the hands.
    public static let hangDepth: CGFloat = 0.9
    /// Seconds a grip holds, picked at random each time.
    public static let grip: ClosedRange<Double> = 8...20
    public static let pullUpTime = 1.2
    /// A Support speeding up faster than this (pt/s²) throws Nimbus off; above `wobbleAt` it wobbles.
    public static let loseAt: CGFloat = 9000, wobbleAt: CGFloat = 1500

    /// The middle of its feet.
    public var position: CGPoint
    public var velocity = CGPoint.zero
    /// The Surface Nimbus is on: the Ledge it stands, sits or lies on or hangs from, or the Ceiling it walks under.
    public var support: PetSurface? {
        didSet {
            if support == nil, [.standing, .lying, .hanging, .upsideDown].contains(hold) || isEdgeSitting { hold = .falling }
            if support != nil, hold == .falling { hold = .standing }
            if support != nil { fallCap = nil; pinned = nil }      // Landed: the parachute folds away.
        }
    }
    /// The fastest Nimbus may fall, in points a second: a parachute while dropping from the Ceiling. Nil falls freely.
    public var fallCap: CGFloat?
    /// Nimbus's size at the last step: where it hangs beside a Wall that moved.
    private var lastSize: CGFloat = 88
    /// How far below its Support the feet are: hanging from a Ledge they dangle below it.
    public var depth: CGFloat { hold == .hanging ? Self.hangDepth * lastSize * CGFloat(1 - PetClimb.lift(pull ?? 0)) : 0 }
    /// How far it is through its pull-up from hanging (0–1); nil while it only hangs.
    public var pull: Double? { pullLeft.map { min(1, max(0, 1 - $0 / Self.pullUpTime)) } }
    public private(set) var hold: PetHold = .falling
    /// Seconds left before a hanging or clinging Nimbus lets go.
    public private(set) var gripLeft = 0.0

    /// How Nimbus feels: the style of its next climb. Nil climbs plainly.
    public var climbFeeling: PetFeeling?
    /// Its climb on the Wall (`PetClimb`), and how far it is over the top (0–1); nil on the Wall.
    public private(set) var climber = PetClimb.Climber()
    public private(set) var mantle: Double?
    public var isClimbing: Bool { climbing != 0 }
    /// Where the pull over the top began, below it; and how far from its place beside the Wall it took hold.
    private var mantleFrom: CGFloat = 0, slack: CGFloat = 0
    private var climbing: CGFloat = 0, crossing: CGFloat = 0, pullLeft: Double?
    /// The Support's speed, smoothed over a tenth of a second.
    private var supportVelocity = CGVector.zero

    public init(position: CGPoint) { self.position = position }

    public var floating: Bool {
        get { hold == .floating }
        set {
            if newValue { hold = .floating } else if hold == .floating { hold = support == nil ? .falling : .standing; pinned = nil }
        }
    }

    private var isEdgeSitting: Bool { if case .edgeSitting = hold { true } else { false } }

    /// Long pauses are split into short steps, so Nimbus never passes through a Surface.
    public mutating func step(_ dt: Double, world: PetWorld, gravity: CGFloat = 2400, size: CGFloat = 88) {
        lastSize = size
        var left = dt
        while left > 0 {
            let h = min(left, 1.0 / 60)
            left -= h
            substep(CGFloat(h), world: world, gravity: gravity, size: size)
        }
    }

    // MARK: Holding on

    /// Grabs a Ledge's edge or a Wall within reach while jumping or falling past it. True when it holds on.
    public mutating func grab(_ world: PetWorld, size: CGFloat, random: inout SeededRandom) -> Bool {
        lastSize = size
        guard hold == .falling || hold == .floating else { return false }
        let reach = Self.reach * size, hands = position.y + Self.hangDepth * size
        let ledge = world.surfaces.filter {
            $0.kind != .floor && $0.kind != .dock && abs($0.y - hands) <= reach && position.x >= $0.minX - reach && position.x <= $0.maxX + reach
        }.min { abs($0.y - hands) < abs($1.y - hands) }
        if let ledge {
            support = ledge
            hold = .hanging
            position = CGPoint(x: min(max(position.x, ledge.minX), ledge.maxX), y: ledge.y - Self.hangDepth * size)
        } else if let wall = world.walls.filter({
            // From close against it to an arm's length away; it then eases to its place beside the Wall.
            let away = (position.x - $0.x) * $0.outward
            return away >= size * Self.nearest - reach && away <= size * Self.wallGap + reach && position.y >= $0.minY && position.y <= $0.maxY
        }).min(by: {
            // The Wall it is already beside, not another Window's side that happens to be nearer.
            abs($0.x + $0.outward * size * Self.wallGap - position.x) < abs($1.x + $1.outward * size * Self.wallGap - position.x)
        }) {
            support = nil
            hold = .clinging(wall)
            slack = position.x - (wall.x + wall.outward * size * Self.wallGap)
        } else {
            return false
        }
        velocity = .zero
        gripLeft = Double.random(in: Self.grip, using: &random)
        climbing = 0; crossing = 0; pullLeft = nil; mantle = nil
        // Not the way it climbed last time.
        if case .clinging = hold { climber = PetClimb.Climber(feeling: climbFeeling, after: climber, seed: gripLeft.bitPattern) }
        return true
    }

    /// Up (1), down (-1) or still (0) along the Wall it clings to.
    public mutating func climb(_ direction: Int) {
        climbing = CGFloat(direction.signum())
        if climbing <= 0 { climber.stop() }
    }

    /// Right (1), left (-1) or still (0) under the Ceiling.
    public mutating func traverse(_ direction: Int) { crossing = CGFloat(direction.signum()) }

    /// From hanging, up onto the Ledge it holds.
    public mutating func pullUp() { if hold == .hanging { pullLeft = Self.pullUpTime } }

    /// Back on its feet after sitting on an edge or lying down.
    public mutating func standUp() { if support != nil, isEdgeSitting || hold == .lying { hold = .standing } }

    /// Lets go of whatever it holds (picked up by the owner): from here it falls.
    /// Where the owner put Nimbus down in the air: it hovers there until picked up again.
    public private(set) var pinned: CGPoint?

    /// Back under a Ceiling, holding on with a fresh grip (waking where it was).
    public mutating func hang(from ceiling: PetSurface) {
        support = ceiling
        hold = .upsideDown
        position = CGPoint(x: min(max(position.x, ceiling.minX), ceiling.maxX), y: ceiling.y)
        velocity = .zero
        gripLeft = (Self.grip.lowerBound + Self.grip.upperBound) / 2
    }

    /// Put down in the air: hover right here.
    public mutating func hover(at point: CGPoint) {
        support = nil
        hold = .floating
        velocity = .zero
        position = point
        pinned = point
    }

    /// Clinging to the side of a Window that moved by `delta`: along with it.
    public mutating func wallMoved(by delta: CGVector) {
        guard case .clinging(var wall) = hold else { return }
        wall.x += delta.dx; wall.minY += delta.dy; wall.maxY += delta.dy
        hold = .clinging(wall)
        position.y += delta.dy          // Across, the clinging step keeps it beside the wall anyway.
    }

    public mutating func letGo() {
        // Hovering where it was put, letting go means coming down; floating on its own, it floats on.
        if hold != .floating || pinned != nil { support = nil; hold = .falling }
        pinned = nil
        climbing = 0; crossing = 0; pullLeft = nil; mantle = nil
    }

    /// Sits at the end of its Ledge with its legs hanging over. Only near an end.
    public mutating func sitAtEdge(size: CGFloat) -> Bool {
        guard hold == .standing, let ledge = support else { return false }
        let reach = Self.reach * size
        if position.x - ledge.minX <= reach { hold = .edgeSitting(.left) } else if ledge.maxX - position.x <= reach { hold = .edgeSitting(.right) } else { return false }
        velocity = .zero
        return true
    }

    // MARK: Moving

    private mutating func substep(_ h: CGFloat, world: PetWorld, gravity: CGFloat, size: CGFloat) {
        let screen = world.screen
        switch hold {
        case .held:
            return
        case .floating:
            if let pin = pinned { position = pin; velocity = .zero; return }
            velocity.x *= exp(-0.5 * h); velocity.y *= exp(-0.5 * h)
            position.x += velocity.x * h; position.y += velocity.y * h
            if position.x < screen.minX { position.x = screen.minX; velocity.x = abs(velocity.x) }
            if position.x > screen.maxX { position.x = screen.maxX; velocity.x = -abs(velocity.x) }
            if position.y < screen.minY { position.y = screen.minY; velocity.y = abs(velocity.y) }
            if position.y > screen.maxY { position.y = screen.maxY; velocity.y = -abs(velocity.y) }
            return
        case .hanging:
            guard let ledge = support else { hold = .falling; return }
            gripLeft -= Double(h)
            if let pull = pullLeft {
                let left = pull - Double(h), inset = min(size * 0.3, ledge.width / 2)
                let x = min(max(position.x, ledge.minX + inset), ledge.maxX - inset)
                // Rises to the edge, and moves in over it on the way.
                position.x += (x - position.x) * min(1, h / CGFloat(max(left, 0.001)) * 1.5)
                pullLeft = max(0, left)
                position.y = ledge.y - depth
                if left <= 0 {
                    pullLeft = nil
                    position = CGPoint(x: x, y: ledge.y)
                    hold = .standing
                }
                return
            }
            if gripLeft <= 0 { support = nil; velocity = .zero }    // Lets go.
            return
        case .clinging(let wall):
            // Holding still tires the grip; climbing renews it.
            if let done = mantle {
                let now = done + Double(h) / climber.finish.length
                mantle = now
                placeOverTop(of: wall, size: size)
                if now >= 1 { reachTop(of: wall, world: world, size: size) }
                return
            }
            if climbing == 0 { gripLeft -= Double(h) }
            if gripLeft <= 0 { hold = .falling; velocity = .zero; return }     // Slides off.
            slack *= exp(-h / 0.07)
            position.x = wall.x + wall.outward * size * Self.wallGap + slack
            if climbing < 0 {
                position.y = max(position.y - Self.climbSpeed * size * h, wall.minY)
                if position.y <= wall.minY + 0.5 { reachBottom(of: wall, world: world) }
            } else if climbing > 0 {
                let unit = size * CGFloat(PetClimb.unit), below = wall.maxY - position.y
                if isDisplaySide(wall) {
                    if below <= size * PetClimb.turnDepth { reachTop(of: wall, world: world, size: size); return }
                } else if climber.u == 0, below <= size * PetClimb.mantleDepth {
                    // Between two moves, with the edge in reach of both hands.
                    if topLedge(of: wall, world: world, size: size) == nil { reachTop(of: wall, world: world, size: size) } else { mantle = 0; mantleFrom = below }
                    return
                }
                position.y = min(max(position.y + CGFloat(climber.step(Double(h), room: Double(below / unit))) * unit, wall.minY), wall.maxY)
            }
            return
        case .upsideDown:
            guard let ceiling = support else { hold = .falling; return }
            if crossing == 0 { gripLeft -= Double(h) }
            if gripLeft <= 0 { support = nil; velocity = .zero; return }      // Drops.
            position.x = min(max(position.x + crossing * Self.ceilingSpeed * size * h, ceiling.minX), ceiling.maxX)
            position.y = ceiling.y
            return
        case .standing, .edgeSitting, .lying:
            if let ground = support {
                if velocity.y > 0 {
                    support = nil
                } else {
                    velocity.y = 0
                    position.y = ground.y
                    if hold != .standing { velocity.x = 0 }
                    position.x = min(max(position.x + velocity.x * h, screen.minX), screen.maxX)
                    if !ground.holds(position.x) { support = nil }      // Walked off the edge.
                    return
                }
            }
        case .falling:
            break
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
        if let cap = fallCap, velocity.y < -cap {
            velocity.y = -cap
            position.y = max(position.y, start.y - cap * h)
        }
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

    /// At the top of a Window's side: up onto its top. At the top of a Display's side: under the Ceiling.
    private mutating func reachTop(of wall: PetWall, world: PetWorld, size: CGFloat) {
        mantle = nil
        if case .display = wall.owner, let ceiling = world.ceilings.first(where: { $0.holds(position.x) }) ?? world.ceilings.first {
            support = ceiling
            hold = .upsideDown
            gripLeft = (Self.grip.lowerBound + Self.grip.upperBound) / 2     // A fresh grip up there.
            position = CGPoint(x: min(max(position.x, ceiling.minX), ceiling.maxX), y: ceiling.y)
        } else if let top = topLedge(of: wall, world: world, size: size) {
            support = top
            hold = .standing
            position = CGPoint(x: insideTop(of: wall, size: size), y: top.y)
        } else {
            // No top to stand on (a Window in front covers it, or it moved): let go rather than climb on the spot.
            hold = .falling
            velocity = .zero
            climbing = 0
        }
    }

    private func isDisplaySide(_ wall: PetWall) -> Bool { if case .display = wall.owner { true } else { false } }
    /// Where it stands after the pull over the top.
    private func insideTop(of wall: PetWall, size: CGFloat) -> CGFloat { wall.x - wall.outward * size * Self.topInset }
    private func topLedge(of wall: PetWall, world: PetWorld, size: CGFloat) -> PetSurface? {
        world.surfaces.first { $0.owner == wall.owner && abs($0.y - wall.maxY) < 2 && $0.holds(insideTop(of: wall, size: size)) }
    }

    /// Up first, then in over the edge.
    private mutating func placeOverTop(of wall: PetWall, size: CGFloat) {
        let way = PetClimb.way(mantle ?? 0, climber.finish), beside = wall.x + wall.outward * size * Self.wallGap
        position = CGPoint(x: beside + (insideTop(of: wall, size: size) - beside) * way.across, y: wall.maxY - mantleFrom * (1 - way.up) + size * way.hop)
    }

    /// At the bottom of a Wall: onto the Ledge there, or down.
    private mutating func reachBottom(of wall: PetWall, world: PetWorld) {
        if let ground = world.surfaces.first(where: { abs($0.y - wall.minY) < 2 && $0.holds(position.x) }) {
            support = ground
            hold = .standing
            position.y = ground.y
        } else {
            hold = .falling
        }
    }

    // MARK: The World changes

    /// The Support moved by `delta` in `dt`: Nimbus moves with it, wobbles when it speeds up fast, and is thrown off by a jerk
    /// or a jump of more than twice its size. The speed-up is measured on the speed smoothed over 0.1 s:
    /// window positions arrive once a frame, and the start of a normal drag must not count as a jerk.
    public mutating func ride(by delta: CGVector, dt: Double, size: CGFloat) -> RideOutcome {
        guard let old = support, dt > 0 else { return .steady }
        let speed = CGVector(dx: delta.dx / dt, dy: delta.dy / dt)
        let k = 1 - exp(-dt / 0.1)
        let smoothed = CGVector(dx: supportVelocity.dx + (speed.dx - supportVelocity.dx) * k, dy: supportVelocity.dy + (speed.dy - supportVelocity.dy) * k)
        let speedUp = hypot(smoothed.dx - supportVelocity.dx, smoothed.dy - supportVelocity.dy) / dt
        supportVelocity = smoothed
        if hypot(delta.dx, delta.dy) > 2 * size || speedUp > Self.loseAt {
            support = nil
            supportVelocity = .zero
            velocity = CGPoint(x: speed.dx * 0.5, y: max(0, speed.dy) * 0.5)     // Thrown off with some of the Window's speed.
            return .lost
        }
        position.x += delta.dx; position.y += delta.dy
        var moved = old
        moved.y += delta.dy; moved.minX += delta.dx; moved.maxX += delta.dx
        support = moved
        return speedUp > Self.wobbleAt ? .wobble(min(1, Double(speedUp / Self.loseAt))) : .steady
    }

    /// The Support changed size: Nimbus keeps its place from the left edge, and is pushed only at the ends. No jumps.
    public mutating func supportResized(to new: PetSurface) {
        guard let old = support else { support = new; return }
        position.x = min(max(position.x + new.minX - old.minX, new.minX), new.maxX)
        position.y = new.y - depth
        support = new
    }


    /// The windows moved or changed: stay on the support that is still under Nimbus, ride along with it, or fall.
    public mutating func follow(_ world: PetWorld) {
        // Clinging: the same side of the same Window, where it is now; gone, nothing to hold.
        if case .clinging(let wall) = hold {
            let same = world.walls.filter { $0.owner == wall.owner && $0.side == wall.side && $0.minY - 1 <= position.y && position.y <= $0.maxY + 1 }
            if let new = same.min(by: { abs($0.x - wall.x) < abs($1.x - wall.x) }) {
                hold = .clinging(new)
                if mantle != nil { placeOverTop(of: new, size: lastSize) } else {
                    position.x = new.x + new.outward * lastSize * Self.wallGap + slack
                    position.y = min(max(position.y, new.minY), new.maxY)
                }
            } else {
                hold = .falling; velocity = .zero; climbing = 0; mantle = nil
            }
            return
        }
        guard let old = support else { return }
        // Under the Ceiling, the new one is found among the Ceilings.
        let pool = hold == .upsideDown ? world.ceilings : world.surfaces
        let near = pool.filter { abs($0.y - old.y) <= 30 && $0.holds(position.x) }.min { abs($0.y - old.y) < abs($1.y - old.y) }
        guard let new = near else { support = nil; return }
        if abs(new.width - old.width) <= 1 { position.x += new.minX - old.minX }
        position.y = new.y - depth
        support = new
    }

    /// The start speed for a jump from `from` to `to` that rises `apex` points above the higher of the two.
    public static func jumpVelocity(from: CGPoint, to: CGPoint, apex: CGFloat, gravity: CGFloat) -> CGPoint {
        let peak = max(from.y, to.y) + apex
        let up = sqrt(2 * gravity * (peak - from.y)), rising = up / gravity, falling = sqrt(2 * (peak - to.y) / gravity)
        return CGPoint(x: (to.x - from.x) / (rising + falling), y: up)
    }
}
