import MACWidgetsCore
import SwiftUI

/// A still landscape for the widget, wallpaper export and the background of a live scene.
/// The water line, ridges and lights use the same coordinates at every screen size.
struct SkyArt: View {
    let theme: VibeTheme
    let day: Day
    let still: Bool

    var body: some View {
        Canvas { context, size in
            let canvas = SkyCanvas(size: size, theme: theme)
            canvas.landscape(&context, day: day)
            if still {
                for band in 0..<SkyLight.count { canvas.light(&context, band: band) }
            }
            if size.height <= 400 {
                // Keep the moon and sun dark enough for the light blue widget accent as well as white text.
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.75)))
            }
        }
    }
}

/// One transparent sheet, shared by the still artwork and Core Animation. No running clock in a widget.
package struct SkyLight: View {
    package static let count = 3
    let theme: VibeTheme
    let band: Int

    package init(theme: VibeTheme, band: Int) {
        self.theme = theme
        self.band = band
    }

    package var body: some View {
        Canvas { context, size in
            SkyCanvas(size: size, theme: theme).light(&context, band: band)
        }
    }
}

private struct SkyCanvas {
    let size: CGSize
    let theme: VibeTheme
    private var unit: Double { min(size.height, size.width) }
    private var horizon: Double { 0.74 }
    private var isSunset: Bool { theme == .sunset }
    private var isAurora: Bool { theme == .aurora }

    private func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * size.width, y: y * size.height) }

    private func circle(_ centre: CGPoint, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }

    private func glow(_ c: inout GraphicsContext, at centre: CGPoint, _ radius: Double, _ color: Color) {
        c.fill(circle(centre, radius), with: .radialGradient(Gradient(colors: [color, color.opacity(0)]),
                                                           center: centre, startRadius: 0, endRadius: radius))
    }

    func landscape(_ c: inout GraphicsContext, day: Day) {
        guard let palette = theme.skyPalette else { return }
        var rng = SeededNumbers(seed: UInt64(Day.earliest.days(to: day)))
        let indigo = Color(red: 0.12, green: 0.16, blue: 0.39)
        let peach = Color(red: 1, green: 0.58, blue: 0.31)
        let sky: [Color] = switch theme {
        case .sunset: [palette.colors[0], Color(red: 0.43, green: 0.22, blue: 0.48),
                       Color(red: 0.91, green: 0.36, blue: 0.37), peach, Color(red: 1, green: 0.83, blue: 0.52)]
        case .aurora: [palette.colors[0], Color(red: 0.04, green: 0.13, blue: 0.24),
                       Color(red: 0.09, green: 0.33, blue: 0.40), Color(red: 0.47, green: 0.62, blue: 0.66)]
        default: [palette.colors[0], indigo, Color(red: 0.32, green: 0.31, blue: 0.61),
                  Color(red: 0.79, green: 0.51, blue: 0.67)]
        }
        c.fill(Path(CGRect(origin: .zero, size: size)),
               with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: p(0, horizon)))

        if isSunset {
            let sun = p(0.64, 0.55)
            glow(&c, at: sun, unit * 0.39, Color.orange.opacity(0.74))
            glow(&c, at: sun, unit * 0.21, Color.yellow.opacity(0.56))
            c.fill(circle(sun, unit * 0.084), with: .color(Color(red: 1, green: 0.95, blue: 0.72)))
        } else {
            // A quiet scatter across the whole sky and a denser band across the stars scene.
            let compact = size.height <= 400
            let count = compact ? 96 : (isAurora ? 270 : 1150)
            for i in 0..<count {
                let x = Double.random(in: 0...1, using: &rng)
                var y = Double.random(in: 0...0.7, using: &rng)
                if !isAurora, i.isMultiple(of: 2) {
                    let spread = Double.random(in: -0.1...0.1, using: &rng) + Double.random(in: -0.1...0.1, using: &rng)
                    y = 0.65 - x * 0.88 + spread
                }
                if !isAurora, hypot(x - 0.77, y - 0.25) < 0.06 { continue }
                let strength = Double.random(in: 0.12...1, using: &rng)
                let radius = max(0.32, unit * 0.0014 * strength * strength)
                c.fill(circle(p(x, y), radius), with: .color(.white.opacity(strength * 0.85)))
            }
            if !isAurora {
                let moon = p(0.77, 0.25), r = unit * 0.059
                glow(&c, at: moon, r * 3.8, Color(red: 0.72, green: 0.79, blue: 1).opacity(0.24))
                c.drawLayer { layer in
                    layer.fill(circle(moon, r), with: .color(Color(red: 0.95, green: 0.97, blue: 1)))
                    layer.blendMode = .destinationOut
                    layer.fill(circle(CGPoint(x: moon.x + r * 0.42, y: moon.y - r * 0.30), r * 0.93), with: .color(.black))
                }
            }
        }

        let ink = palette.colors[0]
        let ridge = isSunset ? Color(red: 0.45, green: 0.16, blue: 0.33) : (isAurora ? palette.colors[1] : indigo)
        for i in 0..<3 {
            var mountain = Path()
            mountain.move(to: p(0, 1))
            let height = (isSunset ? 0.10 : 0.21) * (1 - Double(i) * 0.28)
            let shift = Double(i) * 0.23
            for j in 0...180 {
                let x = Double(j) / 180
                let wave = abs(sin((x + shift) * 7.7) * 0.55 + cos((x - shift) * 14.4) * 0.27)
                let texture = sin(x * 57 + shift) * 0.055 + Double.random(in: -0.032...0.032, using: &rng)
                let y = horizon - height * (0.24 + wave + texture) + Double(i) * 0.017
                mountain.addLine(to: p(x, y))
            }
            mountain.addLine(to: p(1, 1))
            mountain.closeSubpath()
            c.fill(mountain, with: .color((i == 2 ? ink : ridge).opacity([0.42, 0.72, 0.98][i])))
        }

        let water = Path(CGRect(origin: p(0, horizon), size: CGSize(width: size.width, height: (1 - horizon) * size.height)))
        let surface = isSunset ? Color(red: 0.94, green: 0.45, blue: 0.39)
            : (isAurora ? Color(red: 0.08, green: 0.51, blue: 0.54) : Color(red: 0.40, green: 0.40, blue: 0.69))
        c.fill(water, with: .linearGradient(Gradient(colors: [surface, ridge, ink]), startPoint: p(0, horizon), endPoint: p(0, 1)))
        // Broken reflections widen towards the viewer.
        for i in 0..<(size.height > 400 ? 184 : 36) {
            let t = Double.random(in: 0...1, using: &rng), y = horizon + t * 0.26
            let reflected = i.isMultiple(of: 2)
            let centre = isSunset ? 0.64 : (isAurora ? 0.47 : 0.77)
            let spread = (0.025 + t * 0.135) * (isAurora ? 2.7 : 1)
            let x = reflected ? centre + Double.random(in: -spread...spread, using: &rng) : Double.random(in: 0...1, using: &rng)
            let length = Double.random(in: 0.003...0.052, using: &rng) * (0.25 + t)
            let color: Color = isSunset ? Color(red: 1, green: 0.86, blue: 0.53) : (isAurora ? .mint : .white)
            var line = Path()
            line.move(to: p(x - length / 2, y))
            line.addLine(to: p(x + length / 2, y))
            c.stroke(line, with: .color(color.opacity(reflected ? (1 - t * 0.75) * 0.72 : 0.12)),
                     lineWidth: max(0.5, unit * 0.002 * (0.5 + t)))
        }
        shoreline(&c, color: ink)
    }

    private func shoreline(_ c: inout GraphicsContext, color: Color) {
        for side in [0.0, 1.0] {
            let sign = side == 0 ? 1.0 : -1.0
            let y = side == 0 ? 0.78 : 0.86
            var shore = Path()
            shore.move(to: p(side, y))
            shore.addQuadCurve(to: p(side + sign * 0.39, 1), control: p(side + sign * 0.24, y + 0.06))
            shore.addLine(to: p(side, 1))
            shore.closeSubpath()
            c.fill(shore, with: .color(color))
            for i in 0..<12 {
                let d = 0.016 * Double(i)
                let h = (0.19 - d * 0.84) * (0.73 + 0.26 * cos(Double(i) * 4.4))
                let foot = p(side + d * sign, y + d * 0.53 + 0.025)
                var tree = Path()
                for tier in 0..<5 {
                    let top = foot.y - unit * h * (1 - 0.16 * Double(tier))
                    let width = h * unit * (0.065 + 0.028 * Double(tier))
                    tree.move(to: CGPoint(x: foot.x, y: top))
                    tree.addLine(to: CGPoint(x: foot.x - width, y: top + h * unit * 0.39))
                    tree.addLine(to: CGPoint(x: foot.x + width, y: top + h * unit * 0.39))
                    tree.closeSubpath()
                }
                c.fill(tree, with: .color(color))
            }
        }
    }

    func light(_ c: inout GraphicsContext, band: Int) {
        var rng = SeededNumbers(seed: UInt64(band + 31))
        switch theme {
        case .stars:
            for i in 0..<42 {
                let x = Double.random(in: 0...1, using: &rng), y = Double.random(in: 0...0.49, using: &rng)
                guard hypot(x - 0.77, y - 0.25) > 0.085, x > 0.01, x < 0.99, y > 0.02 else { continue }
                let centre = p(x, y)
                let r = unit * (i.isMultiple(of: 5) ? 0.0031 : 0.0016)
                glow(&c, at: centre, r * 6, .cyan.opacity(0.36))
                c.fill(circle(centre, r * 0.7), with: .color(.white))
                if i.isMultiple(of: 5) {
                    var star = Path()
                    for j in 0..<8 {
                        let angle = Double(j) * .pi / 4
                        let d = j.isMultiple(of: 2) ? r * 3.6 : r * 0.55
                        let tip = CGPoint(x: centre.x + cos(angle) * d, y: centre.y + sin(angle) * d)
                        if j == 0 { star.move(to: tip) } else { star.addLine(to: tip) }
                    }
                    star.closeSubpath()
                    c.fill(star, with: .color(.white.opacity(0.9)))
                }
            }
        case .aurora:
            // Each curtain has a bright, folded lower edge and fades towards the upper sky.
            let color: Color = band == 0 ? .cyan : (band == 1 ? Color(red: 0.50, green: 0.37, blue: 1) : .mint)
            let steps = min(780, max(120, Int(size.width / 1.6)))
            let phase = Double(band) * 1.65
            for i in -(steps / 16)...steps {
                let x = Double(i) / Double(steps)
                let wave = sin(x * 6.2 + phase) * 0.095 + sin(x * 16.4 + phase) * 0.03 + sin(x * 35 + phase) * 0.009
                let y = 0.23 + Double(band) * 0.057 + wave
                let height = 0.19 + sin(x * 8.7 - phase) * 0.058 + Double.random(in: 0...0.035, using: &rng)
                let alpha = (0.24 + 0.12 * sin(x * 9.1 + phase)) * Double.random(in: 0.74...1, using: &rng)
                let start = p(x + 0.16 * height, y - height), end = p(x, y + 0.024)
                let gradient = Gradient(stops: [
                    .init(color: color.opacity(0), location: 0),
                    .init(color: color.opacity(alpha * 0.38), location: 0.63),
                    .init(color: color.opacity(alpha), location: 0.87),
                    .init(color: color.opacity(0), location: 1)
                ])
                var ray = Path()
                ray.move(to: start)
                ray.addLine(to: end)
                c.stroke(ray, with: .linearGradient(gradient, startPoint: start, endPoint: end),
                         lineWidth: size.width / Double(steps) * 3.3)
            }
        case .sunset:
            // Thin clouds catch the last light along their lower edges.
            for _ in 0..<7 {
                let x = Double.random(in: -0.12...0.88, using: &rng)
                let y = 0.12 + Double(band) * 0.15 + Double.random(in: 0...0.135, using: &rng)
                let length = Double.random(in: 0.085...0.31, using: &rng)
                let height = Double.random(in: 0.009...0.027, using: &rng)
                var cloud = Path()
                cloud.move(to: p(x, y))
                cloud.addCurve(to: p(x + length * 0.6, y - height),
                               control1: p(x + length * 0.28, y), control2: p(x + length * 0.43, y - height * 2.1))
                cloud.addQuadCurve(to: p(x + length, y), control: p(x + length * 0.71, y - height * 1.3))
                cloud.addQuadCurve(to: p(x, y), control: p(x + length * 0.48, y + height * 0.48))
                let tint = Color(red: 1, green: 0.72, blue: 0.53)
                let gradient = Gradient(colors: [.purple.opacity(0.05), .pink.opacity(0.23), tint.opacity(0.86)])
                c.fill(cloud, with: .linearGradient(gradient, startPoint: p(x, y - height * 1.6), endPoint: p(x, y + height * 0.23)))
            }
        default: break
        }
    }
}
