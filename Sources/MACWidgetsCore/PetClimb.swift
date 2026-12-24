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
    /// The way over the top begins this far below it (times its size) at most, when both hands reach the edge.
    static let mantleDepth: CGFloat = 0.95
    /// A leap covers more, at the same pace.
    static let leapTime = 1.0, leapReach = Double(PetBody.climbSpeed) * leapTime / unit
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

    /// How much of one reach the body has gone up at `u` (0–1): a small dip while the hand reaches, then the pull.
    private static func pull(_ u: Double) -> Double {
        let p = max(0, (u - reached + 0.04) / (1.04 - reached))
        return ease(1 - pow(1 - min(1, p), 1.7)) - 0.05 * pow(arc(u, 0, reached), 2)
    }

    /// How far the body has gone up at `u` of this move, in body units.
    static func lift(_ move: Move, _ u: Double) -> Double {
        switch move {
        case .reach: reach * pull(u)
        case .doze: reach * pull(awake(u))
        case .leap: leapReach * (ease((u - 0.3) / 0.36) + 0.06 * pow(arc(u, 0.58, 0.98), 2)) - 0.12 * pow(arc(u, 0, 0.36), 2)
        case .wave: -0.03 * pow(arc(u, 0, 1), 2)
        case .slip: -0.36 * (ease((u - 0.1) / 0.16) - ease((u - 0.6) / 0.34))
        case .breather: -0.06 * pow(arc(u, 0, 1), 2)
        }
    }

    /// Half asleep, each reach starts late.
    private static func awake(_ u: Double) -> Double { max(0, (u - 0.32) / 0.68) }

    // MARK: Poses

    /// On the way up. Built with the Wall on the right.
    public static func pose(_ climber: Climber, at place: Place) -> PetRig {
        let u = climber.u, near = (climber.rightNext == (place.side > 0))
        var r: PetRig
        switch climber.move {
        case .reach: r = reaching(u, near: near, glance: climber.count % 5 == 3, at: place)
        case .doze: r = dozing(u, near: near, yawns: climber.count % 3 == 1, at: place)
        case .leap: r = leaping(u, at: place)
        case .wave: r = waving(u, near: near, leaping: climber.style == .leaping, at: place)
        case .slip: r = slipping(u, near: near, leaping: climber.style == .leaping, at: place)
        case .breather: r = breathing(u, near: near, leaping: climber.style == .leaping, at: place)
        }
        return place.side < 0 ? r.mirrored : r
    }

    /// Where hands and feet are between two moves. `near`: the hand on the Wall's side goes next, so it is the lower one.
    private static let highest = 1.95, footing = 0.24
    private static func hands(near: Bool, leaping: Bool) -> (near: Double, far: Double) {
        if leaping { return (1.3, 1.12) }
        let low = highest - 2 * reach, high = highest - reach
        return near ? (low, high) : (high, low)
    }

    private static func between(near: Bool, leaping: Bool, lifted: Double, at place: Place) -> PetRig {
        var r = holding(place)
        let at = hands(near: near, leaping: leaping)
        r.gripRight = min(at.near - lifted, place.top); r.gripLeft = min(at.far - lifted, place.top)
        r.toeLeft = footing - lifted; r.toeRight = footing - lifted
        r.turn = 0.3; r.tilt = -0.05; r.lookX = 0.45; r.lookY = 0.85; r.blush = 0.5
        return r
    }

    private static func reaching(_ u: Double, near: Bool, glance looks: Bool, at place: Place) -> PetRig {
        let up = pull(u)
        var r = between(near: near, leaping: false, lifted: reach * up, at: place)
        let free = highest - 2 * reach + 2 * reach * ease(u / reached) - reach * up, off = u < reached ? 0.2 * arc(u, 0, reached) : 0
        if near { r.gripRight = min(free, place.top); r.gripOffRight = off } else { r.gripLeft = min(free, place.top); r.gripOffLeft = off }
        // The feet follow one after the other, the one across from the free hand first.
        func foot(_ from: Double, _ to: Double) -> (Double, Double) { (footing + reach * (ease((u - from) / (to - from)) - up), 0.12 * arc(u, from, to)) }
        let first = foot(0.34, 0.62), second = foot(0.5, 0.82)
        (r.toeLeft, r.toeOffLeft) = near ? first : second
        (r.toeRight, r.toeOffRight) = near ? second : first
        // The shoulders swing with the reach; the body gathers itself, stretches into the pull and settles.
        let swing = (near ? 1.0 : -1) * arc(u, 0, 1)
        r.turn = 0.3 - 0.13 * swing
        r.tilt = -0.05 + 0.09 * swing + settle(u, from: 0.62) * 0.05
        r.squash = 0.09 * bump(u, at: 0.3, 0.14) - 0.12 * bump(u, at: 0.62, 0.18) + settle(u, from: 0.7) * 0.05
        r.lookY = 0.85 - 0.45 * ease((u - 0.45) / 0.4) + 0.45 * ease((u - 0.9) / 0.1)
        r.brows = 0.3 * bump(u, at: 0.2, 0.18) - 0.4 * bump(u, at: 0.62, 0.2)
        r.mouthRound = 0.4 * bump(u, at: 0.62, 0.15)
        let landed = puff(u, from: reached, for: 0.5)
        if near { r.puffRight = landed } else { r.puffLeft = landed }
        // Now and then a proud look at the person watching.
        if looks {
            let glance = pow(arc(u, 0, 1), 2)
            r.turn -= 0.24 * glance; r.lookX -= 0.5 * glance; r.lookY -= 0.7 * glance; r.blush += 0.3 * glance; r.mouthRound *= 1 - glance
        }
        return r
    }

    /// Heavy eyes, late hands, now and then a yawn.
    private static func dozing(_ u: Double, near: Bool, yawns: Bool, at place: Place) -> PetRig {
        var r = reaching(awake(u), near: near, glance: false, at: place)
        let nod = pow(arc(u, 0, 0.4), 2)
        r.eyeOpen = 0.5 - 0.3 * nod
        r.lookY = 0.1 + 0.4 * arc(u, 0.3, 0.8); r.lookX *= 0.6
        r.tilt -= 0.09 * nod; r.squash += 0.06 * nod
        r.brows = -0.25; r.mouthRound *= 0.4; r.blush = 0.35
        if yawns { r.mouthOpen = 0.9 * nod; r.eyeOpen = 0.5 - 0.48 * nod; r.mouthRound = 0; r.brows = 0.3 * nod - 0.2 }
        return r
    }

    /// Crouches, springs off the Wall and catches the next hold with both hands.
    private static func leaping(_ u: Double, at place: Place) -> PetRig {
        let up = lift(.leap, u), flight = arc(u, 0.34, 0.64)
        var r = between(near: true, leaping: true, lifted: up, at: place)
        let gone = leapReach * ease((u - 0.34) / 0.28), off = u < 0.64 ? 0.24 * flight : 0
        r.gripRight = min(r.gripRight + gone + 0.12 * flight, place.top); r.gripLeft = min(r.gripLeft + gone + 0.2 * flight, place.top)
        r.gripOffRight = off; r.gripOffLeft = off
        func foot(_ from: Double, _ to: Double) -> (Double, Double) { (footing - up + leapReach * ease((u - from) / (to - from)), 0.22 * arc(u, from - 0.04, to)) }
        (r.toeLeft, r.toeOffLeft) = foot(0.42, 0.78); (r.toeRight, r.toeOffRight) = foot(0.48, 0.86)
        r.squash = 0.16 * bump(u, at: 0.2, 0.1) - 0.2 * bump(u, at: 0.43, 0.1) + 0.09 * bump(u, at: 0.7, 0.06)
        r.tilt = -0.05 + 0.1 * flight + settle(u, from: 0.64) * 0.16
        r.turn = 0.3 - 0.16 * flight
        r.brows = -0.35 * bump(u, at: 0.2, 0.12) + 0.6 * bump(u, at: 0.5, 0.14)
        r.mouthOpen = 0.75 * bump(u, at: 0.52, 0.13)
        r.blush = 0.65
        r.puffRight = puff(u, from: 0.64, for: 0.34); r.puffLeft = r.puffRight
        return r
    }

    /// Lets one hand go and waves at the person.
    private static func waving(_ u: Double, near: Bool, leaping: Bool, at place: Place) -> PetRig {
        var r = between(near: near, leaping: leaping, lifted: lift(.wave, u), at: place)
        let away = ease(u / 0.24) * (1 - ease((u - 0.76) / 0.24)), beat = sin(u * 2 * .pi * 3.5)
        if near {
            r.gripRight += (1.72 - r.gripRight) * away; r.gripOffRight = away * (0.3 + 0.12 * beat)
        } else {
            r.gripLeft += (1.85 - r.gripLeft) * away; r.gripOffLeft = away * (place.wall + 0.98 + 0.17 * beat)
        }
        r.turn = 0.3 - 0.36 * away; r.tilt = -0.05 + away * (0.05 + 0.03 * beat)
        r.lookX = 0.45 * (1 - away); r.lookY = 0.85 * (1 - away)
        r.mouthOpen = 0.6 * away; r.brows = 0.45 * away; r.blush = 0.5 + 0.35 * away
        return r
    }

    /// A hand slips: it drops, swings on the other hand with wide eyes, and catches itself.
    private static func slipping(_ u: Double, near: Bool, leaping: Bool, at place: Place) -> PetRig {
        let lifted = lift(.slip, u)
        var r = between(near: near, leaping: leaping, lifted: lifted, at: place)
        let loose = ease((u - 0.06) / 0.1) * (1 - ease((u - 0.64) / 0.28)), kick = sin(u * 34)
        if near {
            r.gripRight = min(r.gripRight + loose * (0.55 + 0.1 * kick), 1.8); r.gripOffRight = loose * 0.32
        } else {
            r.gripLeft = min(r.gripLeft + loose * (0.45 + 0.1 * kick), 1.6); r.gripOffLeft = loose * (place.wall + 0.85)
        }
        // The feet lose the Wall and paddle below the body.
        r.toeLeft += (0.02 + 0.08 * kick - r.toeLeft) * loose; r.toeRight += (0.02 - 0.08 * kick - r.toeRight) * loose
        r.toeOffLeft = loose * (0.62 + 0.08 * kick); r.toeOffRight = loose * (0.36 - 0.08 * kick)
        r.tilt = -0.05 + loose * (0.16 + 0.13 * sin((u - 0.1) * 13))
        r.turn = 0.3 - 0.2 * loose
        r.squash = -0.16 * bump(u, at: 0.22, 0.07) + 0.1 * bump(u, at: 0.4, 0.06) + 0.08 * bump(u, at: 0.93, 0.05)
        r.lookY = 0.85 - 1.6 * bump(u, at: 0.36, 0.13); r.lookX = 0.45 - 0.55 * loose
        r.brows = 0.95 * loose; r.mouthRound = 0.85 * loose
        // Caught: a sheepish smile.
        r.blush = 0.5 + 0.5 * ease((u - 0.6) / 0.2)
        return r
    }

    /// Leans on the Wall with closed eyes and gets its breath back.
    private static func breathing(_ u: Double, near: Bool, leaping: Bool, at place: Place) -> PetRig {
        var r = between(near: near, leaping: leaping, lifted: lift(.breather, u), at: place)
        let calm = ease(u / 0.2) * (1 - ease((u - 0.82) / 0.18)), breath = sin(u * 2 * .pi * 2 - .pi / 2)
        r.eyeOpen = 1 - 0.95 * calm
        r.tilt = -0.05 - 0.09 * calm; r.turn = 0.3 - 0.14 * calm
        r.squash = calm * (0.04 - 0.06 * breath)
        r.lookY = 0.85 * (1 - calm); r.brows = 0.35 * calm
        r.mouthRound = 0.55 * calm * max(0, -breath); r.blush = 0.5 + 0.3 * calm
        return r
    }

    /// The soft body rings on after a pull or a catch; still again at the end of the move.
    private static func settle(_ u: Double, from start: Double) -> Double {
        u < start ? 0 : exp(-(u - start) * 7) * sin((u - start) * 22) * (1 - ease((u - 0.86) / 0.14))
    }

    /// How far a little cloud puff has spread since the hand landed: 0 none, then just above 0 up to 1.
    private static func puff(_ u: Double, from start: Double, for length: Double) -> Double {
        u <= start || u >= start + length ? 0 : (u - start) / length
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
    public static func mantle(_ progress: Double, _ finish: Finish = .swing, at place: Place) -> PetRig {
        let m = min(1, max(0, progress))
        var r = holding(place)
        r.gripRight = place.top; r.gripLeft = place.top
        r.toeLeft = 0.2 + 0.25 * m; r.toeRight = 0.42 + 0.5 * m
        switch finish {
        case .swing: swinging(m, &r)
        case .flip: flipping(m, &r)
        case .flop: flopping(m, &r)
        }
        return place.side < 0 ? r.mirrored : r
    }

    private static func swinging(_ m: Double, _ r: inout PetRig) {
        let over = arc(m, 0.12, 0.95)
        // The hands push down on the edge until the body is over it; the feet leave the Wall first.
        r.grip = 1 - ease((m - 0.72) / 0.2); r.toes = 1 - ease((m - 0.3) / 0.2)
        r.footRight = 1.2 * arc(m, 0.35, 0.9); r.legDangle = 0.35 * arc(m, 0.3, 0.75)
        r.form = m < 0.3 ? .climber : .body
        r.turn = 0.34 * (1 - ease((m - 0.35) / 0.55))
        r.tilt = -0.1 - 0.34 * pow(over, 1.5) + 0.1 * ease((m - 0.8) / 0.2)
        r.squash = 0.1 * bump(m, at: 0.08, 0.1) - 0.15 * bump(m, at: 0.45, 0.2) + 0.2 * bump(m, at: 0.97, 0.09)
        r.lookX = 0.5 * (1 - m); r.lookY = 0.55 - 0.5 * m
        r.brows = -0.45 * bump(m, at: 0.4, 0.25) + 0.3 * ease((m - 0.75) / 0.25)
        r.mouthRound = 0.45 * bump(m, at: 0.4, 0.2); r.mouthOpen = 0.5 * ease((m - 0.8) / 0.2); r.blush = 0.55 + 0.2 * m
    }

    /// Crouches at the edge, springs off and turns once in the air.
    private static func flipping(_ m: Double, _ r: inout PetRig) {
        r.grip = 1 - ease((m - 0.2) / 0.08); r.toes = 1 - ease((m - 0.16) / 0.1)
        r.form = m < 0.2 ? .climber : .body
        r.turn = 0.34 * (1 - ease((m - 0.1) / 0.3))
        r.roll = -2 * .pi * ease((m - 0.3) / 0.44)
        r.squash = 0.18 * bump(m, at: 0.17, 0.08) - 0.16 * bump(m, at: 0.33, 0.07) + 0.08 * arc(m, 0.4, 0.7) + 0.24 * bump(m, at: 0.85, 0.06)
        r.airborne = ease((m - 0.14) / 0.08) * (1 - ease((m - 0.72) / 0.1))
        r.lookX = 0.4 * (1 - ease(m / 0.4)); r.lookY = 0.6 * (1 - ease(m / 0.6))
        r.brows = -0.4 * bump(m, at: 0.17, 0.1) + 0.5 * ease((m - 0.35) / 0.2)
        r.mouthOpen = 0.8 * ease((m - 0.3) / 0.12); r.blush = 0.75
        r.puffFeet = puff(m, from: 0.78, for: 0.22)
    }

    /// Hauls itself over the edge, flops down flat, breathes out and gets up.
    private static func flopping(_ m: Double, _ r: inout PetRig) {
        let flat = ease((m - 0.46) / 0.1) * (1 - ease((m - 0.82) / 0.16))
        r.grip = 1 - ease((m - 0.42) / 0.07); r.toes = 1 - ease((m - 0.2) / 0.16)
        r.form = m < 0.3 ? .climber : .body
        r.turn = 0.34 * (1 - ease((m - 0.25) / 0.3))
        r.tilt = -0.1 - 0.3 * arc(m, 0.08, 0.54) + 0.1 * ease((m - 0.4) / 0.14)
        r.legDangle = 0.3 * arc(m, 0.2, 0.46)
        r.squash = 0.08 * bump(m, at: 0.06, 0.06) - 0.12 * bump(m, at: 0.28, 0.1) + flat * (0.2 + 0.035 * sin((m - 0.5) * 30))
        r.eyeOpen = 1 - 0.95 * flat
        r.lookX = 0.4 * (1 - ease(m / 0.5)); r.lookY = 0.5 * (1 - ease(m / 0.5))
        r.brows = -0.4 * bump(m, at: 0.28, 0.14) + 0.3 * flat
        r.mouthRound = 0.45 * bump(m, at: 0.28, 0.12) + 0.5 * bump(m, at: 0.64, 0.07); r.blush = 0.6
        r.puffFeet = puff(m, from: 0.48, for: 0.18)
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

    /// Where the feet are on the way over the edge: how far up and in (0–1), and how high they fly above that, times its size.
    static func way(_ progress: Double, _ finish: Finish) -> (up: Double, across: Double, hop: Double) {
        let m = min(1, max(0, progress))
        switch finish {
        case .swing: return (ease(m / 0.72), ease((m - 0.34) / 0.66), 0)
        case .flip:
            let t = min(1, max(0, (m - 0.26) / 0.54))
            return (ease(t) - 0.09 * pow(arc(m, 0, 0.28), 2), ease((m - 0.3) / 0.5), 0.55 * pow(sin(.pi * t), 1.4))
        case .flop: return (ease(m / 0.48), ease((m - 0.2) / 0.34), 0)
        }
    }
}

extension PetRig {
    /// The same pose seen in a mirror.
    var mirrored: PetRig {
        var r = self
        swap(&r.gripLeft, &r.gripRight); swap(&r.gripOffLeft, &r.gripOffRight); swap(&r.toeLeft, &r.toeRight); swap(&r.toeOffLeft, &r.toeOffRight)
        swap(&r.handLeft, &r.handRight); swap(&r.footLeft, &r.footRight); swap(&r.armLeft, &r.armRight); swap(&r.armAngleLeft, &r.armAngleRight)
        swap(&r.puffLeft, &r.puffRight)
        r.gripWall = -gripWall; r.turn = -turn; r.roll = -roll; r.tilt = -tilt; r.lean = -lean; r.lookX = -lookX
        return r
    }
}
