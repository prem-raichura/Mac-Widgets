import MACWidgetsCards
import MACWidgetsCore
import Observation
import SwiftUI
import WidgetKit

/// Styles on the Widgets page that nobody has saved yet. It belongs to the model, so that it outlives the page while the
/// window is closed, and leaving can ask about it.
@MainActor @Observable
final class StudioDraft {
    private(set) var opened = StudioSettings()
    var settings = StudioSettings()
    var kind = StudioKind.goal1
    /// What somebody asked for last. A widget without that size shows its first.
    var size = WidgetFamily.systemMedium
    /// Photos that were chosen and are not in the app's folder yet.
    private(set) var imports: [UUID: Data] = [:]
    /// The open panel over the stage.
    var tool: StudioTool?
    /// The photo of the look, once it has been read.
    var photo: CGImage?
    var photoProblem: String?
    /// How much of the window's lower edge the tools take.
    var dockHeight = 0.0

    var isChanged: Bool { settings != opened }
    var family: WidgetFamily { kind.sizes.contains(size) ? size : kind.sizes[0] }

    var look: WidgetLook {
        get { settings.look(kind) }
        set { settings.setLook(newValue, for: kind) }
    }

    /// Whether `kind` looks or shows something else than on the desktop.
    func isChanged(_ kind: StudioKind) -> Bool { settings.look(kind) != opened.look(kind) || settings.pin(for: kind) != opened.pin(for: kind) }
    /// Whether going back would change more than the widget on the stage.
    var changesOthers: Bool { StudioKind.allCases.contains { $0 != kind && isChanged($0) } }

    /// Something was saved, here or elsewhere: a target, a deleted goal, the theme. What was changed here stays on top.
    func follow(_ saved: StudioSettings) {
        settings = saved.applying(settings, openedAs: opened)
        opened = saved
        imports = imports.filter { settings.photos.contains($0.key) }
    }

    func revert() {
        settings = opened
        imports = [:]
    }

    func choosePhoto() {
        FilePanel.open([.jpeg, .png, .heic]) { [self] url in
            do {
                take(photo: try BackgroundPhoto.prepare(url))
                photoProblem = nil
            } catch {
                photoProblem = "This photo cannot be opened. Choose a JPEG, PNG or HEIC file."
            }
        }
    }

    func take(photo bytes: Data) {
        let id = UUID()
        imports[id] = bytes
        // Together: a photo without its background is thrown away.
        var next = look
        next.photo = id
        next.background = .photo
        look = next
        imports = imports.filter { settings.photos.contains($0.key) }
    }
}
