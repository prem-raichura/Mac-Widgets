import CoreGraphics
import Foundation

/// A Route carried out with the real body: it walks, jumps, steps off edges, climbs (with a small hop to reach the Wall
/// and a pull-up when it catches a Ledge instead), and walks under the Ceiling. It reports when it has arrived, or failed
/// because the Room changed under it; then the controller plans again.
public struct PetTrip: Sendable {
    public private(set) var finished: Bool
    public private(set) var failed = false

    private enum Phase { case begin, going, hopping, holding }
    private let moves: [PetMove]
    private var index = 0, phase = Phase.begin, elapsed = 0.0, celebrating = 0.0
    private var from: PetSurface?
    private let pace: CGFloat, walkAs: PetActivity

    /// A trip that has not arrived after this long has gone wrong.
    public static let longest = 60.0
    /// The small celebration on reaching a top.
    public static let celebration = 0.8

    /// `pace` is walking speed in sizes a second; `walkAs` what Nimbus shows while walking.
    /// The places still to go, from `start`: for drawing the Route.
    public func points(from start: CGPoint) -> [CGPoint] {
        guard !finished, !failed else { return [] }
        var last = start, points = [start]
        for move in moves[index...] {
            switch move {
            case .walk(let x), .traverse(let x): last = CGPoint(x: x, y: last.y)
            case .jump(let to): last = to
            case .climb(let wall, let toY): points.append(CGPoint(x: wall.x, y: last.y)); last = CGPoint(x: wall.x, y: toY)
            case .drop(let x): last = CGPoint(x: x, y: last.y)
            }
            points.append(last)
        }
        return points
    }

    public init(_ moves: [PetMove], pace: CGFloat = 1.1, walkAs: PetActivity = .explore) {
        self.moves = moves; self.pace = pace; self.walkAs = walkAs; finished = moves.isEmpty
    }

    /// One step of the trip, the body moved along; the Activity to show now.
    public mutating func step(_ body: inout PetBody, world: PetWorld, size: CGFloat, dt: Double, random: inout SeededRandom, gravity: CGFloat = 2400) -> PetActivity {
        guard !finished, !failed else { return .sit }
        // A climb takes the time it takes: each of its moves ends by itself.
        if !body.isClimbing { elapsed += dt }
        guard elapsed <= Self.longest else { failed = true; return .sit }
        if celebrating > 0 {
            celebrating -= dt
            body.step(dt, world: world, gravity: gravity, size: size)
            return .reachTop
        }
        switch moves[index] {
        case .walk(let x):
            return walk(to: x, under: false, &body, world: world, size: size, dt: dt, gravity: gravity)
        case .traverse(let x):
            return walk(to: x, under: true, &body, world: world, size: size, dt: dt, gravity: gravity)
        case .jump(let to):
            if phase == .begin {
                body.velocity = PetBody.jumpVelocity(from: body.position, to: to, apex: size * 1.2, gravity: gravity)
                phase = .going
            }
            body.step(dt, world: world, gravity: gravity, size: size)
            if body.hold == .standing {
                if abs(body.position.y - to.y) < 1 && abs(body.position.x - to.x) < size { advance() } else { failed = true }
            }
            return .jump
        case .drop(let x):
            if phase == .begin {
                from = body.support
                body.velocity.x = (x >= body.position.x ? 1 : -1) * size * 0.4
                phase = .going
            }
            body.step(dt, world: world, gravity: gravity, size: size)
            if body.hold == .standing, body.support != from { body.velocity.x = 0; advance() }
            return body.hold == .falling ? .jump : .explore
        case .climb(let wall, let toY):
            return climb(wall, toY: toY, &body, world: world, size: size, dt: dt, random: &random, gravity: gravity)
        }
    }

    private mutating func walk(to x: CGFloat, under: Bool, _ body: inout PetBody, world: PetWorld, size: CGFloat, dt: Double, gravity: CGFloat) -> PetActivity {
        let gap = x - body.position.x
        if abs(gap) <= 0.5 {
            body.position.x = x
            if under { body.traverse(0) } else { body.velocity.x = 0 }
            advance()
            return under ? .hang : walkAs
        }
        if under {
            body.traverse(gap > 0 ? 1 : -1)
            body.step(dt, world: world, gravity: gravity, size: size)
            if body.hold != .upsideDown { failed = true }
            else if (x - body.position.x) * gap <= 0 {
                // A large pet can cross the target in a single frame at 30 Hz.
                body.position.x = x
                body.traverse(0)
                advance()
            }
            return .hang
        }
        // Never past the target in one step.
        let speed = min(size * pace, abs(gap) / dt)
        body.velocity.x = gap > 0 ? speed : -speed
        body.step(dt, world: world, gravity: gravity, size: size)
        if body.hold != .standing { failed = true }
        return walkAs
    }

    private mutating func climb(_ wall: PetWall, toY: CGFloat, _ body: inout PetBody, world: PetWorld, size: CGFloat, dt: Double, random: inout SeededRandom, gravity: CGFloat) -> PetActivity {
        switch phase {
        case .begin:
            // A small hop up to the Wall's foot, then grab it.
            let up = max(0, wall.minY + size * 0.1 - body.position.y)
            body.velocity = CGPoint(x: 0, y: max(200, sqrt(2 * gravity * up)))
            phase = .hopping
            body.step(dt, world: world, gravity: gravity, size: size)
            return .jump
        case .hopping:
            body.step(dt, world: world, gravity: gravity, size: size)
            if body.hold == .falling, body.velocity.y <= 0 || body.position.y >= wall.minY {
                if body.grab(world, size: size, random: &random) {
                    if body.hold == .hanging { body.pullUp() } else { body.climb(1) }
                    phase = .holding
                }
            } else if body.hold == .standing {
                failed = true          // Back on the ground without a grip.
            }
            return .jump
        case .holding, .going:
            body.step(dt, world: world, gravity: gravity, size: size)
            switch body.hold {
            case .standing:
                celebrating = Self.celebration
                advance()
                return .reachTop
            case .upsideDown:
                advance()
                return .hang
            case .hanging:
                return .pullUp
            case .clinging:
                // A climb that stops partway: hold on there, after the move.
                if toY < wall.maxY - 1, body.position.y >= toY, body.climber.u == 0 { body.climb(0); advance(); return .wallCling }
                return body.mantle == nil ? .climb : .pullUp
            default:
                failed = true          // Lost its grip.
                return .slideDown
            }
        }
    }

    private mutating func advance() {
        index += 1
        phase = .begin
        if index == moves.count { finished = true }
    }
}
