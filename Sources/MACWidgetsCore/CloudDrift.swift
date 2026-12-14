import CoreGraphics
import Foundation

/// A sleeping cloud crossing the sky: one side to the other in 40 to 80 seconds, at a random height, gently up and down,
/// then a pause of 5 to 25 seconds before it comes back the other way. Positions are the cloud's middle.
public struct CloudDrift: Sendable {
    private struct Pass { var start, length, pause: Double; var rightward: Bool; var height, wave, period: CGFloat }

    public let width: CGFloat, height: CGFloat
    private var random: SeededRandom
    private var passes: [Pass] = []

    public init(seed: UInt64, width: CGFloat, height: CGFloat) {
        self.width = width; self.height = height
        random = SeededRandom(seed: seed)
    }

    /// Nil while the sky is empty between two passes.
    public mutating func position(at t: Double) -> CGPoint? {
        while (passes.last.map { $0.start + $0.length + $0.pause } ?? 0) <= t { addPass() }
        guard let pass = passes.last(where: { $0.start <= t }), t < pass.start + pass.length else { return nil }
        let progress = CGFloat((t - pass.start) / pass.length)
        let x = pass.rightward ? progress * width : (1 - progress) * width
        let y = pass.height + pass.wave * sin(CGFloat(t - pass.start) * 2 * .pi / pass.period)
        return CGPoint(x: x, y: y)
    }

    private mutating func addPass() {
        let start = passes.last.map { $0.start + $0.length + $0.pause } ?? 0
        passes.append(Pass(start: start, length: Double.random(in: 40...80, using: &random), pause: Double.random(in: 5...25, using: &random),
                           rightward: passes.last.map { !$0.rightward } ?? Bool.random(using: &random),
                           height: height * CGFloat.random(in: 0.2...0.7, using: &random), wave: CGFloat.random(in: 6...14, using: &random),
                           period: CGFloat.random(in: 8...14, using: &random)))
        if passes.count > 8 { passes.removeFirst() }
    }
}
