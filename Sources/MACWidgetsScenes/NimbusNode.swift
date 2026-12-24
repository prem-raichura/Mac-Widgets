import AppKit
import MACWidgetsCore
import SceneKit
import simd

/// Nimbus in 3D: one smooth, fluffy body with a face, small round hands and feet, and the props its actions need.
/// `apply` moves every part from a rig; nothing here decides what Nimbus does.
@MainActor public final class NimbusNode: SCNNode {
    public let shape: PetShape
    /// The body colour shown now, on its way to the look's colour.
    public private(set) var shownBase: SIMD3<Float>
    private var shownShade: SIMD3<Float>, shownGlow: SIMD3<Float>
    private var irisLook: PetLook

    private let body = SCNNode(), face = SCNNode(), fur: SCNMaterial
    /// The smooth body itself, which carries the Forms' blend shapes while one shows.
    private let meshNode = SCNNode()
    private var morphForms: [PetForm] = []
    private var morphWeights: [Float] = []
    private let muffs = SCNNode()
    private var faceBase = SIMD3<Float>(0, 0, 0), faceAnchor = SIMD3<Float>(0, 0, 0), faceSize: Float = 1
    private var eyes: [SCNNode] = [], irises: [SCNNode] = [], closedEyes: [SCNNode] = []
    private var hands: [SCNNode] = [], feet: [SCNNode] = []
    private let smile = SCNNode(), openMouth = SCNNode(), roundMouth = SCNNode(), brows = SCNNode(), blush = SCNNode()
    private let glasses = SCNNode()
    /// Props are made the first time they are needed.
    private var props: [PropKind: SCNNode] = [:]
    /// Arms and legs: a soft stem from inside the body to each hand and foot, shown only while grown out.
    private var arms: [SCNNode] = [], legs: [SCNNode] = []
    /// Arms and legs that bend in a soft curve, and the little cloud puffs at hands and feet: made for the first climb.
    private var hoses: [Hose] = [], puffs: [SCNNode] = []
    private var armRoots: [SIMD3<Float>] = [], legRoots: [SIMD3<Float>] = []
    private let shadowNode = SCNNode()
    private var extras: [PetLook.Extra: SCNNode] = [:]
    private let baseHands: [SIMD3<Float>], baseFeet: [SIMD3<Float>]

    public init(shape: PetShape, look: PetLook) {
        self.shape = shape
        shownBase = look.base; shownShade = look.shade; shownGlow = look.glow; irisLook = look
        fur = Self.furMaterial()
        baseHands = shape.hands; baseFeet = shape.feet
        super.init()
        addChildNode(body)
        let mesh = Self.geometry(for: shape)
        mesh.materials = [fur]
        meshNode.geometry = mesh
        body.addChildNode(meshNode)
        buildFace()
        buildLimbs()
        buildProps()
        buildShadow()
        setColours()
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not used") }

    // MARK: Moving

    /// Shows a rig. `dt` is the time since the last call; `time` runs on, for flicker and spin.
    public func apply(_ rig: PetRig, blink: Double, look: PetLook, dt: Double, time: Double) {
        // The look blends over about 0.8 s.
        let k = Float(1 - exp(-dt / 0.25))
        shownBase += (look.base - shownBase) * k; shownShade += (look.shade - shownShade) * k; shownGlow += (look.glow - shownGlow) * k
        if look != irisLook { irisLook = look; for iris in irises { iris.geometry?.firstMaterial?.diffuse.contents = Self.irisImage(look) } }
        setColours(glowBoost: Float(rig.glow))
        for kind in [PetLook.Extra.lightning, .rainbow, .stars, .snow] {
            guard let node = extras[kind] else { continue }
            if kind == .snow && !rig.showsParticles {
                if !node.isHidden { node.fade(to: 0) }
                continue
            }
            let goal: CGFloat = look.extra == kind ? 1 : 0
            if goal == 0 && node.isHidden { continue }
            let blended = node.opacity + (goal - node.opacity) * CGFloat(k)
            node.fade(to: blended < 0.01 ? 0 : blended)
            if kind == .lightning { node.childNodes.forEach { $0.opacity = 0.55 + 0.45 * CGFloat(abs(sin(time * 17 + Double($0.position.x) * 9))) } }
            if kind == .snow { node.eulerAngles.y = CGFloat(time * 0.2) }
        }

        let squash = CGFloat(rig.squash)
        body.scale = SCNVector3(1 + squash * 0.5, 1 - squash, 1 + squash * 0.3)
        // The Form: the body's blend shapes; the face, hands and feet ride on it.
        let forms = NimbusForms.weights(rig)
        showForms(forms)
        let limbs = CGFloat(max(0, min(1.1, NimbusForms.blend(forms) { $0.showsLimbs ? 1 : 0 })))
        eulerAngles = SCNVector3(0, CGFloat(rig.turn), CGFloat(rig.tilt + rig.lean * 0.35 + rig.upsideDown * .pi + rig.roll))
        // Squashed, the body's bottom stays down on the feet.
        body.position.y = CGFloat(rig.bob * 1.8) - squash * 0.75

        let open = CGFloat(max(0, min(1, rig.eyeOpen * blink)))
        for eye in eyes { eye.scale = SCNVector3(1, max(0.06, open), 1) }
        for closed in closedEyes { closed.fade(to: 1 - min(1, open * 3)) }
        for iris in irises { iris.position = SCNVector3(CGFloat(rig.lookX) * 0.035, CGFloat(rig.lookY) * 0.03, 0.045) }
        brows.position.y = 0.37 + CGFloat(rig.brows) * 0.04
        brows.childNodes.enumerated().forEach { index, brow in brow.eulerAngles.z = (index == 0 ? -1 : 1) * CGFloat(rig.brows) * 0.25 }
        blush.fade(to: CGFloat(min(1, rig.blush * 1.2)))
        openMouth.scale = SCNVector3(1, max(0.01, CGFloat(rig.mouthOpen)), 1)
        openMouth.fade(to: rig.mouthOpen > 0.05 ? 1 : 0)
        let round = max(0.01, CGFloat(rig.mouthRound))
        roundMouth.scale = SCNVector3(round, round, round)
        roundMouth.fade(to: rig.mouthRound > 0.05 ? 1 : 0)
        smile.fade(to: CGFloat(max(0, 1 - (rig.mouthOpen + rig.mouthRound) * 2)))

        // Round hands rise, come together in front, and the feet step.
        let grip = Float(min(1, max(0, rig.grip))), toes = Float(min(1, max(0, rig.toes)))
        func smooth(_ x: Float) -> Float { x * x * (3 - 2 * x) }
        if hoses.isEmpty, grip > 0.02 || toes > 0.02 { buildHoses() }
        // The near elbow bends toward the Wall, the far one over its shoulder; with hands on an edge above, both go back into the fluff.
        let wallSide: Float = rig.gripWall < 0 ? -1 : 1
        for (i, hand) in hands.enumerated() {
            let side: Float = i == 0 ? -1 : 1, raise = Float(i == 0 ? rig.handLeft : rig.handRight), hold = Float(rig.hold), base = baseHands[i]
            // A raised hand goes out and forward too, or the fluffy body hides it.
            var at: SIMD3<Float> = [base.x * (1 - hold * 0.62) + side * raise * 0.13, base.y + raise * 0.56 + hold * 0.18, base.z + hold * 0.42 + raise * 0.36]
            // An arm grown out: the hand goes along its angle, joined to the body by a stem.
            let reach = Float(i == 0 ? rig.armLeft : rig.armRight), angle = Float(i == 0 ? rig.armAngleLeft : rig.armAngleRight)
            at += simd_normalize(SIMD3<Float>(side * cos(angle), sin(angle), 0.2)) * reach * 0.75
            at += NimbusForms.shift(base, forms, shape: shape) - base
            at.x = min(max(at.x, -1.4), 1.4)        // The hands stay inside the picture.
            if grip > 0.001 {
                let hold = onWall(i, rig, height: i == 0 ? rig.gripLeft : rig.gripRight, off: i == 0 ? rig.gripOffLeft : rig.gripOffRight, isHand: true)
                at += ((hold - body.simdPosition) / body.simdScale - at) * grip
            }
            hand.simdPosition = at
            hand.scale = SCNVector3(limbs, limbs, limbs); hand.isHidden = limbs < 0.02
            // Keep the shoulder inside the changing body, including halfway through a climb.
            let extended = max(reach, grip) > 0.02 && limbs >= 0.02
            let shoulder = extended && !forms.isEmpty ? NimbusForms.shift(armRoots[i], forms, shape: shape) : armRoots[i]
            // Carrying its weight, an arm is fuller, and thinner the longer it is.
            let full = 1 + CGFloat(grip) * 0.35 / CGFloat(max(0.75, simd_length(at - shoulder)))
            let thickness = limbs * full * CGFloat(reach > 0.02 ? 1 : smooth(max(0, grip - 0.3) / 0.7))
            let elbow: SIMD3<Float> = rig.gripWall == 0 ? [side * 0.5, -0.4, -1] : side == wallSide ? [wallSide * 0.8, -0.6, 0.3] : [wallSide * 0.2, 0.9, 0]
            Self.bend(arms[i], hoses.isEmpty ? nil : hoses[i], from: shoulder, to: at, length: 1.15, toward: elbow, amount: grip, shown: extended, thickness: thickness)
        }
        for (i, foot) in feet.enumerated() {
            let lift = Float(i == 0 ? rig.footLeft : rig.footRight), dangle = Float(rig.legDangle), base = baseFeet[i]
            var at: SIMD3<Float> = [base.x, base.y + lift * 0.14 - dangle * 0.32, base.z + lift * 0.05 + dangle * 0.12]
                + (NimbusForms.shift(base, forms, shape: shape) - base)
            if toes > 0.001 {
                at += (onWall(i, rig, height: i == 0 ? rig.toeLeft : rig.toeRight, off: i == 0 ? rig.toeOffLeft : rig.toeOffRight, isHand: false) - at) * toes
            }
            foot.simdPosition = at
            foot.scale = SCNVector3(limbs, limbs, limbs); foot.isHidden = limbs < 0.02
            // On a Wall a leg comes from deeper inside the body: its end never shows below.
            let hip = legRoots[i] + [rig.gripWall < 0 ? -0.12 : 0.12, 0.3, 0] * toes
            let isNear = (i == 1) == (wallSide > 0)
            Self.bend(legs[i], hoses.isEmpty ? nil : hoses[2 + i], from: hip, to: at, length: 0.95, toward: [wallSide * 0.3, isNear ? 0.8 : -0.2, 0.5], amount: toes,
                      shown: max(dangle, toes) > 0.02 && limbs >= 0.02, thickness: 1 + CGFloat(toes) * 0.3)
        }
        showPuffs(rig)
        // The shadow on the ground: smaller and fainter the higher Nimbus is.
        let air = CGFloat(min(1, max(0, rig.airborne)))
        shadowNode.scale = SCNVector3(1 - air * 0.6, 1 - air * 0.6, 1 - air * 0.6)
        // Under the Ceiling there is no ground to shade.
        // No ground below it while it hangs on a Wall.
        shadowNode.opacity = 0.32 * (1 - air * 0.85) * CGFloat(max(0, 1 - rig.upsideDown * 2)) * CGFloat(1 - max(grip, toes))
            * CGFloat(max(0, cos(rig.roll)))

        glasses.fade(to: CGFloat(rig.glasses))
        // Two springs can be partway through a switch. Only the stronger prop is visible.
        let equipment: [(PropKind, Double)] = [(.book, rig.book), (.keyboard, rig.keyboard), (.cup, rig.cup), (.umbrella, rig.umbrella),
            (.notebook, rig.notebook), (.brush, rig.brush), (.cinemaSeat, rig.cinemaSeat)]
        let active = equipment.max { $0.1 < $1.1 }?.0
        for (kind, amount) in equipment {
            guard let prop = show(kind, kind == active ? amount : 0), !prop.isHidden else { continue }
            if kind == .brush {
                prop.simdPosition = hands[1].simdPosition
                prop.eulerAngles.z = -0.3 - CGFloat(rig.handRight) * 0.5
            }
            if kind == .notebook, let pen = prop.childNode(withName: "pen", recursively: false) {
                pen.position = SCNVector3(0.2 + CGFloat(rig.handRight - 0.2) * 1.4, -0.15, 1.12)
            }
            if kind == .cup, let mug = prop.childNode(withName: "mug", recursively: false) {
                let lift = CGFloat(rig.handRight)
                mug.position = SCNVector3(0.36 - lift * 0.6, -0.38 + lift * 0.56, 1.08)
                mug.eulerAngles.z = lift * 0.7
            }
        }
        show(.blanket, rig.blanket)
        show(.lamp, rig.lamp)
        if let heart = show(.heart, rig.heart) { heart.position.y = 1.35 + CGFloat(sin(time * 2)) * 0.05 }
        if let confetti = show(.confetti, rig.confetti) { confetti.eulerAngles.y = CGFloat(time * 0.8) }
        if let sparkles = show(.sparkles, max(rig.sparkles, rig.dizzy)) {
            sparkles.eulerAngles.y = CGFloat(time * (rig.dizzy > 0.5 ? 4 : 1))
            sparkles.position.y = rig.dizzy > 0.5 ? CGFloat(shape.faceY) + 0.75 : 0.3
        }
    }

    /// A place on the Wall in this node's own space. The Wall stays upright and where it is while Nimbus turns, leans and stretches.
    private func onWall(_ i: Int, _ rig: PetRig, height: Double, off: Double, isHand: Bool) -> SIMD3<Float> {
        let side: Float = rig.gripWall < 0 ? -1 : 1, isNear = (i == 1) == (side > 0)
        // The near arm reaches past the side of its face, the far one behind its back: the face stays free.
        let depth: Float = rig.gripWall == 0 ? 0.72 : isNear ? (isHand ? 0.4 : 0.45) : (isHand ? -0.35 : -0.1)
        // Nearer to the camera everything looks larger: moved back onto the line of the Wall.
        let nearer = 1 - depth / 7.2, middle: Float = 0.1
        let x = Float(rig.gripWall) - side * (Float(off) + (isHand ? 0.02 : 0.1)), y = Self.feetBottom(shape) + Float(height)
        return simdOrientation.inverse.act([x * nearer, middle + (y - middle) * nearer, depth])
    }

    /// Shows a Form at `weight` (0 the body, 1 the Form), with the face riding on it.
    public func morph(to form: PetForm, weight: Double) {
        showForms(form == .body ? [] : [(form, Float(weight))])
    }

    /// The Forms on the body now, in blend-shape order.
    public var shownForms: [PetForm] { morphForms }

    /// Puts the Forms' blend shapes on the body (none on the plain body), and moves the face with them.
    private func showForms(_ forms: [(form: PetForm, weight: Float)]) {
        // A settled shape doesn't need its geometry, face or ear muffs set again on each step.
        if forms.count == morphForms.count && forms.indices.allSatisfy({
            forms[$0].form == morphForms[$0] && forms[$0].weight == morphWeights[$0]
        }) { return }
        let wanted = forms.map(\.form)
        morphWeights = forms.map(\.weight)
        if wanted.isEmpty {
            if meshNode.morpher != nil { meshNode.morpher = nil; morphForms = [] }
        } else if let mesh = Self.meshes[shape] {
            if wanted != morphForms {
                let morpher = SCNMorpher()
                morpher.calculationMode = .normalized
                morpher.targets = wanted.map { NimbusForms.target($0, shape: shape, mesh: mesh) }
                meshNode.morpher = morpher; morphForms = wanted
            }
            for (i, f) in forms.enumerated() { meshNode.morpher?.setWeight(CGFloat(f.weight), forTargetAt: i) }
        }
        face.simdPosition = faceBase + (NimbusForms.face(faceAnchor, forms, shape: shape) - faceAnchor)
        // The snowball's ear muffs belong to its own round head: away while it has another Form.
        muffs.fade(to: CGFloat(max(0, min(1, NimbusForms.blend(forms) { _ in 0 }))))
        let size = CGFloat(faceSize * max(0.1, NimbusForms.blend(forms) { $0.faceScale }))
        face.scale = SCNVector3(size, size, size)
    }

    /// The triangles of each Shape's plain body, for building its Forms.
    static var meshes: [PetShape: NimbusForms.Mesh] = [:]

    /// How many Forms' blend shapes are kept for `shape` (at most six).
    public static func cachedForms(_ shape: PetShape) -> Int { NimbusForms.cached(shape) }

    /// How many points the body and a Form have (they must be the same for a blend shape).
    public static func vertexCounts(_ form: PetForm, shape: PetShape) -> (body: Int, form: Int) {
        _ = geometry(for: shape)
        guard let mesh = meshes[shape] else { return (0, 0) }
        let target = NimbusForms.target(form, shape: shape, mesh: mesh)
        return (mesh.vertices.count, target.sources(for: .vertex).first?.vectorCount ?? 0)
    }

    /// Shows a prop at `amount`, making it the first time it is needed. Nil while it was never needed.
    @discardableResult private func show(_ kind: PropKind, _ amount: Double) -> SCNNode? {
        guard amount > 0.001 || props[kind] != nil else { return nil }
        let node = props[kind] ?? {
            let made = NimbusProps.make(kind)
            (NimbusProps.onBody(kind) ? body : self).addChildNode(made)
            props[kind] = made
            return made
        }()
        if amount <= 0.001 && node.isHidden { return nil }
        node.fade(to: CGFloat(amount))
        return node
    }

    /// The props made so far.
    public var builtProps: Set<PropKind> { Set(props.keys) }

    /// The arms and legs shown now: the stem's root (inside the body), its end, and the hand or foot it holds. In body space.
    public var limbs: [(root: SIMD3<Float>, end: SIMD3<Float>, hand: SIMD3<Float>)] {
        let pairs = zip(arms, hands).map { ($0, $1, body) } + zip(legs, feet).map { ($0, $1, self as SCNNode) }
        return pairs.compactMap { stem, end, space in
            guard !stem.isHidden else { return nil }
            let half = stem.simdOrientation.act(SIMD3<Float>(0, Float(stem.scale.y) / 2, 0))
            let toBody = space === body ? SIMD3<Float>(0, 0, 0) : -body.simdPosition
            return (stem.simdPosition - half + toBody, stem.simdPosition + half + toBody, end.simdPosition + toBody)
        }
    }

    /// How far each arm and leg bends out in the middle, in its own thickness; 0 straight.
    public var bows: [Double] { (arms + legs).map { $0.isHidden ? 0 : Double($0.morpher?.weight(forTargetAt: 0) ?? 0) } }

    /// The shadow's size and strength now.
    public var shadow: (scale: Double, opacity: Double) { (Double(shadowNode.scale.x), Double(shadowNode.opacity)) }

    /// The stem is one unit tall with its ends inside the body and the hand or foot.
    private static func stretch(_ stem: SCNNode, from a: SIMD3<Float>, to b: SIMD3<Float>, shown: Bool, thickness: CGFloat = 1) {
        if stem.isHidden == shown { stem.isHidden = !shown }
        guard shown else { return }
        let d = b - a, length = max(simd_length(d), 0.001)
        stem.simdPosition = (a + b) / 2
        stem.simdOrientation = simd_quatf(from: SIMD3<Float>(0, 1, 0), to: d / length)
        stem.scale = SCNVector3(thickness, CGFloat(length), thickness)
    }

    /// A stem that can bend: the usual straight one, and a tube with a blend shape that curves it toward its own x.
    private struct Hose { let plain: SCNGeometry?, tube: SCNGeometry, curved: SCNGeometry }

    /// An arm or leg of `length` that curves `toward` one side when hand and shoulder come closer. Straight at `amount` 0.
    private static func bend(_ stem: SCNNode, _ hose: Hose?, from a: SIMD3<Float>, to b: SIMD3<Float>, length: Float, toward: SIMD3<Float>, amount: Float,
                             shown: Bool, thickness: CGFloat) {
        guard let hose, shown, amount > 0.02 else {
            stretch(stem, from: a, to: b, shown: shown, thickness: thickness)
            if let hose, stem.morpher != nil { stem.morpher = nil; stem.geometry = hose.plain }
            return
        }
        if stem.morpher == nil {
            let morpher = SCNMorpher()
            morpher.calculationMode = .normalized
            morpher.targets = [hose.curved]
            stem.geometry = hose.tube; stem.morpher = morpher
        }
        let d = b - a, reach = max(simd_length(d), 0.001), along = d / reach
        // With the hand almost at the shoulder there is no arm left to see.
        let thickness = thickness * CGFloat(min(1, max(0.1, (reach - 0.05) / 0.2)))
        stretch(stem, from: a, to: b, shown: true, thickness: thickness)
        let out = toward - along * simd_dot(toward, along), wide = simd_length(out)
        guard wide > 0.01 else { stem.morpher?.setWeight(0, forTargetAt: 0); return }
        let x = out / wide
        stem.simdOrientation = simd_quatf(simd_float3x3(x, along, simd_cross(x, along)))
        // A short one bends less, or it would fold onto itself.
        let depth = min(0.26, reach * 0.42, sqrt(max(0, length * length - reach * reach)) / 2) * amount
        stem.morpher?.setWeight(CGFloat(depth) / max(0.01, thickness), forTargetAt: 0)
    }

    private func buildHoses() {
        let armRadius = shape.handRadius * 0.55
        hoses = arms.map { Hose(plain: $0.geometry, tube: tube(armRadius), curved: tube(armRadius, curve: 1)) }
            + legs.map { Hose(plain: $0.geometry, tube: tube(0.07), curved: tube(0.07, curve: 1)) }
        for _ in 0..<3 {
            let puff = SCNNode()
            for _ in 0..<4 { Self.add(puff, SCNSphere(radius: 0.13), fur, SCNVector3(0, 0, 0)) }
            puff.isHidden = true; addChildNode(puff); puffs.append(puff)
        }
    }

    /// A tube one unit tall with round ends, whose middle is `curve` out along x. The normals follow the curve exactly at every weight in between.
    private func tube(_ radius: Float, curve: Float = 0) -> SCNGeometry {
        let ends: [Float] = [0, 0.006, 0.022, 0.05, 0.085, 0.13], sides = 16, end = ends.last!
        let heights = ends + [0.22, 0.31, 0.4, 0.5, 0.6, 0.69, 0.78] + ends.reversed().map { 1 - $0 }
        var points: [SCNVector3] = [], normals: [SCNVector3] = [], indices: [Int32] = []
        for (ring, t) in heights.enumerated() {
            let out = curve * 4 * t * (1 - t), slope = curve * 4 * (1 - 2 * t)
            // How far into a round end: 0 along the tube, 1 at its tip.
            let tip = max(0, 1 - min(t, 1 - t) / end), wide = sqrt(max(0, 1 - tip * tip)), up = t < 0.5 ? -tip : tip
            for k in 0..<sides {
                let angle = Float(k) / Float(sides) * 2 * .pi, c = cos(angle), s = sin(angle)
                points.append(SCNVector3(c * radius * wide + out, t - 0.5, s * radius * wide))
                normals.append(SCNVector3(c * wide, up - c * wide * slope, s * wide))
                guard ring < heights.count - 1 else { continue }
                let here = Int32(ring * sides + k), next = Int32(ring * sides + (k + 1) % sides), above = Int32(sides)
                indices += [here, here + above, next, next, here + above, next + above]
            }
        }
        let made = SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals)],
                               elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
        made.materials = [fur]
        return made
    }

    /// A few bits of cloud that puff out and are gone, where a hand has just taken hold or both feet have landed.
    private func showPuffs(_ rig: PetRig) {
        for (i, puff) in puffs.enumerated() {
            let p = Float([rig.puffLeft, rig.puffRight, rig.puffFeet][i]), shown = p > 0 && p < 1 && rig.showsParticles
            if puff.isHidden == shown { puff.isHidden = !shown }
            guard shown else { continue }
            let onFeet = i == 2, side: Float = rig.gripWall < 0 ? -1 : 1
            puff.simdOrientation = simdOrientation.inverse
            puff.simdPosition = onFeet ? simdOrientation.inverse.act([0, Self.feetBottom(shape) + 0.05, 0.6])
                : onWall(i, rig, height: i == 0 ? rig.gripLeft : rig.gripRight, off: 0.04, isHand: true)
            // Out quickly, then slower; each bit grows at once and shrinks away.
            let spread = 1 - (1 - p) * (1 - p), size = min(1, p * 6) * (1 - p) * (1 + p)
            for (k, ball) in puff.childNodes.enumerated() {
                // Up and down along the Wall, clear of the face; from the feet to both sides.
                let turn: Float = onFeet ? [0.12, 0.62, 2.52, 3.02][k] : [1.45, 0.95, -1.4, -0.9][k]
                let way: SIMD3<Float> = onFeet ? [cos(turn), sin(turn), 0] : [-side * cos(turn), sin(turn), 0.1]
                ball.simdPosition = way * ((onFeet ? 0.5 : 0.17) + spread * (onFeet ? 0.5 : 0.2) * (k % 3 == 0 ? 1 : 0.75))
                ball.simdScale = SIMD3<Float>(repeating: size * (k % 3 == 0 ? 1 : 0.72) * (onFeet ? 1.15 : 0.8))
            }
        }
    }

    // MARK: Building

    private static var geometries: [PetShape: SCNGeometry] = [:]

    /// Builds the smooth bodies off the main thread; afterwards, making a Nimbus is quick.
    public static func prepare(_ shapes: [PetShape]) async {
        for shape in shapes where geometries[shape] == nil {
            let puffs = shape.puffs
            let mesh = await Task.detached(priority: .utility) { CloudMesh.weld(CloudMesh.make(puffs: puffs)) }.value
            geometries[shape] = makeGeometry(mesh)
            meshes[shape] = mesh
        }
    }

    private static func makeGeometry(_ mesh: NimbusForms.Mesh) -> SCNGeometry {
        SCNGeometry(sources: [SCNGeometrySource(vertices: mesh.vertices.map { SCNVector3($0) }), SCNGeometrySource(normals: mesh.normals.map { SCNVector3($0) })],
                    elements: [SCNGeometryElement(indices: mesh.indices, primitiveType: .triangles)])
    }

    /// The smooth body is cut into triangles once per shape and kept.
    public static func geometry(for shape: PetShape) -> SCNGeometry {
        if let made = geometries[shape] { return made.copy() as! SCNGeometry }
        let mesh = CloudMesh.weld(CloudMesh.make(puffs: shape.puffs))
        let geometry = makeGeometry(mesh)
        geometries[shape] = geometry
        meshes[shape] = mesh
        return geometry.copy() as! SCNGeometry
    }

    private var appliedColours: (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)?

    private func setColours(glowBoost: Float = 0) {
        let glow = shownGlow * (1 + glowBoost * 0.6)
        let colours = (shownBase, shownShade, glow)
        if let appliedColours, appliedColours == colours { return }
        appliedColours = colours
        fur.diffuse.contents = Self.colour(shownBase)
        fur.setValue(SCNVector3(shownShade), forKey: "deepColor")
        fur.setValue(SCNVector3(glow), forKey: "glowColor")
    }

    private func buildFace() {
        let fs = CGFloat(shape.faceScale)
        let z = CGFloat(CloudMesh.frontZ(puffs: shape.puffs, x: 0, y: shape.faceY + 0.04 * shape.faceScale))
        face.position = SCNVector3(0, CGFloat(shape.faceY), z - 0.035 * fs)
        face.scale = SCNVector3(fs, fs, fs)
        faceBase = face.simdPosition; faceAnchor = SIMD3<Float>(0, shape.faceY, Float(z)); faceSize = Float(fs)
        body.addChildNode(face)
        let ink = Self.gloss(0.16, 0.1, 0.12), eyeR: CGFloat = 0.14
        for side in [-1.0, 1.0] as [CGFloat] {
            let ex = side * 0.25, ey: CGFloat = 0.1
            let eye = SCNNode(); eye.position = SCNVector3(ex, ey, 0); face.addChildNode(eye); eyes.append(eye)
            Self.add(eye, SCNSphere(radius: eyeR), Self.gloss(0.98, 0.97, 0.98), SCNVector3(0, 0, -0.04), scale: SCNVector3(1, 1.08, 0.55))
            let plane = SCNPlane(width: eyeR * 1.55, height: eyeR * 1.6)
            let im = SCNMaterial(); im.lightingModel = .constant; im.diffuse.contents = Self.irisImage(irisLook); im.transparencyMode = .aOne; im.isDoubleSided = true
            plane.materials = [im]
            let iris = SCNNode(geometry: plane); iris.position = SCNVector3(0, 0, 0.045); eye.addChildNode(iris); irises.append(iris)
            Self.add(eye, SCNSphere(radius: eyeR * 0.24), Self.constant(1, 1, 1), SCNVector3(eyeR * 0.32, eyeR * 0.42, 0.06))
            Self.add(eye, SCNSphere(radius: eyeR * 0.1), Self.constant(1, 1, 1, 0.85), SCNVector3(-eyeR * 0.3, -eyeR * 0.35, 0.06))
            Self.add(eye, Self.arc(eyeR * 2.05, 0.045, 0.024, up: true), ink, SCNVector3(0, eyeR * 0.72, 0.04))
            let closed = Self.add(face, Self.arc(0.16, 0.045, 0.028, up: false), ink, SCNVector3(ex, ey, 0.02)); closed.fade(to: 0); closedEyes.append(closed)
            Self.add(brows, Self.arc(0.14, 0.03, 0.016, up: true), ink, SCNVector3(ex * 0.95, 0, 0))
            let pink = Self.constant(1, 0.5, 0.55, 0.35); pink.blendMode = .alpha; pink.writesToDepthBuffer = false
            pink.colorBufferWriteMask = [.red, .green, .blue]       // On the body, never a hole in it: what is behind Nimbus stays hidden.
            Self.add(blush, SCNSphere(radius: 0.1), pink, SCNVector3(side * 0.43, -0.07, -0.04), scale: SCNVector3(1.3, 0.55, 0.3))
        }
        brows.position = SCNVector3(0, 0.37, 0); face.addChildNode(brows); face.addChildNode(blush)
        smile.geometry = Self.arc(0.15, 0.04, 0.018, up: false); smile.geometry?.firstMaterial = ink; smile.position = SCNVector3(0, -0.06, 0.03); face.addChildNode(smile)
        openMouth.geometry = Self.mouth(0.15, 0.1); openMouth.geometry?.firstMaterial = Self.gloss(0.85, 0.32, 0.36); openMouth.position = SCNVector3(0, -0.04, 0.03)
        face.addChildNode(openMouth)
        roundMouth.geometry = SCNSphere(radius: 0.035); roundMouth.geometry?.firstMaterial = Self.gloss(0.5, 0.15, 0.2); roundMouth.position = SCNVector3(0, -0.09, 0.02)
        face.addChildNode(roundMouth)
        // Round glasses for reading.
        let frame = Self.matte(0.12, 0.12, 0.15)
        for side in [-1.0, 1.0] as [CGFloat] {
            Self.add(glasses, SCNTorus(ringRadius: 0.15, pipeRadius: 0.016), frame, SCNVector3(side * 0.25, 0.1, 0.07), euler: SCNVector3(Double.pi / 2, 0, 0))
        }
        Self.add(glasses, SCNCapsule(capRadius: 0.012, height: 0.17), frame, SCNVector3(0, 0.12, 0.07), euler: SCNVector3(0, 0, Double.pi / 2))
        glasses.fade(to: 0); face.addChildNode(glasses)
    }

    private func buildLimbs() {
        let toe = Self.constant(0.3, 0.3, 0.45, 0.5)
        for i in 0..<2 {
            let hand = SCNNode(); hand.simdPosition = baseHands[i]
            Self.add(hand, SCNSphere(radius: CGFloat(shape.handRadius)), fur, SCNVector3(0, 0, 0))
            body.addChildNode(hand); hands.append(hand)
            let foot = SCNNode(); foot.simdPosition = baseFeet[i]
            let pad = Self.add(foot, SCNSphere(radius: 0.18), fur, SCNVector3(0, 0, 0), scale: SCNVector3(1.1, 0.8, 1.15))
            for k in [-1.0, 0.0, 1.0] as [CGFloat] {
                Self.add(pad, SCNCapsule(capRadius: 0.006, height: 0.07), toe, SCNVector3(k * 0.06, -0.03, 0.18), euler: SCNVector3(0.4, 0, 0))
            }
            // Feet stand on the ground: they do not rise when the body squashes or breathes.
            addChildNode(foot); feet.append(foot)
            // Stems: from inside the body out to each hand, and down to each foot.
            let arm = SCNNode(geometry: SCNCapsule(capRadius: CGFloat(shape.handRadius) * 0.55, height: 1))
            arm.geometry?.materials = [fur]
            arm.isHidden = true; body.addChildNode(arm); arms.append(arm)
            armRoots.append(Self.inside(shape, from: baseHands[i], toward: [0, baseHands[i].y, baseHands[i].z * 0.5],
                                        depth: shape.handRadius * 0.8))
            let leg = SCNNode(geometry: SCNCylinder(radius: 0.07, height: 1)); leg.geometry?.materials = [fur]
            leg.isHidden = true; addChildNode(leg); legs.append(leg)
            legRoots.append(Self.inside(shape, from: baseFeet[i], toward: [baseFeet[i].x * 0.8, 0, baseFeet[i].z * 0.6]))
        }
        if shape == .snowball {
            // Ear muffs: a band over the top and two soft pink pads.
            body.addChildNode(muffs)
            Self.add(muffs, SCNTorus(ringRadius: 0.84, pipeRadius: 0.035), Self.matte(0.25, 0.31, 0.66), SCNVector3(0, 0.48, 0.05),
                     scale: SCNVector3(1, 1.05, 1), euler: SCNVector3(Double.pi / 2, 0, 0))
            for side in [-1.0, 1.0] as [CGFloat] {
                Self.add(muffs, SCNSphere(radius: 0.17), Self.matte(0.95, 0.61, 0.69), SCNVector3(side * 0.8, 0.55, 0.05), scale: SCNVector3(0.6, 1, 1))
            }
        }
    }

    /// A point just inside the body, found by walking from `from` toward `toward`.
    private static func inside(_ shape: PetShape, from: SIMD3<Float>, toward: SIMD3<Float>, depth: Float = 0.03) -> SIMD3<Float> {
        for step in 0...40 {
            let p = from + (toward - from) * Float(step) / 40
            if CloudMesh.distance(puffs: shape.puffs, to: p) < -depth { return p }
        }
        return toward
    }

    /// A soft dark ellipse on the ground under the feet.
    private func buildShadow() {
        let side = 64
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let colours = [NSColor(white: 0, alpha: 1).cgColor, NSColor(white: 0, alpha: 0).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colours, locations: [0, 1]),
                  let context = NSGraphicsContext.current?.cgContext else { return false }
            context.drawRadialGradient(gradient, startCenter: CGPoint(x: rect.midX, y: rect.midY), startRadius: 0,
                                       endCenter: CGPoint(x: rect.midX, y: rect.midY), endRadius: rect.width / 2, options: [])
            return true
        }
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = image
        material.writesToDepthBuffer = false
        material.blendMode = .alpha
        let plane = SCNPlane(width: shape == .cloud ? 1.9 : 1.5, height: 0.55)
        plane.materials = [material]
        shadowNode.geometry = plane
        shadowNode.eulerAngles.x = -.pi / 2
        shadowNode.position = SCNVector3(0, CGFloat(Self.feetBottom(shape)) - 0.004, 0.15)
        shadowNode.opacity = 0.32
        shadowNode.renderingOrder = -1
        addChildNode(shadowNode)
    }

    /// The lowest point of the feet, in Nimbus's own space.
    static func feetBottom(_ shape: PetShape) -> Float { shape.feet[0].y - 0.18 * 0.8 }

    private func buildProps() {

        // What each look brings along.
        let lightning = SCNNode(), bolt = Self.constant(0.95, 0.85, 1)
        var q = SeededRandom(seed: 5)
        for (cx, cy) in [(-0.45, 0.5), (0.5, 0.6), (-0.9, 0.1), (0.95, 0.0), (-0.2, 0.75), (0.25, 0.3)] as [(Double, Double)] {
            var p = SIMD2(cx, cy)
            for _ in 0..<4 {
                let n = SIMD2(p.x + Double.random(in: -0.09...0.09, using: &q), p.y - 0.06 - Double.random(in: 0...0.05, using: &q))
                Self.add(lightning, SCNCapsule(capRadius: 0.013, height: simd_length(n - p)), bolt, SCNVector3((p.x + n.x) / 2, (p.y + n.y) / 2, 0.62),
                         euler: SCNVector3(0, 0, atan2(n.x - p.x, p.y - n.y)))
                p = n
            }
        }
        body.addChildNode(lightning); extras[.lightning] = lightning
        let rainbow = SCNNode()
        for (i, c) in [(1, 0.5, 0.55), (1, 0.75, 0.45), (1, 0.95, 0.5), (0.55, 0.9, 0.6), (0.5, 0.75, 1.0), (0.7, 0.55, 1.0)].enumerated() {
            let m = Self.constant(c.0, c.1, c.2, 0.55); m.blendMode = .alpha
            Self.add(rainbow, SCNTorus(ringRadius: 0.95 - CGFloat(i) * 0.06, pipeRadius: 0.03), m, SCNVector3(0.85, 0.35, -0.45), euler: SCNVector3(Double.pi / 2, 0, 0))
        }
        let drop = Self.gloss(0.85, 0.92, 1, alpha: 0.4)
        for (x, y) in [(-0.95, 0.05), (-1.1, -0.45), (1.0, -0.25), (0.85, -0.55)] as [(Double, Double)] {
            Self.add(rainbow, SCNSphere(radius: 0.06), drop, SCNVector3(x, y, 0.75), scale: SCNVector3(1, 1.25, 1))
        }
        addChildNode(rainbow); extras[.rainbow] = rainbow
        let stars = SCNNode()
        var s = SeededRandom(seed: 3)
        for _ in 0..<24 {
            Self.add(stars, SCNSphere(radius: Double.random(in: 0.012...0.024, using: &s)), Self.constant(1, 0.95, 0.75),
                     SCNVector3(Double.random(in: -1.1...1.1, using: &s), Double.random(in: -0.4...0.9, using: &s), 0.62))
        }
        body.addChildNode(stars); extras[.stars] = stars
        let snow = SCNNode()
        var f = SeededRandom(seed: 7)
        for _ in 0..<22 {
            Self.add(snow, SCNSphere(radius: Double.random(in: 0.02...0.045, using: &f)), Self.constant(1, 1, 1, 0.95),
                     SCNVector3(Double.random(in: -1.5...1.5, using: &f), Double.random(in: -0.5...1.4, using: &f), Double.random(in: 0.3...0.9, using: &f)))
        }
        addChildNode(snow); extras[.snow] = snow
        for (kind, node) in extras { node.fade(to: kind == irisLook.extra ? 1 : 0) }
    }

    // MARK: Materials and shapes

    private static let noise = """
    float hash3(float3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
    float vnoise(float3 x) { float3 i = floor(x); float3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
      return mix(mix(mix(hash3(i + float3(0,0,0)), hash3(i + float3(1,0,0)), f.x), mix(hash3(i + float3(0,1,0)), hash3(i + float3(1,1,0)), f.x), f.y),
                 mix(mix(hash3(i + float3(0,0,1)), hash3(i + float3(1,0,1)), f.x), mix(hash3(i + float3(0,1,1)), hash3(i + float3(1,1,1)), f.x), f.y), f.z); }
    float fbm(float3 p) { return vnoise(p) * 0.5 + vnoise(p * 2.1) * 0.25 + vnoise(p * 4.3) * 0.125 + vnoise(p * 8.7) * 0.0625; }
    """

    /// Cotton fibres and a soft glow at the edges. The colours are arguments, so one compiled shader serves every look.
    /// Helper functions come first, each section marker on its own line, the arguments after the helpers.
    static func furMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased; m.roughness.contents = 1; m.metalness.contents = 0
        let fragmentNoise = noise.replacingOccurrences(of: "hash3", with: "fhash3").replacingOccurrences(of: "vnoise", with: "fvnoise")
            .replacingOccurrences(of: "fbm", with: "ffbm")
        m.shaderModifiers = [
            .surface: noise + "\n#pragma body\n" + """
            float3 p = _surface.position * 70.0;
            float3 n = float3(vnoise(p) - 0.5, vnoise(p + 7.1) - 0.5, vnoise(p + 13.7) - 0.5);
            float3 q = _surface.position * 9.0;
            float3 m = float3(vnoise(q) - 0.5, vnoise(q + 3.3) - 0.5, vnoise(q + 9.1) - 0.5);
            _surface.normal = normalize(_surface.normal + n * 0.32 + m * 0.12);
            """,
            .fragment: fragmentNoise + "\n#pragma arguments\nfloat3 glowColor;\nfloat3 deepColor;\n#pragma body\n" + """
            float rim = 1.0 - saturate(dot(normalize(_surface.normal), normalize(_surface.view)));
            float f = ffbm(_surface.position * 40.0);
            float3 c = _output.color.rgb;
            c = mix(c * deepColor, c, saturate(_surface.normal.y * 0.5 + 0.7));
            c = max(c, deepColor * 0.55);
            float3 iri = 0.5 + 0.5 * cos(6.2831 * (_surface.normal.x * 0.6 + _surface.normal.y * 0.4 + float3(0.0, 0.33, 0.67)));
            c += pow(rim, 1.4) * glowColor * (1.25 + f * 0.6);
            c += pow(rim, 3.0) * iri * 0.18;
            c += glowColor * 0.12;
            c *= 0.92 + f * 0.16;
            c = 1.0 - exp(-c * 1.55);
            _output.color.rgb = c;
            """]
        m.setValue(SCNVector3(0.8, 0.8, 1), forKey: "glowColor")
        m.setValue(SCNVector3(0.8, 0.8, 0.95), forKey: "deepColor")
        return m
    }

    static func colour(_ c: SIMD3<Float>) -> NSColor { NSColor(srgbRed: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1) }
    static func constant(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = NSColor(srgbRed: r, green: g, blue: b, alpha: a)
        if a < 1 { m.transparencyMode = .aOne }
        return m
    }
    static func gloss(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, alpha: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
        m.roughness.contents = 0.08; m.clearCoat.contents = 1; m.metalness.contents = 0
        if alpha < 1 { m.transparencyMode = .dualLayer; m.blendMode = .alpha }
        return m
    }
    static func matte(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = NSColor(srgbRed: r, green: g, blue: b, alpha: 1); m.roughness.contents = 0.85
        return m
    }

    @discardableResult static func add(_ parent: SCNNode, _ g: SCNGeometry, _ m: SCNMaterial, _ at: SCNVector3, scale: SCNVector3 = SCNVector3(1, 1, 1),
                                       euler: SCNVector3 = SCNVector3(0, 0, 0)) -> SCNNode {
        g.materials = [m]
        let n = SCNNode(geometry: g); n.position = at; n.scale = scale; n.eulerAngles = euler
        parent.addChildNode(n)
        return n
    }

    /// The iris: a coloured ring, lighter at the bottom, and a dark pupil.
    static func irisImage(_ look: PetLook) -> CGImage {
        let size = 128, rect = CGRect(x: 0, y: 0, width: size, height: size), space = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let dark = CGColor(srgbRed: 0.08, green: 0.05, blue: 0.08, alpha: 1)
        ctx.setFillColor(dark); ctx.fillEllipse(in: rect)
        let (inner, outer) = look.iris
        let colours = [CGColor(srgbRed: CGFloat(outer.x), green: CGFloat(outer.y), blue: CGFloat(outer.z), alpha: 1),
                       CGColor(srgbRed: CGFloat(inner.x), green: CGFloat(inner.y), blue: CGFloat(inner.z), alpha: 1)] as CFArray
        let gradient = CGGradient(colorsSpace: space, colors: colours, locations: [0, 1])!
        ctx.saveGState(); ctx.addEllipse(in: rect.insetBy(dx: 5, dy: 5)); ctx.clip()
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 64, y: 128), end: CGPoint(x: 64, y: 0), options: [])
        ctx.restoreGState()
        ctx.setFillColor(dark); ctx.fillEllipse(in: rect.insetBy(dx: 31, dy: 31))
        return ctx.makeImage()!
    }

    static func arc(_ w: CGFloat, _ h: CGFloat, _ t: CGFloat, up: Bool) -> SCNGeometry {
        let s: CGFloat = up ? 1 : -1, p = NSBezierPath()
        p.move(to: CGPoint(x: -w / 2, y: 0))
        p.curve(to: CGPoint(x: w / 2, y: 0), controlPoint1: CGPoint(x: -w / 4, y: s * h * 1.3), controlPoint2: CGPoint(x: w / 4, y: s * h * 1.3))
        p.line(to: CGPoint(x: w / 2 - t * 0.3, y: -s * t * 0.5))
        p.curve(to: CGPoint(x: -w / 2 + t * 0.3, y: -s * t * 0.5), controlPoint1: CGPoint(x: w / 4, y: s * (h * 1.3 - t * 1.5)),
                controlPoint2: CGPoint(x: -w / 4, y: s * (h * 1.3 - t * 1.5)))
        p.close(); p.flatness = 0.001
        let g = SCNShape(path: p, extrusionDepth: 0.01); g.chamferRadius = 0.003
        return g
    }

    static func mouth(_ w: CGFloat, _ h: CGFloat) -> SCNGeometry {
        let p = NSBezierPath()
        p.move(to: CGPoint(x: -w / 2, y: 0))
        p.curve(to: CGPoint(x: w / 2, y: 0), controlPoint1: CGPoint(x: -w / 2.4, y: -h * 1.35), controlPoint2: CGPoint(x: w / 2.4, y: -h * 1.35))
        p.close(); p.flatness = 0.001
        let g = SCNShape(path: p, extrusionDepth: 0.01); g.chamferRadius = 0.004
        return g
    }

    static func heartPath() -> NSBezierPath {
        let p = NSBezierPath()
        p.move(to: CGPoint(x: 0, y: -0.14))
        p.curve(to: CGPoint(x: -0.13, y: 0.06), controlPoint1: CGPoint(x: -0.05, y: -0.08), controlPoint2: CGPoint(x: -0.13, y: -0.04))
        p.curve(to: CGPoint(x: 0, y: 0.06), controlPoint1: CGPoint(x: -0.13, y: 0.15), controlPoint2: CGPoint(x: -0.02, y: 0.15))
        p.curve(to: CGPoint(x: 0.13, y: 0.06), controlPoint1: CGPoint(x: 0.02, y: 0.15), controlPoint2: CGPoint(x: 0.13, y: 0.15))
        p.curve(to: CGPoint(x: 0, y: -0.14), controlPoint1: CGPoint(x: 0.13, y: -0.04), controlPoint2: CGPoint(x: 0.05, y: -0.08))
        p.close(); p.flatness = 0.001
        return p
    }
}

/// The scene around Nimbus: light from the front left, a glow from behind, a soft fill, and a camera.
@MainActor public final class NimbusStage {
    public let scene = SCNScene()
    public let camera = SCNNode()
    public private(set) var nimbus: NimbusNode
    private var renderer: SCNRenderer?

    public init(shape: PetShape, look: PetLook) {
        nimbus = NimbusNode(shape: shape, look: look)
        scene.background.contents = NSColor.clear
        scene.rootNode.addChildNode(nimbus)
        func light(_ type: SCNLight.LightType, _ intensity: CGFloat, _ at: SCNVector3, _ c: NSColor) {
            let l = SCNLight(); l.type = type; l.intensity = intensity; l.color = c
            let n = SCNNode(); n.light = l; n.position = at; n.look(at: SCNVector3(0, 0, 0)); scene.rootNode.addChildNode(n)
        }
        light(.directional, 520, SCNVector3(-2, 3, 5), NSColor(srgbRed: 1, green: 0.98, blue: 0.96, alpha: 1))
        light(.directional, 950, SCNVector3(3, 3, -4), NSColor(srgbRed: 0.9, green: 0.85, blue: 1, alpha: 1))
        light(.directional, 220, SCNVector3(-3, -1, 2), NSColor(srgbRed: 0.85, green: 0.88, blue: 1, alpha: 1))
        light(.ambient, 260, SCNVector3(0, 0, 0), NSColor(srgbRed: 0.95, green: 0.95, blue: 1, alpha: 1))
        let c = SCNCamera()
        c.fieldOfView = 26; c.wantsHDR = true; c.wantsExposureAdaptation = false
        c.bloomIntensity = 0.3; c.bloomThreshold = 0.92; c.bloomBlurRadius = 12; c.exposureOffset = 0.15
        camera.camera = c
        camera.position = SCNVector3(0, 0.4, 7.2); camera.look(at: SCNVector3(0, 0.1, 0))
        scene.rootNode.addChildNode(camera)
    }

    /// An Entrance in progress: Nimbus's visibility, offset, size and turn, and the prop it comes out of. Nil ends it.
    public func entrance(_ frame: PetEntranceFrame?) {
        guard let frame else {
            nimbus.opacity = 1; nimbus.position = SCNVector3(0, 0, 0); nimbus.scale = SCNVector3(1, 1, 1)
            entranceProps.values.forEach { $0.isHidden = true }
            showsProp = false
            return
        }
        nimbus.opacity = CGFloat(frame.shown)
        nimbus.position = SCNVector3(CGFloat(frame.offsetX), CGFloat(frame.offsetY), 0)
        nimbus.scale = SCNVector3(CGFloat(frame.scale), CGFloat(frame.scale), CGFloat(frame.scale))
        nimbus.eulerAngles.z += CGFloat(frame.spin)
        for (kind, node) in entranceProps where kind != frame.prop { node.isHidden = true }
        if let kind = frame.prop, frame.propShown > 0 {
            let node = entranceProps[kind] ?? {
                let made = NimbusProps.entrance(kind, ground: NimbusNode.feetBottom(nimbus.shape))
                scene.rootNode.addChildNode(made); entranceProps[kind] = made
                return made
            }()
            node.isHidden = false
            node.opacity = CGFloat(frame.propShown)
            NimbusProps.open(node, kind, frame.propOpen)
            showsProp = true
        } else {
            if let kind = frame.prop { entranceProps[kind]?.isHidden = true }
            showsProp = false
        }
    }
    /// Whether an Entrance prop is showing now.
    public private(set) var showsProp = false
    private var entranceProps: [EntranceProp: SCNNode] = [:]

    /// Swaps the body for another shape, keeping its place in the scene.
    public func reshape(_ shape: PetShape, look: PetLook) {
        guard shape != nimbus.shape else { return }
        let next = NimbusNode(shape: shape, look: look)
        next.transform = nimbus.transform
        nimbus.removeFromParentNode()
        scene.rootNode.addChildNode(next)
        nimbus = next
    }

    /// A still picture, once the shaders are ready (they compile in the background on first use).
    /// How far up a square view (0 bottom, 1 top) the bottom of the feet is drawn, for each Shape: the Surface line.
    /// Worked out from the camera, so Nimbus stands exactly on its Ledge.
    public static func feetLine(for shape: PetShape, upsideDown: Bool = false) -> CGFloat {
        let key = FootKey(shape: shape, upsideDown: upsideDown)
        if let known = feetLines[key] { return known }
        let eye = SIMD3<Float>(0, 0.4, 7.2), target = SIMD3<Float>(0, 0.1, 0)
        let forward = simd_normalize(target - eye), right = simd_normalize(simd_cross(forward, SIMD3<Float>(0, 1, 0)))
        let up = simd_cross(right, forward), spread = tan(Float(26) / 2 * .pi / 180)
        // Upside down, Nimbus is turned half a turn: its feet are on top.
        let foot = shape.feet[0], centre = upsideDown ? SIMD3<Float>(-foot.x, -foot.y, foot.z) : foot
        let radii = SIMD3<Float>(0.18 * 1.1, 0.18 * 0.8, 0.18 * 1.15)
        var lowest = Float.infinity, highest = -Float.infinity
        for i in 0..<36 {
            for j in 0...18 {
                let around = Float(i) / 36 * 2 * .pi, down = Float(j) / 18 * .pi
                let p = centre + radii * SIMD3<Float>(sin(down) * cos(around), -cos(down), sin(down) * sin(around))
                let v = p - eye
                let y = simd_dot(v, up) / simd_dot(v, forward) / spread
                lowest = min(lowest, y); highest = max(highest, y)
            }
        }
        let line = CGFloat(((upsideDown ? highest : lowest) + 1) / 2)
        feetLines[key] = line
        return line
    }
    private struct FootKey: Hashable {
        let shape: PetShape
        let upsideDown: Bool
    }
    private static var feetLines: [FootKey: CGFloat] = [:]

    public func snapshot(size: CGFloat) async -> CGImage? {
        let r = renderer ?? SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        r.scene = scene; r.pointOfView = camera; renderer = r
        let frame = CGSize(width: size, height: size)
        var image = r.snapshot(atTime: 0, with: frame, antialiasingMode: .multisampling4X)
        for _ in 0..<12 {
            try? await Task.sleep(for: .milliseconds(150))
            let again = r.snapshot(atTime: 0, with: frame, antialiasingMode: .multisampling4X)
            if again.tiffRepresentation == image.tiffRepresentation { break }
            image = again
        }
        return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}

extension SCNNode {
    /// SceneKit still handles a fully transparent part on every frame, so a part that is not seen is hidden as well.
    func fade(to value: CGFloat) {
        if opacity != value { opacity = value }
        if isHidden != (value <= 0.001) { isHidden = value <= 0.001 }
    }
}

