import CoreGraphics

/// The mark of the app (D-014): a pane, which is the person's work, a ring that passes in front of it, and a small companion
/// on the ring. The menu bar, the app and the app icon (scripts/icon.sh) all draw it from here.
public struct RingMark: Sendable {
    /// All in a square of 256, counted from the top left corner.
    private let pane: CGRect, corner: Double
    private let ring: CGSize, line: Double
    /// Cut out of the pane along the front of the ring, so that the two stay apart in one colour too.
    private let gap: Double
    private let companion: CGPoint, companionRadius: Double
    private var notice: CGPoint?

    private static let side = 256.0, centre = CGPoint(x: 128, y: 112), tilt = -24 * Double.pi / 180

    public static let full = RingMark(pane: CGRect(x: 68, y: 76, width: 120, height: 120), corner: 36, ring: CGSize(width: 112, height: 46), line: 12,
                                      gap: 28, companion: CGPoint(x: 207.3, y: 51.5), companionRadius: 17)
    /// For 32 pixels and less: a thicker ring, a larger companion and no gap.
    public static let small = RingMark(pane: CGRect(x: 64, y: 72, width: 128, height: 128), corner: 38, ring: CGSize(width: 114, height: 48), line: 20,
                                       gap: 0, companion: CGPoint(x: 208, y: 50), companionRadius: 24)
    /// The menu bar while a notice waits: a dot of its own in the free corner, cut out of what is behind it.
    public static let smallWithNotice: RingMark = { var mark = small; mark.notice = CGPoint(x: 216, y: 190); return mark }()

    /// Fills `rect` in a context that counts from the top.
    public func draw(in context: CGContext, rect: CGRect, pane paneColour: CGColor, companion companionColour: CGColor) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / Self.side, y: rect.height / Self.side)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(paneColour)
        context.setStrokeColor(paneColour)
        context.addPath(CGPath(roundedRect: pane, cornerWidth: corner, cornerHeight: corner, transform: nil))
        context.fillPath()
        if gap > 0 {
            context.setBlendMode(.clear)
            context.setLineWidth(gap)
            context.addPath(arc(from: 0.04, by: .pi - 0.04))
            context.strokePath()
            context.setBlendMode(.normal)
        }
        context.setLineWidth(line)
        context.addPath(arc(from: 0, by: 2 * .pi))
        context.closePath()
        context.strokePath()
        let dot = CGRect(x: companion.x - companionRadius, y: companion.y - companionRadius, width: companionRadius * 2, height: companionRadius * 2)
        context.setFillColor(companionColour)
        context.fillEllipse(in: dot)
        if let notice {
            let spot = CGRect(x: notice.x, y: notice.y, width: 0, height: 0).insetBy(dx: -33, dy: -33)
            context.setBlendMode(.clear)
            context.fillEllipse(in: spot.insetBy(dx: -14, dy: -14))
            context.setBlendMode(.normal)
            context.fillEllipse(in: spot)
        }
        context.endTransparencyLayer()
    }

    /// A part of the ring. From 0 to half a turn, it is the front.
    private func arc(from start: Double, by turn: Double) -> CGPath {
        let path = CGMutablePath()
        let place = CGAffineTransform(translationX: Self.centre.x, y: Self.centre.y).rotated(by: Self.tilt).scaledBy(x: ring.width, y: ring.height)
        path.addRelativeArc(center: .zero, radius: 1, startAngle: start, delta: turn, transform: place)
        return path
    }
}
