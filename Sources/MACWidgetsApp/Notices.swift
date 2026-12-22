import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// One line about something that just happened (D-035). Until Nimbus can say it, it shows at the bottom of the window.
struct Notice: Identifiable, Equatable {
    let id = UUID()
    let text: String
    var canUndo = false

    /// A title short enough for one line.
    static func name(_ title: String) -> String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.count <= 40 ? title : title.prefix(39).trimmingCharacters(in: .whitespaces) + "…"
    }
}

/// Shows the notice over the window and takes it away again. Undo is also Command-Z while it shows.
struct NoticeHost: ViewModifier {
    let model: AppModel
    @State private var hovering = false
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// VoiceOver needs time to say the line and to find the button.
    private var time: Double { NSWorkspace.shared.isVoiceOverEnabled ? 20 : NoticeTiming.quickFeedback }

    func body(content: Content) -> some View {
        // A sheet has its buttons there. The notice comes back after it, with its whole time.
        let shown = model.isEditing ? nil : model.notice
        content.overlay(alignment: .bottom) {
            ZStack {
                if let notice = shown {
                    toast(notice)
                        .id(notice.id)
                        .onHover { hovering = $0 }
                        .task(id: hovering) {
                            // Stays while the pointer is on it, and starts again when it leaves.
                            guard !hovering, (try? await Task.sleep(for: .seconds(time))) != nil else { return }
                            model.endNotice(notice.id)
                        }
                        .transition(reduceMotion ? .opacity : .offset(y: 16).combined(with: .opacity))
                }
            }
            .padding(.bottom, 20)
            .animation(shown == nil && !reduceMotion ? .designExit : .token(.pop, lowPower: appearance.lowPower, reduceMotion: reduceMotion), value: shown)
            .onChange(of: model.notice) { hovering = false }
        }
    }

    @ViewBuilder private func toast(_ notice: Notice) -> some View {
        if notice.canUndo {
            Toast(notice.text, actionTitle: "Undo") { model.undoDelete() }
                .background {
                    Button("Undo") {
                        // While somebody types, Command-Z belongs to the text.
                        if let text = NSApp.keyWindow?.firstResponder as? NSTextView { text.undoManager?.undo() } else { model.undoDelete() }
                    }.keyboardShortcut("z", modifiers: .command).opacity(0)
                        .accessibilityHidden(true).focusable(false)
                }
        } else {
            Toast(notice.text)
        }
    }
}
