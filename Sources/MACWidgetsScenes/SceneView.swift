import AppKit
import MACWidgetsCore
import QuartzCore
import SwiftUI

/// The moving part of a theme, with a clear background. Core Animation draws it, so the app itself has
/// almost nothing to do while it runs.
public struct SceneView: NSViewRepresentable {
    private let theme: VibeTheme
    private let intensity: Double
    private let isPaused: Bool

    public init(theme: VibeTheme, intensity: Double, isPaused: Bool) {
        self.theme = theme
        self.intensity = intensity
        self.isPaused = isPaused
    }

    public func makeNSView(context: Context) -> SceneLayerView { SceneLayerView() }

    public func updateNSView(_ view: SceneLayerView, context: Context) {
        view.show(theme, intensity: intensity, isPaused: isPaused)
    }
}

public final class SceneLayerView: NSView {
    private struct Scene: Equatable {
        var theme = VibeTheme.none
        var intensity = 0.0
        var isPaused = true
        var size = CGSize.zero
    }

    private var scene = Scene()
    private var moving: CALayer?
    private var builtSize = CGSize.zero

    public override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not used") }

    /// Clicks go to whatever is behind the scene.
    public override func hitTest(_ point: NSPoint) -> NSView? { nil }

    public func show(_ theme: VibeTheme, intensity: Double, isPaused: Bool) {
        var next = scene
        next.theme = theme
        next.intensity = intensity
        next.isPaused = isPaused
        apply(next)
    }

    public override func layout() {
        super.layout()
        var next = scene
        next.size = bounds.size
        apply(next)
    }

    private func apply(_ next: Scene) {
        guard next != scene else { return }
        let old = scene
        scene = next
        if let moving, next.size.width > 0, next.size.height > 0, next.theme == old.theme, next.intensity == old.intensity,
           next.isPaused == old.isPaused {
            return resize(moving, to: next.size)
        }
        builtSize = next.size
        moving?.removeFromSuperlayer()
        moving = nil
        // A paused scene is taken away. Flakes that hang in the air would look broken.
        guard !next.isPaused, next.theme != .none, next.size.width > 0, next.size.height > 0 else { return }
        let new = Self.snow(in: next.size, intensity: next.intensity)
        layer?.addSublayer(new)
        moving = new
    }

    /// Goes on with the same flakes, so that nothing blinks while a window is resized.
    private func resize(_ sky: CALayer, to size: CGSize) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sky.frame = CGRect(origin: .zero, size: size)
        sky.sublayers?.forEach { $0.frame = sky.frame }
        if let falling = sky.sublayers?.last as? CAEmitterLayer {
            falling.emitterPosition = CGPoint(x: size.width / 2, y: size.height + 12)
            falling.emitterSize = CGSize(width: size.width * 1.2, height: 0)
            falling.birthRate = Float(size.width / builtSize.width)
            falling.lifetime = Float(size.height / builtSize.height)
        }
        CATransaction.commit()
    }

    /// Flakes per second for a width in points, at three distances.
    public static func flakesPerSecond(width: Double, intensity: Double) -> [Double] {
        let amount = min(width, 4000) / 1000 * intensity
        return [amount * 16, amount * 8, amount * 3]
    }

    /// New flakes come in at the top. At the start, flakes also appear all over the sky once, because it
    /// would stay half empty for half a minute otherwise.
    private static func snow(in size: CGSize, intensity: Double) -> CALayer {
        let sky = CALayer()
        sky.frame = CGRect(origin: .zero, size: size)

        let falling = CAEmitterLayer()
        falling.emitterShape = .line
        falling.emitterPosition = CGPoint(x: size.width / 2, y: size.height + 12)
        falling.emitterSize = CGSize(width: size.width * 1.2, height: 0)
        falling.emitterCells = cells(in: size, intensity: intensity)

        let first = CAEmitterLayer()
        first.emitterShape = .rectangle
        first.emitterMode = .surface
        first.emitterPosition = CGPoint(x: size.width / 2, y: size.height / 2)
        first.emitterSize = size
        let moment = 0.5
        first.emitterCells = cells(in: size, intensity: intensity)
        for cell in first.emitterCells ?? [] { cell.birthRate *= cell.lifetime / Float(moment) }
        let appear = CABasicAnimation(keyPath: "opacity")
        appear.fromValue = 0
        appear.duration = 1.6
        first.add(appear, forKey: "appear")
        DispatchQueue.main.asyncAfter(deadline: .now() + moment) { [weak first] in first?.birthRate = 0 }

        for layer in [first, falling] {
            layer.frame = sky.frame
            layer.beginTime = CACurrentMediaTime()
            sky.addSublayer(layer)
        }
        return sky
    }

    private static func cells(in size: CGSize, intensity: Double) -> [CAEmitterCell] {
        let rates = flakesPerSecond(width: size.width, intensity: intensity)
        // Small flakes are further away: slower and fainter.
        let layers: [(speed: Double, scale: Double, alpha: Float)] = [(26, 0.10, 0.45), (42, 0.18, 0.65), (62, 0.30, 0.85)]
        return zip(rates, layers).map { rate, look in
            let cell = CAEmitterCell()
            cell.contents = flake
            cell.birthRate = Float(rate)
            cell.lifetime = Float((size.height + 24) / (look.speed * 0.75))
            cell.velocity = look.speed
            cell.velocityRange = look.speed * 0.25
            cell.emissionLongitude = -.pi / 2
            cell.emissionRange = .pi / 14
            cell.xAcceleration = 0.6
            cell.scale = look.scale
            cell.scaleRange = look.scale * 0.45
            cell.color = CGColor(red: 1, green: 1, blue: 1, alpha: CGFloat(look.alpha))
            cell.alphaRange = 0.2
            return cell
        }
    }

    /// A soft white dot.
    private static let flake: CGImage = {
        let side = 32
        let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let colors = [CGColor(red: 1, green: 1, blue: 1, alpha: 1), CGColor(red: 1, green: 1, blue: 1, alpha: 0.85),
                      CGColor(red: 1, green: 1, blue: 1, alpha: 0)]
        let gradient = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 0.45, 1])!
        let centre = CGPoint(x: side / 2, y: side / 2)
        context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre,
                                   endRadius: CGFloat(side) / 2, options: [])
        return context.makeImage()!
    }()
}
