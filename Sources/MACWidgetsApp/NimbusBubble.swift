import AppKit
import MACWidgetsCards
import MACWidgetsCore
import Observation
import SwiftUI

/// What Nimbus says, in a small window of its own that follows it (D-035).
@MainActor
final class NimbusBubble {
    private let model: AppModel
    private let state = BubbleState()
    private var panel: BubblePanel?
    private var shown: Notice?

    init(model: AppModel) { self.model = model }

    var isVisible: Bool { panel?.isVisible ?? false }
    /// Nimbus then waits for the click.
    var isHovered: Bool { shown != nil && state.isHovered }

    /// Called with every step of Nimbus. `body` and `screen` are in screen coordinates.
    func follow(_ body: CGRect, on screen: CGRect) {
        let notice = model.noticePlace == .nimbus ? model.notice : nil
        guard let notice else { return hide() }
        let panel = panel ?? BubblePanel()
        self.panel = panel
        if shown != notice {
            shown = notice
            state.leaves = false
            state.isHovered = false
            let view = NSHostingView(rootView: BubbleView(notice: notice, model: model, state: state).modifier(AppLook(model: model)))
            panel.contentView = view
            panel.setContentSize(view.fittingSize)
        }
        let edges = BubbleView.shadow
        let glass = CGSize(width: panel.frame.width - edges.leading - edges.trailing, height: panel.frame.height - edges.top - edges.bottom)
        let place = BubblePlace.make(size: glass, body: body, screen: screen)
        if state.tail != place.tail { state.tail = place.tail }
        if state.isAbove != place.isAbove { state.isAbove = place.isAbove }
        let origin = NSPoint(x: place.origin.x - edges.leading, y: place.origin.y - edges.bottom)
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hide() {
        guard shown != nil else { return }
        shown = nil
        state.leaves = true
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(MotionTiming.reducedFade))
            // It may have something new to say by now.
            guard let self, self.shown == nil else { return }
            self.panel?.orderOut(nil)
            self.panel?.contentView = nil
        }
    }
}

@MainActor @Observable
private final class BubbleState {
    var tail: CGFloat = 40
    var isAbove = true
    var leaves = false
    var isHovered = false
}

/// Never takes the keyboard from the app in use. The menu bar panel has the same notices for the keyboard.
private final class BubblePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        title = "Nimbus"
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = NSWindow.Level(NSWindow.Level.statusBar.rawValue + 1)   // Above Nimbus.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false
    }
}

private struct BubbleView: View {
    let notice: Notice
    let model: AppModel
    let state: BubbleState
    @State private var isHere = false
    @Environment(\.designAppearance) private var appearance
    @Environment(\.designTextSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let shadow = EdgeInsets(top: 20, leading: 26, bottom: 30, trailing: 26)
    nonisolated static let tail = 8.0
    static let padding = 14.0, widest = 260.0

    static let gap = 10.0

    private func length(_ text: String, _ token: TypeToken, _ weight: NSFont.Weight) -> Double {
        let size = token.size(textSize), font = NSFont.systemFont(ofSize: size, weight: weight)
        let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
        return (text as NSString).size(withAttributes: [.font: rounded]).width.rounded(.up) + 2
    }

    /// The words set the width, up to the widest bubble, with the button beside them when both fit. A hosting view alone would
    /// ask for one endless line.
    private var room: (width: Double, isOneLine: Bool) {
        let line = length(notice.text, .body, .regular), widest = Self.widest * textSize.rawValue - 2 * Self.padding
        let button = (notice.action.map { length($0.title, .chip, .semibold) + 24 } ?? 0) + (notice.stays ? 32 : 0)
        let both = line + (button > 0 ? Self.gap + button : 0)
        return both <= widest ? (max(both, 60), true) : (min(max(line, 90), widest), false)
    }

    var body: some View {
        let glass = GlassMaterial.resolve(.floating, in: appearance), solid = GlassMaterial.resolve(.solid, in: appearance)
        let shape = BubbleShape(tail: state.tail, isAbove: state.isAbove)
        let room = room, row = room.isOneLine ? AnyLayout(HStackLayout(spacing: Self.gap)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
        row {
            Text(notice.text).designType(.body).foregroundStyle(Color.token(.textPrimary, in: appearance)).fixedSize(horizontal: false, vertical: true)
            if notice.action != nil || notice.stays { NoticeButtons(notice: notice, model: model) }
        }
        .frame(width: room.width, alignment: .leading)
        .padding(Self.padding)
        .padding(.vertical, Self.tail)
        .background {
            // It moves with Nimbus, and a blur of what is behind would have to be made again at every step.
            shape.fill(Color(solid.top).opacity(0.94))
            shape.fill(LinearGradient(colors: [Color(glass.top), Color(glass.bottom)], startPoint: .top, endPoint: .bottom))
        }
        .overlay { shape.stroke(Color(glass.rim), lineWidth: glass.rimWidth) }
        .elevation(.e4)
        .padding(Self.shadow)
        // Out of Nimbus: from the tail (DESIGN/11).
        .scaleEffect(isHere || reduceMotion ? 1 : 0.6, anchor: UnitPoint(x: min(max((state.tail + Self.shadow.leading) / (room.width + 2 * Self.padding + 2 * Self.shadow.leading), 0), 1), y: state.isAbove ? 0.85 : 0.15))
        .opacity(isHere && !state.leaves ? 1 : 0)
        .animation(reduceMotion ? .easeOut(duration: MotionTiming.reducedFade) : .token(.pop, lowPower: appearance.lowPower), value: isHere)
        .animation(.easeOut(duration: MotionTiming.reducedFade), value: state.leaves)
        .onHover { state.isHovered = $0 }
        .modifier(EndsByItself(notice: notice, isHeld: state.isHovered, model: model))
        .onAppear {
            isHere = true
            AccessibilityNotification.Announcement(notice.text).post()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(model.data.pet.name) says")
    }
}

/// The action, and a way to send away what would stay.
struct NoticeButtons: View {
    let notice: Notice
    let model: AppModel

    var body: some View {
        HStack(spacing: 4) {
            if let action = notice.action { Button(action.title) { model.act(on: notice) }.crystalButton(.primary, small: true) }
            if notice.stays { CloseButton { model.endNotice(notice.id) } }
        }
        .fixedSize()
    }
}

/// Takes a quick notice away after its time. It stays while the pointer is on it, and starts again when that leaves.
struct EndsByItself: ViewModifier {
    let notice: Notice
    let isHeld: Bool
    let model: AppModel

    func body(content: Content) -> some View {
        content.task(id: isHeld) {
            // VoiceOver needs time to say the line and to find the button.
            let time = NSWorkspace.shared.isVoiceOverEnabled ? 20 : NoticeTiming.quickFeedback
            guard !notice.stays, !isHeld, (try? await Task.sleep(for: .seconds(time))) != nil else { return }
            model.endNotice(notice.id)
        }
    }
}

/// A rounded rectangle with a small tail at the bottom, or at the top when the bubble is below Nimbus.
struct BubbleShape: Shape {
    var tail: CGFloat
    var isAbove: Bool

    func path(in rect: CGRect) -> Path {
        let height = CGFloat(BubbleView.tail), glass = rect.insetBy(dx: 0, dy: height)
        let base = isAbove ? glass.maxY - 1 : glass.minY + 1, tip = isAbove ? rect.maxY : rect.minY, x = rect.minX + tail
        var point = Path()
        point.move(to: CGPoint(x: x - 9, y: base))
        point.addQuadCurve(to: CGPoint(x: x, y: tip), control: CGPoint(x: x - 2, y: base))
        point.addQuadCurve(to: CGPoint(x: x + 9, y: base), control: CGPoint(x: x + 2, y: base))
        point.closeSubpath()
        return Path(roundedRect: glass, cornerRadius: RadiusToken.tile.rawValue, style: .continuous).union(point)
    }
}
