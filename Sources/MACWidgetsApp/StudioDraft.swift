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
    var kind = StudioKind.heatmap
    /// What somebody asked for last. A widget without that size shows its first.
    var size = WidgetFamily.systemMedium
    /// Photos that were chosen and are not in the app's folder yet.
    private(set) var imports: [UUID: Data] = [:]

    var isChanged: Bool { settings != opened }
    var family: WidgetFamily { kind.sizes.contains(size) ? size : kind.sizes[0] }

    var look: WidgetLook {
        get { settings.look(kind) }
        set { settings.setLook(newValue, for: kind) }
    }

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

    func take(photo bytes: Data) {
        let id = UUID()
        imports[id] = bytes
        look.photo = id
        look.background = .photo
        imports = imports.filter { settings.photos.contains($0.key) }
    }
}
