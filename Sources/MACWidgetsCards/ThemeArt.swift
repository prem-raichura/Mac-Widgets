import MACWidgetsCore
import SwiftUI

/// The still picture of a theme. Widgets cannot move all the time, so they show one picture a day.
/// The app draws the same scene without flakes and lets real ones fall in front of it.
public struct ThemeArt: View {
    private let theme: VibeTheme
    private let scene: SnowScene
    private let day: Day
    private let showsFlakes: Bool

    public init(_ theme: VibeTheme, scene: SnowScene, day: Day, showsFlakes: Bool = true) {
        self.theme = theme
        self.scene = scene
        self.day = day
        self.showsFlakes = showsFlakes
    }

    public var body: some View {
        Group {
            switch theme {
            case .none: Color.clear
            case .snow: SnowArt(scene: scene, day: day, showsFlakes: showsFlakes)
            }
        }
        .clipped()   // The light of a sky can reach further than the picture.
        .accessibilityHidden(true)
    }
}

/// Two snowy hills with firs under different skies.
private struct SnowArt: View {
    let scene: SnowScene
    let day: Day
    let showsFlakes: Bool

    private var shades: [Color] { scene.colors }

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

            let back = hill(in: size, height: 34 * scale, rise: 11 * scale, shift: 0.2)
            // Ends below the text of a widget, so that no line runs through it.
            let front = hill(in: size, height: 10 * scale, rise: 4 * scale, shift: 0.72)
            context.fill(back, with: .color(shades[3]))
            for (x, tall) in firs {
                fir(at: CGPoint(x: size.width * x, y: size.height - 8 * scale), height: tall * scale, in: &context)
            }
            context.fill(front, with: .color(shades[4]))
            context.stroke(front, with: .color(.white.opacity(0.28)), lineWidth: 1.2 * scale)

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
                context.fill(Path(ellipseIn: spot), with: .color(.white.opacity(opacity)))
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
        case .night:
            var numbers = SeededNumbers(seed: 3)
            for _ in 0..<min(260, Int(size.width * size.height / 2600)) {
                let spot = CGPoint(x: .random(in: 0...size.width, using: &numbers), y: .random(in: 0...size.height * 0.72, using: &numbers))
                let side = Double.random(in: 0.7...1.9, using: &numbers) * (isLarge ? 1.15 : 0.8)
                let opacity = Double.random(in: 0.2...0.9, using: &numbers) * (isLarge ? 1 : 0.35)
                context.fill(Path(ellipseIn: CGRect(x: spot.x, y: spot.y, width: side, height: side)), with: .color(.white.opacity(opacity)))
            }
            guard isLarge else { return }
            // On an upright display, it would be behind the clock.
            let moon = CGPoint(x: size.width * 0.82, y: size.height * (size.width < size.height ? 0.34 : 0.2)), radius = 17 * scale
            glow(at: moon, radius: radius * 5, color: Color(red: 0.75, green: 0.82, blue: 1).opacity(0.22), in: &context)
            context.fill(Path(ellipseIn: CGRect(x: moon.x - radius, y: moon.y - radius, width: radius * 2, height: radius * 2)),
                         with: .color(Color(red: 0.93, green: 0.95, blue: 1)))
        case .dawn:
            glow(at: CGPoint(x: size.width * 0.68, y: size.height * 0.9), radius: size.width * (isLarge ? 0.62 : 0.5),
                 color: Color(red: 1, green: 0.58, blue: 0.42).opacity(isLarge ? 0.5 : 0.16), in: &context)
        case .aurora:
            let ribbons: [(Double, Double, Color)] = [
                (0.24, 0.0, Color(red: 0.25, green: 0.95, blue: 0.65)), (0.36, 0.37, Color(red: 0.2, green: 0.8, blue: 0.85)),
                (0.17, 0.68, Color(red: 0.55, green: 0.45, blue: 0.95)),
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
                    layer.stroke(ribbon, with: .color(color.opacity(isLarge ? 0.5 : 0.15)), lineWidth: size.height * 0.11)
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

    private func fir(at foot: CGPoint, height: Double, in context: inout GraphicsContext) {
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
            context.fill(branch, with: .color(shades[0]))
            let snow = Path { path in
                path.move(to: CGPoint(x: foot.x, y: top))
                path.addLine(to: CGPoint(x: foot.x - half * 0.62, y: top + (bottom - top) * 0.62))
            }
            context.stroke(snow, with: .color(.white.opacity(0.2)), style: StrokeStyle(lineWidth: height * 0.035, lineCap: .round))
        }
    }
}
