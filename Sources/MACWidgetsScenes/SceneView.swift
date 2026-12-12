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
    }

    private var scene = Scene()
    private var sheets: [SnowSheet] = []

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
        let next = Scene(theme: theme, intensity: intensity, isPaused: isPaused)
        guard next != scene else { return }
        scene = next
        sheets.forEach { $0.removeFromSuperlayer() }
        // A paused scene is taken away. Flakes that hang in the air would look broken.
        sheets = isPaused || theme == .none ? [] : SnowSheet.Depth.allCases.map { SnowSheet($0, intensity: intensity) }
        sheets.forEach { layer?.addSublayer($0) }
        cover()
    }

    public override func layout() {
        super.layout()
        cover()
    }

    private func cover() { sheets.forEach { $0.cover(bounds.size) } }
}

/// One picture with flakes, repeated over the whole view, that glides down for ever.
///
/// Single flakes would need a new picture of the screen up to 120 times a second. For snow, 30 are enough,
/// and only an animation can ask for fewer.
final class SnowSheet: CALayer {
    enum Depth: CaseIterable {
        case far, middle, near

        /// Different sizes and speeds, so that the repeats never line up.
        var tile: CGSize {
            switch self {
            case .far: CGSize(width: 520, height: 610)
            case .middle: CGSize(width: 710, height: 780)
            case .near: CGSize(width: 930, height: 870)
            }
        }
        /// In points per second. What is further away is slower, smaller and fainter.
        var speed: Double { switch self { case .far: 24; case .middle: 40; case .near: 60 } }
        var flakeSize: ClosedRange<Double> { switch self { case .far: 1.8...3.2; case .middle: 3.2...5.6; case .near: 5.5...9.5 } }
        var opacity: Double { switch self { case .far: 0.6; case .middle: 0.78; case .near: 0.92 } }
        /// For an area of 1000 by 1000 points at full intensity.
        var flakes: Double { switch self { case .far: 640; case .middle: 230; case .near: 60 } }
        /// Small flakes need the full resolution. Large soft ones look the same with half of it.
        var scale: CGFloat { self == .near ? 1 : 2 }
    }

    private static let frames = CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)

    private let depth: Depth
    private let glide = CALayer()
    private let picture: CGImage

    init(_ depth: Depth, intensity: Double) {
        self.depth = depth
        picture = Self.draw(depth, intensity: intensity)
        super.init()
        addSublayer(glide)
        let fall = CABasicAnimation(keyPath: "transform.translation.y")
        fall.fromValue = 0
        fall.toValue = -depth.tile.height
        fall.duration = depth.tile.height / depth.speed
        fall.repeatCount = .infinity
        fall.preferredFrameRateRange = Self.frames
        glide.add(fall, forKey: "fall")
        let sway = CABasicAnimation(keyPath: "transform.translation.x")
        sway.fromValue = -9
        sway.toValue = 9
        sway.duration = 300 / depth.speed
        sway.autoreverses = true
        sway.repeatCount = .infinity
        sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        sway.preferredFrameRateRange = Self.frames
        add(sway, forKey: "sway")
        let appear = CABasicAnimation(keyPath: "opacity")
        appear.fromValue = 0
        appear.duration = 1.2
        add(appear, forKey: "appear")
    }

    override init(layer: Any) {
        let other = layer as! SnowSheet
        depth = other.depth
        picture = other.picture
        super.init(layer: layer)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not used") }

    /// Adds the tiles that a larger view needs. The flakes on screen go on without a jump.
    func cover(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let tile = depth.tile
        let columns = Int((size.width / tile.width).rounded(.up)) + 1   // One more for the sway.
        let rows = Int((size.height / tile.height).rounded(.up)) + 2    // To glide into view, and for the shift.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let needed = columns * rows
        while (glide.sublayers?.count ?? 0) < needed {
            let new = CALayer()
            new.contents = picture
            new.actions = ["position": NSNull(), "bounds": NSNull()]
            glide.addSublayer(new)
        }
        for (index, layer) in (glide.sublayers ?? []).enumerated() {
            layer.isHidden = index >= needed
            let column = index % columns
            // Every column starts at another height. Side by side, the same flakes would be easy to spot.
            let shift = (CGFloat(column) * 0.38).truncatingRemainder(dividingBy: 1) * tile.height
            layer.frame = CGRect(x: CGFloat(column) * tile.width - tile.width / 2,
                                 y: CGFloat(index / columns) * tile.height - shift, width: tile.width, height: tile.height)
        }
        CATransaction.commit()
    }

    static func count(_ depth: Depth, intensity: Double) -> Int {
        Int((depth.flakes * intensity * depth.tile.width * depth.tile.height / 1_000_000).rounded())
    }

    /// A flake at the top goes on at the bottom of the next tile, so that no seam shows. None touches the sides.
    private static func draw(_ depth: Depth, intensity: Double) -> CGImage {
        let tile = depth.tile
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = CGContext(data: nil, width: Int(tile.width * depth.scale), height: Int(tile.height * depth.scale), bitsPerComponent: 8, bytesPerRow: 0,
                                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.scaleBy(x: depth.scale, y: depth.scale)
        var numbers = SeededNumbers(seed: UInt64(depth.speed))
        for _ in 0..<count(depth, intensity: intensity) {
            let radius = Double.random(in: depth.flakeSize, using: &numbers) / 2
            let x = Double.random(in: radius...(tile.width - radius), using: &numbers)
            let y = Double.random(in: 0...tile.height, using: &numbers)
            let alpha = depth.opacity * Double.random(in: 0.6...1, using: &numbers)
            let colors = [CGColor(red: 1, green: 1, blue: 1, alpha: alpha), CGColor(red: 1, green: 1, blue: 1, alpha: alpha * 0.8),
                          CGColor(red: 1, green: 1, blue: 1, alpha: 0)]
            let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 0.4, 1])!
            for turn in [-tile.height, 0, tile.height] where (-radius...(tile.height + radius)).contains(y + turn) {
                let centre = CGPoint(x: x, y: y + turn)
                context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre,
                                           endRadius: radius, options: [])
            }
        }
        return context.makeImage()!
    }
}
