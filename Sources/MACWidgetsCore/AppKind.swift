/// Only this classification lasts until the next activation.
public enum AppKind: Sendable, CaseIterable {
    case code, terminal, browser, music, video, notes, design, finder, calendar, calls, presentation, other

    public static func classify(bundleID: String, category: String?) -> AppKind {
        switch category {
        case "public.app-category.developer-tools": return .code
        case "public.app-category.graphics-design": return .design
        case "public.app-category.music": return .music
        case "public.app-category.video": return .video
        default: break
        }
        // Broad categories such as productivity include both Notes and Keynote.
        switch bundleID.lowercased() {
        case "com.apple.dt.xcode", "com.microsoft.vscode": return .code
        case "com.apple.terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty": return .terminal
        case "com.apple.safari", "com.google.chrome", "org.mozilla.firefox", "com.microsoft.edgemac": return .browser
        case "com.apple.music", "com.spotify.client": return .music
        case "com.apple.tv", "com.apple.quicktimeplayerx", "org.videolan.vlc", "com.colliderli.iina": return .video
        case "com.apple.notes", "com.apple.textedit", "notion.id", "md.obsidian": return .notes
        case "com.figma.desktop", "com.bohemiancoding.sketch3", "com.adobe.photoshop": return .design
        case "com.apple.finder": return .finder
        case "com.apple.ical": return .calendar
        case "com.apple.facetime", "us.zoom.xos", "com.microsoft.teams2", "com.microsoft.teams": return .calls
        case "com.apple.iwork.keynote", "com.microsoft.powerpoint": return .presentation
        default: return .other
        }
    }

    public var quiet: Bool { self == .calls || self == .video }
}
