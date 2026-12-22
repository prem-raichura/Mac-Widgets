import Foundation

/// How the app itself looks (D-028, D-041). The widgets have their own styles.
public struct AppearanceSettings: Codable, Equatable, Sendable {
    public enum Scheme: String, Codable, CaseIterable, Sendable {
        case automatic, light, dark

        public var name: String { rawValue.capitalized }
    }

    public var scheme = Scheme.automatic
    public var textSize = TextSize.standard
    public var highContrastGlass = false

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        scheme = values.value(.scheme, or: .automatic)
        textSize = values.value(.textSize, or: .standard)
        highContrastGlass = values.value(.highContrastGlass, or: false)
    }
}

/// What the tiles of the menu bar panel are about (D-027). The rest is in the app.
public struct MenuTiles: Equatable, Sendable {
    public static let most = 6
    /// Numbers keep this much room next to many habits.
    static let numbers = 2

    public let habits: [Habit]
    public let numberGoals: [NumberGoal]

    public init(_ data: AppData) {
        let numbers = min(data.numberGoals.count, max(Self.numbers, Self.most - data.habits.count))
        habits = Array(data.habits.prefix(Self.most - numbers))
        numberGoals = Array(data.numberGoals.prefix(numbers))
    }

    /// "GATE in 47 days", or the date when there is nothing to count down to.
    public static func status(_ data: AppData, on today: Day, calendar: Calendar = .current, locale: Locale = .current) -> String {
        guard let goal = data.mainGoal else {
            return today.startOfDay(calendar: calendar).formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.wide).day().month(.wide))
        }
        let name = Notice.name(goal.title)
        return switch goal.status(on: today) {
        case .upcoming(let days): "\(name) in \(days) \(days == 1 ? "day" : "days")"
        case .today: "\(name) is today"
        case .past(let days): "\(name) was \(days) \(days == 1 ? "day" : "days") ago"
        }
    }

    /// The place an arrow key leads to in rows of two. A wide tile is a row of its own at the end.
    public static func move(from place: Int, by step: (column: Int, row: Int), count: Int, endsWide: Bool) -> Int {
        guard count > 0 else { return 0 }
        let small = endsWide ? count - 1 : count, isWide = endsWide && place == count - 1
        if step.column != 0 {
            let next = place + step.column
            return !isWide && (0..<small).contains(next) && next / 2 == place / 2 ? next : place
        }
        if isWide { return step.row < 0 && small > 0 ? (small - 1) / 2 * 2 : place }
        let next = place + 2 * step.row
        if next < 0 { return place }
        if next < small { return next }
        // Below a gap in the last row: its only tile, else the wide one.
        if next / 2 == (small - 1) / 2 { return small - 1 }
        return endsWide ? count - 1 : place
    }
}

public extension ThemeShelf {
    /// What a click on the theme tile goes through. Automatic is part of it, so that a slip can be taken back.
    static let cycle: [VibeTheme] = [.automatic] + themes.filter { $0 != .none && $0.festival == nil } + [.none]

    static func next(after theme: VibeTheme) -> VibeTheme {
        cycle.firstIndex(of: theme).map { cycle[($0 + 1) % cycle.count] } ?? .automatic
    }
}
