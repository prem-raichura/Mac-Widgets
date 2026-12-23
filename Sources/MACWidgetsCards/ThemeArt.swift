import MACWidgetsCore
import SwiftUI

/// The still picture of a theme. Widgets cannot move all the time, so they show one picture a day.
/// The app draws the same scene without flakes and lets real ones fall in front of it.
public struct ThemeArt: View {
    private let theme: VibeTheme
    private let scene: SnowScene
    private let day: Day
    private let showsFlakes: Bool
    private let inDaylight: Bool

    /// `inDaylight` is for light mode. Only the seasons have a day; everything else stays as it is.
    public init(_ theme: VibeTheme, scene: SnowScene, day: Day, showsFlakes: Bool = true, inDaylight: Bool = false) {
        self.theme = theme
        self.scene = scene
        self.day = day
        self.showsFlakes = showsFlakes
        self.inDaylight = inDaylight
    }

    public var body: some View {
        Group {
            switch theme {
            case .none: Color.clear
            case .stars, .aurora, .sunset: SkyArt(theme: theme, day: day, still: showsFlakes)
            case .christmas, .newYear, .diwali, .holi, .ganeshChaturthi, .navratri, .rakshaBandhan:
                FestivalArt(festival: theme.festival!, day: day, still: showsFlakes)
            case .vinyl, .cassette, .pixel: RetroArt(theme: theme, day: day, still: showsFlakes)
            default: Landscape(theme: theme, scene: scene, day: day, showsFlakes: showsFlakes, light: inDaylight ? theme.daylight : nil)
            }
        }
        .clipped()   // The light of a sky can reach further than the picture.
        .accessibilityHidden(true)
    }
}

/// Five skies, with the seasonal artwork concentrated near the edges of a widget.
private struct Landscape: View {
    let theme: VibeTheme
    let scene: SnowScene
    let day: Day
    let showsFlakes: Bool
    /// By day the season gives the sky its colour, and the landscape what stands in it.
    let light: Daylight?

    private var shades: [Color] { light?.shades.map { Color(hex: $0) } ?? scene.colors }
    private var wood: Color { light.map { Color(hex: $0.wood) } ?? shades[0] }

    var body: some View {
        Canvas { context, size in
            // The same size in every widget, and larger in a window.
            let scale = min(4.5, max(1, size.height / 300))
            // In a widget, anything bright in the sky would be behind text.
            let isLarge = size.height > 400
            let sky = Path(CGRect(origin: .zero, size: size))
            context.fill(sky, with: .linearGradient(Gradient(colors: Array(shades[0...2])), startPoint: .zero,
                                                    endPoint: CGPoint(x: size.width * 0.35, y: size.height)))

            drawSky(in: &context, size: size, scale: scale, isLarge: isLarge)

            if theme != .snow {
                seasonalLandscape(in: &context, size: size, scale: scale, large: isLarge)
                return
            }

            let back = hill(in: size, height: 34 * scale, rise: 11 * scale, shift: 0.2)
            // Ends below the text of a widget, so that no line runs through it.
            let front = hill(in: size, height: 10 * scale, rise: 4 * scale, shift: 0.72)
            context.fill(back, with: .color(shades[3]))
            for (x, tall) in firs {
                fir(at: CGPoint(x: size.width * x, y: size.height - 8 * scale), height: tall * scale, in: &context)
            }
            context.fill(front, with: .color(shades[4]))
            context.stroke(front, with: .color(.white.opacity(light == nil ? 0.28 : 0.9)), lineWidth: 1.2 * scale)

            guard showsFlakes else { return }
            let count = min(isLarge ? 170 : 90, Int(size.width * size.height / 900))
            for flake in SnowField(day: day, count: count).flakes {
                let centre = CGPoint(x: flake.x * size.width, y: flake.y * size.height)
                // Next to a number, a bright flake would look like a full stop or a degree sign.
                let margin = 13.0
                let isFree = isLarge || centre.x < margin || centre.y < margin
                    || centre.x > size.width - margin || centre.y > size.height - margin
                let side = isFree ? (1.6 + flake.size * 3) * min(scale, 2) : 1.1 + flake.size * 0.8
                let opacity = isFree ? flake.opacity * 0.8 : 0.1 + flake.size * 0.2
                let spot = CGRect(x: centre.x - side / 2, y: centre.y - side / 2, width: side, height: side)
                // White on a light sky needs an edge.
                if light != nil, isFree { context.fill(Path(ellipseIn: spot.insetBy(dx: -side / 4, dy: -side / 4)), with: .color(Color(red: 0.62, green: 0.72, blue: 0.88).opacity(opacity))) }
                context.fill(Path(ellipseIn: spot), with: .color(.white.opacity(light == nil ? opacity : min(1, opacity * 1.3))))
            }
        }
    }

    private func seasonalLandscape(in context: inout GraphicsContext, size: CGSize, scale: Double, large: Bool) {
        let rain = theme == .rain
        let tint: Color = switch theme {
        // Far enough apart to tell spring from autumn in a small widget, where only a little of them shows.
        case .blossoms: Color(hex: 0xDC7F9E)
        case .leaves: Color(hex: 0xE08F4A)
        default: Color(hex: 0x7FA0D2)
        }
        let bottom = CGPoint(x: 0, y: size.height)
        let sky = Path(CGRect(origin: .zero, size: size))
        if light == nil {   // By day the sky has the colour already.
            let colors = [Color.clear, tint.opacity(large ? 0.18 : 0.06), tint.opacity(large ? 0.62 : 0.16)]
            context.fill(sky, with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: bottom))
        }

        // Layer distant ridges behind a flowering grove or the banks of a lake.
        let unit = large ? size.height / 300 : min(1, size.height / 180)
        for (level, h) in [70.0, 51, 35].enumerated() {
            let ridge = hill(in: size, height: h * unit, rise: unit * (12 - Double(level) * 2), shift: 0.11 + Double(level) * 0.35)
            context.fill(ridge, with: .color(shades[3 + level % 2].opacity(0.5 + Double(level) * 0.22)))
        }
        // By day only its firs tell the Forest from Dusk. In a widget they would stand behind the words.
        if light != nil, scene == .forest, large {
            for (x, tall) in firs { fir(at: CGPoint(x: size.width * x, y: size.height - (rain ? 30 : 8) * unit), height: tall * unit, hasSnow: false, in: &context) }
        }
        if rain {
            let lake = CGRect(x: 0, y: size.height - 32 * unit, width: size.width, height: 32 * unit)
            context.fill(Path(lake), with: .linearGradient(Gradient(colors: [shades[3], shades[0]]),
                                                          startPoint: CGPoint(x: 0, y: lake.minY), endPoint: bottom))
            for spot in SnowField(day: day, count: large ? 38 : 10).flakes {
                let w = unit * (6 + spot.size * 24)
                let ripple = CGRect(x: size.width * spot.x, y: lake.maxY - unit * (2 + spot.y * 29), width: w, height: w * 0.18)
                context.stroke(Path(ellipseIn: ripple), with: .color(tint.opacity(large ? 0.48 : 0.22)), lineWidth: 0.6 * unit)
            }
        } else {
            let front = hill(in: size, height: 12 * unit, rise: 5 * unit, shift: 0.72)
            context.fill(front, with: .color(shades[4]))
            // Keep the bright canopy at the edge on compact cards.
            for (x, height) in [(0.07, 47.0), (0.93, 66), (0.99, 39)] {
                let treeHeight = large ? height * unit : min(27 * unit, size.width * 0.12)
                tree(at: CGPoint(x: x * size.width, y: size.height - 6 * unit), height: treeHeight,
                     tint: tint, in: &context, large: large)
            }
        }
        guard showsFlakes else { return }
        let field = SnowField(day: day, count: min(300, max(15, Int(size.width * size.height / (large ? 3500 : 1100)))))
        context.withCGContext { cg in
            for (i, spot) in field.flakes.enumerated() {
                let x = size.width * spot.x, y = size.height * spot.y
                let edge = min(x, size.width - x, y, size.height - y) < 12
                let radius = (rain ? 4.2 : 2.2) + spot.size * (rain ? 5 : 3)
                SeasonalMark.draw(theme, in: cg, at: CGPoint(x: x, y: y),
                                  radius: radius * (large ? min(scale, 2) : 0.86),
                                  angle: rain ? 0.17 : spot.x * 27, variant: i,
                                  opacity: spot.opacity * (large || edge ? 0.93 : 0.12), light: light)
            }
        }
    }

    private func tree(at foot: CGPoint, height: Double, tint: Color, in context: inout GraphicsContext, large: Bool) {
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: foot.x + x * height, y: foot.y - y * height) }
        let branches = [(-0.28, 0.64), (0.26, 0.68), (-0.12, 0.80), (0.12, 0.86), (-0.01, 0.62)]
        var twigs = Path()
        for (x, y) in branches {
            let point = p(x, y)
            let r = height * 0.21
            let crown = Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 1.83 * r))
            context.fill(crown, with: .color(tint.opacity(large ? 0.50 : 0.15)))
            twigs.move(to: p(0, 0.23))
            twigs.addQuadCurve(to: point, control: p(x * 0.22, y * 0.78))
        }
        context.stroke(twigs, with: .color(wood), lineWidth: height * 0.022)
        var trunk = Path()
        trunk.move(to: foot)
        trunk.addQuadCurve(to: p(0.02, 0.75), control: p(-0.06, 0.38))
        context.stroke(trunk, with: .color(wood), lineWidth: height * 0.053)
        guard large else { return }
        context.withCGContext { cg in
            for (i, (x, y)) in branches.enumerated() {
                for j in 0..<12 {
                    let angle = Double(j) * 2.4, r = 0.048 * sqrt(Double(j))
                    let point = p(x + r * cos(angle), y + r * sin(angle))
                    SeasonalMark.draw(theme, in: cg, at: point, radius: height * 0.049, angle: angle + x,
                                      variant: i + j, opacity: 0.6 + 0.1 * Double(j % 4), light: light)
                }
            }
        }
    }

    /// Where they stand, from 0 to 1, and how tall they are.
    private var firs: [(Double, Double)] {
        guard scene == .forest else { return [(0.83, 25), (0.89, 34), (0.95, 28)] }
        var numbers = SeededNumbers(seed: 11)
        return (0..<19).map { index in
            (Double(index) / 18 + .random(in: -0.015...0.015, using: &numbers), .random(in: 22...44, using: &numbers))
        }
    }

    private func drawSky(in context: inout GraphicsContext, size: CGSize, scale: Double, isLarge: Bool) {
        switch scene {
        case .dusk, .forest: break
        case .night where light != nil:
            // The moon can be seen by day as well.
            guard isLarge else { return }
            let radius = 17 * scale
            context.fill(Path(ellipseIn: CGRect(x: size.width * 0.82 - radius, y: size.height * 0.2 - radius, width: radius * 2, height: radius * 2)),
                         with: .color(.white.opacity(0.6)))
        case .night:
            var numbers = SeededNumbers(seed: 3)
            for _ in 0..<min(260, Int(size.width * size.height / 2600)) {
                let spot = CGPoint(x: .random(in: 0...size.width, using: &numbers), y: .random(in: 0...size.height * 0.72, using: &numbers))
                let side = Double.random(in: 0.7...1.9, using: &numbers) * (isLarge ? 1.15 : 0.8)
                let opacity = Double.random(in: 0.2...0.9, using: &numbers) * (isLarge ? 1 : 0.35)
                context.fill(Path(ellipseIn: CGRect(x: spot.x, y: spot.y, width: side, height: side)), with: .color(.white.opacity(opacity)))
            }
            guard isLarge else { return }
            let moon = CGPoint(x: size.width * 0.82, y: size.height * 0.2), radius = 17 * scale
            glow(at: moon, radius: radius * 5, color: Color(hex: 0xB9CBEC).opacity(0.22), in: &context)
            context.fill(Path(ellipseIn: CGRect(x: moon.x - radius, y: moon.y - radius, width: radius * 2, height: radius * 2)),
                         with: .color(Color(hex: 0xEDF1F8)))
        case .dawn:
            glow(at: CGPoint(x: size.width * 0.68, y: size.height * 0.9), radius: size.width * (isLarge ? 0.62 : 0.5),
                 color: Color(hex: light == nil ? 0xF0A582 : 0xFBD9C2).opacity(light != nil ? 0.8 : isLarge ? 0.5 : 0.16), in: &context)
        case .aurora:
            let ribbons: [(Double, Double, Color)] = [
                (0.24, 0.0, Color(hex: 0x7CCDB2)), (0.36, 0.37, Color(hex: 0x74AFD0)),
                (0.17, 0.68, Color(hex: 0x9489D2)),
            ]
            for (height, shift, color) in ribbons {
                let ribbon = Path { path in
                    for step in 0...60 {
                        let x = Double(step) / 60
                        let wave = sin((x * 1.3 + shift) * .pi * 2) * 0.05 + sin((x * 3.1 + shift) * .pi * 2) * 0.018
                        let point = CGPoint(x: x * size.width, y: (height + wave) * size.height)
                        if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                }
                context.drawLayer { layer in
                    layer.addFilter(.blur(radius: size.height * 0.045))
                    layer.stroke(ribbon, with: .color(color.opacity(light != nil ? 0.28 : isLarge ? 0.5 : 0.15)), lineWidth: size.height * 0.11)
                }
            }
        }
    }

    private func glow(at centre: CGPoint, radius: Double, color: Color, in context: inout GraphicsContext) {
        let area = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: area), with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: centre,
                                                                  startRadius: 0, endRadius: radius))
    }

    private func hill(in size: CGSize, height: Double, rise: Double, shift: Double) -> Path {
        Path { path in
            path.move(to: CGPoint(x: -4, y: size.height + 4))
            for step in 0...40 {
                let x = Double(step) / 40
                let wave = sin((x + shift) * .pi * 2) * rise
                path.addLine(to: CGPoint(x: x * (size.width + 8) - 4, y: size.height - height - wave))
            }
            path.addLine(to: CGPoint(x: size.width + 4, y: size.height + 4))
            path.closeSubpath()
        }
    }

    private func fir(at foot: CGPoint, height: Double, hasSnow: Bool = true, in context: inout GraphicsContext) {
        for level in 0..<3 {
            let top = foot.y - height + height * 0.24 * Double(level)
            let half = height * (0.15 + 0.075 * Double(level))
            let bottom = top + height * 0.44
            let branch = Path { path in
                path.move(to: CGPoint(x: foot.x, y: top))
                path.addLine(to: CGPoint(x: foot.x + half, y: bottom))
                path.addLine(to: CGPoint(x: foot.x - half, y: bottom))
                path.closeSubpath()
            }
            context.fill(branch, with: .color(wood))
            guard hasSnow else { continue }
            let snow = Path { path in
                path.move(to: CGPoint(x: foot.x, y: top))
                path.addLine(to: CGPoint(x: foot.x - half * 0.62, y: top + (bottom - top) * 0.62))
            }
            context.stroke(snow, with: .color(.white.opacity(light == nil ? 0.2 : 0.8)), style: StrokeStyle(lineWidth: height * 0.035, lineCap: .round))
        }
    }
}

/// A shared drawing for the still artwork and the moving sheets. Local coordinates run from -1 to 1.
public enum SeasonalMark {
    public static func draw(_ theme: VibeTheme, in context: CGContext, at point: CGPoint, radius: CGFloat,
                            angle: CGFloat, variant: Int, opacity: CGFloat, light: Daylight? = nil) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: point.x, y: point.y)
        context.rotate(by: angle)
        context.scaleBy(x: radius, y: radius)
        context.setAlpha(opacity)
        let mark = light.map { RGBA(hex: $0.marks[abs(variant % $0.marks.count)]) }
        switch theme {
        case .rain:
            let drop = mark ?? RGBA(red: 0.73, green: 0.83, blue: 0.96, alpha: 0.84)
            context.setStrokeColor(red: drop.red, green: drop.green, blue: drop.blue, alpha: drop.alpha)
            context.setLineWidth(0.115)
            context.setLineCap(.round)
            context.move(to: CGPoint(x: 0, y: -0.9))
            context.addLine(to: CGPoint(x: 0, y: 0.9))
            context.strokePath()
        case .blossoms:
            // A folded petal with a notch at the wide end.
            let petal = mark ?? RGBA(red: 0.98, green: variant.isMultiple(of: 2) ? 0.78 : 0.88, blue: variant.isMultiple(of: 2) ? 0.8 : 0.87, alpha: 1)
            context.setFillColor(red: petal.red, green: petal.green, blue: petal.blue, alpha: 1)
            context.move(to: CGPoint(x: 0, y: 0.94))
            context.addCurve(to: CGPoint(x: -0.2, y: -0.92), control1: CGPoint(x: -0.8, y: 0.34), control2: CGPoint(x: -0.8, y: -0.76))
            context.addLine(to: CGPoint(x: 0, y: -0.66))
            context.addLine(to: CGPoint(x: 0.2, y: -0.92))
            context.addCurve(to: CGPoint(x: 0, y: 0.94), control1: CGPoint(x: 0.72, y: -0.81), control2: CGPoint(x: 0.78, y: 0.21))
            context.fillPath()
            context.setFillColor(red: 0.85, green: 0.48, blue: 0.54, alpha: 0.46)
            context.fillEllipse(in: CGRect(x: -0.2, y: -0.25, width: 0.38, height: 1.02))
        case .leaves:
            // Peach, honey and rust.
            let leaf = mark ?? [RGBA(hex: 0xE0916B), RGBA(hex: 0xE6B26C), RGBA(hex: 0xC76C52)][abs(variant % 3)]
            context.setFillColor(red: leaf.red, green: leaf.green, blue: leaf.blue, alpha: 1)
            context.move(to: CGPoint(x: 0, y: 0.56))
            for (x, y) in [(-0.74, 0.28), (-0.49, 0.17), (-0.86, -0.39), (-0.28, -0.22), (0, -0.96),
                           (0.28, -0.22), (0.86, -0.39), (0.49, 0.17), (0.74, 0.28)] {
                context.addLine(to: CGPoint(x: x, y: y))
            }
            context.fillPath()
            context.setStrokeColor(red: 0.54, green: 0.29, blue: 0.22, alpha: 0.88)
            context.setLineWidth(0.09)
            context.move(to: CGPoint(x: 0, y: 0.97))
            context.addLine(to: CGPoint(x: 0, y: -0.66))
            context.strokePath()
        case .christmas:
            context.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.9)
            context.fillEllipse(in: CGRect(x: -0.6, y: -0.6, width: 1.2, height: 1.2))
        case .newYear:
            // Confetti.
            let colours: [(CGFloat, CGFloat, CGFloat)] = [(1, 0.35, 0.45), (1, 0.82, 0.25), (0.35, 0.75, 1), (0.55, 0.9, 0.45), (0.85, 0.5, 1)]
            let c = colours[abs(variant % colours.count)]
            context.setCalmFill(c.0, c.1, c.2)
            context.fill(CGRect(x: -0.55, y: -0.28, width: 1.1, height: 0.56))
        case .diwali, .rakshaBandhan:
            // A golden spark (Diwali) or a glint of gold and pink (Raksha Bandhan).
            let pink = theme == .rakshaBandhan && variant.isMultiple(of: 3)
            context.setCalmFill(1, pink ? 0.5 : 0.82, pink ? 0.7 : 0.35)
            context.move(to: CGPoint(x: 0, y: -1))
            for (x, y) in [(0.22, -0.22), (1, 0), (0.22, 0.22), (0, 1), (-0.22, 0.22), (-1, 0), (-0.22, -0.22)] {
                context.addLine(to: CGPoint(x: x, y: y))
            }
            context.fillPath()
        case .holi:
            // A soft puff of colour.
            let colours: [(CGFloat, CGFloat, CGFloat)] = [(1, 0.3, 0.6), (1, 0.82, 0.2), (0.25, 0.8, 0.45), (0.3, 0.55, 1), (0.7, 0.35, 0.95), (1, 0.5, 0.2)]
            let c = colours[abs(variant % colours.count)]
            for (r, a) in [(1.0, 0.25), (0.7, 0.45), (0.42, 0.8)] as [(CGFloat, CGFloat)] {
                context.setCalmFill(c.0, c.1, c.2, alpha: a)
                context.fillEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
            }
        case .ganeshChaturthi:
            // A marigold petal.
            context.setCalmFill(1, variant.isMultiple(of: 2) ? 0.55 : 0.76, 0.08)
            context.move(to: CGPoint(x: 0, y: 0.94))
            context.addCurve(to: CGPoint(x: 0, y: -0.94), control1: CGPoint(x: -0.9, y: 0.4), control2: CGPoint(x: -0.7, y: -0.8))
            context.addCurve(to: CGPoint(x: 0, y: 0.94), control1: CGPoint(x: 0.7, y: -0.8), control2: CGPoint(x: 0.9, y: 0.4))
            context.fillPath()
        case .navratri:
            let c = Festival.navratriColour(night: abs(variant % 9) + 1)
            context.setCalmFill(c[0], c[1], c[2])
            context.fillEllipse(in: CGRect(x: -0.55, y: -0.55, width: 1.1, height: 1.1))
        case .vinyl:
            // A music note.
            context.setCalmFill(1, 0.86, 0.62)
            context.fillEllipse(in: CGRect(x: -0.75, y: 0.2, width: 0.62, height: 0.46))
            context.fill(CGRect(x: -0.2, y: -0.85, width: 0.13, height: 1.3))
            context.fill(CGRect(x: -0.2, y: -0.85, width: 0.6, height: 0.16))
        case .cassette:
            // A neon spark, pink or blue.
            let blue = variant.isMultiple(of: 2)
            context.setCalmFill(blue ? 0.35 : 1, blue ? 0.85 : 0.35, blue ? 1 : 0.85)
            context.move(to: CGPoint(x: 0, y: -1)); context.addLine(to: CGPoint(x: 0.3, y: 0)); context.addLine(to: CGPoint(x: 0, y: 1))
            context.addLine(to: CGPoint(x: -0.3, y: 0)); context.closePath(); context.fillPath()
        case .pixel:
            // A square pixel in one of five colours.
            let colours: [(CGFloat, CGFloat, CGFloat)] = [(1, 0.95, 0.7), (0.55, 0.85, 1), (1, 0.55, 0.65), (0.6, 1, 0.6), (1, 0.8, 0.35)]
            let c = colours[abs(variant % colours.count)]
            context.setCalmFill(c.0, c.1, c.2)
            context.fill(CGRect(x: -0.6, y: -0.6, width: 1.2, height: 1.2))
        case .none, .snow, .automatic, .stars, .aurora, .sunset: break
        }
    }
}
