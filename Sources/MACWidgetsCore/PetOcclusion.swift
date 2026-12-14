import CoreGraphics

/// What hides Nimbus. It is drawn above every Window, so standing on a Window or Widget it is masked by the Windows
/// in front of that Support; on the floor, the Dock or under the Ceiling nothing is in front of it.
public enum PetOcclusion {
    /// The rectangles of the Windows in front of `support`, front first. Widgets sit behind every Window.
    public static func cover(for support: PetSurface?, scan: DesktopScan) -> [CGRect] {
        guard let support else { return [] }
        let apps = scan.windows.filter { $0.kind == .app && $0.onScreen }
        switch support.owner {
        case .window(let id):
            guard let mine = scan.windows.first(where: { $0.id == id }) else { return [] }
            return apps.filter { $0.order < mine.order }.map(\.frame)
        case .widget:
            return apps.map(\.frame)
        default:
            return []
        }
    }

    /// How much of `body` the cover hides, 0...1, counting overlapping covers once.
    public static func hidden(_ body: CGRect, by cover: [CGRect]) -> Double {
        guard !cover.isEmpty, body.width > 0, body.height > 0 else { return 0 }
        let steps = 12
        var covered = 0
        for i in 0..<steps {
            for j in 0..<steps {
                let point = CGPoint(x: body.minX + (CGFloat(i) + 0.5) / CGFloat(steps) * body.width,
                                    y: body.minY + (CGFloat(j) + 0.5) / CGFloat(steps) * body.height)
                if cover.contains(where: { $0.contains(point) }) { covered += 1 }
            }
        }
        return Double(covered) / Double(steps * steps)
    }

    /// Places to hide: a Ledge's end where a Window in front of that Ledge begins, beside the body.
    public static func hideSpots(in world: PetWorld, scan: DesktopScan, size: CGFloat) -> [PetSpot] {
        world.spots.filter { spot in
            guard spot.kind == .corner || isEdge(spot.kind) else { return false }
            let band = CGRect(x: spot.point.x - size * 0.7, y: spot.point.y + 1, width: size * 1.4, height: size)
            return cover(for: spot.surface, scan: scan).contains { front in
                front.intersects(band) && (abs(front.minX - spot.point.x) < 2 || abs(front.maxX - spot.point.x) < 2)
            }
        }
    }

    private static func isEdge(_ kind: PetSpot.Kind) -> Bool { if case .edge = kind { true } else { false } }
}
