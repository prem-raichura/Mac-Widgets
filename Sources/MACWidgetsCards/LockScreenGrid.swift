import MACWidgetsCore
import SwiftUI

/// The cells of the lock screen on one display. They fill it, whatever its shape, and the cards stay in proportion.
public struct LockScreenGrid {
    public let size: CGSize

    public init(size: CGSize) { self.size = size }

    /// macOS shows the battery and Wi-Fi here.
    private var top: Double { size.height * 0.032 }

    public var cell: CGSize {
        CGSize(width: size.width / Double(LockScreenSettings.columns), height: (size.height - top) / Double(LockScreenSettings.rows))
    }

    /// Two cells hold a small card of 164 points and the gap around it.
    public var scale: Double { min(cell.width, cell.height) * 2 / 182 }

    /// How far the cards wander at most, so that nothing stays in one spot for hours.
    public var drift: Double { min(size.width, size.height) / 956 * 4 }

    public func frame(of item: LockScreenSettings.Item) -> CGRect { frame(item.size, column: item.column, row: item.row) }

    public func frame(_ card: CardSize, column: Int, row: Int) -> CGRect {
        let area = frame(of: LockScreenSettings.Area(card, column: column, row: row)), own = card.points
        return CGRect(x: area.midX - own.width * scale / 2, y: area.midY - own.height * scale / 2,
                      width: own.width * scale, height: own.height * scale)
    }

    public func frame(of area: LockScreenSettings.Area) -> CGRect {
        CGRect(x: Double(area.columns.lowerBound) * cell.width, y: top + Double(area.rows.lowerBound) * cell.height,
               width: Double(area.columns.count) * cell.width, height: Double(area.rows.count) * cell.height)
    }

    /// Where they are in a minute: a few points from home, for displays that remember a picture which never moves.
    public static func wander(minute: Double) -> CGSize {
        CGSize(width: (sin(minute * 0.7) * 4).rounded(), height: (cos(minute * 0.9) * 4).rounded())
    }
}
