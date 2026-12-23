import Foundation

/// The themes in the order of the filmstrip (D-023).
public enum ThemeShelf {
    public struct Group: Identifiable, Equatable, Sendable {
        public let title: String
        public let themes: [VibeTheme]
        public var id: String { title }
    }

    public static let groups = [
        Group(title: "Off", themes: [.none]),
        Group(title: "Seasons", themes: [.snow, .blossoms, .rain, .leaves]),
        Group(title: "Sky", themes: [.stars, .aurora, .sunset]),
        Group(title: "Festivals", themes: Festival.allCases.map(\.theme)),
        Group(title: "Retro", themes: [.vinyl, .cassette, .pixel]),
    ]

    public static let themes = groups.flatMap(\.themes)

    /// The picture `offset` places further along, stopping at both ends.
    public static func step(from theme: VibeTheme, by offset: Int) -> VibeTheme {
        guard let place = themes.firstIndex(of: theme) else { return themes[0] }
        return themes[min(max(place + offset, 0), themes.count - 1)]
    }
}

public extension VibeSettings {
    /// Whether a festival's picture shows on its days.
    func shows(_ festival: Festival) -> Bool { festivals && festivalChoices.contains(festival) }

    /// The first festival somebody wants does not bring all the others along.
    mutating func set(_ festival: Festival, shown: Bool) {
        if shown {
            if !festivals { festivalChoices = [] }
            festivals = true
            festivalChoices.insert(festival)
        } else {
            festivalChoices.remove(festival)
            if festivalChoices.isEmpty { setAllFestivals(false) }
        }
    }

    mutating func setAllFestivals(_ shown: Bool) {
        festivals = shown
        // Those that somebody chose come back with the switch.
        if festivalChoices.isEmpty { festivalChoices = Set(Festival.allCases) }
    }
}

public extension Festival {
    /// "Next: 27 October – 31 October 2027 · Five days", or "Now" while it lasts.
    func when(from today: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        guard let dates = Festival.next(self, from: today) else { return "\(days). Dates known to \(String(Festival.lastKnownYear))." }
        let style = Date.IntervalFormatStyle(date: .abbreviated, time: .omitted, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        let span = style.format(dates.lowerBound.startOfDay(calendar: calendar)..<dates.upperBound.startOfDay(calendar: calendar))
        return "\(dates.contains(today) ? "Now" : "Next"): \(span) · \(days)"
    }
}

/// What stands above and below the big preview.
public struct ThemeHeader: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
        case use, inUse
        /// A festival is never an everyday theme. It shows on its days.
        case showFestival(Festival), hideFestival(Festival)

        public var title: String {
            switch self {
            case .use: "Use"
            case .inUse: "In use"
            case .showFestival: "Show on its days"
            case .hideFestival: "Don’t show"
            }
        }

        /// The page's one leading button, except where it takes something away.
        public var leads: Bool { if case .hideFestival = self { false } else { true } }
    }

    public let title: String
    public let action: Action
    public let notes: [String]

    /// `rest` is why motion stands still, such as "on battery".
    public static func make(_ picked: VibeTheme, vibe: VibeSettings, today: Day, rest: String?, calendar: Calendar = .current, locale: Locale = .current) -> ThemeHeader {
        let action: Action = if let festival = picked.festival { vibe.shows(festival) ? .hideFestival(festival) : .showFestival(festival) }
            else { vibe.theme == picked ? .inUse : .use }
        let current = vibe.theme(on: today)
        var notes: [String] = []
        if let festival = picked.festival { notes.append(festival.when(from: today, calendar: calendar, locale: locale)) }
        if let festival = current.festival, picked.festival == nil {
            notes.append("\(festival.name) shows today." + (vibe.theme == .none ? "" : " Your theme comes back after it."))
        } else if vibe.theme == .automatic, picked.festival == nil {
            let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.wide)
            notes.append("Automatic follows the season\(vibe.festivals ? " and festivals" : ""). In \(today.startOfDay(calendar: calendar).formatted(style)) that is \(current.name).")
        }
        if picked != .none, let rest { notes.append("Motion is paused \(rest).") }
        return ThemeHeader(title: picked == .none ? "No theme" : picked.name, action: action, notes: notes)
    }
}
