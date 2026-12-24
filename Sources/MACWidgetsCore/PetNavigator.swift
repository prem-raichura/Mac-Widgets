import CoreGraphics
import Foundation

/// One step of a Route.
public enum PetMove: Equatable, Sendable {
    case walk(toX: CGFloat)
    case jump(to: CGPoint)
    case climb(PetWall, toY: CGFloat)
    /// Steps off a Ledge's end at this x and falls.
    case drop(atX: CGFloat)
    /// Along the Ceiling, upside down.
    case traverse(toX: CGFloat)
}

/// What each kind of move costs; a Personality changes them.
public struct RouteCosts: Equatable, Sendable {
    public var walk, jump, climb, drop: CGFloat
    public init(walk: CGFloat, jump: CGFloat, climb: CGFloat, drop: CGFloat) {
        self.walk = walk; self.jump = jump; self.climb = climb; self.drop = drop
    }
    public static let standard = RouteCosts(walk: 1, jump: 40, climb: 60, drop: 20)
    /// An Explorer likes climbing; a Calm Nimbus avoids it.
    public static let explorer = RouteCosts(walk: 1, jump: 40, climb: 10, drop: 20)
    public static let calm = RouteCosts(walk: 1, jump: 40, climb: 300, drop: 20)
}

/// Finds the cheapest Route through the Room: Ledges and Ceiling pieces are the stops,
/// jumps, drops and climbs join them, and walking along one costs its length.
public struct PetNavigator: Sendable {
    /// How high a jump reaches (times its size): the apex plus the hands.
    public static let jumpRise: CGFloat = 1.55
    /// How far a jump reaches sideways (times its size).
    public static let jumpAcross: CGFloat = 6

    private struct Link { var from: Int, to: Int, depart: CGFloat, arrive: CGPoint, move: PetMove, cost: CGFloat }

    private let stops: [PetSurface]
    private let links: [Link]
    private let costs: RouteCosts

    public init(world: PetWorld, size: CGFloat, costs: RouteCosts = .standard) {
        self.costs = costs
        let ledges = world.surfaces, stops = world.surfaces + world.ceilings
        self.stops = stops
        var links: [Link] = []
        let rise = Self.jumpRise * size, across = Self.jumpAcross * size, step = size * 0.3
        for (a, from) in ledges.enumerated() {
            for (b, to) in ledges.enumerated() where a != b {
                // A jump: up to `rise` higher, at most `across` to the side.
                let gap = max(from.minX, to.minX) - min(from.maxX, to.maxX)
                // Where the Ledges overlap, only upward: a jump down there would go straight up and land back where it began.
                if to.y - from.y <= rise, gap > 0 || to.y > from.y, gap <= across {
                    let depart: CGFloat, land: CGFloat
                    if gap <= 0 { depart = (max(from.minX, to.minX) + min(from.maxX, to.maxX)) / 2; land = depart }
                    // Aimed a little inside the far Ledge, so a jump never lands just past its end.
                    else if to.minX >= from.maxX { depart = from.maxX; land = to.minX + min(step, to.width / 2) }
                    else { depart = from.minX; land = to.maxX - min(step, to.width / 2) }
                    links.append(Link(from: a, to: b, depart: depart, arrive: CGPoint(x: land, y: to.y), move: .jump(to: CGPoint(x: land, y: to.y)), cost: costs.jump))
                }
            }
            // A drop off each end onto the highest Ledge below.
            for (end, x) in [(from.minX, from.minX - step), (from.maxX, from.maxX + step)] {
                if let (b, below) = ledges.enumerated().filter({ $0.element.y < from.y && $0.element.holds(x) }).max(by: { $0.element.y < $1.element.y }) {
                    links.append(Link(from: a, to: b, depart: end, arrive: CGPoint(x: x, y: below.y), move: .drop(atX: x), cost: costs.drop))
                }
            }
        }
        // Climbs: from a Ledge that reaches a Wall's foot, up to the Window's top or, for a Display side, the Ceiling.
        for wall in world.walls {
            let foot = wall.x + wall.outward * PetBody.wallGap * size, inside = wall.x - wall.outward * PetBody.topInset * size
            let top: Int?
            if case .display = wall.owner {
                top = world.ceilings.firstIndex { $0.holds(foot) }.map { ledges.count + $0 }
            } else {
                top = ledges.firstIndex { $0.owner == wall.owner && abs($0.y - wall.maxY) < 2 && $0.holds(inside) }
            }
            guard let top else { continue }
            let arriveX: CGFloat = top >= ledges.count ? foot : inside
            for (a, from) in ledges.enumerated() where from.holds(foot) && wall.minY <= from.y + rise && wall.maxY > from.y && a != top {
                links.append(Link(from: a, to: top, depart: foot, arrive: CGPoint(x: arriveX, y: stops[top].y),
                                  move: .climb(wall, toY: wall.maxY), cost: costs.climb))
            }
        }
        self.links = links
    }

    /// The cheapest Route from where Nimbus stands to a Spot, or nil when it cannot get there (or is not standing).
    public func route(from start: CGPoint, hold: PetHold, to spot: PetSpot) -> [PetMove]? {
        guard [.standing, .lying].contains(hold) || { if case .edgeSitting = hold { true } else { false } }(),
              let first = stops.firstIndex(where: { $0.kind != .ceiling && $0.y == start.y && $0.holds(start.x) }),
              let goal = stops.firstIndex(where: { $0 == spot.surface && ($0.kind == .ceiling) == (spot.surface.kind == .ceiling) })
        else { return nil }
        // Cheapest-first search; a state is a stop and the x Nimbus arrives at.
        struct State { var stop: Int; var x: CGFloat; var cost: CGFloat; var path: [Int] }
        var open = [State(stop: first, x: start.x, cost: 0, path: [])]
        var settled: [String: CGFloat] = [:]
        var best: (cost: CGFloat, state: State)?
        while let index = open.indices.min(by: { open[$0].cost < open[$1].cost }) {
            let state = open.remove(at: index)
            if let best, state.cost >= best.cost { break }
            let key = "\(state.stop):\(Int(state.x.rounded()))"
            if let seen = settled[key], seen <= state.cost { continue }
            settled[key] = state.cost
            if state.stop == goal {
                let total = state.cost + abs(spot.point.x - state.x) * costs.walk
                if best == nil || total < best!.cost { best = (total, state) }
            }
            for (number, link) in links.enumerated() where link.from == state.stop {
                // Sideways travel costs walking, also when it happens in the air: a detour never beats walking.
                let cost = state.cost + (abs(link.depart - state.x) + abs(link.arrive.x - link.depart)) * costs.walk + link.cost
                open.append(State(stop: link.to, x: link.arrive.x, cost: cost, path: state.path + [number]))
            }
        }
        guard let best else { return nil }
        var moves: [PetMove] = []
        var x = start.x, stop = first
        func go(to target: CGFloat) {
            guard abs(target - x) > 0.5 else { return }
            moves.append(stops[stop].kind == .ceiling ? .traverse(toX: target) : .walk(toX: target))
        }
        for number in best.state.path {
            let link = links[number]
            go(to: link.depart)
            moves.append(link.move)
            x = link.arrive.x; stop = link.to
        }
        go(to: spot.point.x)
        return moves
    }
}
