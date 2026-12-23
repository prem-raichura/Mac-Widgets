import MACWidgetsCore
import SwiftUI

// Things that float over a page: the glass sheet (D-018), the confirmation dialog and the toast (D-035).

public enum NoticeTiming {
    /// How long quick feedback ("Final report deleted. Undo") stays before it fades.
    public static let quickFeedback = 5.0
}

public extension View {
    /// A floating glass sheet over this view (D-018). Esc or a click outside closes it and runs `onCancel`, as its Cancel
    /// button would; `closesOutside` is false while a click outside would throw away what was typed. The keyboard then
    /// goes back to `returnFocus`, the button that opened it. Content with fields of its own takes the focus itself. What may
    /// be higher than a small window goes into a `SheetBody`.
    func glassSheet<Content: View>(isPresented: Binding<Bool>, title: String, returnFocus: FocusState<Bool>.Binding? = nil,
                                   takesFocus: Bool = true, closesOutside: Bool = true, onCancel: @escaping () -> Void = {},
                                   @ViewBuilder content: @escaping () -> Content) -> some View {
        modifier(GlassSheetModifier(isPresented: isPresented, title: title, returnFocus: returnFocus, takesFocus: takesFocus, closesOutside: closesOutside,
                                    onCancel: onCancel, sheetContent: content))
    }
}

private struct GlassSheetModifier<SheetContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let returnFocus: FocusState<Bool>.Binding?
    let takesFocus: Bool
    let closesOutside: Bool
    let onCancel: () -> Void
    let sheetContent: () -> SheetContent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.designAppearance) private var appearance
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        // While the sheet is open, everything behind it is out of reach for Tab, clicks and VoiceOver.
        content
            .disabled(isPresented)
            .environment(\.isBehindSheet, isPresented)   // Out of reach, but not pale.
            .onChange(of: isPresented) { _, isOpen in
                guard !isOpen, let returnFocus else { return }
                // Once what is behind the sheet can take the keyboard again.
                Task { returnFocus.wrappedValue = true }
            }
            .accessibilityHidden(isPresented)
            .overlay {
            ZStack {
                if isPresented {
                    Color.black.opacity(0.10)
                        .contentShape(Rectangle())
                        .onTapGesture { if closesOutside { cancel() } }
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    VStack(alignment: .leading, spacing: 16) {
                        Text(title).designType(.headline).foregroundStyle(Color.token(.textPrimary, dark: appearance.dark))
                            .accessibilityAddTraits(.isHeader)
                        sheetContent()
                    }
                    .padding(24)
                    .frame(minWidth: 420, maxWidth: 560)
                    .glass(.window, cornerRadius: RadiusToken.sheet.rawValue)
                    .elevation(.e3)
                    .padding(.vertical, 24)
                    .modifier(TakesFocus(isOn: takesFocus))
                    .focused($focused)
                    .focusEffectDisabled()
                    .onAppear { if takesFocus { focused = true } }
                    .onExitCommand { cancel() }
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .animation(isPresented ? .token(.pop, reduceMotion: reduceMotion)
                                   : (reduceMotion ? .linear(duration: MotionTiming.reducedFade) : .designExit), value: isPresented)
        }
    }

    private func cancel() {
        guard isPresented else { return }
        onCancel()
        isPresented = false
    }
}

/// What a sheet holds: it scrolls where the window is too low for it, and its buttons stay in sight below.
public struct SheetBody<Content: View, Foot: View>: View {
    private let content: Content, foot: Foot

    public init(@ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot = { EmptyView() }) {
        self.content = content(); self.foot = foot()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HugHeight {
                // The room around it is for the rings of what has the keyboard, which scrolling would cut off.
                ScrollView { content.frame(maxWidth: .infinity, alignment: .leading).padding(6) }.scrollBounceBehavior(.basedOnSize)
            }
            .padding(-6)
            foot
        }
    }
}

/// As high as its content, and never higher than the room there is. A `ScrollView` alone takes all of it.
public struct HugHeight: Layout {
    public init() {}

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let own = view.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? own.width, height: min(own.height, proposal.height ?? .infinity))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// `focusable(false)` would also keep the keyboard from everything inside.
private struct TakesFocus: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn { content.focusable() } else { content }
    }
}

/// The only kind of "Are you sure?" the app asks, for things that cannot be undone. Return and Esc both cancel, and the
/// keyboard starts on Cancel, so its sheet takes no focus itself.
public struct ConfirmationContent: View {
    let question: String
    let detail: String?
    let actionTitle: String
    let isDestructive: Bool
    let onConfirm: () -> Void
    let onCancel: () -> Void
    @Environment(\.designAppearance) private var appearance
    @FocusState private var onCancelButton: Bool

    /// `isDestructive` is false for something that only needs a yes, such as asking a website for more.
    public init(question: String, detail: String? = nil, actionTitle: String, isDestructive: Bool = true,
                onConfirm: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.question = question; self.detail = detail; self.actionTitle = actionTitle; self.isDestructive = isDestructive
        self.onConfirm = onConfirm; self.onCancel = onCancel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(question).foregroundStyle(Color.token(.textPrimary, dark: appearance.dark))
                if let detail { Text(detail).foregroundStyle(Color.token(.textSecondary, dark: appearance.dark)) }
            }
            .designType(.body)
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button("Cancel", action: onCancel)
                    .crystalButton(.secondary)
                    .keyboardShortcut(.defaultAction)
                    .focused($onCancelButton)
                // The action has no keyboard shortcut: it only happens on purpose.
                Button(actionTitle, action: onConfirm)
                    .crystalButton(isDestructive ? .destructive : .primary)
            }
        }
        .onAppear { onCancelButton = true }
        .onExitCommand(perform: onCancel)
        // Esc also without keyboard navigation, when no button can have the keyboard.
        .background { Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction).focusable(false).opacity(0).accessibilityHidden(true) }
    }
}

/// A crystal pill with one line and at most one action; the window's fallback when Nimbus cannot speak (D-035).
public struct Toast: View {
    let message: String
    let actionTitle: String?
    let action: (() -> Void)?
    /// Sends away a notice that would stay.
    let dismiss: (() -> Void)?
    @Environment(\.designAppearance) private var appearance

    public init(_ message: String, actionTitle: String? = nil, action: (() -> Void)? = nil, dismiss: (() -> Void)? = nil) {
        self.message = message; self.actionTitle = actionTitle; self.action = action; self.dismiss = dismiss
    }

    public var body: some View {
        HStack(spacing: 10) {
            Text(message).designType(.body).foregroundStyle(Color.token(.textPrimary, dark: appearance.dark)).lineLimit(1)
            if let actionTitle, let action {
                Button(actionTitle, action: action).crystalButton(.primary, small: true)
            }
            if let dismiss { CloseButton(action: dismiss) }
        }
        .padding(.leading, 16)
        .padding(.trailing, actionTitle == nil && dismiss == nil ? 16 : 8)
        .padding(.vertical, 8)
        .glass(.floating, cornerRadius: RadiusToken.pill.rawValue)
        .elevation(.e4)
        .accessibilityElement(children: .contain)
        // Notices are announced (D-041), like the prototype's role="status".
        .onAppear { AccessibilityNotification.Announcement(message).post() }
    }
}
