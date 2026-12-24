import CoreGraphics
import Foundation

/// Climbing hand over hand: one hand reaches up and takes hold, then the body follows in one long pull while the feet push.
/// The body (`PetBody`) and the pose use the same beat, so a hand that holds stays where it is on the Wall.
public enum PetClimb {
    /// Seconds for one reach and pull.
    public static let beat = 0.78
    /// The share of a beat after which the free hand holds again, and the pull begins.
    public static let reached = 0.4
    /// One body unit of the drawing in sizes: the view is 1.75 sizes high and shows 3.33 units.
    public static let unit = 0.526
    /// How far one beat goes up, in body units.
    public static let reach = Double(PetBody.climbSpeed) * beat / unit
    /// How long it takes to get from the Wall onto the top.
    public static let mantleTime = 1.05
    /// That begins this far below the top (times its size), when both hands hold the edge.
    static let mantleDepth: CGFloat = 0.78
    /// Its feet are this far (times its size) below the Ceiling when it turns over: its middle stays where it is.
    static let turnDepth: CGFloat = 1.02

    /// The Wall as Nimbus sees it, in body units.
    public struct Place: Equatable, Sendable {
        /// 1 with the Wall on the right, -1 on the left.
        public var side: Double
        /// From its middle to the Wall. Smaller than 0 once its middle is past the edge.
        public var wall: Double
        /// From its feet up to the Wall's top.
        public var top: Double
        public init(side: Double, wall: Double, top: Double) { self.side = side; self.wall = wall; self.top = top }

        /// Beside this Wall.
        public init(_ wall: PetWall, from feet: CGPoint, size: CGFloat) {
            let unit = Double(size) * PetClimb.unit
            self.init(side: -Double(wall.outward), wall: Double(feet.x - wall.x) * Double(wall.outward) / unit, top: Double(wall.maxY - feet.y) / unit)
        }
    }

    static func ease(_ x: Double) -> Double { let p = min(1, max(0, x)); return p * p * (3 - 2 * p) }
    private static func bump(_ x: Double, at c: Double, _ width: Double) -> Double { exp(-pow((x - c) / width, 2)) }
    /// 0 at both ends of a…b, 1 in the middle.
    private static func arc(_ x: Double, _ a: Double, _ b: Double) -> Double { sin(.pi * min(1, max(0, (x - a) / (b - a)))) }

    /// How many reaches the body has gone up after `beats`: a small dip while the hand reaches, then the pull.
    public static func rise(_ beats: Double) -> Double {
        let n = floor(beats)
        return n + pull(beats - n)
    }

    private static func pull(_ u: Double) -> Double {
        let p = max(0, (u - reached + 0.04) / (1.04 - reached))
        return ease(1 - pow(1 - min(1, p), 1.7)) - 0.05 * pow(arc(u, 0, reached), 2)
    }

    // MARK: Poses

    /// On the way up, `beats` after it began.
    public static func pose(beats: Double, at place: Place) -> PetRig {
        let n = floor(beats), u = beats - n, up = pull(u), even = Int(n) % 2 == 0
        var r = holding(place)
        // The hand on the Wall's side moves in even beats, the other one in odd beats. Heights are from the feet.
        let highest = 1.95
        let free = highest - 2 * reach + 2 * reach * ease(u / reached) - reach * up, held = highest - reach - reach * up
        r.gripRight = min(even ? free : held, place.top); r.gripLeft = min(even ? held : free, place.top)
        let off = u < reached ? 0.2 * arc(u, 0, reached) : 0
        r.gripOffRight = even ? off : 0; r.gripOffLeft = even ? 0 : off
        // The feet follow one after the other, the one across from the free hand first.
        func foot(_ from: Double, _ to: Double) -> (Double, Double) { (0.24 + reach * (ease((u - from) / (to - from)) - up), 0.12 * arc(u, from, to)) }
        let first = foot(0.34, 0.62), second = foot(0.5, 0.82)
        (r.toeLeft, r.toeOffLeft) = even ? first : second
        (r.toeRight, r.toeOffRight) = even ? second : first
        // The shoulders swing with the reach; the body gathers itself, then stretches into the pull.
        let swing = (even ? 1.0 : -1) * arc(u, 0, 1)
        r.turn = 0.3 - 0.13 * swing
        r.tilt = -0.05 + 0.09 * swing
        r.squash = 0.09 * bump(u, at: 0.3, 0.14) - 0.12 * bump(u, at: 0.62, 0.18)
        r.lookX = 0.45; r.lookY = 0.85 - 0.45 * ease((u - 0.45) / 0.4) + 0.45 * ease((u - 0.9) / 0.1)
        r.brows = 0.3 * bump(u, at: 0.2, 0.18) - 0.4 * bump(u, at: 0.62, 0.2)
        r.mouthRound = 0.4 * bump(u, at: 0.62, 0.15)
        r.blush = 0.5
        // Now and then a proud look at the person watching.
        if Int(n) % 5 == 3 {
            let glance = pow(arc(u, 0, 1), 2)
            r.turn -= 0.24 * glance; r.lookX -= 0.5 * glance; r.lookY -= 0.7 * glance; r.blush += 0.3 * glance; r.mouthRound *= 1 - glance
        }
        return place.side < 0 ? r.mirrored : r
    }

    /// Holding on without climbing, `t` seconds long: a look around, one foot swinging.
    public static func rest(_ t: Double, at place: Place) -> PetRig {
        var r = holding(place)
        r.gripRight = min(1.72, place.top); r.gripLeft = min(1.2, place.top)
        r.toeLeft = 0.2; r.toeRight = 0.34 + 0.05 * sin(t * 2.4); r.toeOffRight = 0.12 + 0.1 * sin(t * 2.4)
        r.turn = 0.16 + 0.16 * sin(t * 0.8); r.tilt = -0.06 + 0.03 * sin(t * 1.6)
        r.squash = 0.03 * sin(t * 2.1)
        r.lookX = -0.5 * sin(t * 0.8); r.lookY = 0.15 + 0.3 * sin(t * 0.55); r.blush = 0.5
        return place.side < 0 ? r.mirrored : r
    }

    /// Over the edge: `progress` 0 with both hands on it, 1 standing on top.
    public static func mantle(_ progress: Double, at place: Place) -> PetRig {
        let m = min(1, max(0, progress)), over = arc(m, 0.12, 0.95)
        var r = holding(place)
        r.gripRight = place.top; r.gripLeft = place.top
        // The hands push down on the edge until the body is over it; the feet leave the Wall first.
        r.grip = 1 - ease((m - 0.72) / 0.2)
        r.toes = 1 - ease((m - 0.3) / 0.2)
        r.toeLeft = 0.2 + 0.25 * m; r.toeRight = 0.42 + 0.5 * m
        r.footRight = 1.2 * arc(m, 0.35, 0.9); r.legDangle = 0.35 * arc(m, 0.3, 0.75)
        r.form = m < 0.3 ? .climber : .body
        r.turn = 0.34 * (1 - ease((m - 0.35) / 0.55))
        r.tilt = -0.1 - 0.34 * pow(over, 1.5) + 0.1 * ease((m - 0.8) / 0.2)
        r.squash = 0.1 * bump(m, at: 0.08, 0.1) - 0.15 * bump(m, at: 0.45, 0.2) + 0.2 * bump(m, at: 0.97, 0.09)
        r.lookX = 0.5 * (1 - m); r.lookY = 0.55 - 0.5 * m
        r.brows = -0.45 * bump(m, at: 0.4, 0.25) + 0.3 * ease((m - 0.75) / 0.25)
        r.mouthRound = 0.45 * bump(m, at: 0.4, 0.2); r.mouthOpen = 0.5 * ease((m - 0.8) / 0.2); r.blush = 0.55 + 0.2 * m
        return place.side < 0 ? r.mirrored : r
    }

    /// Hanging by both hands from an edge `top` above its feet, `t` seconds long: the body swings, the hands stay.
    public static func hang(_ t: Double, top: Double) -> PetRig {
        var r = onEdge(top)
        r.legDangle = 0.9; r.footLeft = 0.5 + 0.5 * sin(t * 3); r.footRight = 0.5 - 0.5 * sin(t * 3)
        r.tilt = 0.08 * sin(t * 1.5); r.lookX = 0.4 * sin(t * 0.9); r.lookY = 0.3; r.blush = 0.5
        return r
    }

    /// From hanging up onto the edge: the hands hold it until the body is over it.
    public static func pullUp(_ progress: Double, top: Double) -> PetRig {
        let m = min(1, max(0, progress))
        var r = onEdge(top)
        r.grip = 1 - ease((m - 0.62) / 0.26)
        r.legDangle = 0.9 * (1 - ease((m - 0.35) / 0.4))
        r.footLeft = 0.9 * arc(m, 0.45, 0.85); r.footRight = 0.9 * arc(m, 0.6, 0.98)
        r.tilt = 0.07 * sin(m * .pi * 3) * (1 - m)
        r.squash = 0.08 * bump(m, at: 0.1, 0.09) - 0.14 * bump(m, at: 0.42, 0.18) + 0.18 * bump(m, at: 0.98, 0.07)
        r.lookY = 0.7 * (1 - ease((m - 0.4) / 0.4))
        r.brows = -0.4 * bump(m, at: 0.42, 0.22) + 0.3 * ease((m - 0.8) / 0.2)
        r.mouthRound = 0.45 * bump(m, at: 0.42, 0.18); r.blush = 0.5
        return r
    }

    /// Facing the person, with a hand on the edge at each side of the head. There is no Wall beside it (`gripWall` 0).
    private static func onEdge(_ top: Double) -> PetRig {
        var r = PetRig()
        r.grip = 1; r.gripLeft = top; r.gripRight = top; r.gripOffLeft = 0.7; r.gripOffRight = -0.74
        return r
    }

    private static func holding(_ place: Place) -> PetRig {
        var r = PetRig()
        r.grip = 1; r.toes = 1; r.gripWall = place.wall; r.form = .climber
        return r
    }

    /// How far up the body is `progress` of the way through a pull-up: a small sag first.
    static func lift(_ progress: Double) -> Double { ease((progress - 0.14) / 0.82) - 0.04 * arc(progress, 0, 0.2) }

    /// Where the feet are on the way over the edge: up first, then in.
    static func way(_ progress: Double) -> (up: Double, across: Double) { (ease(progress / 0.72), ease((progress - 0.34) / 0.66)) }
}

extension PetRig {
    /// The same pose seen in a mirror.
    var mirrored: PetRig {
        var r = self
        swap(&r.gripLeft, &r.gripRight); swap(&r.gripOffLeft, &r.gripOffRight); swap(&r.toeLeft, &r.toeRight); swap(&r.toeOffLeft, &r.toeOffRight)
        swap(&r.handLeft, &r.handRight); swap(&r.footLeft, &r.footRight); swap(&r.armLeft, &r.armRight); swap(&r.armAngleLeft, &r.armAngleRight)
        r.gripWall = -gripWall; r.turn = -turn; r.tilt = -tilt; r.lean = -lean; r.lookX = -lookX
        return r
    }
}
