import CoreGraphics
import MACWidgetsCore
import SwiftUI

/// Where the turning parts of the retro pictures sit, and how they are drawn. The still picture and the moving
/// layer on the desktop use the same numbers, so the spinning record and reels lie exactly over the drawn ones.
public enum RetroLayout {
    /// The record on the turntable (Vinyl).
    public static func record(in size: CGSize) -> CGRect {
        let unit = min(size.width, size.height), side = unit * 0.5
        return CGRect(x: size.width * 0.7 - side / 2, y: size.height * 0.6 - side / 2, width: side, height: side)
    }

    /// The cassette shell (Cassette).
    public static func cassette(in size: CGSize) -> CGRect {
        let unit = min(size.width, size.height), width = unit * 0.78, height = width * 0.62
        return CGRect(x: size.width * 0.5 - width / 2, y: size.height * 0.7 - height / 2, width: width, height: height)
    }

    /// The two reels in the cassette's window.
    public static func reels(in size: CGSize) -> [CGRect] {
        let shell = cassette(in: size), side = shell.height * 0.3
        return [0.32, 0.68].map { CGRect(x: shell.minX + shell.width * $0 - side / 2, y: shell.minY + shell.height * 0.58 - side / 2, width: side, height: side) }
    }

    /// A record seen from above, filling `rect`: grooves, a warm label and the spindle.
    public static func drawRecord(in cg: CGContext, rect: CGRect) {
        cg.saveGState(); defer { cg.restoreGState() }
        cg.setFillColor(red: 0.05, green: 0.05, blue: 0.06, alpha: 1)
        cg.fillEllipse(in: rect)
        let centre = CGPoint(x: rect.midX, y: rect.midY), r = rect.width / 2
        cg.setLineWidth(max(0.5, r * 0.006))
        for k in stride(from: 0.4, through: 0.96, by: 0.035) {
            cg.setStrokeColor(red: 0.2, green: 0.2, blue: 0.22, alpha: 0.6)
            cg.strokeEllipse(in: CGRect(x: centre.x - r * k, y: centre.y - r * k, width: r * k * 2, height: r * k * 2))
        }
        // A sheen across the grooves, which turns with the record.
        cg.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.07)
        cg.move(to: centre)
        cg.addArc(center: centre, radius: r * 0.96, startAngle: -0.5, endAngle: 0.1, clockwise: false)
        cg.closePath(); cg.fillPath()
        cg.setFillColor(red: 0.85, green: 0.38, blue: 0.2, alpha: 1)
        cg.fillEllipse(in: CGRect(x: centre.x - r * 0.33, y: centre.y - r * 0.33, width: r * 0.66, height: r * 0.66))
        cg.setFillColor(red: 0.98, green: 0.85, blue: 0.6, alpha: 1)
        cg.fill(CGRect(x: centre.x - r * 0.2, y: centre.y - r * 0.12, width: r * 0.4, height: r * 0.05))
        cg.setFillColor(red: 0.92, green: 0.9, blue: 0.85, alpha: 1)
        cg.fillEllipse(in: CGRect(x: centre.x - r * 0.03, y: centre.y - r * 0.03, width: r * 0.06, height: r * 0.06))
    }

    /// One cassette reel filling `rect`: a white hub with six teeth, and the tape wound around it.
    public static func drawReel(in cg: CGContext, rect: CGRect) {
        cg.saveGState(); defer { cg.restoreGState() }
        let centre = CGPoint(x: rect.midX, y: rect.midY), r = rect.width / 2
        cg.setFillColor(red: 0.18, green: 0.12, blue: 0.1, alpha: 1)
        cg.fillEllipse(in: rect)
        cg.setFillColor(red: 0.95, green: 0.93, blue: 0.9, alpha: 1)
        cg.fillEllipse(in: CGRect(x: centre.x - r * 0.45, y: centre.y - r * 0.45, width: r * 0.9, height: r * 0.9))
        cg.setFillColor(red: 0.18, green: 0.12, blue: 0.1, alpha: 1)
        for k in 0..<6 {
            let angle = Double(k) / 6 * 2 * .pi
            cg.fillEllipse(in: CGRect(x: centre.x + cos(angle) * r * 0.27 - r * 0.08, y: centre.y + sin(angle) * r * 0.27 - r * 0.08,
                                      width: r * 0.16, height: r * 0.16))
        }
    }

    /// The turning part alone, as a picture for the moving layer (`scale` points to pixels).
    public static func image(_ draw: (CGContext, CGRect) -> Void, side: CGFloat, scale: CGFloat = 2) -> CGImage? {
        let pixels = Int(side * scale)
        guard pixels > 0, let cg = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        cg.scaleBy(x: scale, y: scale)
        draw(cg, CGRect(x: 0, y: 0, width: side, height: side))
        return cg.makeImage()
    }
}

/// The still picture of a retro theme: the background of the app, widgets, the wallpaper and the saver.
struct RetroArt: View {
    let theme: VibeTheme
    let day: Day
    let still: Bool

    var body: some View {
        Canvas { context, size in
            RetroCanvas(size: size, theme: theme, day: day).draw(&context, still: still)
            if size.height <= 400 {
                // In a widget, keep white text and the light accent readable.
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.78)))
            }
        }
    }
}

private struct RetroCanvas {
    let size: CGSize
    let theme: VibeTheme
    let day: Day

    private var unit: Double { min(size.width, size.height) }
    private func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * size.width, y: y * size.height) }
    private func glow(_ c: inout GraphicsContext, _ centre: CGPoint, _ radius: Double, _ color: Color) {
        c.fill(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
               with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: centre, startRadius: 0, endRadius: radius))
    }

    func draw(_ c: inout GraphicsContext, still: Bool) {
        var rng = SeededNumbers(seed: UInt64(Day.earliest.days(to: day)) &+ 31)
        switch theme {
        case .vinyl: vinyl(&c, rng: &rng)
        case .cassette: cassette(&c, rng: &rng)
        default: pixel(&c, rng: &rng)
        }
        if still {
            for i in 0..<Int(unit / 12) {
                let point = p(Double.random(in: 0.03...0.97, using: &rng), Double.random(in: 0.05...0.45, using: &rng))
                let radius = unit * Double.random(in: 0.007...0.014, using: &rng)
                let angle = theme == .pixel ? 0 : Double.random(in: -0.4...0.4, using: &rng)
                c.withCGContext { cg in SeasonalMark.draw(theme, in: cg, at: point, radius: radius, angle: angle, variant: i, opacity: 0.7) }
            }
        }
    }

    private func vinyl(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        let palette = theme.skyPalette!.colors
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [palette[0], Color(red: 0.24, green: 0.13, blue: 0.1)]),
                                                                              startPoint: p(0.5, 0), endPoint: p(0.5, 1)))
        glow(&c, p(0.25, 0.25), unit * 0.5, Color(red: 1, green: 0.62, blue: 0.3).opacity(0.25))
        // A shelf of records on the left.
        let shelf = p(0.06, 0.42)
        c.fill(Path(CGRect(x: shelf.x, y: shelf.y + unit * 0.3, width: size.width * 0.34, height: unit * 0.02)), with: .color(Color(red: 0.35, green: 0.2, blue: 0.12)))
        var x = shelf.x
        let spines: [Color] = [Color(red: 0.85, green: 0.3, blue: 0.25), Color(red: 0.95, green: 0.75, blue: 0.3), Color(red: 0.25, green: 0.5, blue: 0.7),
                               Color(red: 0.4, green: 0.65, blue: 0.4), Color(red: 0.6, green: 0.35, blue: 0.6), Color(red: 0.9, green: 0.55, blue: 0.3)]
        var k = 0
        while x < shelf.x + size.width * 0.32 {
            let width = unit * Double.random(in: 0.018...0.03, using: &rng), height = unit * Double.random(in: 0.22...0.3, using: &rng)
            c.fill(Path(CGRect(x: x, y: shelf.y + unit * 0.3 - height, width: width, height: height)), with: .color(spines[k % spines.count]))
            x += width + unit * 0.004; k += 1
        }
        // The turntable, its record and the tone arm.
        let record = RetroLayout.record(in: size)
        let deck = record.insetBy(dx: -record.width * 0.18, dy: -record.width * 0.14)
        c.fill(Path(roundedRect: deck, cornerRadius: unit * 0.02), with: .color(Color(red: 0.42, green: 0.26, blue: 0.16)))
        c.fill(Path(roundedRect: deck.insetBy(dx: unit * 0.008, dy: unit * 0.008), cornerRadius: unit * 0.016), with: .color(Color(red: 0.16, green: 0.14, blue: 0.13)))
        c.withCGContext { cg in RetroLayout.drawRecord(in: cg, rect: record) }
        var arm = Path()
        arm.move(to: CGPoint(x: deck.maxX - unit * 0.05, y: deck.minY + unit * 0.06))
        arm.addLine(to: CGPoint(x: deck.maxX - unit * 0.07, y: record.midY + unit * 0.02))
        arm.addLine(to: CGPoint(x: record.midX + record.width * 0.3, y: record.midY + record.width * 0.18))
        c.stroke(arm, with: .color(Color(white: 0.78)), style: StrokeStyle(lineWidth: unit * 0.008, lineCap: .round, lineJoin: .round))
    }

    private func cassette(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        let palette = theme.skyPalette!.colors
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [palette[0], Color(red: 0.42, green: 0.12, blue: 0.4),
                                                                                         Color(red: 0.95, green: 0.4, blue: 0.45)]),
                                                                              startPoint: p(0.5, 0), endPoint: p(0.5, 0.55)))
        // A striped sun over a neon grid.
        let sun = p(0.5, 0.48), r = unit * 0.24
        c.drawLayer { layer in
            layer.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: r * 2, height: r * 2)),
                       with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.86, blue: 0.35), Color(red: 1, green: 0.35, blue: 0.5)]),
                                             startPoint: CGPoint(x: sun.x, y: sun.y - r), endPoint: CGPoint(x: sun.x, y: sun.y + r)))
            layer.blendMode = .clear
            for k in 0..<6 {
                let y = sun.y + r * (0.1 + Double(k) * 0.15)
                layer.fill(Path(CGRect(x: sun.x - r, y: y, width: r * 2, height: r * 0.025 * Double(k + 1))), with: .color(.black))
            }
        }
        let floor = p(0, 0.55).y
        c.fill(Path(CGRect(x: 0, y: floor, width: size.width, height: size.height - floor)), with: .color(Color(red: 0.08, green: 0.03, blue: 0.14)))
        let neon = Color(red: 1, green: 0.3, blue: 0.85).opacity(0.85)
        for k in 0..<9 {
            let t = Double(k) / 8, y = floor + (size.height - floor) * t * t
            var line = Path(); line.move(to: CGPoint(x: 0, y: y)); line.addLine(to: CGPoint(x: size.width, y: y))
            c.stroke(line, with: .color(neon), lineWidth: unit * 0.003)
        }
        for k in -8...8 {
            var line = Path(); line.move(to: CGPoint(x: size.width * 0.5 + Double(k) * unit * 0.03, y: floor))
            line.addLine(to: CGPoint(x: size.width * 0.5 + Double(k) * unit * 0.4, y: size.height))
            c.stroke(line, with: .color(neon), lineWidth: unit * 0.003)
        }
        // The cassette, its label and the window with the reels.
        let shell = RetroLayout.cassette(in: size)
        c.fill(Path(roundedRect: shell, cornerRadius: unit * 0.025), with: .color(Color(red: 0.13, green: 0.13, blue: 0.16)))
        let label = CGRect(x: shell.minX + shell.width * 0.08, y: shell.minY + shell.height * 0.1, width: shell.width * 0.84, height: shell.height * 0.66)
        c.fill(Path(roundedRect: label, cornerRadius: unit * 0.012), with: .color(Color(red: 0.98, green: 0.93, blue: 0.82)))
        for (k, colour) in [Color(red: 1, green: 0.4, blue: 0.5), Color(red: 1, green: 0.7, blue: 0.3), Color(red: 0.35, green: 0.75, blue: 0.95)].enumerated() {
            c.fill(Path(CGRect(x: label.minX, y: label.minY + label.height * (0.08 + Double(k) * 0.08), width: label.width, height: label.height * 0.06)),
                   with: .color(colour))
        }
        let window = CGRect(x: shell.minX + shell.width * 0.2, y: shell.minY + shell.height * 0.42, width: shell.width * 0.6, height: shell.height * 0.32)
        c.fill(Path(roundedRect: window, cornerRadius: unit * 0.02), with: .color(Color(red: 0.07, green: 0.06, blue: 0.08)))
        for reel in RetroLayout.reels(in: size) { c.withCGContext { cg in RetroLayout.drawReel(in: cg, rect: reel) } }
    }

    private func pixel(_ c: inout GraphicsContext, rng: inout SeededNumbers) {
        let block = max(2, (unit / 45).rounded())
        func px(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ colour: Color) {
            c.fill(Path(CGRect(x: (x * size.width / block).rounded() * block, y: (y * size.height / block).rounded() * block,
                               width: max(block, (w * size.width / block).rounded() * block), height: max(block, (h * size.height / block).rounded() * block))),
                   with: .color(colour))
        }
        // The whole picture first, so no stripe of the real wallpaper shows between the blocks.
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.4, green: 0.28, blue: 0.55)))
        // Bands of sky, as an 8-bit game draws them.
        let bands: [Color] = [Color(red: 0.05, green: 0.06, blue: 0.2), Color(red: 0.1, green: 0.12, blue: 0.35), Color(red: 0.2, green: 0.2, blue: 0.5),
                              Color(red: 0.4, green: 0.28, blue: 0.55), Color(red: 0.75, green: 0.4, blue: 0.5)]
        for (k, colour) in bands.enumerated() { px(0, Double(k) * 0.12, 1, 0.13, colour) }
        // A blocky moon, stars and clouds.
        for (dx, dy) in [(0, 0), (1, 0), (-1, 1), (0, 1), (1, 1), (2, 1), (-1, 2), (0, 2), (1, 2), (2, 2), (0, 3), (1, 3)] as [(Double, Double)] {
            c.fill(Path(CGRect(x: size.width * 0.78 + dx * block, y: size.height * 0.12 + dy * block, width: block, height: block)),
                   with: .color(Color(red: 1, green: 0.95, blue: 0.7)))
        }
        for _ in 0..<30 { px(Double.random(in: 0...1, using: &rng), Double.random(in: 0...0.4, using: &rng), 0, 0, Color(white: 0.95)) }
        for cloud in [(0.15, 0.2), (0.5, 0.12)] {
            px(cloud.0, cloud.1, 0.14, 0.04, Color(white: 0.85)); px(cloud.0 + 0.03, cloud.1 - 0.03, 0.07, 0.04, Color(white: 0.9))
        }
        // Stepped mountains, grass and blocky trees.
        let mountains: [(Double, Double, Color)] = [(0.05, 0.38, Color(red: 0.25, green: 0.2, blue: 0.45)), (0.4, 0.3, Color(red: 0.3, green: 0.24, blue: 0.5)),
                                                    (0.72, 0.4, Color(red: 0.22, green: 0.18, blue: 0.4))]
        for (left, peak, colour) in mountains {
            for step in 0..<10 {
                let inset = Double(9 - step) * 0.016     // Narrow at the peak, wide at the foot.
                px(left + inset, peak + Double(step) * 0.028, 0.34 - inset * 2, 0.03, colour)
            }
        }
        px(0, 0.66, 1, 0.34, Color(red: 0.16, green: 0.45, blue: 0.22))
        px(0, 0.66, 1, 0.03, Color(red: 0.3, green: 0.65, blue: 0.3))
        for x in stride(from: 0.06, to: 0.98, by: 0.13) {
            px(x, 0.58, 0.04, 0.08, Color(red: 0.1, green: 0.4, blue: 0.2)); px(x + 0.013, 0.66, 0.014, 0.04, Color(red: 0.35, green: 0.22, blue: 0.12))
        }
    }
}
