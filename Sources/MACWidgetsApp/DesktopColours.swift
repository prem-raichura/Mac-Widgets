import AppKit
import MACWidgetsCore
import SwiftUI

/// Whether the Mac is dark, whatever the app itself was told to be.
@MainActor @Observable
final class MacColours {
    static let shared = MacColours()
    private(set) var isDark = MacColours.read()

    private init() {
        // Sent to all apps when somebody changes it, or at sunset.
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { MacColours.shared.isDark = MacColours.read() }
        }
    }

    private static func read() -> Bool { UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" }
}

/// For a preview of a widget: the colours of the desktop, where Light or Dark chosen in Settings changes nothing.
struct DesktopColours: ViewModifier {
    let model: AppModel
    @Environment(\.colorScheme) private var own

    static func scheme(_ chosen: AppearanceSettings.Scheme, own: ColorScheme, macIsDark: Bool) -> ColorScheme {
        chosen == .automatic ? own : macIsDark ? .dark : .light
    }

    /// The theme over the wallpaper looks as its picture on the Themes page: after the app's own setting. The Mac decides
    /// where that is Automatic.
    static func wallpaperHasDay(_ chosen: AppearanceSettings.Scheme, macIsDark: Bool) -> Bool {
        chosen == .automatic ? !macIsDark : chosen == .light
    }

    func body(content: Content) -> some View {
        content.environment(\.colorScheme, Self.scheme(model.data.appearance.scheme, own: own, macIsDark: MacColours.shared.isDark))
    }
}
