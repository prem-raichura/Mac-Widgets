import CoreGraphics
import Foundation

/// The desktop as Nimbus reads it: the Displays, and the Windows and Widgets on them, front first.
/// Only rectangles and layers; never titles or pictures. Frames are in AppKit coordinates (origin at the bottom left of the main Display).
public struct DesktopScan: Equatable, Sendable {
    public struct Display: Equatable, Sendable {
        public var id: UInt32
        public var frame: CGRect
        /// Without the menu bar and the Dock.
        public var visible: CGRect
        /// The camera housing at the top, on Macs that have one.
        public var notch: CGRect?

        public init(id: UInt32, frame: CGRect, visible: CGRect, notch: CGRect?) {
            self.id = id; self.frame = frame; self.visible = visible; self.notch = notch
        }
    }

    public struct Window: Equatable, Sendable {
        public enum Kind: Equatable, Sendable { case app, widget }

        public var id: Int
        public var frame: CGRect
        public var kind: Kind
        /// 0 is the front.
        public var order: Int
        /// False for a minimized Window (or one on another Space): it still exists, but is not shown.
        public var onScreen: Bool

        public init(id: Int, frame: CGRect, kind: Kind, order: Int, onScreen: Bool) {
            self.id = id; self.frame = frame; self.kind = kind; self.order = order; self.onScreen = onScreen
        }
    }

    /// The layer macOS draws desktop Widgets on.
    public static let widgetLayer = -2147483601
    /// Smaller Windows (tooltips, bubbles, toolbars) are not furniture.
    public static let smallest: CGFloat = 60

    public var displays: [Display]
    public var windows: [Window]

    public init(displays: [Display], windows: [Window]) { self.displays = displays; self.windows = windows }

    /// The Windows and Widgets that are shown, front first.
    public var visible: [Window] { windows.filter(\.onScreen) }

    /// Reads the raw window list (all windows, front first, top-left coordinates).
    /// `own`: this app; `widgetHost`: the process that shows desktop Widgets; `ignored`: Stage Manager and the like;
    /// `running`: apps whose off-screen windows count as minimized.
    public static func read(_ info: [[String: Any]], displays: [Display], own: pid_t, widgetHost: pid_t?,
                            ignored: Set<pid_t>, running: Set<pid_t>) -> DesktopScan {
        let height = (displays.first { $0.frame.origin == .zero } ?? displays.first)?.frame.height ?? 0
        var windows: [Window] = []
        for entry in info {
            guard let id = entry[kCGWindowNumber as String] as? Int,
                  let pid = (entry[kCGWindowOwnerPID as String] as? Int).map(pid_t.init),
                  let layer = entry[kCGWindowLayer as String] as? Int,
                  let bounds = entry[kCGWindowBounds as String] as? [String: Double],
                  pid != own, !ignored.contains(pid) else { continue }
            let kind: Window.Kind
            if layer == 0 { kind = .app } else if layer == widgetLayer, pid == widgetHost { kind = .widget } else { continue }
            if let alpha = entry[kCGWindowAlpha as String] as? Double, alpha < 0.1 { continue }
            let width = bounds["Width"] ?? 0, tall = bounds["Height"] ?? 0
            guard width >= smallest, tall >= smallest else { continue }
            let onScreen = entry[kCGWindowIsOnscreen as String] as? Bool ?? false
            if !onScreen && !running.contains(pid) { continue }
            let frame = CGRect(x: bounds["X"] ?? 0, y: height - (bounds["Y"] ?? 0) - tall, width: width, height: tall)
            windows.append(Window(id: id, frame: frame, kind: kind, order: windows.count, onScreen: onScreen))
        }
        return DesktopScan(displays: displays, windows: windows)
    }
}
