import AppKit
import MACWidgetsCore
import Observation

/// Keeps the chosen picture as the wallpaper of every desktop, because macOS shows that wallpaper behind the clock of its
/// lock screen. macOS changes the wallpaper of the open desktop only, so each other one gets it when it is opened.
@MainActor @Observable
final class WallpaperKeeper {
    /// Why the wallpaper could not be changed, or nil.
    private(set) var problem: String?
    /// Goes up with every new wallpaper, so that the page can show it.
    private(set) var changes = 0
    /// The last try on this desktop. Drawing the picture takes time, so other changes of the app do not repeat it.
    @ObservationIgnored private var lastTry: [String]?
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
                for await _ in center.notifications(named: name).map({ _ in }) { self?.newDesktop() }
            }
        }
    }

    /// Again after every change of the picture.
    private func follow() {
        withObservationTracking {
            _ = (model.data.lockScreen.isOn, model.data.lockScreen.hasPicture, model.data.lockScreen.scene)
            check()
        } onChange: { [weak self] in
            Task { @MainActor in self?.follow() }
        }
    }

    /// Another desktop, or a display that woke up or changed: worth a new try.
    func newDesktop() {
        lastTry = nil
        check()
    }

    func check() {
        let settings = model.data.lockScreen
        guard settings.isOn, settings.hasPicture else {
            problem = nil
            lastTry = nil
            return
        }
        let displays = displays()
        guard wallpaper.current(on: displays, shown: shown) != settings.scene else { return }
        let situation = [settings.scene.rawValue] + displays.map { "\($0.size)@\($0.scale)" }
        guard situation != lastTry else { return }
        lastTry = situation
        do {
            try wallpaper.use(settings.scene, today: model.today, on: displays, set: set)
            problem = nil
            changes += 1
        } catch {
            problem = error is MacWallpaper.Problem ? error.localizedDescription : "Your wallpaper could not be changed. \(error.localizedDescription)"
        }
    }
}
