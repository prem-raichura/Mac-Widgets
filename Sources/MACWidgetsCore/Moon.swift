import Foundation

/// The moon as seen from Earth, worked out offline. New and full moons follow Jean Meeus, "Astronomical Algorithms",
/// chapter 49, which is right to a few minutes.
public struct Moon: Equatable, Sendable {
    public enum Kind: Sendable { case new, full }

    public enum Phase: String, CaseIterable, Sendable {
        case new, waxingCrescent, firstQuarter, waxingGibbous, full, waningGibbous, lastQuarter, waningCrescent

        public var name: String {
            switch self {
            case .new: "New moon"
            case .waxingCrescent: "Waxing crescent"
            case .firstQuarter: "First quarter"
            case .waxingGibbous: "Waxing gibbous"
            case .full: "Full moon"
            case .waningGibbous: "Waning gibbous"
            case .lastQuarter: "Last quarter"
            case .waningCrescent: "Waning crescent"
            }
        }
    }

    public let phase: Phase
    /// The lit part, from 0 to 1.
    public let illumination: Double
    /// From 0 at the new moon, through 0.5 at the full moon, to 1 at the next new moon.
    public let cycle: Double
    public let nextFull: Date
    public let nextNew: Date
    public var isWaxing: Bool { cycle < 0.5 }

    public init(at date: Date) {
        let lastNew = Self.previous(.new, atOrBefore: date)
        let full = Self.next(.full, after: lastNew), nextNew = Self.next(.new, after: lastNew)
        cycle = date < full ? 0.5 * date.timeIntervalSince(lastNew) / full.timeIntervalSince(lastNew)
                            : 0.5 + 0.5 * date.timeIntervalSince(full) / nextNew.timeIntervalSince(full)
        illumination = (1 - cos(2 * .pi * cycle)) / 2
        self.nextNew = nextNew
        nextFull = full > date ? full : Self.next(.full, after: date)
        // A phase that happens at one moment is named for a day around it.
        func near(_ moment: Date) -> Bool { abs(date.timeIntervalSince(moment)) < 86400 }
        let firstQuarter = lastNew.addingTimeInterval(full.timeIntervalSince(lastNew) / 2)
        let lastQuarter = full.addingTimeInterval(nextNew.timeIntervalSince(full) / 2)
        phase = if near(lastNew) || near(nextNew) { .new }
            else if near(full) { .full }
            else if near(firstQuarter) { .firstQuarter }
            else if near(lastQuarter) { .lastQuarter }
            else if cycle < 0.25 { .waxingCrescent }
            else if cycle < 0.5 { .waxingGibbous }
            else if cycle < 0.75 { .waningGibbous }
            else { .waningCrescent }
    }

    public static func next(_ kind: Kind, after date: Date) -> Date {
        let start = estimate(date)
        return (start - 2...start + 3).map { moment(kind, cycle: Double($0)) }.filter { $0 > date }.min()!
    }

    static func previous(_ kind: Kind, atOrBefore date: Date) -> Date {
        let start = estimate(date)
        return (start - 3...start + 2).map { moment(kind, cycle: Double($0)) }.filter { $0 <= date }.max()!
    }

    // MARK: Meeus

    private static let synodicMonth = 29.530588861

    private static func julianDay(_ date: Date) -> Double { date.timeIntervalSince1970 / 86400 + 2440587.5 }

    /// The number of the lunation, counted from the new moon of 6 January 2000.
    private static func estimate(_ date: Date) -> Int { Int(((julianDay(date) - 2451550.09766) / synodicMonth).rounded(.down)) }

    private static func moment(_ kind: Kind, cycle: Double) -> Date {
        let k = cycle + (kind == .full ? 0.5 : 0), t = k / 1236.85
        let radians = Double.pi / 180
        let e = 1 - 0.002516 * t - 0.0000074 * t * t
        let m = (2.5534 + 29.10535670 * k - 0.0000014 * t * t - 0.00000011 * t * t * t) * radians
        let mm = (201.5643 + 385.81693528 * k + 0.0107582 * t * t + 0.00001238 * t * t * t - 0.000000058 * pow(t, 4)) * radians
        let f = (160.7108 + 390.67050284 * k - 0.0016118 * t * t - 0.00000227 * t * t * t + 0.000000011 * pow(t, 4)) * radians
        let omega = (124.7746 - 1.56375588 * k + 0.0020672 * t * t + 0.00000215 * t * t * t) * radians
        let isNew = kind == .new
        var jde = 2451550.09766 + synodicMonth * k + 0.00015437 * t * t - 0.000000150 * t * t * t + 0.00000000073 * pow(t, 4)
        jde += (isNew ? -0.40720 : -0.40614) * sin(mm)
            + (isNew ? 0.17241 : 0.17302) * e * sin(m)
            + (isNew ? 0.01608 : 0.01614) * sin(2 * mm)
            + (isNew ? 0.01039 : 0.01043) * sin(2 * f)
            + (isNew ? 0.00739 : 0.00734) * e * sin(mm - m)
            - (isNew ? 0.00514 : 0.00515) * e * sin(mm + m)
            + (isNew ? 0.00208 : 0.00209) * e * e * sin(2 * m)
            - 0.00111 * sin(mm - 2 * f) - 0.00057 * sin(mm + 2 * f) + 0.00056 * e * sin(2 * mm + m) - 0.00042 * sin(3 * mm)
            + 0.00042 * e * sin(m + 2 * f) + 0.00038 * e * sin(m - 2 * f) - 0.00024 * e * sin(2 * mm - m) - 0.00017 * sin(omega)
            - 0.00007 * sin(mm + 2 * m) + 0.00004 * sin(2 * mm - 2 * f) + 0.00004 * sin(3 * m) + 0.00003 * sin(mm + m - 2 * f)
            + 0.00003 * sin(2 * mm + 2 * f) - 0.00003 * sin(mm + m + 2 * f) + 0.00003 * sin(mm - m + 2 * f)
            - 0.00002 * sin(mm - m - 2 * f) - 0.00002 * sin(3 * mm + m) + 0.00002 * sin(4 * mm)
        // Terrestrial time runs about 69 seconds ahead of the clock.
        return Date(timeIntervalSince1970: (jde - 2440587.5) * 86400 - 69)
    }
}
