import AppKit
import MACWidgetsCore
import SceneKit

/// A small object Nimbus holds or uses for a while. Each is made the first time it is needed, then kept.
public enum PropKind: String, Hashable, Sendable, CaseIterable {
    case book, umbrella, heart, confetti, sparkles, blanket, lamp, keyboard, cup
    case laptop, workstation, notebook, brush, cinemaSeat
}

@MainActor enum NimbusProps {
    /// The prop of an Entrance, standing on the ground line (`ground`, in body units). Opened by `open(_:_:_:)`.
    static func entrance(_ kind: EntranceProp, ground: Float) -> SCNNode {
        let node = SCNNode(), g = CGFloat(ground)
        node.name = "entrance.\(kind.rawValue)"
        let frame = NimbusNode.matte(0.95, 0.93, 0.9), soft = NimbusNode.matte(0.78, 0.74, 0.95)
        switch kind {
        case .door:
            // Behind Nimbus and a little larger than it, so it steps out of the doorway.
            node.position = SCNVector3(0, 0, -0.7)
            for x in [-0.98, 0.98] { NimbusNode.add(node, SCNBox(width: 0.1, height: 2.3, length: 0.12, chamferRadius: 0.03), frame, SCNVector3(x, g + 1.15, 0)) }
            NimbusNode.add(node, SCNBox(width: 2.06, height: 0.12, length: 0.12, chamferRadius: 0.03), frame, SCNVector3(0, g + 2.3, 0))
            NimbusNode.add(node, SCNPlane(width: 1.86, height: 2.24), NimbusNode.constant(1, 0.9, 0.7), SCNVector3(0, g + 1.12, -0.03)).name = "light"
            let hinge = SCNNode(); hinge.name = "leaf"; hinge.position = SCNVector3(-0.93, g + 1.12, 0.02); node.addChildNode(hinge)
            NimbusNode.add(hinge, SCNBox(width: 1.86, height: 2.24, length: 0.05, chamferRadius: 0.01), soft, SCNVector3(0.93, 0, 0))
        case .portal:
            node.position = SCNVector3(0, g + 0.85, -0.3)
            NimbusNode.add(node, SCNTorus(ringRadius: 0.78, pipeRadius: 0.06), NimbusNode.constant(0.62, 0.56, 1), SCNVector3(0, 0, 0), euler: SCNVector3(CGFloat.pi / 2, 0, 0))
            let glow = SCNPlane(width: 1.5, height: 1.5); glow.cornerRadius = 0.75
            NimbusNode.add(node, glow, NimbusNode.constant(0.55, 0.5, 1, 0.45), SCNVector3(0, 0, -0.02))
        case .elevator:
            node.position = SCNVector3(0, 0, -0.9)
            NimbusNode.add(node, SCNBox(width: 2.1, height: 2.4, length: 0.6, chamferRadius: 0.06), frame, SCNVector3(0, g + 1.2, 0))
            for (name, x) in [("left", -0.49), ("right", 0.49)] {
                NimbusNode.add(node, SCNBox(width: 0.97, height: 2.2, length: 0.04, chamferRadius: 0.01), soft, SCNVector3(x, g + 1.15, 0.32)).name = name
            }
        case .tunnel:
            node.position = SCNVector3(0, g + 0.01, 0.1)
            NimbusNode.add(node, SCNTorus(ringRadius: 0.7, pipeRadius: 0.08), NimbusNode.constant(0.62, 0.56, 1), SCNVector3(0, 0, 0))
            NimbusNode.add(node, SCNCylinder(radius: 0.68, height: 0.01), NimbusNode.constant(0.12, 0.08, 0.25), SCNVector3(0, -0.005, 0))
        case .fold:
            node.position = SCNVector3(-0.8, g + 0.85, 1.4)      // In front of the whole of Nimbus, face included.
            let sheet = SCNPlane(width: 1.6, height: 1.7); sheet.firstMaterial = NimbusNode.constant(0.8, 0.76, 1, 0.85)
            sheet.firstMaterial?.isDoubleSided = true
            let hinge = SCNNode(); hinge.name = "sheet"; node.addChildNode(hinge)
            let leaf = SCNNode(geometry: sheet); leaf.position = SCNVector3(0.8, 0, 0); hinge.addChildNode(leaf)
        case .curtain:
            node.position = SCNVector3(0, g + 0.95, 1.4)      // In front of the whole of Nimbus, face included.
            for (name, x) in [("left", -0.62), ("right", 0.62)] {
                let cloth = SCNPlane(width: 1.25, height: 2.1); cloth.firstMaterial = NimbusNode.matte(0.62, 0.46, 0.86); cloth.firstMaterial?.isDoubleSided = true
                let side = SCNNode(geometry: cloth); side.name = name; side.position = SCNVector3(x, 0, 0); node.addChildNode(side)
            }
        }
        return node
    }

    /// How open an Entrance prop is, 0 shut to 1 open.
    static func open(_ node: SCNNode, _ kind: EntranceProp, _ amount: Double) {
        let a = CGFloat(amount)
        switch kind {
        case .door:
            node.childNode(withName: "leaf", recursively: false)?.eulerAngles.y = -a * 1.7
            node.childNode(withName: "light", recursively: false)?.opacity = a
        case .portal: node.scale = SCNVector3(0.3 + 0.7 * a, 0.3 + 0.7 * a, 1)
        case .elevator:
            node.childNode(withName: "left", recursively: false)?.position.x = -0.49 - a * 0.95
            node.childNode(withName: "right", recursively: false)?.position.x = 0.49 + a * 0.95
        case .tunnel: break
        case .fold: node.childNode(withName: "sheet", recursively: false)?.eulerAngles.y = -a * .pi / 2
        case .curtain:
            node.childNode(withName: "left", recursively: false)?.position.x = -0.62 - a * 0.75
            node.childNode(withName: "right", recursively: false)?.position.x = 0.62 + a * 0.75
        }
    }

    /// Where a prop hangs: on the body (it moves with breathing and squash) or on Nimbus as a whole.
    static func onBody(_ kind: PropKind) -> Bool {
        [.book, .sparkles, .blanket, .keyboard, .cup, .laptop, .workstation, .notebook, .brush].contains(kind)
    }

    static func make(_ kind: PropKind) -> SCNNode {
        let node = SCNNode()
        node.name = "prop.\(kind.rawValue)"
        switch kind {
        case .laptop, .workstation:
            let metal = NimbusNode.matte(0.42, 0.48, 0.64)
            let dark = NimbusNode.matte(0.12, 0.15, 0.26)
            NimbusNode.add(node, SCNBox(width: 1.05, height: 0.07, length: 0.43, chamferRadius: 0.03), metal, SCNVector3(0, -0.57, 0.96))
            if kind == .laptop {
                let lid = NimbusNode.add(node, SCNBox(width: 1, height: 0.51, length: 0.06, chamferRadius: 0.03),
                                         metal, SCNVector3(0, -0.3, 1.2), euler: SCNVector3(0.2, 0, 0))
                NimbusNode.add(lid, SCNSphere(radius: 0.071), NimbusNode.constant(0.9, 0.95, 1), SCNVector3(0, 0, 0.02), scale: SCNVector3(1, 1, 0.3))
            } else {
                NimbusNode.add(node, SCNBox(width: 0.15, height: 0.3, length: 0.1, chamferRadius: 0.02), metal, SCNVector3(0, -0.45, 1.08))
                NimbusNode.add(node, SCNBox(width: 1.12, height: 0.46, length: 0.1, chamferRadius: 0.04), dark, SCNVector3(0, -0.22, 1.1))
                for i in 0..<3 {
                    NimbusNode.add(node, SCNBox(width: 0.65 - CGFloat(i) * 0.15, height: 0.036, length: 0.01, chamferRadius: 0.005),
                                   NimbusNode.constant(0.44, 0.98, 0.73), SCNVector3(-0.1, -0.1 - CGFloat(i) * 0.11, 1.16))
                }
            }
        case .notebook:
            let binding = NimbusNode.matte(0.22, 0.46, 0.8)
            NimbusNode.add(node, SCNBox(width: 0.88, height: 0.44, length: 0.065, chamferRadius: 0.03), binding, SCNVector3(0, -0.3, 1))
            for x in [-0.205, 0.205] as [CGFloat] {
                NimbusNode.add(node, SCNBox(width: 0.38, height: 0.36, length: 0.02, chamferRadius: 0.01),
                               NimbusNode.matte(1, 0.96, 0.82), SCNVector3(x, -0.3, 1.04))
            }
            NimbusNode.add(node, SCNCapsule(capRadius: 0.03, height: 0.48), NimbusNode.matte(1, 0.54, 0.1),
                           SCNVector3Zero, euler: SCNVector3(0, 0, -0.4)).name = "pen"
        case .brush:
            NimbusNode.add(node, SCNCapsule(capRadius: 0.043, height: 0.7), NimbusNode.matte(0.68, 0.36, 0.19), SCNVector3(0, 0.12, 0))
            NimbusNode.add(node, SCNCylinder(radius: 0.068, height: 0.14), NimbusNode.matte(0.7, 0.75, 0.9), SCNVector3(0, 0.39, 0))
            NimbusNode.add(node, SCNCone(topRadius: 0.025, bottomRadius: 0.1, height: 0.21), NimbusNode.gloss(1, 0.27, 0.35), SCNVector3(0, 0.55, 0))
        case .cinemaSeat:
            let velvet = NimbusNode.matte(0.71, 0.12, 0.24)
            NimbusNode.add(node, SCNBox(width: 2.04, height: 1.6, length: 0.32, chamferRadius: 0.16), velvet, SCNVector3(0, -0.03, -0.68))
            for x in [-0.93, 0.93] as [CGFloat] {
                NimbusNode.add(node, SCNBox(width: 0.32, height: 0.65, length: 1.15, chamferRadius: 0.14), velvet, SCNVector3(x, -0.51, 0.14))
            }
        case .keyboard:
            let base = NimbusNode.add(node, SCNBox(width: 1.06, height: 0.35, length: 0.075, chamferRadius: 0.035),
                                      NimbusNode.matte(0.2, 0.22, 0.42), SCNVector3(0, -0.32, 1.02), euler: SCNVector3(-0.82, 0, 0))
            let key = SCNBox(width: 0.105, height: 0.09, length: 0.03, chamferRadius: 0.012)
            let ivory = NimbusNode.matte(0.9, 0.94, 1)
            for row in [-1, 1] {
                for column in -3...3 {
                    NimbusNode.add(base, key, ivory, SCNVector3(CGFloat(column) * 0.135, CGFloat(row) * 0.065, 0.05))
                }
            }
        case .cup:
            NimbusNode.add(node, SCNBox(width: 0.46, height: 0.12, length: 0.33, chamferRadius: 0.025),
                           NimbusNode.matte(0.23, 0.44, 0.81), SCNVector3(-0.76, -0.77, 0.52))
            let mug = SCNNode()
            mug.name = "mug"
            node.addChildNode(mug)
            let ceramic = NimbusNode.gloss(0.95, 0.49, 0.22)
            NimbusNode.add(mug, SCNCylinder(radius: 0.19, height: 0.32), ceramic, SCNVector3Zero)
            NimbusNode.add(mug, SCNCylinder(radius: 0.16, height: 0.01), NimbusNode.matte(0.28, 0.14, 0.08), SCNVector3(0, 0.16, 0))
            NimbusNode.add(mug, SCNTorus(ringRadius: 0.086, pipeRadius: 0.025), ceramic, SCNVector3(0.2, 0, 0),
                           euler: SCNVector3(CGFloat.pi / 2, 0, 0))
        case .book:
            NimbusNode.add(node, SCNBox(width: 0.5, height: 0.34, length: 0.04, chamferRadius: 0.01), NimbusNode.matte(0.25, 0.36, 0.85),
                           SCNVector3(0, -0.2, 0.95), euler: SCNVector3(-0.55, 0, 0))
        case .umbrella:
            NimbusNode.add(node, SCNCone(topRadius: 0.02, bottomRadius: 0.75, height: 0.32), NimbusNode.matte(0.36, 0.48, 0.95), SCNVector3(0.2, 1.55, 0))
            NimbusNode.add(node, SCNCapsule(capRadius: 0.02, height: 0.9), NimbusNode.matte(0.3, 0.3, 0.35), SCNVector3(0.2, 1.1, 0.05))
        case .heart:
            let heart = SCNShape(path: NimbusNode.heartPath(), extrusionDepth: 0.06)
            heart.chamferRadius = 0.02
            NimbusNode.add(node, heart, NimbusNode.gloss(0.95, 0.35, 0.45), SCNVector3(0, 0, 0))
            node.position = SCNVector3(0.85, 1.35, 0.3)
        case .confetti:
            var random = SeededRandom(seed: 9)
            let colours: [(CGFloat, CGFloat, CGFloat)] = [(1, 0.45, 0.55), (1, 0.75, 0.3), (0.45, 0.8, 1), (0.6, 0.5, 1), (0.4, 0.9, 0.6)]
            for i in 0..<20 {
                let c = colours[i % colours.count], a = Double(i) / 20 * 2 * .pi
                NimbusNode.add(node, SCNBox(width: 0.05, height: 0.1, length: 0.01, chamferRadius: 0.005), NimbusNode.matte(c.0, c.1, c.2),
                               SCNVector3(cos(a) * 1.3, 0.2 + Double.random(in: 0...1.1, using: &random), sin(a) * 0.6 + 0.3),
                               euler: SCNVector3(Double(i), Double(i) * 0.7, Double(i) * 1.3))
            }
        case .lamp:
            // A small lamp beside Nimbus: a stand and a warm glowing shade.
            NimbusNode.add(node, SCNCylinder(radius: 0.03, height: 0.9), NimbusNode.matte(0.35, 0.33, 0.4), SCNVector3(1.3, -0.4, 0.4))
            NimbusNode.add(node, SCNCylinder(radius: 0.16, height: 0.03), NimbusNode.matte(0.35, 0.33, 0.4), SCNVector3(1.3, -0.84, 0.4))
            NimbusNode.add(node, SCNCone(topRadius: 0.1, bottomRadius: 0.22, height: 0.24), NimbusNode.constant(1, 0.86, 0.55), SCNVector3(1.3, 0.1, 0.4))
        case .blanket:
            // A soft knitted blanket over the lower body, tucked round the front.
            // Draped in front of the body (it is fluffy and round, so the blanket sits outside it), with a soft hem.
            // A soft rounded lump over the lower front, and a lighter folded edge along its top.
            NimbusNode.add(node, SCNSphere(radius: 1), NimbusNode.matte(0.66, 0.58, 0.92), SCNVector3(0, -0.66, 0.55), scale: SCNVector3(1.3, 0.36, 0.62))
            NimbusNode.add(node, SCNSphere(radius: 1), NimbusNode.matte(0.9, 0.86, 1), SCNVector3(0, -0.36, 0.62), scale: SCNVector3(1.22, 0.1, 0.58))
        case .sparkles:
            for i in 0..<5 {
                let a = Double(i) / 5 * 2 * .pi
                NimbusNode.add(node, SCNSphere(radius: 0.035), NimbusNode.constant(1, 0.92, 0.55), SCNVector3(cos(a) * 0.6, sin(a * 2) * 0.1, sin(a) * 0.5 + 0.2))
            }
        }
        return node
    }
}
