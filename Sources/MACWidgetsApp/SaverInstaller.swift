import Foundation

/// Puts the screen saver into the person's own folder, where macOS looks for it, and takes it away again.
struct SaverInstaller {
    enum State { case missing, installed, occupied }

    enum Problem: LocalizedError, Equatable {
        case incomplete, occupied
        var errorDescription: String? {
            switch self {
            case .incomplete: "This copy of the app has no screen saver. Install the app again."
            case .occupied: "Another screen saver in your Library has the same name. Rename or remove that one first."
            }
        }
    }

    static let identifier = "local.macwidgets.saver"
    private static let name = "MAC Widgets.saver"
    let source: URL?
    let folder: URL
    var target: URL { folder.appending(path: Self.name) }

    init(source: URL? = Bundle.main.builtInPlugInsURL?.appending(path: SaverInstaller.name),
         folder: URL = .libraryDirectory.appending(path: "Screen Savers")) {
        self.source = source
        self.folder = folder
    }

    /// Read from the disk each time. `Bundle` would remember the version from before an update.
    static func info(of saver: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: saver.appending(path: "Contents/Info.plist")) else { return nil }
        return try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }

    var state: State {
        guard FileManager.default.fileExists(atPath: target.path) else { return .missing }
        return Self.info(of: target)?["CFBundleIdentifier"] as? String == Self.identifier ? .installed : .occupied
    }

    /// Where macOS keeps the chosen wallpaper and screen saver. Read only: changing it by hand could lose a wallpaper.
    static let choices = URL.applicationSupportDirectory.appending(path: "com.apple.wallpaper/Store/Index.plist")

    /// Nil when this version of macOS keeps its choice somewhere else.
    static func isChosen(in file: URL = choices) -> Bool? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return [name, name.replacing(" ", with: "%20")].contains { data.range(of: Data($0.utf8)) != nil }
    }

    func install() throws {
        guard state != .occupied else { throw Problem.occupied }
        guard let source, Self.info(of: source) != nil else { throw Problem.incomplete }
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        // Copied in full first, so that macOS never finds half a saver.
        let stage = try manager.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
        defer { try? manager.removeItem(at: stage) }
        let copy = stage.appending(path: Self.name)
        try manager.copyItem(at: source, to: copy)
        if state == .installed {
            // In one step. When it fails, the old saver is still there.
            _ = try manager.replaceItemAt(target, withItemAt: copy)
        } else {
            try manager.moveItem(at: copy, to: target)
        }
    }

    /// Only for a saver that somebody has installed before.
    func update() throws {
        guard state == .installed, let source, let new = Self.info(of: source)?["CFBundleVersion"] as? String,
              new != Self.info(of: target)?["CFBundleVersion"] as? String else { return }
        try install()
    }

    func remove() throws {
        switch state {
        case .missing: return
        case .occupied: throw Problem.occupied
        case .installed: try FileManager.default.removeItem(at: target)
        }
    }
}
