import MACWidgetsCore
import SwiftUI

/// The pages' icons as approved (hifi-key-screens.html): the shape in dusk blue, one detail in peach. Apple's symbols have
/// only one part for most of these, so they are drawn here, in a square of 16.
struct PageIcon: View {
    let page: AppPage
    let shape: Color
    let detail: Color
    var size = IconSize.sidebar.rawValue + 1

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 16, y: size.height / 16)
            Pen(context: context, shape: shape, detail: detail).draw(page)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct Pen {
    let context: GraphicsContext
    let shape: Color, detail: Color

    private func line(_ path: Path, _ width: Double, isDetail: Bool = false, dash: [CGFloat] = []) {
        context.stroke(path, with: .color(isDetail ? detail : shape), style: StrokeStyle(lineWidth: width, lineCap: dash.isEmpty ? .round : .butt, lineJoin: .round, dash: dash))
    }
    private func dot(_ x: Double, _ y: Double, _ radius: Double, isDetail: Bool = true) { context.fill(circle(x, y, radius), with: .color(isDetail ? detail : shape)) }
    private func circle(_ x: Double, _ y: Double, _ radius: Double) -> Path { Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)) }
    private func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ corner: Double) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: corner, style: .continuous)
    }
    private func lines(_ parts: [[(Double, Double)]], closed: Bool = false) -> Path {
        Path { path in
            for part in parts {
                path.addLines(part.map { CGPoint(x: $0.0, y: $0.1) })
                if closed { path.closeSubpath() }
            }
        }
    }

    func draw(_ page: AppPage) {
        switch page {
        case .today:
            line(circle(8, 8, 3.2), 1.6)
            line(lines([[(8, 1.5), (8, 3.1)], [(8, 12.9), (8, 14.5)], [(1.5, 8), (3.1, 8)], [(12.9, 8), (14.5, 8)], [(3.4, 3.4), (4.5, 4.5)], [(11.5, 11.5), (12.6, 12.6)],
                        [(3.4, 12.6), (4.5, 11.5)], [(11.5, 4.5), (12.6, 3.4)]]), 1.5, isDetail: true)
        case .dates:
            line(box(2, 3, 12, 11, 2.5), 1.6)
            line(lines([[(2.4, 6.5), (13.6, 6.5)]]), 1.6)
            dot(10.5, 10, 1.4)
        case .numbers:
            line(lines([[(3, 13), (3, 8)], [(8, 13), (8, 6)], [(13, 13), (13, 9)]]), 2)
            dot(8, 3, 1.4)
        case .habits:
            line(circle(8, 8, 6), 1.6)
            line(lines([[(5.2, 8.2), (7.2, 10.2), (11, 6.2)]]), 1.7, isDetail: true)
        case .milestones:
            line(lines([[(4, 14), (4, 2.5)]]), 1.6)
            context.fill(lines([[(4.8, 3), (12.5, 3), (10.5, 5.5), (12.5, 8), (4.8, 8)]], closed: true), with: .color(detail))
        case .focus:
            line(circle(8, 9, 5.3), 1.6)
            line(lines([[(8, 9), (8, 6.2)], [(6.5, 1.8), (9.5, 1.8)]]), 1.6, isDetail: true)
        case .music:
            line(lines([[(6, 12), (6, 3.5), (13, 2), (13, 10.5)]]), 1.6)
            dot(4.5, 12, 2)
            dot(11.5, 10.5, 2, isDetail: false)
        case .weather:
            dot(6, 6, 2.6)
            line(cloud([((11.5, 13.5), 0), ((11.5, 8.5), 2.5), ((4.9, 9.5), 3.5), ((5, 13.5), 2)], from: (5, 13.5)), 1.5)
        case .moods:
            line(circle(8, 8, 6), 1.6)
            dot(6, 6.6, 0.85, isDetail: false)
            dot(10, 6.6, 0.85, isDetail: false)
            line(Path { $0.move(to: CGPoint(x: 5.5, y: 9.5)); $0.addCurve(to: CGPoint(x: 10.5, y: 9.5), control1: CGPoint(x: 6.8, y: 11.1), control2: CGPoint(x: 9.2, y: 11.1)) }, 1.6, isDetail: true)
        case .github:
            line(circle(4.5, 3.5, 1.6), 1.4)
            line(circle(4.5, 12.5, 1.6), 1.4)
            line(lines([[(4.5, 5.2), (4.5, 10.8)]]), 1.4)
            line(Path { $0.move(to: CGPoint(x: 11.5, y: 7.6)); $0.addCurve(to: CGPoint(x: 4.5, y: 10.9), control1: CGPoint(x: 11.5, y: 10), control2: CGPoint(x: 4.5, y: 9)) }, 1.4)
            dot(11.5, 6, 1.8)
        case .themes:
            line(lines([[(8, 1.8), (9.6, 5.8), (13.6, 7.4), (9.6, 9), (8, 13), (6.4, 9), (2.4, 7.4), (6.4, 5.8)]], closed: true), 1.5)
            dot(13, 13, 1.5)
        case .widgets:
            line(box(2, 2, 5, 5, 1.5), 1.5)
            context.fill(box(8.6, 1.6, 5.8, 5.8, 1.7), with: .color(detail))
            line(box(2, 9, 12, 5, 1.5), 1.5)
        case .lockScreen:
            line(box(3, 7, 10, 7, 2), 1.6)
            line(Path { path in
                path.move(to: CGPoint(x: 5.5, y: 7))
                path.addLine(to: CGPoint(x: 5.5, y: 5))
                path.addArc(center: CGPoint(x: 8, y: 5), radius: 2.5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                path.addLine(to: CGPoint(x: 10.5, y: 7))
            }, 1.6)
            dot(8, 10.5, 1.3)
        case .nimbus:
            line(cloud([((12, 12.5), 0), ((12, 6.9), 2.8), ((4.4, 7.8), 4), ((4.5, 12.5), 2.4)], from: (4.5, 12.5)), 1.5)
            dot(7, 10, 0.95)
            dot(10, 10, 0.95)
        case .settings:
            line(circle(8, 8, 5.4), 1.5, dash: [2.4, 1.6])
            dot(8, 8, 2.2)
        }
    }

    /// Bows from point to point, each around the outside. A radius of 0 is a straight line.
    private func cloud(_ steps: [(to: (Double, Double), radius: Double)], from start: (Double, Double)) -> Path {
        Path { path in
            var last = CGPoint(x: start.0, y: start.1)
            path.move(to: last)
            for step in steps {
                let next = CGPoint(x: step.to.0, y: step.to.1)
                if step.radius == 0 { path.addLine(to: next) } else {
                    let half = CGPoint(x: (last.x - next.x) / 2, y: (last.y - next.y) / 2), reach = half.x * half.x + half.y * half.y
                    let radius = max(step.radius, reach.squareRoot()), side = -((radius * radius - reach) / reach).squareRoot()
                    let centre = CGPoint(x: side * half.y + (last.x + next.x) / 2, y: -side * half.x + (last.y + next.y) / 2)
                    path.addArc(center: centre, radius: radius, startAngle: .radians(atan2(last.y - centre.y, last.x - centre.x)),
                                endAngle: .radians(atan2(next.y - centre.y, next.x - centre.x)), clockwise: true)
                }
                last = next
            }
            path.closeSubpath()
        }
    }
}
