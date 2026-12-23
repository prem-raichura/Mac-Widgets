import Foundation

/// What the Music page shows and says.
public struct MusicLines: Equatable, Sendable {
    /// Nil while there is a song.
    public private(set) var hero: LiveLine?
    public private(set) var note: LiveLine?
    public private(set) var title: String?
    public private(set) var artist: String?
    public private(set) var isPlaying = false
    /// False when the buttons would press nothing.
    public private(set) var canPlay = false
    /// "2:59". Nil for a stream.
    public private(set) var position: String?
    /// "4:50", or "Live".
    public private(set) var length: String?
    public private(set) var fraction: Double?
    public private(set) var spokenTime: String?

    public static func make(isOn: Bool, isUnavailable: Bool, isPlayerGone: Bool, song: Song?, at date: Date) -> MusicLines {
        var lines = MusicLines()
        guard isOn else {
            lines.hero = LiveLine("Music is off.", detail: "Shows what is playing in any app or browser tab. Titles stay on this Mac and are deleted when you turn this off.",
                                  action: .turnOnMusic)
            return lines
        }
        guard !isUnavailable else {
            lines.hero = LiveLine("MAC Widgets cannot see what is playing.", detail: "If this stays, quit the app and open it again, or install it again.",
                                  action: .tryMusic, isProblem: true)
            return lines
        }
        guard let song else {
            lines.hero = LiveLine("Nothing is playing. Play something in any app, and it shows here.")
            return lines
        }
        lines.title = shown(song.title) ?? "Untitled"
        lines.artist = song.artist.flatMap(shown)
        lines.isPlaying = song.isPlaying(at: date)
        lines.canPlay = !isPlayerGone
        if let duration = song.duration, duration > 0 {
            let position = song.position(at: date)
            lines.position = clock(position)
            lines.length = clock(duration)
            lines.fraction = min(1, max(0, position / duration))
        } else {
            lines.length = "Live"
        }
        lines.spokenTime = [lines.position, lines.length].compactMap { $0 }.joined(separator: " of ")
        if isPlayerGone {
            // The app only knows that nothing plays there any more. A closed tab, for example, leaves the browser open.
            lines.note = LiveLine(song.player.flatMap(shown).map { "Playback ended in \($0). Press play there to go on." }
                ?? "Playback ended. Press play in your player to go on.")
        }
        return lines
    }

    /// What it means that the song is on the lock screen, or why it cannot be there. Under the switch for it.
    public static func lockScreen(_ settings: LockScreenSettings, isFull: Bool) -> LiveLine? {
        guard settings.widgets.contains(.song) else {
            return isFull ? LiveLine("Your lock screen is full. Remove a widget there first.", action: .openLockScreen, isProblem: true) : nil
        }
        return settings.isOn ? LiveLine("Anybody near your Mac can read it on the lock screen and the screen saver.") : LiveLine("Lock screen widgets are off.", action: .openLockScreen)
    }

    /// "2:59", or "1:02:03" from an hour on. Whole seconds that have passed.
    public static func clock(_ seconds: Double) -> String {
        let longest = 359_999.0
        let whole = seconds.isNaN ? 0 : Int(min(longest, max(0, seconds)))
        let minutes = String(format: "%d:%02d", whole / 60 % 60, whole % 60)
        return whole < 3600 ? minutes : String(format: "%d:%02d:%02d", whole / 3600, whole / 60 % 60, whole % 60)
    }

    private static func shown(_ name: String) -> String? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}
