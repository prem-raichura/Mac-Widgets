import Foundation

/// The places in the window, in the order of the sidebar (D-017).
public enum AppPage: String, CaseIterable, Sendable {
    case today
    case dates, numbers, habits, milestones, focus
    case music, weather, moods, github
    case themes, widgets, lockScreen
    case nimbus
    case settings

    public var label: String {
        switch self {
        case .today: "Today"
        case .dates: "Dates"
        case .numbers: "Numbers"
        case .habits: "Habits"
        case .milestones: "Milestones"
        case .focus: "Focus"
        case .music: "Music"
        case .weather: "Weather"
        case .moods: "Moods"
        case .github: "GitHub"
        case .themes: "Themes"
        case .widgets: "Widgets"
        case .lockScreen: "Lock screen"
        case .nimbus: "Nimbus"
        case .settings: "Settings"
        }
    }

    /// The SF Symbol in the sidebar (D-016).
    public var symbol: String {
        switch self {
        case .today: "sun.horizon"
        case .dates: "calendar"
        case .numbers: "number"
        case .habits: "checkmark.circle"
        case .milestones: "flag"
        case .focus: "timer"
        case .music: "music.note"
        case .weather: "cloud.sun"
        case .moods: "face.smiling"
        case .github: "chevron.left.forwardslash.chevron.right"
        case .themes: "paintpalette"
        case .widgets: "square.grid.2x2"
        case .lockScreen: "lock"
        case .nimbus: "cloud"
        case .settings: "gearshape"
        }
    }

    /// The group in the sidebar. Today and Settings stand alone.
    public var pillar: Pillar? {
        switch self {
        case .today, .settings: nil
        case .dates, .numbers, .habits, .milestones, .focus: .progress
        case .music, .weather, .moods, .github: .live
        case .themes, .widgets, .lockScreen: .ambience
        case .nimbus: .companion
        }
    }

    public init(_ section: PlannerSection) {
        self = switch section {
        case .today: .today
        case .dates: .dates
        case .numbers: .numbers
        case .habits: .habits
        case .milestones: .milestones
        }
    }

    /// Where a page of the old Vibe area lives now. Its Now page became part of Today.
    public init(_ page: VibePage) {
        self = switch page {
        case .now: .today
        case .github: .github
        case .songs: .music
        case .weather: .weather
        case .focus: .focus
        case .pet: .nimbus
        case .moods: .moods
        case .lock: .lockScreen
        case .themes: .themes
        }
    }

    /// The planner list on this page, if it is one.
    public var section: PlannerSection? {
        switch self {
        case .today: .today
        case .dates: .dates
        case .numbers: .numbers
        case .habits: .habits
        case .milestones: .milestones
        default: nil
        }
    }

    private var place: Int { Self.allCases.firstIndex(of: self)! }

    /// Where `page` comes from when it replaces this one (D-037): one lower in the sidebar arrives from below.
    public func slide(to page: AppPage) -> PageSlide? {
        page == self ? nil : page.place > place ? .fromBelow : .fromAbove
    }

    /// The page `offset` places further down, stopping at both ends.
    public func stepped(by offset: Int) -> AppPage {
        Self.allCases[min(max(place + offset, 0), Self.allCases.count - 1)]
    }
}

public enum PageSlide: Sendable {
    case fromBelow, fromAbove

    /// How far a page moves in points while it arrives and leaves.
    public static let arriving = 28.0, leaving = 24.0
}

public enum Pillar: CaseIterable, Sendable {
    case progress, live, ambience, companion

    public var label: String {
        switch self {
        case .progress: "Progress"
        case .live: "Live"
        case .ambience: "Ambience"
        case .companion: "Companion"
        }
    }

    public var pages: [AppPage] { AppPage.allCases.filter { $0.pillar == self } }
}

public enum SidebarLayout {
    /// Below 900 pt only the icons stay, and at the largest text size already below 1000 pt (D-042).
    public static func isFolded(windowWidth: Double, textSize: TextSize) -> Bool {
        windowWidth < (textSize == .largest ? 1000 : 900)
    }

    public static func width(folded: Bool) -> Double { folded ? 60 : 200 }
}

extension DeepLink {
    /// The page this link opens. Nil for links that press a button, and for `open`, which keeps the page.
    public var page: AppPage? {
        switch self {
        case .show(let section): AppPage(section)
        case .vibe(let page): AppPage(page)
        case .studio: .widgets
        case .open, .markHabitDone, .song, .focus, .mood, .petFocus: nil
        }
    }
}
