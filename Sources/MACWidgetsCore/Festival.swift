import Foundation

/// A festival theme shown on its days, only when the owner switches festivals on. The saved theme is never changed,
/// so the owner's own theme comes back the day after.
public enum Festival: String, Codable, CaseIterable, Identifiable, Sendable {
    case christmas, newYear, diwali, holi, ganeshChaturthi, navratri, rakshaBandhan

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .christmas: "Christmas"
        case .newYear: "New Year"
        case .diwali: "Diwali"
        case .holi: "Holi"
        case .ganeshChaturthi: "Ganesh Chaturthi"
        case .navratri: "Navratri"
        case .rakshaBandhan: "Raksha Bandhan"
        }
    }

    /// The days, in words, for the Themes page.
    public var days: String {
        switch self {
        case .christmas: "24 to 26 December"
        case .newYear: "31 December and 1 January"
        case .diwali: "Five days, Dhanteras to Bhai Dooj"
        case .holi: "Holika Dahan and Holi"
        case .ganeshChaturthi: "Eleven days, to Anant Chaturdashi"
        case .navratri: "Nine nights and Dussehra"
        case .rakshaBandhan: "One day"
        }
    }

    public var theme: VibeTheme { VibeTheme(rawValue: rawValue)! }

    /// What is shown on a festival day: the festival and, for Navratri, the night (1–9, Dussehra 10).
    public struct Today: Equatable, Sendable {
        public let festival: Festival
        public let night: Int?
    }

    /// The moving festivals are known to this year (the table below).
    public static let lastKnownYear = 2035

    /// The festival on `day`, if any.
    public static func on(_ day: Day) -> Today? {
        if day.month == 12 && (24...26).contains(day.day) { return Today(festival: .christmas, night: nil) }
        if (day.month == 12 && day.day == 31) || (day.month == 1 && day.day == 1) { return Today(festival: .newYear, night: nil) }
        guard let year = table[day.year] else { return nil }
        func within(_ from: Day, _ to: Day) -> Bool { from <= day && day <= to }
        if within(year.diwali.adding(-2), year.diwali.adding(2)) { return Today(festival: .diwali, night: nil) }
        if within(year.holi.adding(-1), year.holi) { return Today(festival: .holi, night: nil) }
        if within(year.ganesh, year.anant) { return Today(festival: .ganeshChaturthi, night: nil) }
        if within(year.navratri, year.dussehra) {
            let night = day == year.dussehra ? 10 : min(9, year.navratri.days(to: day) + 1)
            return Today(festival: .navratri, night: night)
        }
        if day == year.raksha { return Today(festival: .rakshaBandhan, night: nil) }
        return nil
    }

    /// The days of `festival` now, or the next time it comes within a year; nil when it is not in the table.
    public static func next(_ festival: Festival, from day: Day) -> ClosedRange<Day>? {
        var start = day
        if on(day)?.festival == festival {
            while on(start.adding(-1))?.festival == festival { start = start.adding(-1) }
        } else {
            guard let found = (1...400).lazy.map({ day.adding($0) }).first(where: { on($0)?.festival == festival }) else { return nil }
            start = found
        }
        var end = start
        while on(end.adding(1))?.festival == festival { end = end.adding(1) }
        return start...end
    }

    /// A real day of `festival` to show in a Preview: the first of its next days, or of its last known ones.
    public static func previewDay(_ festival: Festival, from day: Day) -> Day {
        if let days = next(festival, from: day) { return days.lowerBound }
        return next(festival, from: Day(year: lastKnownYear, month: 1, day: 1))!.lowerBound
    }

    /// A colour for each night of Navratri (red, green, blue, 0…1), and gold for Dussehra.
    public static func navratriColour(night: Int) -> [Double] {
        let colours: [[Double]] = [[1, 0.55, 0.1], [0.97, 0.95, 0.9], [0.86, 0.13, 0.18], [0.18, 0.32, 0.85], [1, 0.84, 0.16],
                                   [0.16, 0.66, 0.32], [0.58, 0.6, 0.64], [0.55, 0.26, 0.78], [0.05, 0.6, 0.58]]
        return (1...9).contains(night) ? colours[night - 1] : [1, 0.78, 0.3]
    }

    struct Year {
        let holi, raksha, ganesh, anant, navratri, dussehra, diwali: Day
    }

    /// New Delhi dates: Holi (Rangwali, Holika Dahan the evening before), Raksha Bandhan, Ganesh Chaturthi to Anant
    /// Chaturdashi, Sharad Navratri to Dussehra, and Diwali (Lakshmi Puja). Computed from the panchang rules and checked
    /// against Drik Panchang, calendar.kreotek.com, qppstudio.net and timeanddate.com.
    static let table: [Int: Year] = {
        let rows: [(Int, [String])] = [
            (2026, ["03-04", "08-28", "09-14", "09-25", "10-11", "10-20", "11-08"]),
            (2027, ["03-22", "08-17", "09-04", "09-14", "09-30", "10-09", "10-29"]),
            (2028, ["03-11", "08-05", "08-23", "09-02", "09-19", "09-27", "10-17"]),
            (2029, ["03-01", "08-23", "09-11", "09-21", "10-08", "10-16", "11-05"]),
            (2030, ["03-20", "08-13", "09-01", "09-10", "09-28", "10-06", "10-26"]),
            (2031, ["03-09", "08-02", "09-20", "09-29", "10-17", "10-25", "11-14"]),
            (2032, ["03-27", "08-20", "09-08", "09-18", "10-05", "10-14", "11-02"]),
            (2033, ["03-16", "08-10", "08-28", "09-08", "09-24", "10-03", "10-22"]),
            (2034, ["03-05", "08-29", "09-16", "09-27", "10-13", "10-22", "11-10"]),
            (2035, ["03-24", "08-18", "09-05", "09-16", "10-02", "10-11", "10-30"]),
        ]
        var out: [Int: Year] = [:]
        for (year, dates) in rows {
            let d = dates.map { text -> Day in
                let parts = text.split(separator: "-").compactMap { Int($0) }
                return Day(year: year, month: parts[0], day: parts[1])
            }
            out[year] = Year(holi: d[0], raksha: d[1], ganesh: d[2], anant: d[3], navratri: d[4], dussehra: d[5], diwali: d[6])
        }
        return out
    }()
}
