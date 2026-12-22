import AppKit
import UniformTypeIdentifiers

/// Choosing files in a sheet of the window. A panel that runs on its own holds the whole app until it closes, and opened
/// inside a click it may never show.
@MainActor
enum FilePanel {
    static func open(_ types: [UTType], then use: @escaping (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        show(panel, then: use)
    }

    static func save(as name: String, _ types: [UTType], then use: @escaping (URL) -> Void) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = types
        panel.nameFieldStringValue = name
        show(panel, then: use)
    }

    private static func show(_ panel: NSSavePanel, then use: @escaping (URL) -> Void) {
        let done: (NSApplication.ModalResponse) -> Void = { answer in if answer == .OK, let url = panel.url { use(url) } }
        if let window = NSApp.keyWindow ?? NSApp.mainWindow { panel.beginSheetModal(for: window, completionHandler: done) } else { panel.begin(completionHandler: done) }
    }
}
