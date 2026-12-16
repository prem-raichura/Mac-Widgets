import AppKit
import ApplicationServices

/// What Nimbus may read through Accessibility: where things are, never what they say.
protocol AXReading {
    /// Whether macOS lets this app use Accessibility; with `prompt`, macOS asks the owner.
    func trusted(prompt: Bool) -> Bool
    /// Where the Dock's icons are, in screen coordinates (origin bottom left).
    func dockIconFrames() -> [CGRect]
    /// Where the text cursor is in the front app, in screen coordinates; nil when there is none.
    @MainActor func focusedCaretBounds() async -> CGRect?
}

/// "Let Nimbus see the Dock and text cursor". Off by default. macOS is asked for the permission only at the moment
/// the owner switches it on; while it is off, or not allowed, nothing is read.
@MainActor final class AccessibilitySwitch {
    private let reader: AXReading
    private var generation = 0

    var isOn: Bool {
        didSet {
            if isOn != oldValue { generation &+= 1 }
            if isOn && !oldValue { _ = reader.trusted(prompt: true) }
        }
    }

    init(reader: AXReading, isOn: Bool = false) {
        self.reader = reader
        self.isOn = isOn
    }

    func dockIcons() -> [CGRect] {
        guard isOn, reader.trusted(prompt: false) else { return [] }
        return reader.dockIconFrames()
    }

    func caret() async -> CGRect? {
        guard isOn, reader.trusted(prompt: false) else { return nil }
        let request = generation
        guard let rect = await reader.focusedCaretBounds(), isOn, request == generation, reader.trusted(prompt: false),
              !rect.isNull, !rect.isInfinite,
              rect.origin.x.isFinite, rect.origin.y.isFinite, rect.size.width.isFinite, rect.size.height.isFinite,
              rect.size.width >= 0, rect.size.height > 0 else { return nil }
        return rect
    }
}

/// The real reader. It asks only for roles, children, positions, sizes, the selected range and that range's bounds:
/// never a value, title or text.
struct SystemAXReader: AXReading {
    /// An Accessibility call that takes longer than this is given up; Nimbus never waits on another app.
    private static let patience: Float = 0.2
    private static let mostIcons = 64

    func trusted(prompt: Bool) -> Bool {
        // The value of kAXTrustedCheckOptionPrompt; the global itself is not safe to touch from Swift 6.
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": prompt] as CFDictionary)
    }

    func dockIconFrames() -> [CGRect] {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return [] }
        let app = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(app, Self.patience)
        var frames: [CGRect] = []
        for list in children(of: app) where role(of: list) == kAXListRole as String {
            for item in children(of: list) { if let frame = frame(of: item) { frames.append(Self.flipped(frame)) } }
        }
        // A Dock never has more; anything stranger is not trusted.
        return Array(frames.prefix(Self.mostIcons))
    }

    @MainActor func focusedCaretBounds() async -> CGRect? {
        guard let rect = await readBounds() else { return nil }
        return Self.flipped(rect)
    }

    /// All cross-process AX requests run off the animation thread. Only a rectangle crosses back.
    @concurrent private func readBounds() async -> CGRect? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, Self.patience)
        guard let focused = element(kAXFocusedUIElementAttribute, of: system) else { return nil }
        AXUIElementSetMessagingTimeout(focused, Self.patience)
        guard let range = value(kAXSelectedTextRangeAttribute, of: focused), AXValueGetType(range) == .cfRange else { return nil }
        var bounds: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(focused, kAXBoundsForRangeParameterizedAttribute as CFString, range, &bounds) == .success,
              let value = bounds, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(value as! AXValue, .cgRect, &rect), rect.width >= 0, rect.height > 0 else { return nil }
        return rect
    }

    // MARK: Reading

    /// Another app answers these: every answer's type is checked before it is used.
    private func raw(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func element(_ name: String, of parent: AXUIElement) -> AXUIElement? {
        guard let found = raw(name, of: parent), CFGetTypeID(found) == AXUIElementGetTypeID() else { return nil }
        return (found as! AXUIElement)
    }

    private func value(_ name: String, of element: AXUIElement) -> AXValue? {
        guard let found = raw(name, of: element), CFGetTypeID(found) == AXValueGetTypeID() else { return nil }
        return (found as! AXValue)
    }

    private func children(of element: AXUIElement) -> [AXUIElement] {
        guard let found = raw(kAXChildrenAttribute, of: element), CFGetTypeID(found) == CFArrayGetTypeID() else { return [] }
        return ((found as! CFArray) as [AnyObject]).prefix(Self.mostIcons * 2).compactMap {
            CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil
        }
    }

    private func role(of element: AXUIElement) -> String? {
        guard let found = raw(kAXRoleAttribute, of: element), CFGetTypeID(found) == CFStringGetTypeID() else { return nil }
        return (found as! CFString) as String
    }

    private func frame(of element: AXUIElement) -> CGRect? {
        guard let position = value(kAXPositionAttribute, of: element), AXValueGetType(position) == .cgPoint,
              let size = value(kAXSizeAttribute, of: element), AXValueGetType(size) == .cgSize else { return nil }
        var origin = CGPoint.zero, extent = CGSize.zero
        guard AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(size, .cgSize, &extent), extent.width > 0, extent.height > 0 else { return nil }
        return CGRect(origin: origin, size: extent)
    }

    /// Accessibility measures from the top of the main display; the rest of the app from its bottom.
    private static func flipped(_ rect: CGRect) -> CGRect {
        let height = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }
}
