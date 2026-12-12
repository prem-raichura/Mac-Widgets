import MACWidgetsCore
import SwiftUI

/// The still picture of a theme. Widgets cannot move all the time, so they show one picture a day.
/// The app draws the same scene without flakes and lets real ones fall in front of it.
public struct ThemeArt: View {
    private let theme: VibeTheme
    private let day: Day
    private let showsFlakes: Bool

    public init(_ theme: VibeTheme, day: Day, showsFlakes: Bool = true) {
        self.theme = theme
        self.day = day
        self.showsFlakes = showsFlakes
    }

    public var body: some View {
        Group {
            switch theme {
            case .none: Color.clear
            case .snow: SnowArt(shades: theme.shadesBehindText.map(Color.init(hex:)), day: day, showsFlakes: showsFlakes)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Dusk over two snowy hills with a few firs.
private struct SnowArt: View {
    let shades: [Color]
    let day: Day
    let showsFlakes: Bool

    var body: some View {
        Canvas { context, size in
            // The same size in every widget, and larger in a window.
            let scale = min(2.6, max(1, size.height / 300))
            let sky = Path(CGRect(origin: .zero, size: size))
            context.fill(sky, with: .linearGradient(Gradient(colors: Array(shades[0...2])), startPoint: .zero,
                                                    endPoint: CGPoint(x: size.width * 0.35, y: size.height)))

            let back = hill(in: size, height: 34 * scale, rise: 11 * scale, shift: 0.2)
            // Ends below the text of a widget, so that no line runs through it.
            let front = hill(in: size, height: 10 * scale, rise: 4 * scale, shift: 0.72)
            context.fill(back, with: .color(shades[3]))
            for (x, tall) in [(0.83, 25.0), (0.89, 34.0), (0.95, 28.0)] {
                fir(at: CGPoint(x: size.width * x, y: size.height - 8 * scale), height: tall * scale, in: &context)
            }
            context.fill(front, with: .color(shades[4]))
            context.stroke(front, with: .color(.white.opacity(0.28)), lineWidth: 1.2 * scale)

            guard showsFlakes else { return }
            let count = min(90, Int(size.width * size.height / 900))
            for flake in SnowField(day: day, count: count).flakes {
                let centre = CGPoint(x: flake.x * size.width, y: flake.y * size.height)
                // Next to a number, a bright flake would look like a full stop or a degree sign.
                let margin = 13.0
                let isAtEdge = centre.x < margin || centre.y < margin
                    || centre.x > size.width - margin || centre.y > size.height - margin
                let side = isAtEdge ? (1.6 + flake.size * 3) * scale : 1.1 + flake.size * 0.8
                let opacity = isAtEdge ? flake.opacity * 0.8 : 0.1 + flake.size * 0.2
                let spot = CGRect(x: centre.x - side / 2, y: centre.y - side / 2, width: side, height: side)
                context.fill(Path(ellipseIn: spot), with: .color(.white.opacity(opacity)))
            }
        }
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
