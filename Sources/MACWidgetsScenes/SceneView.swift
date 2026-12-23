import AppKit
import MACWidgetsCards
import MACWidgetsCore
import QuartzCore
import SwiftUI

/// The moving part of a theme, with a clear background. Core Animation draws it, so the app itself has
/// almost nothing to do while it runs.
public struct SceneView: NSViewRepresentable {
    private let theme: VibeTheme
    private let intensity: Double
    private let isPaused: Bool

    private let tracksVisibility: Bool
    /// The still picture is drawn under it: only then do the record and reels turn over it.
    private let hasPicture: Bool
    /// Over a season by day.
    private let inDaylight: Bool

    public init(theme: VibeTheme, intensity: Double, isPaused: Bool, tracksVisibility: Bool = false, hasPicture: Bool = true, inDaylight: Bool = false) {
        self.inDaylight = inDaylight
        self.tracksVisibility = tracksVisibility
        self.hasPicture = hasPicture
        self.theme = theme
        self.intensity = intensity
        self.isPaused = isPaused
    }

    public func makeNSView(context: Context) -> SceneLayerView { SceneLayerView() }

    public func updateNSView(_ view: SceneLayerView, context: Context) {
        view.tracksVisibility = tracksVisibility
        view.show(theme, intensity: intensity, isPaused: isPaused, hasPicture: hasPicture, inDaylight: inDaylight)
    }
}

public final class SceneLayerView: NSView {
    private struct Scene: Equatable {
        var theme = VibeTheme.none
        var intensity = 0.0
        var isPaused = true
        var hasPicture = true
        var light: Daylight?
    }

    // Only editor windows follow occlusion. The desktop and saver have their own lifecycles.
    var tracksVisibility = false {
        didSet { if tracksVisibility != oldValue { followWindow() } }
    }
    private var scene = Scene()
    private var displayed = Scene()
    private var sheets: [SeasonSheet] = []
    private var lights: [CALayer] = []

    public override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not used") }

    /// Clicks go to whatever is behind the scene.
    public override func hitTest(_ point: NSPoint) -> NSView? { nil }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if tracksVisibility { followWindow() }
    }

    private func followWindow() {
        let center = NotificationCenter.default
        let name = NSWindow.didChangeOcclusionStateNotification
        center.removeObserver(self, name: name, object: nil)
        if tracksVisibility, let window {
            center.addObserver(self, selector: #selector(windowVisibilityChanged(_:)), name: name, object: window)
        }
        refresh()
    }

    public func show(_ theme: VibeTheme, intensity: Double, isPaused: Bool, hasPicture: Bool = true, inDaylight: Bool = false) {
        scene = Scene(theme: theme, intensity: intensity, isPaused: isPaused, hasPicture: hasPicture, light: inDaylight ? theme.daylight : nil)
        refresh()
    }

    @objc private func windowVisibilityChanged(_ notification: Notification) { refresh() }

    private func refresh() {
        var next = scene
        if tracksVisibility, window?.occlusionState.contains(.visible) != true { next.isPaused = true }
        guard next != displayed else { return }
        displayed = next
        sheets.forEach { $0.removeFromSuperlayer() }
        lights.forEach { $0.removeFromSuperlayer() }
        sheets = []
        lights = []
        guard !next.isPaused, next.theme != .none else { return }
        if next.theme.skyPalette != nil && next.theme.festival == nil && !next.theme.isRetro {
            lights = (0..<SkyLight.count).map { skyLight(band: $0, scene: next) }
            lights.forEach { layer?.addSublayer($0) }
        } else {
            sheets = SeasonSheet.Depth.allCases.map { SeasonSheet($0, theme: next.theme, intensity: next.intensity, light: next.light) }
            sheets.forEach { layer?.addSublayer($0) }
            // The record spins and the reels turn, exactly over the still picture's.
            if next.hasPicture, next.theme == .vinyl || next.theme == .cassette {
                let holder = CALayer()
                holder.name = "spin"
                holder.actions = ["position": NSNull(), "bounds": NSNull()]
                layer?.addSublayer(holder)
                lights = [holder]
            }
        }
        cover()
    }

    public override func layout() {
        super.layout()
        cover()
    }

    private func cover() {
        sheets.forEach { $0.cover(bounds.size) }
        if let spin = lights.first(where: { $0.name == "spin" }) { place(spin); return }
        guard !lights.isEmpty else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for light in lights {
            // Overdraw both edges so the clouds never reveal a vertical seam.
            light.frame = displayed.theme == .stars ? bounds : bounds.insetBy(dx: -48, dy: 0)
        }
        CATransaction.commit()
    }

    /// The turning record (Vinyl) or the two reels (Cassette), each turning about its own centre.
    private func place(_ holder: CALayer) {
        let size = bounds.size
        guard size.width > 0, size.height > 0 else { return }
        let vinyl = displayed.theme == .vinyl
        let rects = vinyl ? [RetroLayout.record(in: size)] : RetroLayout.reels(in: size)
        // AppKit layers count from the bottom; the pictures from the top.
        func flipped(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: size.height - r.maxY, width: r.width, height: r.height) }
        let union = rects.dropFirst().reduce(flipped(rects[0])) { $0.union(flipped($1)) }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        holder.frame = union
        if holder.sublayers?.count != rects.count || holder.sublayers?.first?.bounds.width != rects[0].width {
            holder.sublayers?.forEach { $0.removeFromSuperlayer() }
            for _ in rects {
                let part = CALayer()
                part.contents = RetroLayout.image(vinyl ? RetroLayout.drawRecord : RetroLayout.drawReel, side: rects[0].width)
                let turn = CABasicAnimation(keyPath: "transform.rotation.z")
                turn.fromValue = 0
                turn.toValue = -2 * Double.pi
                turn.duration = vinyl ? 1.8 : 3     // 33⅓ turns a minute; reels a little slower.
                turn.repeatCount = .infinity
                turn.preferredFrameRateRange = CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
                part.add(turn, forKey: "turn")
                holder.addSublayer(part)
            }
        }
        for (part, rect) in zip(holder.sublayers ?? [], rects) {
            let r = flipped(rect)
            part.frame = CGRect(x: r.minX - union.minX, y: r.minY - union.minY, width: r.width, height: r.height)
        }
        CATransaction.commit()
    }

    /// Render each transparent layer once. Only the compositor changes its brightness and position.
    private func skyLight(band: Int, scene: Scene) -> CALayer {
        let layer = CALayer()
        let view = SkyLight(theme: scene.theme, band: band).frame(width: 1440, height: 900)
        layer.contents = ImageRenderer(content: view).cgImage
        let stars = scene.theme == .stars
        let sunset = scene.theme == .sunset
        let index = Double(band)
        func animate(_ key: String, path: String, from: Double, to: Double, duration: Double) {
            let animation = CABasicAnimation(keyPath: path)
            animation.fromValue = from
            animation.toValue = to
            animation.duration = duration
            animation.autoreverses = true
            animation.repeatCount = .infinity
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 12, maximum: 30, preferred: 24)
            layer.add(animation, forKey: key)
        }
        let high = scene.intensity
        let low = high * (stars ? 0.14 : (sunset ? 0.64 : 0.32))
        let reverse = band.isMultiple(of: 2)
        animate("light", path: "opacity", from: reverse ? high : low, to: reverse ? low : high,
                duration: (stars ? 2.1 : 6.5) + index * 1.3)
        if !stars {
            let travel = (reverse ? 1.0 : -1.0) * (22 + 10 * index)
            animate("drift", path: "transform.translation.x", from: -travel, to: travel,
                    duration: (sunset ? 22 : 10) + 3 * index)
        }
        return layer
    }
}

/// A seamless sheet of petals, raindrops, leaves or snow. Core Animation moves the whole sheet.
///
/// Single flakes would need a new picture of the screen up to 120 times a second. For snow, 30 are enough,
/// and only an animation can ask for fewer.
final class SeasonSheet: CALayer {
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

    init(_ depth: Depth, theme: VibeTheme = .snow, intensity: Double, light: Daylight? = nil) {
        self.depth = depth
        picture = Self.draw(depth, theme: theme, intensity: intensity, light: light)
        super.init()
        addSublayer(glide)
        let fall = CABasicAnimation(keyPath: "transform.translation.y")
        fall.fromValue = 0
        fall.toValue = -depth.tile.height
        let speed: Double = switch theme {
        case .rain: 245 + depth.speed * 4
        case .leaves: depth.speed * 1.45
        case .blossoms, .ganeshChaturthi: depth.speed * 0.87
        case .holi, .diwali, .rakshaBandhan, .vinyl, .cassette: depth.speed * 0.6
        default: depth.speed
        }
        fall.duration = depth.tile.height / speed
        fall.repeatCount = .infinity
        fall.preferredFrameRateRange = Self.frames
        glide.add(fall, forKey: "fall")
        if theme != .rain {
            let amplitude = [.snow, .christmas].contains(theme) ? 9.0 : (theme == .leaves ? 39.0 : 27.0)
            let sway = CABasicAnimation(keyPath: "transform.translation.x")
            sway.fromValue = -amplitude
            sway.toValue = amplitude
            sway.duration = ([.snow, .christmas].contains(theme) ? 300 : 125) / speed
            sway.autoreverses = true
            sway.repeatCount = .infinity
            sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            sway.preferredFrameRateRange = Self.frames
            add(sway, forKey: "sway")
        }
        let appear = CABasicAnimation(keyPath: "opacity")
        appear.fromValue = 0
        appear.duration = 1.2
        add(appear, forKey: "appear")
    }

    override init(layer: Any) {
        let other = layer as! SeasonSheet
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
    private static func draw(_ depth: Depth, theme: VibeTheme, intensity: Double, light: Daylight?) -> CGImage {
        let tile = depth.tile
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = CGContext(data: nil, width: Int(tile.width * depth.scale), height: Int(tile.height * depth.scale), bitsPerComponent: 8, bytesPerRow: 0,
                                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.scaleBy(x: depth.scale, y: depth.scale)
        var numbers = SeededNumbers(seed: UInt64(depth.speed))
        let (density, scale): (Double, Double) = switch theme {
        case .blossoms: (0.40, 1.8)
        case .leaves: (0.24, 2.55)
        case .rain: (0.92, 2.9)
        case .ganeshChaturthi: (0.34, 2)
        case .newYear: (0.3, 1.9)
        case .holi: (0.16, 4.2)
        case .diwali, .rakshaBandhan: (0.22, 1.7)
        case .navratri: (0.3, 1.5)
        case .vinyl: (0.12, 2.6)
        case .cassette: (0.2, 1.6)
        case .pixel: (0.3, 1.6)
        default: (1, 1)
        }
        for i in 0..<count(depth, intensity: intensity * density) {
            let radius = Double.random(in: depth.flakeSize, using: &numbers) * scale / 2
            let x = Double.random(in: radius...(tile.width - radius), using: &numbers)
            let y = Double.random(in: 0...tile.height, using: &numbers)
            let alpha = depth.opacity * Double.random(in: 0.6...1, using: &numbers)
            if ![.snow, .christmas].contains(theme) {
                let angle = theme == .rain ? 0.0 : Double.random(in: 0...(2 * .pi), using: &numbers)
                for y0 in [y, y - tile.height, y + tile.height] where (-radius...(tile.height + radius)).contains(y0) {
                    SeasonalMark.draw(theme, in: context, at: CGPoint(x: x, y: y0), radius: radius,
                                      angle: angle, variant: i, opacity: theme == .rain ? alpha * 0.62 : alpha, light: light)
                }
                continue
            }
            // By day a flake has a breath of blue around it, or nobody would see it against the light.
            let colors = [CGColor(red: 1, green: 1, blue: 1, alpha: alpha), CGColor(red: 1, green: 1, blue: 1, alpha: alpha * (light == nil ? 0.8 : 1)),
                          light == nil ? CGColor(red: 1, green: 1, blue: 1, alpha: alpha * 0.4) : CGColor(red: 0.62, green: 0.72, blue: 0.88, alpha: alpha * 0.55),
                          light == nil ? CGColor(red: 1, green: 1, blue: 1, alpha: 0) : CGColor(red: 0.62, green: 0.72, blue: 0.88, alpha: 0)]
            let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 0.4, 0.7, 1])!
            for turn in [-tile.height, 0, tile.height] where (-radius...(tile.height + radius)).contains(y + turn) {
                let centre = CGPoint(x: x, y: y + turn)
                context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre,
                                           endRadius: radius, options: [])
            }
        }
        return context.makeImage()!
    }
}
