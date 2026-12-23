// Draws the app icon (D-015, Glass layers): a frosted pane over soft peach and blue light, with the mark on top.
// Run scripts/icon.sh, which compiles this together with the app's own mark.
import AppKit
import SwiftUI

@main
struct Icon {
    static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    static func colour(_ hex: UInt32, _ alpha: Double = 1) -> CGColor {
        CGColor(colorSpace: space, components: [Double(hex >> 16 & 255) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255, alpha])!
    }

    static func glow(_ context: CGContext, _ hex: UInt32, at centre: CGPoint, radius: Double) {
        let gradient = CGGradient(colorsSpace: space, colors: [colour(hex), colour(hex, 0)] as CFArray, locations: [0, 1])!
        context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: radius, options: [])
    }

    static func tile(_ rect: CGRect, corner: Double) -> CGPath {
        RoundedRectangle(cornerRadius: corner, style: .continuous).path(in: rect).cgPath
    }

    /// A line of light along the inside of an edge, brighter at the top.
    static func rim(_ context: CGContext, _ path: CGPath, in rect: CGRect, width: Double, top: Double, bottom: Double) {
        context.saveGState()
        context.addPath(path); context.clip()
        context.addPath(path); context.setLineWidth(width * 2); context.replacePathWithStrokedPath(); context.clip()
        let light = CGGradient(colorsSpace: space, colors: [colour(0xFFFFFF, top), colour(0xFFFFFF, bottom)] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(light, start: CGPoint(x: 0, y: rect.minY), end: CGPoint(x: 0, y: rect.maxY), options: [])
        context.restoreGState()
    }

    /// With few pixels: no frosted pane, and the small cut of the mark.
    static func draw(isSmall: Bool) -> CGImage {
        let side = 1024.0
        let context = CGContext(data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x: 0, y: side)
        context.scaleBy(x: 1, y: -1)
        // Apple's grid: the tile leaves a margin of 100 on every side.
        let body = CGRect(x: 100, y: 100, width: 824, height: 824), shape = tile(body, corner: 185)
        context.saveGState()
        context.addPath(shape); context.clip()
        context.setFillColor(colour(0xE6EAF0)); context.fill(body)
        glow(context, 0xF3BFA2, at: CGPoint(x: body.minX + body.width * 0.24, y: body.minY + body.height * 0.22), radius: 440)
        glow(context, 0x93AEDA, at: CGPoint(x: body.minX + body.width * 0.80, y: body.minY + body.height * 0.82), radius: 520)
        context.restoreGState()

        if !isSmall {
            let pane = body.insetBy(dx: body.width * 0.125, dy: body.width * 0.125), frost = tile(pane, corner: 148)
            // Its shadow, only outside of the pane, because one can see through it.
            context.saveGState()
            context.addPath(shape); context.clip()
            context.addRect(CGRect(x: 0, y: 0, width: side, height: side)); context.addPath(frost); context.clip(using: .evenOdd)
            context.setShadow(offset: CGSize(width: 0, height: -20), blur: 56, color: colour(0x26303D, 0.34))
            context.setFillColor(colour(0xFFFFFF)); context.addPath(frost); context.fillPath()
            context.restoreGState()
            context.saveGState()
            context.addPath(frost); context.clip()
            let milk = CGGradient(colorsSpace: space, colors: [colour(0xFFFFFF, 0.66), colour(0xF2F6FC, 0.40)] as CFArray, locations: [0, 1])!
            context.drawLinearGradient(milk, start: CGPoint(x: 0, y: pane.minY), end: CGPoint(x: 0, y: pane.maxY), options: [])
            context.restoreGState()
            rim(context, frost, in: pane, width: 6, top: 1, bottom: 0.55)
        }
        rim(context, shape, in: body, width: isSmall ? 12 : 6, top: 0.95, bottom: 0.35)

        // The pane of the mark hangs below its middle and the companion rises above it: 12 of its 256 further down, it looks centred.
        let size = isSmall ? 760.0 : 640.0
        let mark = CGRect(x: 512 - size / 2, y: 512 - size / 2 + size * 12 / 256, width: size, height: size)
        (isSmall ? RingMark.small : .full).draw(in: context, rect: mark, pane: colour(0x4A6A9A), companion: colour(0xE0916B))
        return context.makeImage()!
    }

    static func main() throws {
        let folder = URL(filePath: CommandLine.arguments[1])
        for (name, isSmall) in [("MACWidgets.png", false), ("MACWidgetsSmall.png", true)] {
            let data = NSBitmapImageRep(cgImage: draw(isSmall: isSmall)).representation(using: .png, properties: [:])!
            try data.write(to: folder.appending(path: name))
        }
    }
}
