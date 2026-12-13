import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// Makes a snow picture the wallpaper of the Mac, which is also what its lock screen shows. Only ever after a click,
/// because macOS cannot give an app every kind of wallpaper back.
@MainActor
struct MacWallpaper {
    enum Problem: LocalizedError {
        case notDrawn
        var errorDescription: String? { "The picture could not be drawn." }
    }

    let folder: URL

    init(folder: URL = Store.defaultDirectory.appending(path: "Wallpapers")) { self.folder = folder }

    /// A name for each size, because macOS keeps showing an old picture when only the file changes.
    func file(for scene: SnowScene, size: CGSize) -> URL {
        folder.appending(path: "\(scene.rawValue)-\(Int(size.width))x\(Int(size.height)).png")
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
    func draw(_ scene: SnowScene, size: CGSize, scale: Double, today: Day) throws -> URL {
        guard let data = Self.png(scene, size: size, scale: scale, today: today, hasFlakes: false) else { throw Problem.notDrawn }
        let file = file(for: scene, size: CGSize(width: size.width * scale, height: size.height * scale))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        return file
    }

    var current: SnowScene? { NSScreen.main.flatMap { scene(of: NSWorkspace.shared.desktopImageURL(for: $0)) } }

    func use(_ scene: SnowScene, today: Day) throws {
        for screen in NSScreen.screens {
            let file = try draw(scene, size: screen.frame.size, scale: screen.backingScaleFactor, today: today)
            try NSWorkspace.shared.setDesktopImageURL(file, for: screen, options: [:])
        }
    }
}
