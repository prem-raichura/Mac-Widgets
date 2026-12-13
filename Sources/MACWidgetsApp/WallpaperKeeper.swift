import AppKit
import MACWidgetsCore
import Observation

/// Keeps the chosen picture as the wallpaper of every desktop, because macOS shows that wallpaper behind the clock of its
/// lock screen. macOS changes the wallpaper of the open desktop only, so each other one gets it when it is opened.
@MainActor @Observable
final class WallpaperKeeper {
    /// Why the wallpaper could not be changed, or nil.
    private(set) var problem: String?
    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let wallpaper: MacWallpaper
    @ObservationIgnored private let displays: @MainActor () -> [MacWallpaper.Display]
    @ObservationIgnored private let shown: @MainActor (Int) -> URL?
    @ObservationIgnored private let set: @MainActor (Int, URL) throws -> Void

    init(model: AppModel, wallpaper: MacWallpaper = MacWallpaper(), displays: @escaping @MainActor () -> [MacWallpaper.Display] = { MacWallpaper.displays },
         shown: @escaping @MainActor (Int) -> URL? = { NSWorkspace.shared.desktopImageURL(for: NSScreen.screens[$0]) },
         set: @escaping @MainActor (Int, URL) throws -> Void = { try NSWorkspace.shared.setDesktopImageURL($1, for: NSScreen.screens[$0], options: [:]) }) {
        self.model = model
        self.wallpaper = wallpaper
        self.displays = displays
        self.shown = shown
        self.set = set
    }

    func start() {
        follow()
        let workspace = NSWorkspace.shared.notificationCenter
        for (center, name) in [(workspace, NSWorkspace.activeSpaceDidChangeNotification), (workspace, NSWorkspace.didWakeNotification),
                               (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification)] {
            Task { [weak self] in
                for await _ in center.notifications(named: name).map({ _ in }) { self?.check() }
            }
        }
    }

    /// Again after every change of the picture.
    private func follow() {
        withObservationTracking {
            _ = (model.data.lockScreen.hasPicture, model.data.lockScreen.scene)
            check()
        } onChange: { [weak self] in
            Task { @MainActor in self?.follow() }
        }
    }

    func check() {
        let settings = model.data.lockScreen
        guard settings.hasPicture else {
            problem = nil
            return
        }
        let displays = displays()
        guard wallpaper.current(on: displays, shown: shown) != settings.scene else { return }
        do {
            try wallpaper.use(settings.scene, today: model.today, on: displays, set: set)
            problem = nil
        } catch {
            problem = error.localizedDescription
        }
    }
}
