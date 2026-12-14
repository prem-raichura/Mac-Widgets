import AppKit
import MACWidgetsCore
import SceneKit

/// A small object Nimbus holds or uses for a while. Each is made the first time it is needed, then kept.
public enum PropKind: String, Hashable, Sendable, CaseIterable { case book, umbrella, heart, confetti, sparkles }

@MainActor enum NimbusProps {
    /// Where a prop hangs: on the body (it moves with breathing and squash) or on Nimbus as a whole.
    static func onBody(_ kind: PropKind) -> Bool { kind == .book || kind == .sparkles }

    static func make(_ kind: PropKind) -> SCNNode {
        let node = SCNNode()
        node.name = "prop.\(kind.rawValue)"
        switch kind {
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
        case .sparkles:
            for i in 0..<5 {
                let a = Double(i) / 5 * 2 * .pi
                NimbusNode.add(node, SCNSphere(radius: 0.035), NimbusNode.constant(1, 0.92, 0.55), SCNVector3(cos(a) * 0.6, sin(a * 2) * 0.1, sin(a) * 0.5 + 0.2))
            }
        }
        return node
    }
}
