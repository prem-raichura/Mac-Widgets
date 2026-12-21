import CoreText
import Foundation

/// Fonts that ship inside the app, the widget and the screen saver, in each one's Resources/Fonts folder.
public enum CardFonts {
    /// Caveat, a handwriting face by the Caveat Project Authors under the SIL Open Font License 1.1.
    public static let caveat = "Caveat"

    /// Once per process, from the bundle this code runs in: the app, the widget or the screen saver.
    private static let registered: Void = register(fontsIn: Bundle(for: Marker.self).resourceURL?.appending(path: "Fonts"))

    static func ensureRegistered() { registered }

    /// Makes every .ttf in the folder usable by name in this process. A missing folder changes nothing.
    public static func register(fontsIn folder: URL?) {
        guard let folder, let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        for font in files where font.pathExtension == "ttf" {
            // A second registration of the same file fails harmlessly.
            CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
        }
    }
}

private final class Marker {}
