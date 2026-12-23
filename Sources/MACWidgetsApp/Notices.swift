import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Shows a notice at the bottom of the window while Nimbus cannot say it. Undo is Command-Z in either case.
struct NoticeHost: ViewModifier {
    let model: AppModel
    @State private var hovering = false
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        // A sheet has its buttons there. The notice comes back after it, with its whole time.
        let shown = model.isEditing || model.noticePlace != .window ? nil : model.notice
        content.overlay(alignment: .bottom) {
            ZStack {
                if let notice = shown {
                    toast(notice)
                        .id(notice.id)
                        .onHover { hovering = $0 }
                        .modifier(EndsByItself(notice: notice, isHeld: hovering, model: model))
                        .transition(reduceMotion ? .opacity : .offset(y: 16).combined(with: .opacity))
                }
            }
            // On the Widgets page the tools are there.
            .padding(.bottom, model.page == .widgets ? max(20, model.style.dockHeight + 10) : 20)
            .animation(shown == nil && !reduceMotion ? .designExit : .token(.pop, lowPower: appearance.lowPower, reduceMotion: reduceMotion), value: shown)
            .onChange(of: model.notice) { hovering = false }
        }
        .background {
            if !model.isEditing, model.notice?.canUndo == true {
                Button("Undo") {
                    // While somebody types, Command-Z belongs to the text.
                    if let text = NSApp.keyWindow?.firstResponder as? NSTextView { text.undoManager?.undo() } else { model.undoDelete() }
                }
                .keyboardShortcut("z", modifiers: .command).opacity(0).accessibilityHidden(true).focusable(false)
            }
        }
    }

    private func toast(_ notice: Notice) -> some View {
        Toast(notice.text, actionTitle: notice.action?.title, action: notice.action.map { _ in { model.act(on: notice) } },
              dismiss: notice.stays ? { model.endNotice(notice.id) } : nil)
    }
}
