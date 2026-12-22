import Foundation

/// How a day felt. Each level has a name and a weather symbol, so that colour is never the only sign.
public enum MoodLevel: Int, Codable, CaseIterable, Comparable, Identifiable, Sendable {
    case awful = 1, bad, okay, good, great

    public var id: Int { rawValue }
    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    public var name: String {
        switch self {
        case .awful: "Awful"
        case .bad: "Bad"
        case .okay: "Okay"
        case .good: "Good"
        case .great: "Great"
        }
    }

    public var symbol: String {
        switch self {
        case .awful: "cloud.bolt.rain.fill"
        case .bad: "cloud.rain.fill"
        case .okay: "cloud.fill"
        case .good: "cloud.sun.fill"
        case .great: "sun.max.fill"
        }
    }

    /// Two arms around a grey middle, checked with the dataviz validator for light and dark surfaces.
    public func hex(dark: Bool) -> UInt32 {
        switch self {
        case .awful: dark ? 0xA3C4FF : 0x1F4E9E
        case .bad: dark ? 0x3B6AD8 : 0x4A84E8
        case .okay: dark ? 0x6F6F6F : 0xA6A6A6
        case .good: dark ? 0xB5822F : 0xF09D1E
        case .great: dark ? 0xFFB347 : 0xC25E08
        }
    }

    /// For a number on its colour: black or white, whichever is easier to read.
    public func ink(dark: Bool) -> RGBA {
        let ground = RGBA(hex: hex(dark: dark)), black = RGBA(hex: 0), white = RGBA(hex: 0xFFFFFF)
        return RGBA.contrast(white, ground) >= RGBA.contrast(black, ground) ? white : black
    }
}

extension Day {
    /// 0 for a month that does not exist.
    public static func dayCount(year: Int, month: Int) -> Int {
        return (28...31).last { Day(String(format: "%04d-%02d-%02d", year, month, $0)) != nil } ?? 0
    }
}

extension AppData {
    public func mood(on day: Day) -> MoodLevel? { moodLog[day.description].flatMap(MoodLevel.init) }

    /// Nil removes it. A day that has not come yet keeps nothing.
    public mutating func setMood(_ mood: MoodLevel?, on day: Day, today: Day) {
        guard day <= today else { return }
        moodLog[day.description] = mood?.rawValue
    }

    public func moods(in year: Int) -> [Day: MoodLevel] {
        Dictionary(uniqueKeysWithValues: moodLog.compactMap { key, value in
            guard let day = Day(key), day.year == year, let mood = MoodLevel(rawValue: value) else { return nil }
            return (day, mood)
        })
    }

    public var firstMoodYear: Int? { moodLog.keys.compactMap { Day($0)?.year }.min() }

    public func moodCounts(in year: Int) -> [MoodLevel: Int] {
        moods(in: year).values.reduce(into: [:]) { $0[$1, default: 0] += 1 }
    }

    /// Entries that are not a real day or not a level are left out, one by one. So is a day in other words than
    /// `description` gives it, because two keys for one day would contradict each other.
    static func readMoodLog<Key: CodingKey>(_ values: KeyedDecodingContainer<Key>, key: Key) -> [String: Int] {
        let raw = (try? values.decode([String: MaybeInt].self, forKey: key)) ?? [:]
        return raw.compactMapValues { $0.value }.filter { Day($0.key)?.description == $0.key && MoodLevel(rawValue: $0.value) != nil }
    }
}

/// An entry that is not a whole number reads as nil, so it cannot spoil the others.
private struct MaybeInt: Decodable {
    let value: Int?
    init(from decoder: any Decoder) throws { value = try? decoder.singleValueContainer().decode(Int.self) }
}
