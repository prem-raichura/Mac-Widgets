import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Makes a snow picture the wallpaper of the Mac, which is also what its lock screen shows. Only after the person chose
/// it, because macOS cannot give an app every kind of wallpaper back.
@MainActor
struct MacWallpaper {
    enum Problem: LocalizedError, Equatable {
        case notDrawn, partly
        var errorDescription: String? {
            switch self {
            case .notDrawn: "The picture could not be drawn. Your wallpaper was not changed. Choose another picture."
            case .partly: "Only some of your displays have the new wallpaper. Choose another picture, then this one again."
            }
        }
    }

    struct Display {
        let size: CGSize
        let scale: Double
        fileprivate var pixels: CGSize { CGSize(width: size.width * scale, height: size.height * scale) }
    }

    let folder: URL

    init(folder: URL = Store.defaultDirectory.appending(path: "Wallpapers")) { self.folder = folder }

    /// A name for each size and for these colours (the third set), because macOS keeps showing an old picture when only
    /// the file changes. A file that is there is not drawn again, so the number goes up whenever the art changes.
    func file(for scene: SnowScene, size: CGSize) -> URL {
        folder.appending(path: "\(scene.rawValue)-3-\(Int(size.width))x\(Int(size.height)).png")
    }

    /// Nil for any other wallpaper.
    func scene(of file: URL?) -> SnowScene? {
        guard let file, file.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path else { return nil }
        return file.lastPathComponent.split(separator: "-").first.flatMap { SnowScene(rawValue: String($0)) }
    }

    static func png(_ scene: SnowScene, size: CGSize, scale: Double, today: Day, hasFlakes: Bool) -> Data? {
        let art = ThemeArt(.snow, scene: scene, day: today, showsFlakes: hasFlakes).frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: art)
        renderer.scale = scale
        return renderer.cgImage.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
    }

    /// Without flakes at rest, because real ones can fall in front of it.
    func draw(_ scene: SnowScene, on display: Display, today: Day) throws -> URL {
        let file = file(for: scene, size: display.pixels)
        // Every desktop asks for itself, and there can be many.
        if let size = try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int, size > 0 { return file }
        guard let data = Self.png(scene, size: display.size, scale: display.scale, today: today, hasFlakes: false) else { throw Problem.notDrawn }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        return file
    }

    /// The picture that every display shows in its own size, or nil.
    func current(on displays: [Display], shown: (Int) -> URL?) -> SnowScene? {
        let scenes = displays.enumerated().map { index, display in
            shown(index).flatMap { file in scene(of: file).flatMap { file.lastPathComponent == self.file(for: $0, size: display.pixels).lastPathComponent ? $0 : nil } }
        }
        guard let first = scenes.first, let scene = first, scenes.allSatisfy({ $0 == scene }) else { return nil }
        return scene
    }

    func use(_ scene: SnowScene, today: Day, on displays: [Display], set: (Int, URL) throws -> Void) throws {
        // All pictures first. Until they are saved, no wallpaper is touched.
        let files = try displays.map { try draw(scene, on: $0, today: today) }
        for (index, file) in files.enumerated() {
            do { try set(index, file) } catch { throw index == 0 ? error : Problem.partly }
        }
    }

    // MARK: This Mac

    static var displays: [Display] { NSScreen.screens.map { Display(size: $0.frame.size, scale: $0.backingScaleFactor) } }

    var current: SnowScene? {
        let screens = NSScreen.screens
        return current(on: Self.displays) { NSWorkspace.shared.desktopImageURL(for: screens[$0]) }
    }

    func use(_ scene: SnowScene, today: Day) throws {
        let screens = NSScreen.screens
        try use(scene, today: today, on: Self.displays) { try NSWorkspace.shared.setDesktopImageURL($1, for: screens[$0], options: [:]) }
    }
}
