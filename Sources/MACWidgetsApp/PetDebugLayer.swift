import AppKit
import MACWidgetsCore
import QuartzCore

/// "Show what Nimbus sees": its Room drawn over the screen for checking. Ledges and Ceilings green, Walls blue,
/// Spots as orange dots, the Route it is on as a white line, and one line of state (Hold, Activity, frames, processor).
@MainActor final class PetDebugLayer {
    let layer = CALayer()
    private let surfaces = CAShapeLayer(), walls = CAShapeLayer(), spots = CAShapeLayer(), route = CAShapeLayer()
    private let label = CATextLayer()
    /// How much was drawn last time, for checks.
    private(set) var drawn = (surfaces: 0, walls: 0, spots: 0, route: 0)
    private(set) var text = ""

    init() {
        for (shape, color, width) in [(surfaces, NSColor.systemGreen, 3.0), (walls, NSColor.systemBlue, 3.0), (route, NSColor.white, 2.0)] {
            shape.strokeColor = color.cgColor; shape.fillColor = nil; shape.lineWidth = width
            layer.addSublayer(shape)
        }
        route.lineDashPattern = [6, 4]
        spots.fillColor = NSColor.systemOrange.cgColor
        layer.addSublayer(spots)
        label.fontSize = 12; label.foregroundColor = NSColor.white.cgColor; label.backgroundColor = NSColor.black.withAlphaComponent(0.6).cgColor
        label.contentsScale = NSScreen.main?.backingScaleFactor ?? 2; label.alignmentMode = .left
        layer.addSublayer(label)
    }

    /// Draws the Room of Nimbus's Display; `origin` is that Display's panel origin on the screen.
    func show(world: PetWorld, route points: [CGPoint], hold: PetHold, activity: PetActivity, fps: Double, cpu: Double, origin: CGPoint) {
        func local(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x - origin.x, y: point.y - origin.y) }
        var count = (surfaces: 0, walls: 0, spots: 0, route: 0)
        let ledges = CGMutablePath()
        for ledge in world.surfaces + world.ceilings {
            ledges.move(to: local(CGPoint(x: ledge.minX, y: ledge.y))); ledges.addLine(to: local(CGPoint(x: ledge.maxX, y: ledge.y))); count.surfaces += 1
        }
        let sides = CGMutablePath()
        for wall in world.walls { sides.move(to: local(CGPoint(x: wall.x, y: wall.minY))); sides.addLine(to: local(CGPoint(x: wall.x, y: wall.maxY))); count.walls += 1 }
        let dots = CGMutablePath()
        for spot in world.spots { let at = local(spot.point); dots.addEllipse(in: CGRect(x: at.x - 4, y: at.y - 4, width: 8, height: 8)); count.spots += 1 }
        let line = CGMutablePath()
        if let first = points.first, points.count > 1 {
            line.move(to: local(first))
            for point in points.dropFirst() { line.addLine(to: local(point)); count.route += 1 }
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        surfaces.path = ledges; walls.path = sides; spots.path = dots; route.path = line
        text = "  \(hold) · \(activity) · \(Int(fps.rounded())) fps · \(String(format: "%.1f", cpu))% CPU  "
        label.string = text
        let visible = world.screen
        label.frame = CGRect(x: visible.minX - origin.x + 12, y: visible.maxY - origin.y - 30, width: 420, height: 18)
        CATransaction.commit()
        drawn = count
    }
}
