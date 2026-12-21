import MACWidgetsCore
import SwiftUI

/// The still picture of a festival, drawn in code: the background of the app, widgets, the wallpaper and the saver.
/// No images of deities; the motifs are lamps, flowers, colours, lights and threads.
struct FestivalArt: View {
    let festival: Festival
    let day: Day
    let still: Bool

    var body: some View {
        Canvas { context, size in
            FestivalCanvas(size: size, festival: festival, day: day).draw(&context, still: still)
            if size.height <= 400 {
                // In a widget, keep white text and the light accent readable over bright lamps and colours.
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.78)))
            }
        }
    }
}

private struct FestivalCanvas {
    let size: CGSize
    let festival: Festival
    let day: Day

    private var unit: Double { min(size.width, size.height) }
    private func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * size.width, y: y * size.height) }
    private func circle(_ c: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }
    private func rgb(_ v: [Double], _ a: Double = 1) -> Color { Color(red: v[0], green: v[1], blue: v[2]).opacity(a) }

    private func glow(_ c: inout GraphicsContext, _ centre: CGPoint, _ radius: Double, _ color: Color) {
        c.fill(circle(centre, radius), with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: centre, startRadius: 0, endRadius: radius))
    }

    func draw(_ c: inout GraphicsContext, still: Bool) {
        var rng = SeededNumbers(seed: UInt64(Day.earliest.days(to: day)) &+ 17)
        sky(&c, rng: &rng)
        switch festival {
        case .christmas: christmas(&c, rng: &rng)
        case .newYear: newYear(&c, rng: &rng)
        case .diwali: diwali(&c, rng: &rng)
        case .holi: holi(&c, rng: &rng)
        case .ganeshChaturthi: ganesh(&c, rng: &rng)
        case .navratri: navratri(&c, rng: &rng)
        case .rakshaBandhan: rakhi(&c, rng: &rng)
        }
        if still {
            // The falling marks the desktop animates, resting in the picture.
            for i in 0..<Int(unit / 9) {
                let point = p(Double.random(in: 0.03...0.97, using: &rng), Double.random(in: 0.05...0.7, using: &rng))
                let radius = unit * Double.random(in: 0.006...0.013, using: &rng)
                let angle = Double.random(in: 0...6.28, using: &rng)
                c.withCGContext { cg in
                    SeasonalMark.draw(festival.theme, in: cg, at: point, radius: radius, angle: angle, variant: i, opacity: 0.75)
                }
            }
        }
    }

    private func sky(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        let palette = festival.theme.skyPalette!.colors
        let rect = Path(CGRect(origin: .zero, size: size))
        c.fill(rect, with: .linearGradient(Gradient(colors: Array(palette.prefix(3))), startPoint: p(0.5, 0), endPoint: p(0.5, 0.8)))
        if [.christmas, .newYear, .navratri, .diwali].contains(festival) {
            for _ in 0..<Int(unit / 6) {
                let star = p(Double.random(in: 0...1, using: &rng), Double.random(in: 0...0.55, using: &rng))
                c.fill(circle(star, unit * Double.random(in: 0.0012...0.003, using: &rng)),
                       with: .color(.white.opacity(Double.random(in: 0.3...0.8, using: &rng))))
            }
        }
        var ground = Path()
        ground.move(to: p(0, 0.8))
        ground.addCurve(to: p(1, 0.78), control1: p(0.3, 0.76), control2: p(0.7, 0.82))
        ground.addLine(to: p(1, 1)); ground.addLine(to: p(0, 1)); ground.closeSubpath()
        c.fill(ground, with: .color(palette[3]))
    }

    // MARK: Festivals

    private func christmas(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        var snow = Path()
        snow.move(to: p(0, 0.84)); snow.addCurve(to: p(1, 0.82), control1: p(0.35, 0.78), control2: p(0.7, 0.88))
        snow.addLine(to: p(1, 1)); snow.addLine(to: p(0, 1)); snow.closeSubpath()
        c.fill(snow, with: .color(Color(white: 0.9)))
        let foot = p(0.5, 0.84), h = size.height * 0.62, w = h * 0.62
        for tier in 0..<4 {
            let top = foot.y - h + Double(tier) * h * 0.2, bottom = foot.y - Double(3 - tier) * h * 0.14
            let half = w * (0.26 + Double(tier) * 0.08)
            var layer = Path()
            layer.move(to: CGPoint(x: foot.x, y: top))
            layer.addLine(to: CGPoint(x: foot.x + half, y: bottom)); layer.addLine(to: CGPoint(x: foot.x - half, y: bottom)); layer.closeSubpath()
            c.fill(layer, with: .color(Color(red: 0.06, green: 0.36 - Double(tier) * 0.03, blue: 0.2)))
        }
        c.fill(Path(CGRect(x: foot.x - w * 0.05, y: foot.y - h * 0.08, width: w * 0.1, height: h * 0.1)), with: .color(Color(red: 0.36, green: 0.2, blue: 0.1)))
        let bulbs: [[Double]] = [[1, 0.25, 0.25], [1, 0.82, 0.2], [0.3, 0.7, 1], [1, 0.45, 0.8]]
        for i in 0..<26 {
            let t = Double.random(in: 0.12...0.95, using: &rng)
            let x = foot.x + Double.random(in: -1...1, using: &rng) * w * (0.1 + 0.3 * t)
            let point = CGPoint(x: x, y: foot.y - h + t * h * 0.92)
            glow(&c, point, unit * 0.018, rgb(bulbs[i % 4], 0.7))
            c.fill(circle(point, unit * 0.006), with: .color(rgb(bulbs[i % 4])))
        }
        let star = CGPoint(x: foot.x, y: foot.y - h - unit * 0.01)
        glow(&c, star, unit * 0.07, Color(red: 1, green: 0.88, blue: 0.4).opacity(0.8))
        c.fill(starPath(star, unit * 0.035, points: 5), with: .color(Color(red: 1, green: 0.9, blue: 0.45)))
    }

    private func newYear(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        var skyline = Path()
        var x = 0.0
        skyline.move(to: p(0, 0.86))
        while x < 1 {
            let width = Double.random(in: 0.04...0.09, using: &rng), top = Double.random(in: 0.55...0.78, using: &rng)
            skyline.addLine(to: p(x, top)); skyline.addLine(to: p(x + width, top)); x += width
        }
        skyline.addLine(to: p(1, 0.86)); skyline.addLine(to: p(1, 1)); skyline.addLine(to: p(0, 1)); skyline.closeSubpath()
        c.fill(skyline, with: .color(Color(red: 0.04, green: 0.05, blue: 0.12)))
        for _ in 0..<60 {
            let window = p(Double.random(in: 0...1, using: &rng), Double.random(in: 0.66...0.9, using: &rng))
            c.fill(Path(CGRect(x: window.x, y: window.y, width: unit * 0.006, height: unit * 0.008)),
                   with: .color(Color(red: 1, green: 0.85, blue: 0.5).opacity(0.7)))
        }
        let bursts: [([Double], CGPoint)] = [([1, 0.4, 0.5], p(0.24, 0.25)), ([0.4, 0.8, 1], p(0.55, 0.16)), ([1, 0.85, 0.35], p(0.8, 0.3))]
        for (color, centre) in bursts {
            glow(&c, centre, unit * 0.12, rgb(color, 0.35))
            for ray in 0..<24 {
                let angle = Double(ray) / 24 * 2 * .pi, length = unit * Double.random(in: 0.08...0.13, using: &rng)
                var line = Path()
                line.move(to: CGPoint(x: centre.x + cos(angle) * length * 0.25, y: centre.y + sin(angle) * length * 0.25))
                line.addLine(to: CGPoint(x: centre.x + cos(angle) * length, y: centre.y + sin(angle) * length))
                c.stroke(line, with: .color(rgb(color, 0.9)), style: StrokeStyle(lineWidth: unit * 0.004, lineCap: .round))
                c.fill(circle(CGPoint(x: centre.x + cos(angle) * length * 1.08, y: centre.y + sin(angle) * length * 1.08), unit * 0.004),
                       with: .color(rgb(color)))
            }
        }
    }

    private func diwali(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        // String lights across the top.
        var wire = Path()
        wire.move(to: p(0, 0.06)); wire.addQuadCurve(to: p(1, 0.06), control: p(0.5, 0.22))
        c.stroke(wire, with: .color(Color(white: 0.15)), lineWidth: unit * 0.003)
        for i in 0...24 {
            let t = Double(i) / 24, y = 0.06 + 0.16 * 4 * t * (1 - t) * 0.5
            let bulb = p(t, y + 0.015)
            glow(&c, bulb, unit * 0.025, Color(red: 1, green: 0.75, blue: 0.3).opacity(0.7))
            c.fill(circle(bulb, unit * 0.006), with: .color(Color(red: 1, green: 0.85, blue: 0.45)))
        }
        // A rangoli at the front.
        let centre = p(0.5, 0.9), petals: [[Double]] = [[0.95, 0.25, 0.45], [1, 0.7, 0.15], [0.2, 0.7, 0.55], [0.55, 0.3, 0.85]]
        for ring in (0..<4).reversed() {
            let r = unit * (0.035 + Double(ring) * 0.025)
            for k in 0..<(8 + ring * 4) {
                let angle = Double(k) / Double(8 + ring * 4) * 2 * .pi
                c.fill(Path(ellipseIn: CGRect(x: centre.x + cos(angle) * r - unit * 0.012, y: centre.y + sin(angle) * r * 0.45 - unit * 0.006,
                                               width: unit * 0.024, height: unit * 0.012)), with: .color(rgb(petals[ring])))
            }
        }
        // Diyas along the ground, each with its flame.
        for i in 0..<9 {
            let base = p(0.08 + Double(i) * 0.105, 0.8 + (i.isMultiple(of: 2) ? 0.0 : 0.012))
            var bowl = Path()
            bowl.move(to: CGPoint(x: base.x - unit * 0.03, y: base.y))
            bowl.addQuadCurve(to: CGPoint(x: base.x + unit * 0.03, y: base.y), control: CGPoint(x: base.x, y: base.y + unit * 0.035))
            bowl.closeSubpath()
            c.fill(bowl, with: .color(Color(red: 0.72, green: 0.33, blue: 0.14)))
            let flame = CGPoint(x: base.x, y: base.y - unit * 0.02)
            glow(&c, flame, unit * 0.05, Color(red: 1, green: 0.6, blue: 0.15).opacity(0.75))
            c.fill(Path(ellipseIn: CGRect(x: flame.x - unit * 0.007, y: flame.y - unit * 0.016, width: unit * 0.014, height: unit * 0.026)),
                   with: .color(Color(red: 1, green: 0.88, blue: 0.45)))
        }
    }

    private func holi(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        let colours: [[Double]] = [[1, 0.3, 0.6], [1, 0.82, 0.2], [0.25, 0.8, 0.45], [0.3, 0.55, 1], [0.7, 0.35, 0.95], [1, 0.5, 0.2]]
        for i in 0..<14 {
            let centre = p(Double.random(in: 0.05...0.95, using: &rng), Double.random(in: 0.2...0.85, using: &rng))
            glow(&c, centre, unit * Double.random(in: 0.12...0.24, using: &rng), rgb(colours[i % colours.count], 0.6))
        }
        for _ in 0..<160 {
            let dot = p(Double.random(in: 0...1, using: &rng), Double.random(in: 0.1...0.95, using: &rng))
            c.fill(circle(dot, unit * Double.random(in: 0.002...0.006, using: &rng)),
                   with: .color(rgb(colours[Int.random(in: 0..<colours.count, using: &rng)], 0.85)))
        }
    }

    private func ganesh(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        // Two rows of marigold garlands across the top, with leaves, and marigolds on the ground.
        for _ in 0..<40 {
            let flower = p(Double.random(in: 0.02...0.98, using: &rng), Double.random(in: 0.83...0.97, using: &rng))
            c.fill(circle(flower, unit * Double.random(in: 0.012...0.02, using: &rng)), with: .color(Color(red: 1, green: Double.random(in: 0.5...0.8, using: &rng), blue: 0.08)))
        }
        for (row, depth) in [(0, 0.05), (1, 0.2)] {
            for i in 0...30 {
                let t = Double(i) / 30, sag = (row == 0 ? 0.08 : 0.06) * sin(t * .pi * (row == 0 ? 3 : 2)).magnitude
                garland(&c, at: p(t, depth + sag), index: i)
            }
        }
        // A plate of modaks between two lamps.
        let plate = p(0.5, 0.8)
        modaks(&c, on: plate)
    }

    private func garland(_ c: inout GraphicsContext, at flower: CGPoint, index i: Int) {
        do {
            c.fill(circle(flower, unit * 0.022),
                   with: .color(i.isMultiple(of: 2) ? Color(red: 1, green: 0.55, blue: 0.05) : Color(red: 1, green: 0.78, blue: 0.1)))
            c.fill(circle(flower, unit * 0.009), with: .color(Color(red: 0.85, green: 0.35, blue: 0.02)))
            if i.isMultiple(of: 3) {
                c.fill(Path(ellipseIn: CGRect(x: flower.x - unit * 0.008, y: flower.y + unit * 0.02, width: unit * 0.016, height: unit * 0.04)),
                       with: .color(Color(red: 0.15, green: 0.55, blue: 0.2)))
            }
        }
    }

    private func modaks(_ c: inout GraphicsContext, on plate: CGPoint) {
        c.fill(Path(ellipseIn: CGRect(x: plate.x - unit * 0.16, y: plate.y - unit * 0.02, width: unit * 0.32, height: unit * 0.05)),
               with: .color(Color(red: 0.8, green: 0.62, blue: 0.25)))
        for k in 0..<5 {
            let x = plate.x + Double(k - 2) * unit * 0.05, top = plate.y - unit * (k == 2 ? 0.09 : 0.065)
            var modak = Path()
            modak.move(to: CGPoint(x: x, y: top))
            modak.addQuadCurve(to: CGPoint(x: x + unit * 0.025, y: plate.y - unit * 0.005), control: CGPoint(x: x + unit * 0.03, y: top + unit * 0.02))
            modak.addLine(to: CGPoint(x: x - unit * 0.025, y: plate.y - unit * 0.005))
            modak.addQuadCurve(to: CGPoint(x: x, y: top), control: CGPoint(x: x - unit * 0.03, y: top + unit * 0.02))
            c.fill(modak, with: .color(Color(red: 0.98, green: 0.92, blue: 0.78)))
        }
        for side in [-1.0, 1.0] {
            let lamp = CGPoint(x: plate.x + side * unit * 0.25, y: plate.y - unit * 0.02)
            glow(&c, lamp, unit * 0.06, Color(red: 1, green: 0.6, blue: 0.15).opacity(0.7))
            c.fill(Path(ellipseIn: CGRect(x: lamp.x - unit * 0.008, y: lamp.y - unit * 0.02, width: unit * 0.016, height: unit * 0.03)),
                   with: .color(Color(red: 1, green: 0.88, blue: 0.45)))
        }
    }

    private func navratri(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        let night = Festival.on(day)?.night ?? 1
        let colour = Festival.navratriColour(night: night)
        glow(&c, p(0.5, 0.62), unit * 0.6, rgb(colour, 0.55))
        // A garba circle of dots, in the night's colour.
        let centre = p(0.5, 0.7)
        for ring in 0..<4 {
            let r = unit * (0.1 + Double(ring) * 0.07)
            for k in 0..<(12 + ring * 6) {
                let angle = Double(k) / Double(12 + ring * 6) * 2 * .pi
                let dot = CGPoint(x: centre.x + cos(angle) * r * 1.6, y: centre.y + sin(angle) * r * 0.4)
                c.fill(circle(dot, unit * 0.007), with: .color(ring.isMultiple(of: 2) ? rgb(colour) : Color(red: 1, green: 0.85, blue: 0.4)))
            }
        }
        // A pair of dandiya sticks.
        for side in [-1.0, 1.0] {
            var stick = Path()
            stick.move(to: CGPoint(x: centre.x - side * unit * 0.09, y: centre.y - unit * 0.18))
            stick.addLine(to: CGPoint(x: centre.x + side * unit * 0.09, y: centre.y - unit * 0.02))
            c.stroke(stick, with: .color(rgb(colour)), style: StrokeStyle(lineWidth: unit * 0.012, lineCap: .round))
            c.stroke(stick, with: .color(Color(red: 1, green: 0.85, blue: 0.4).opacity(0.8)),
                     style: StrokeStyle(lineWidth: unit * 0.004, lineCap: .round, dash: [unit * 0.01, unit * 0.01]))
        }
    }

    private func rakhi(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        // The thread across the picture, with the rakhi's flower in the middle.
        var thread = Path()
        thread.move(to: p(0, 0.6)); thread.addCurve(to: p(1, 0.58), control1: p(0.3, 0.72), control2: p(0.7, 0.44))
        c.stroke(thread, with: .color(Color(red: 0.95, green: 0.3, blue: 0.4)), style: StrokeStyle(lineWidth: unit * 0.014, lineCap: .round))
        c.stroke(thread, with: .color(Color(red: 1, green: 0.82, blue: 0.35)),
                 style: StrokeStyle(lineWidth: unit * 0.005, lineCap: .round, dash: [unit * 0.015, unit * 0.012]))
        let centre = p(0.5, 0.585)
        glow(&c, centre, unit * 0.2, Color(red: 1, green: 0.7, blue: 0.4).opacity(0.5))
        for k in 0..<12 {
            let angle = Double(k) / 12 * 2 * .pi
            let petal = CGPoint(x: centre.x + cos(angle) * unit * 0.07, y: centre.y + sin(angle) * unit * 0.07)
            c.fill(circle(petal, unit * 0.04), with: .color(k.isMultiple(of: 2) ? Color(red: 1, green: 0.55, blue: 0.2) : Color(red: 0.95, green: 0.3, blue: 0.5)))
        }
        c.fill(circle(centre, unit * 0.06), with: .color(Color(red: 1, green: 0.8, blue: 0.3)))
        c.fill(circle(centre, unit * 0.03), with: .color(Color(red: 0.2, green: 0.45, blue: 0.85)))
        glow(&c, CGPoint(x: centre.x - unit * 0.01, y: centre.y - unit * 0.01), unit * 0.02, .white.opacity(0.8))
    }

    private func starPath(_ centre: CGPoint, _ radius: Double, points: Int) -> Path {
        var path = Path()
        for i in 0..<(points * 2) {
            let angle = Double(i) / Double(points * 2) * 2 * .pi - .pi / 2, r = i.isMultiple(of: 2) ? radius : radius * 0.45
            let point = CGPoint(x: centre.x + cos(angle) * r, y: centre.y + sin(angle) * r)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}
