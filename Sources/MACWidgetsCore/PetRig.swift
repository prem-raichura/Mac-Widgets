import Foundation

  /// One pose of Nimbus. Values are 0...1 unless noted; the drawing turns them into movement.
public struct PetRig: Equatable, Sendable {
    /// Positive squashes, negative stretches (-1...1).
    public var squash = 0.0
    /// Lean in radians.
    public var tilt = 0.0
    /// A turn around the upright axis, in radians.
    public var turn = 0.0
    /// Set on the final pose by the renderer's power policy.
    public var showsParticles = true
    /// How far each round hand is raised.
    public var handLeft = 0.0, handRight = 0.0
    /// Hands together in front: holding a book, clapping, hugging.
    public var hold = 0.0
    /// How far each round foot is lifted.
    public var footLeft = 0.0, footRight = 0.0
    public var eyeOpen = 1.0
    /// Where the eyes look (-1...1).
    public var lookX = 0.0, lookY = 0.0
    public var mouthOpen = 0.0, mouthRound = 0.0
    /// -1 worried, 1 raised.
    public var brows = 0.0
    public var blush = 0.4
    public var glasses = 0.0, book = 0.0, umbrella = 0.0, heart = 0.0, confetti = 0.0, sparkles = 0.0
    public var glow = 0.0
    /// Up and down, as a share of Nimbus's height.
    public var bob = 0.0
    /// Arms grown out of the body (0 tucked in, 1 full reach), and where they point (radians: 0 out to the side, π/2 up).
    public var armLeft = 0.0, armRight = 0.0, armAngleLeft = 0.0, armAngleRight = 0.0
    /// Legs hanging over an edge (0–1); upside down under the Ceiling (0–1); leaning to the side (−1…1);
    /// how high above its Support (0 on it, 1 far up), for the shadow.
    public var legDangle = 0.0, upsideDown = 0.0, lean = 0.0, airborne = 0.0
    /// Hands and feet on a Wall (0–1), whatever way the body turns: how far to its right the Wall is, how high above the feet line
    /// each hand and foot holds, and how far off the Wall it is on its way to the next hold. In body units.
    public var grip = 0.0, toes = 0.0, gripWall = 0.0
    public var gripLeft = 0.0, gripRight = 0.0, gripOffLeft = 0.0, gripOffRight = 0.0
    public var toeLeft = 0.0, toeRight = 0.0, toeOffLeft = 0.0, toeOffRight = 0.0
    /// A turn head over heels, and how far the little cloud puffs at its hands and feet have spread (0 none).
    public var roll = 0.0, puffLeft = 0.0, puffRight = 0.0, puffFeet = 0.0
    public var dizzy = 0.0
    /// A blanket over it while it sleeps; a little lamp beside it in dark mode.
    public var blanket = 0.0, lamp = 0.0
    public var keyboard = 0.0, cup = 0.0
    public var notebook = 0.0, brush = 0.0, cinemaSeat = 0.0
    /// The Form asked for, the Form it comes from, and how far the change has got (`PetFormTimeline`). Not springs.
    public var form = PetForm.body, formFrom = PetForm.body
    public var formProgress = 1.0

    public init() {}

    /// Keep contact points, gaze and prop placement intact at every intensity.
    public mutating func scaleExpression(_ amount: Double) {
        bob *= amount
        squash *= amount
        tilt *= amount
        blush *= amount
        glow *= amount
    }

    public nonisolated(unsafe) static let fields: [WritableKeyPath<PetRig, Double>] = [\.squash, \.tilt, \.turn, \.handLeft, \.handRight, \.hold, \.footLeft, \.footRight,
        \.eyeOpen, \.lookX, \.lookY, \.mouthOpen, \.mouthRound, \.brows, \.blush, \.glasses, \.book, \.umbrella, \.heart, \.confetti, \.keyboard, \.cup,
        \.notebook, \.brush, \.cinemaSeat,
        \.sparkles, \.glow, \.bob, \.dizzy, \.armLeft, \.armRight, \.armAngleLeft, \.armAngleRight, \.legDangle, \.upsideDown, \.lean, \.airborne, \.blanket, \.lamp, \.grip, \.toes] + holds + exact
    /// Follow the pose at once.
    nonisolated(unsafe) static let exact: [WritableKeyPath<PetRig, Double>] = [\.roll, \.puffLeft, \.puffRight, \.puffFeet]
    /// Places on the Wall. They follow at once, or a hand that holds would slide.
    nonisolated(unsafe) static let holds: [WritableKeyPath<PetRig, Double>] = [\.gripWall, \.gripLeft, \.gripRight, \.gripOffLeft, \.gripOffRight,
        \.toeLeft, \.toeRight, \.toeOffLeft, \.toeOffRight]

    /// How Nimbus feels, laid over any pose: head tilt, eyes, brows, blush and posture. Relaxed changes nothing.
    public mutating func express(_ feeling: PetFeeling) {
        switch feeling {
        case .relaxed: break
        case .curious: tilt += 0.1; lookY += 0.15
        case .confused: tilt -= 0.1; brows += 0.3
        case .tired: eyeOpen = max(0, eyeOpen - 0.25); squash += 0.04
        case .happy: blush += 0.15
        case .affectionate: blush += 0.35
        case .excited: blush += 0.2; bob *= 1.6
        case .surprised: brows += 0.5; eyeOpen = min(1.2, eyeOpen + 0.1)
        case .concentrating: lookY -= 0.2; brows -= 0.1
        }
    }

    /// The pose an action asks for at a moment. `phase` is seconds into the action.
    public static func target(for action: PetActivity, phase t: Double, signals: PetSignals) -> PetRig {
        var r = PetRig()
        r.bob = sin(t * 2.1) * 0.012                // Breathing.
        switch action {
        case .walk, .followPointer, .peek, .run, .pointerChase:
            let pace = action == .run || action == .pointerChase ? 12.0 : 8.0
            r.footLeft = max(0, sin(t * pace)); r.footRight = max(0, -sin(t * pace))
            r.handLeft = 0.2 + 0.15 * sin(t * pace); r.handRight = 0.2 - 0.15 * sin(t * pace)
            r.tilt = sin(t * pace) * 0.04 + (action == .peek ? 0.3 : 0)
            r.bob += abs(sin(t * pace)) * 0.02
            if action == .followPointer {
                r.brows = 0.35; r.handRight += 0.3
            } else if action == .pointerChase {
                r.armRight = 0.65; r.armAngleRight = 0.2; r.mouthOpen = 0.35
            }
        case .pointerCatch:
            r.armRight = min(1, t * 5); r.armAngleRight = 0.25; r.lookX = 0.8
            r.brows = 0.42; r.mouthOpen = 0.4; r.blush = 0.5
        case .sitBesidePointer:
            r.squash = 0.09; r.handLeft = 0.12; r.handRight = 0.12; r.blush = 0.32; r.eyeOpen = 0.82
        case .fallBackPlayfully:
            let fall = sin(min(1, t / 1.2) * .pi)
            r.tilt = -0.75 * fall; r.squash = 0.15 * fall; r.mouthOpen = 0.55 * fall
            r.handLeft = fall; r.handRight = fall; r.footRight = fall; r.eyeOpen = 1 - 0.8 * fall
        case .float:
            r.footLeft = 0.6; r.footRight = 0.6; r.bob += sin(t * 1.4) * 0.03; r.tilt = sin(t * 0.9) * 0.05; r.glow = 0.3
        case .jump:
            r.squash = -0.15; r.handLeft = 0.6; r.handRight = 0.6; r.mouthOpen = 0.5
        case .sit:
            r.squash = 0.08
        case .nap, .sleep:
            r.squash = 0.1; r.eyeOpen = 0; r.blush = 0.3; r.bob = sin(t * 1.2) * 0.015
            if action == .sleep { r.blanket = 1 }
        case .charge:
            r.glow = 1; r.squash = -0.1; r.sparkles = 0.4; r.mouthOpen = 0.3; r.blush = 0.6
        case .nightLamp:
            r.lamp = 1; r.glow = 0.25; r.eyeOpen = 0.8; r.blush = 0.5; r.lookX = 0.5; r.squash = 0.06
        case .curlUp:
            r.squash = 0.32; r.eyeOpen = 0; r.blush = 0.5; r.blanket = 1; r.mouthRound = 0.15; r.lookY = -0.3
        case .lookAround:
            r.lookX = sin(t * 1.3); r.lookY = sin(t * 0.7) * 0.4
        case .wave:
            r.handRight = 0.8 + 0.2 * sin(t * 10); r.mouthOpen = 0.4
        case .yawn:
            r.mouthRound = 1; r.eyeOpen = 0.3; r.handLeft = 0.3; r.handRight = 0.3; r.squash = -0.08
        case .spin:
            r.turn = t * 2 * .pi / 1.2; r.handLeft = 0.5; r.handRight = 0.5; r.mouthOpen = 0.6
        case .bask:
            r.eyeOpen = 0.2; r.glow = 0.5; r.handLeft = 0.2; r.handRight = 0.2; r.blush = 0.6
        case .puff:
            r.squash = sin(t * 12) * 0.12; r.blush = 0.8
        case .attentiveWatch:
            r.eyeOpen = 0.95; r.lookY = 0.28; r.tilt = 0.055; r.handLeft = 0.13; r.handRight = 0.13
        case .glassesOn:
            r.glasses = min(1, t * 3); r.handLeft = 0.9; r.handRight = 0.9; r.hold = 0.6; r.eyeOpen = 0.65
        case .typeAlong:
            r.keyboard = 1
            r.glasses = 1; r.hold = 1; r.lookY = -0.4
            r.handLeft = 0.14 + 0.13 * sin(14 * t); r.handRight = 0.28 - r.handLeft
            r.tilt = 0.04 * sin(7 * t)
        case .coffeeSip:
            let sip = pow(max(0, sin(t * 1.2)), 3)
            r.cup = 1; r.hold = 1; r.handRight = 0.12 + 0.36 * sip
            r.eyeOpen = 0.95 - 0.74 * sip; r.mouthRound = 0.45 * sip; r.blush = 0.35
        case .notebookWrite:
            r.notebook = 1; r.hold = 1; r.lookY = -0.5; r.tilt = -0.08
            r.handRight = 0.2 + 0.08 * sin(10 * t)
        case .brushPaint:
            // Bring the hand forward and in so the brush tip stays in frame even while turning.
            r.brush = 1; r.hold = 0.92; r.handRight = 0.5 + 0.35 * sin(3 * t); r.lookX = 0.7
            r.lookY = 0.25 * sin(3 * t); r.tilt = -0.08 * sin(3 * t); r.blush = 0.4
        case .cinemaSit:
            r.cinemaSeat = 1; r.eyeOpen = 0.9; r.squash = 0.05; r.lookY = 0.2
        case .musicSway:
            r.tilt = sin(t * 3) * 0.14; r.eyeOpen = 0.12; r.blush = 0.55
            r.handLeft = 0.35 + r.tilt; r.handRight = 0.35 - r.tilt
        case .curiousPause:
            r.brows = 0.5; r.tilt = 0.18; r.lookX = sin(t * 3) * 0.5; r.mouthRound = 0.2
        case .read:
            r.glasses = 1; r.book = 1; r.hold = 1; r.lookY = -0.6; r.eyeOpen = 0.8
        case .glance:
            r.glasses = 1; r.book = 1; r.hold = 1; r.lookY = 0.6
        case .clap:
            r.hold = 0.5 + 0.5 * sin(t * 14); r.mouthOpen = 1; r.sparkles = 0.4
        case .stretch:
            r.handLeft = 1; r.handRight = 1; r.squash = -0.2; r.eyeOpen = 0.4; r.mouthRound = 0.6
        case .party:
            r.handLeft = 1; r.handRight = 1; r.confetti = 1; r.sparkles = 1; r.mouthOpen = 1; r.glow = 0.6; r.bob += abs(sin(t * 7)) * 0.06
        case .cheer:
            r.handLeft = 0.7 + 0.3 * sin(t * 9); r.handRight = 0.7 - 0.3 * sin(t * 9); r.mouthOpen = 1; r.sparkles = 0.7
        case .hop:
            r.bob += abs(sin(t * 6)) * 0.08; r.squash = cos(t * 12) * 0.06; r.mouthOpen = 0.6
        case .dance:
            r.tilt = sin(t * 4) * 0.12; r.handLeft = 0.5 + 0.4 * sin(t * 4); r.handRight = 0.5 - 0.4 * sin(t * 4)
            r.bob += abs(sin(t * 4)) * 0.03; r.mouthOpen = 0.5; r.footLeft = max(0, sin(t * 4)) * 0.4; r.footRight = max(0, -sin(t * 4)) * 0.4
        case .comfort:
            r.heart = 1; r.blush = 0.9; r.eyeOpen = 0.7; r.hold = 0.4; r.tilt = 0.08
        case .dizzy:
            r.dizzy = 1; r.tilt = sin(t * 6) * 0.15; r.eyeOpen = 0.6; r.mouthRound = 0.5
        case .petted:
            r.eyeOpen = 0.1; r.blush = 1; r.glow = 0.6; r.mouthOpen = 0.3
        case .surprised:
            r.mouthRound = 1; r.brows = 1; r.handLeft = 0.6; r.handRight = 0.6
        case .held:
            r.handLeft = 0.5; r.handRight = 0.5; r.mouthRound = 0.4; r.footLeft = 0.3 + 0.1 * sin(t * 5); r.footRight = 0.3 - 0.1 * sin(t * 5)
        case .thrown:
            r.squash = -0.1; r.handLeft = 0.8; r.handRight = 0.8; r.mouthOpen = 1
        case .shiver:
            r.tilt = sin(t * 40) * 0.03; r.hold = 0.6; r.blush = 0.6
        case .fan:
            r.handRight = 0.6 + 0.3 * sin(t * 16); r.eyeOpen = 0.6; r.mouthRound = 0.3
        case .catchSnow:
            r.lookY = 1; r.handLeft = 0.7; r.handRight = 0.7; r.mouthOpen = 0.4
        case .sneeze:
            r.squash = sin(min(t, 0.6) * 5) * 0.15; r.eyeOpen = 0.2; r.mouthRound = 1
        case .butterfly:
            r.lookX = sin(t * 2); r.lookY = 0.5; r.handLeft = 0.5; r.handRight = 0.5; r.sparkles = 0.3
        case .rainbow:
            r.sparkles = 0.6; r.glow = 0.8; r.mouthOpen = 0.8
        case .climb:
            r = PetClimb.pose(.init(showing: t), at: .init(side: 1, wall: Double(PetBody.wallGap) / PetClimb.unit, top: 9))
        case .hang:
            r.armLeft = 1; r.armRight = 1; r.armAngleLeft = 1.57; r.armAngleRight = 1.57; r.legDangle = 0.9
            r.tilt = sin(t * 1.5) * 0.08; r.lookY = 0.3; r.eyeOpen = 0.9
        case .pullUp:
            r.armLeft = max(0.3, 1 - t / 1.2); r.armRight = r.armLeft; r.armAngleLeft = 1.57; r.armAngleRight = 1.57
            r.squash = -0.1; r.mouthRound = 0.5; r.brows = 0.4; r.legDangle = max(0, 0.8 - t)
        case .slideDown:
            r.armLeft = 0.7; r.armRight = 0.7; r.armAngleLeft = 1.3; r.armAngleRight = 1.3; r.mouthRound = 0.8; r.brows = 0.6; r.legDangle = 0.5
        case .edgeSit:
            r.legDangle = 1; r.squash = 0.06; r.footLeft = 0.5 + 0.5 * sin(t * 3); r.footRight = 0.5 - 0.5 * sin(t * 3); r.lookY = -0.3; r.blush = 0.5
        case .lieFlat:
            r.squash = 0.35; r.eyeOpen = 0.5; r.blush = 0.5; r.lookY = -0.2
        case .lookOver:
            r.lean = 0.4; r.lookY = -0.8; r.brows = 0.4; r.handLeft = 0.3; r.handRight = 0.3
        case .crawl:
            r.squash = 0.2; r.tilt = 0.12; r.footLeft = max(0, sin(t * 10)) * 0.5; r.footRight = max(0, -sin(t * 10)) * 0.5
            r.armLeft = 0.3; r.armRight = 0.3; r.armAngleLeft = -0.6 + 0.3 * sin(t * 10); r.armAngleRight = -0.6 - 0.3 * sin(t * 10)
        case .tiptoe:
            r.squash = -0.12; r.footLeft = max(0, sin(t * 14)) * 0.4; r.footRight = max(0, -sin(t * 14)) * 0.4
            r.handLeft = 0.4; r.handRight = 0.4; r.mouthRound = 0.2; r.eyeOpen = 0.8
        case .sneak:
            r.squash = 0.15; r.lookX = sin(t * 1.5) * 0.8; r.eyeOpen = 0.5; r.brows = -0.4; r.hold = 0.4
            r.footLeft = max(0, sin(t * 5)) * 0.3; r.footRight = max(0, -sin(t * 5)) * 0.3
        case .reachTop:
            r.armLeft = 1; r.armRight = 1; r.armAngleLeft = 1.2; r.armAngleRight = 1.2; r.squash = -0.1; r.mouthOpen = 0.7; r.blush = 0.7
            r.glow = 0.3; r.sparkles = 0.3
        case .rideWindow:
            r.armLeft = 0.35; r.armRight = 0.35; r.armAngleLeft = 0.1; r.armAngleRight = 0.1; r.squash = 0.05; r.lookY = -0.2; r.mouthOpen = 0.2
        case .balance:
            r.armLeft = 0.8; r.armRight = 0.8; r.tilt = sin(t * 3) * 0.12; r.mouthRound = 0.4
        case .tripRecover:
            r.tilt = sin(t * 8) * 0.25 * exp(-t * 2); r.mouthRound = 0.7; r.armLeft = 0.6; r.armRight = 0.6
            r.armAngleLeft = 1 + sin(t * 9); r.armAngleRight = 0.5
        case .landPuff:
            r.squash = 0.3 * exp(-t * 4); r.eyeOpen = 0.4; r.blush = 0.6
        case .lookUp:
            r.lookY = 0.9; r.brows = 0.35; r.mouthOpen = 0.1
        case .lookDown:
            r.lookY = -0.9; r.brows = -0.1; r.eyeOpen = 0.8
        case .widgetHop:
            r.squash = -0.15; r.footLeft = 0.6; r.footRight = 0.6; r.armLeft = 0.4; r.armRight = 0.4; r.armAngleLeft = 0.8; r.armAngleRight = 0.8
            r.mouthOpen = 0.5; r.blush = 0.4
        case .restBetweenWidgets:
            r.squash = 0.2; r.armLeft = 0.6; r.armRight = 0.6; r.armAngleLeft = 0; r.armAngleRight = 0; r.eyeOpen = 0.4; r.blush = 0.6
        case .hideBehind:
            r.lean = -0.3; r.squash = 0.1; r.eyeOpen = 0.7; r.lookX = 0.8; r.brows = 0.2; r.mouthRound = 0.2
        case .peekSide:
            r.lean = 0.5; r.tilt = 0.15; r.lookX = 0.9 * sin(t * 2); r.brows = 0.5; r.handLeft = 0.5
        case .slideRoundEdge:
            r.squash = 0.25; r.tilt = 0.3; r.armLeft = 0.5; r.armRight = 0.5; r.armAngleLeft = 1.2; r.armAngleRight = 1.2; r.mouthOpen = 0.6; r.legDangle = 0.3
        case .wallLean:
            r.lean = -0.45; r.squash = 0.05; r.eyeOpen = 0.75; r.handLeft = 0.4; r.blush = 0.3
        case .wallCling:
            r = PetClimb.rest(t, at: .init(side: 1, wall: Double(PetBody.wallGap) / PetClimb.unit, top: 9))
        case .ceilingHang:
            r.upsideDown = 1; r.armLeft = 0.9; r.armRight = 0.9; r.armAngleLeft = 1.57; r.armAngleRight = 1.57; r.lookY = -0.4; r.blush = 0.4
        case .ceilingWalk:
            r.upsideDown = 1; r.armLeft = 0.8; r.armRight = 0.8; r.armAngleLeft = 1.57 + 0.3 * sin(t * 6); r.armAngleRight = 1.57 - 0.3 * sin(t * 6)
            r.footLeft = max(0, sin(t * 6)); r.footRight = max(0, -sin(t * 6))
        case .swing:
            r.upsideDown = 1; r.armLeft = 1; r.armRight = 1; r.armAngleLeft = 1.57; r.armAngleRight = 1.57; r.tilt = 0.35 * sin(t * 2.2)
            r.mouthOpen = 0.5      // Feet stay on the Ceiling: no dangling legs upside down.
        case .dropFromCeiling:
            r.armLeft = 1; r.armRight = 1; r.armAngleLeft = 1.3; r.armAngleRight = 1.3; r.squash = -0.12; r.mouthRound = 0.6; r.legDangle = 0.8; r.airborne = 1
        case .peekEdge:
            r.lean = 0.35; r.lookX = -0.9; r.brows = 0.45; r.eyeOpen = 1; r.handRight = 0.5
        case .rollFloor:
            r.squash = 0.3; r.tilt = 0.6 * sin(t * 8); r.eyeOpen = 0.3; r.mouthOpen = 0.6
        case .cornerSit:
            r.squash = 0.12; r.lean = -0.25; r.legDangle = 0.2; r.eyeOpen = 0.6; r.blush = 0.5; r.lookX = 0.4
        case .stretchLong:
            r.squash = -0.25; r.armLeft = 1; r.armRight = 1; r.armAngleLeft = 1.5; r.armAngleRight = 1.5; r.mouthOpen = 0.9; r.eyeOpen = 0.2
        case .dockSkate:
            r.lean = 0.3; r.squash = 0.08; r.armLeft = 0.7; r.armRight = 0.7; r.armAngleLeft = 0.2; r.armAngleRight = 0.2; r.mouthOpen = 0.4
            r.tilt = 0.06 * sin(t * 3)
        case .dockRest:
            r.squash = 0.22; r.eyeOpen = 0.45; r.blush = 0.55; r.lookY = -0.5; r.handLeft = 0.6; r.handRight = 0.6
        case .sitUnderMenuBar:
            r.upsideDown = 1; r.squash = 0.15; r.eyeOpen = 0.55; r.lookY = -0.6; r.blush = 0.5; r.handLeft = 0.7; r.handRight = 0.7
        case .notchPeek:
            r.upsideDown = 1; r.lean = 0.4; r.lookX = 0.8 * sin(t * 1.6); r.eyeOpen = 1; r.brows = 0.5; r.armLeft = 0.6; r.armAngleLeft = 1.57
        case .dream:
            // Asleep, with little sparkles of a dream.
            r.eyeOpen = 0; r.squash = 0.06; r.sparkles = 0.6; r.blush = 0.5; r.mouthRound = 0.15 + 0.1 * sin(t * 1.3)
        case .hugSelf:
            r.hold = 1; r.handLeft = 0.25; r.handRight = 0.25; r.eyeOpen = 0.35; r.blush = 1; r.tilt = sin(t * 1.4) * 0.08
        case .laugh:
            r.mouthOpen = 0.55 + 0.25 * abs(sin(t * 9)); r.eyeOpen = 0.25; r.squash = 0.05 * abs(sin(t * 9)); r.blush = 0.8
            r.handLeft = 0.3; r.handRight = 0.3
        case .meditate:
            r.eyeOpen = 0.05; r.handLeft = 0.35; r.handRight = 0.35; r.bob = sin(t * 1.2) * 0.03; r.glow = 0.25 + 0.15 * sin(t * 1.2)
        case .confusedLook:
            r.tilt = 0.18 * sin(t * 1.5 + 0.6); r.brows = 0.55; r.lookX = 0.6 * sin(t * 1.1); r.mouthRound = 0.3
        case .explore:
            let pace = 8.0
            r.footLeft = max(0, sin(t * pace)); r.footRight = max(0, -sin(t * pace))
            r.handLeft = 0.2 + 0.15 * sin(t * pace); r.handRight = 0.2 - 0.15 * sin(t * pace); r.tilt = sin(t * pace) * 0.04
        }
        if signals.weather == .rain && [.walk, .sit].contains(action) { r.umbrella = 1 }
        r.form = form(for: action)
        return r
    }

    /// The Form an Activity takes (the storyboard); most keep the body.
    public static func form(for action: PetActivity) -> PetForm {
        switch action {
        case .rollFloor: .ball
        // Sleep and curl-up keep the round body: their blanket would cover the flat cloud's face (the lock-screen look).
        case .nap, .dream: .sleepingCloud
        case .dropFromCeiling: .parachute
        case .slideDown, .slideRoundEdge: .droplet
        case .restBetweenWidgets: .hammock
        case .charge: .capsule
        case .climb, .wallCling: .climber
        case .thrown: .wings
        case .hop: .spring
        case .puff: .balloon
        case .spin: .spaceship
        case .sneak: .ghost
        case .shiver: .shell
        default: .body
        }
    }
}

/// How a pose blends into the next.
public enum PetSpring: Sendable {
    /// Poses, about 0.35 s.
    case gentle
    /// Reactions, about 0.18 s.
    case snappy
    /// A landing squash: one small overshoot.
    case bouncy
    /// After a throw.
    case release

    /// Angular frequency and damping ratio.
    var shape: (omega: Double, zeta: Double) {
        switch self {
        case .gentle: (5.8 / 0.35, 1)
        case .snappy: (5.8 / 0.18, 1)
        case .bouncy: (12.7, 0.63)
        case .release: (5.8 / 0.4, 1)
        }
    }
}

/// Moves a rig toward its target with a spring on every value, so nothing ever jumps.
public struct PetMotion: Sendable {
    public var rig: PetRig
    private var speed = PetRig()
    /// With Reduce Motion, Forms cross-fade.
    public var reduceMotion = false
    private var formLine: PetFormTimeline?, formAge = 0.0
    /// The holds asked for last, and what is left of the way from an earlier hold to a new one.
    private var asked: [Double]?, glide = [Double](repeating: 0, count: PetRig.holds.count)

    public init(rig: PetRig) { self.rig = rig; speed = PetRig(); for field in PetRig.fields { speed[keyPath: field] = 0 } }

    public mutating func step(toward target: PetRig, spring: PetSpring, dt: Double) {
        let (w, zeta) = spring.shape, held = rig
        // A long spin may have accumulated dozens of turns. Settle by the shortest arc.
        if abs(rig.turn - target.turn) > .pi {
            rig.turn = target.turn + (rig.turn - target.turn).remainder(dividingBy: 2 * .pi)
        }
        let decay = zeta == 1 ? exp(-w * dt) : 0
        for field in PetRig.fields {
            let goal = target[keyPath: field], v = speed[keyPath: field]
            let e = rig[keyPath: field] - goal
            if e == 0 && v == 0 { continue }
            // End the tiny tail of a settled spring, but keep momentum when crossing the target.
            if abs(e) < 1e-10 && abs(v) < 1e-10 {
                rig[keyPath: field] = goal
                speed[keyPath: field] = 0
            } else if zeta == 1 {
                // The exact critically damped step: stable for any frame time.
                let c = v + w * e
                rig[keyPath: field] = goal + (e + c * dt) * decay
                speed[keyPath: field] = (v - w * c * dt) * decay
            } else {
                var x = e, u = v, left = dt
                while left > 0 { let h = min(left, 1.0 / 240); left -= h; u += (-w * w * x - 2 * zeta * w * u) * h; x += u * h }
                rig[keyPath: field] = goal + x
                speed[keyPath: field] = u
            }
        }
        stepHolds(toward: target, from: held, dt: dt)
        for field in PetRig.exact { rig[keyPath: field] = target[keyPath: field]; speed[keyPath: field] = 0 }
        stepForm(toward: target.form, dt: dt)
    }

    /// A hand that holds follows its hold exactly, or it would slide. Asked to be somewhere else all at once (another pose), it glides there.
    private mutating func stepHolds(toward target: PetRig, from held: PetRig, dt: Double) {
        let isHolding = target.grip > 0 || target.toes > 0, fade = exp(-dt / 0.07)
        for (i, field) in PetRig.holds.enumerated() {
            speed[keyPath: field] = 0
            // Letting go, the hands leave from where they were.
            guard isHolding else { rig[keyPath: field] = held[keyPath: field]; continue }
            let goal = target[keyPath: field]
            // Taking hold starts at the hold, not at the last Wall.
            if let last = asked?[i] { if abs(goal - last) > 0.2 { glide[i] = held[keyPath: field] - goal } } else { glide[i] = 0 }
            glide[i] = abs(glide[i]) < 1e-6 ? 0 : glide[i] * fade
            rig[keyPath: field] = goal + glide[i]
        }
        asked = isHolding ? PetRig.holds.map { target[keyPath: $0] } : nil
    }

    /// Plays a change of Form; a new one asked for meanwhile starts when this one has settled, so nothing jumps.
    private mutating func stepForm(toward wanted: PetForm, dt: Double) {
        if formLine == nil && wanted != rig.form {
            rig.formFrom = rig.form; rig.form = wanted; rig.formProgress = 0
            formLine = PetFormTimeline(from: rig.formFrom, to: wanted, reduceMotion: reduceMotion); formAge = 0
        }
        guard let line = formLine else { return }
        formAge += dt
        rig.formProgress = line.weight(at: formAge)
        if formAge >= line.duration { rig.formFrom = rig.form; rig.formProgress = 1; formLine = nil }
    }
}

/// Blinks at random, now and then twice.
public struct Blinker: Sendable {
    private var wait = 3.0, closing = -1.0, again = false
    /// 1 as usual; lower blinks less often and more slowly (tired), higher more often (excited).
    public var pace = 1.0
    public init() {}

    /// 1 open, 0 closed.
    public mutating func step(dt: Double, random: inout SeededRandom) -> Double {
        if closing >= 0 {
            closing += dt
            let length = 0.12 / pace
            if closing < length { return abs(closing - length / 2) / (length / 2) }
            closing = -1
            if again { again = false; wait = 0.15 } else { wait = Double.random(in: 2...6, using: &random) / pace; again = Double.random(in: 0..<1, using: &random) < 0.2 }
            return 1
        }
        wait -= dt
        if wait <= 0 { closing = 0 }
        return 1
    }
}
