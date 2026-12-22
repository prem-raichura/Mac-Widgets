import Foundation

extension Day {
    /// A date as people type it: "7 Feb", "Feb 7, 2028", "7/2/2027", "tomorrow". Without a year it is the next such day,
    /// or with `past` the last one. Nil for anything that is not a real date.
    public init?(typed text: String, today: Day, past: Bool = false, locale: Locale = .current) {
        let input = Self.plain(text)
        switch input {
        case "today": self = today; return
        case "tomorrow": self = today.adding(1); return
        case "yesterday": self = today.adding(-1); return
        default: break
        }
        guard let (day, month, year) = Self.numbers(in: input, locale: locale) ?? Self.words(in: input, locale: locale) else { return nil }
        if let year {
            guard let found = Self.real(year, month, day) else { return nil }
            self = found
            return
        }
        // Up to eight years away, because of 29 February.
        let years = (0...8).map { past ? today.year - $0 : today.year + $0 }
        guard let found = years.lazy.compactMap({ Self.real($0, month, day) }).first(where: { past ? $0 <= today : $0 >= today }) else { return nil }
        self = found
    }

    /// "Sun, 7 Feb", with the year when the day is not within about a year.
    public func short(today: Day, locale: Locale = .current) -> String {
        text(withYear: abs(today.days(to: self)) > 330, locale: locale)
    }

    /// Text for a date field that `init(typed:)` reads back as this very day.
    public func typedText(today: Day, past: Bool, locale: Locale = .current) -> String {
        [short(today: today, locale: locale), text(withYear: true, locale: locale)]
            .first { Day(typed: $0, today: today, past: past, locale: locale) == self } ?? description
    }

    private func text(withYear: Bool, locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).weekday(.abbreviated).day().month(.abbreviated)
        return startOfDay(calendar: calendar).formatted(withYear ? style.year() : style)
    }

    // MARK: Reading

    /// Lower case, without accents and commas, and with the digits of every script as 0 to 9.
    private static func plain(_ text: String) -> String {
        // Only digits: the Chinese signs for numbers are part of the names of months.
        String(text.map { sign in
            guard sign.unicodeScalars.count == 1, sign.unicodeScalars.first?.properties.generalCategory == .decimalNumber, let value = sign.wholeNumberValue else { return sign }
            return Character("\(value)")
        })
        .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacing(#/[,،]/#, with: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func real(_ year: Int, _ month: Int, _ day: Int) -> Day? {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
        return Day(String(format: "%04d-%02d-%02d", year, month, day))
    }

    /// "2027-02-07", "7/2/2027", "7.2.27", "7/2", in the order of the Mac's region.
    private static func numbers(in text: String, locale: Locale) -> (day: Int, month: Int, year: Int?)? {
        if let iso = text.wholeMatch(of: #/(\d{4})-(\d{1,2})-(\d{1,2})/#) {
            guard let day = Int(iso.3), let month = Int(iso.2), let year = Int(iso.1) else { return nil }
            return (day, month, year)
        }
        guard let match = text.wholeMatch(of: #/(\d{1,2})[\/.\-](\d{1,2})(?:[\/.\-](\d{4}|\d{2}))?\.?/#), let first = Int(match.1), let second = Int(match.2) else { return nil }
        let year = match.3.flatMap { Int($0) }.map { $0 < 100 ? 2000 + $0 : $0 }
        let pattern = DateFormatter.dateFormat(fromTemplate: "dMy", options: 0, locale: locale) ?? "d/M/y"
        let dayFirst = (pattern.firstIndex(of: "d") ?? pattern.startIndex) < (pattern.firstIndex(of: "M") ?? pattern.endIndex)
        return dayFirst ? (first, second, year) : (second, first, year)
    }

    /// A month's name with a day and maybe a year of four digits. The name of a weekday is allowed and ignored.
    private static func words(in text: String, locale: Locale) -> (day: Int, month: Int, year: Int?)? {
        func names(_ lists: [[String]]) -> [[String]] { lists.map { $0.map { plain($0).replacing(".", with: "") } } }
        var months: [[String]] = [], weekdays: Set<String> = []
        for name in [locale, Locale(identifier: "en_US")] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = name
            months += names([calendar.shortMonthSymbols, calendar.monthSymbols, calendar.shortStandaloneMonthSymbols, calendar.standaloneMonthSymbols])
            weekdays.formUnion(names([calendar.shortWeekdaySymbols, calendar.weekdaySymbols, calendar.shortStandaloneWeekdaySymbols, calendar.standaloneWeekdaySymbols]).joined())
        }
        /// The exact name, or like "Sept" at least three letters that only one name begins with.
        func number(ofMonth token: String) -> Int? {
            if let index = months.lazy.compactMap({ $0.firstIndex(of: token) }).first { return index + 1 }
            guard token.count >= 3 else { return nil }
            return months.lazy.compactMap { names in
                let fitting = names.indices.filter { names[$0].hasPrefix(token) }
                return fitting.count == 1 ? fitting[0] + 1 : nil
            }.first
        }
        var month: Int?, values: [String] = []
        for token in text.split(separator: " ").map({ String($0).replacing(".", with: "") }) where !token.isEmpty && !weekdays.contains(token) {
            if token.allSatisfy(\.isNumber) {
                values.append(token)
            } else if month == nil, let found = number(ofMonth: token) {
                month = found
            } else {
                return nil
            }
        }
        guard let month, (1...2).contains(values.count), values[0].count <= 2, let day = Int(values[0]) else { return nil }
        guard values.count == 2 else { return (day, month, nil) }
        guard values[1].count == 4, let year = Int(values[1]) else { return nil }
        return (day, month, year)
    }
}
