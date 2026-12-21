import Foundation

public enum CardSize: String, Codable, CaseIterable, Sendable {
    case small, medium, large

    /// In cells of the lock screen.
    public var columns: Int { self == .small ? 2 : 4 }
    public var rows: Int { self == .large ? 4 : 2 }
}

public extension StudioKind {
    /// The Greeting says the name and the time, so it stays off the lock screen.
    var offersLockScreen: Bool { self != .greeting }

    /// Widgets that show the weather, and draw again after each new forecast.
    var usesWeather: Bool { self == .weather || self == .greeting }

    var cardSizes: [CardSize] {
        switch self {
        case .goal1, .goal2, .goal3, .moon: [.small]
        case .greeting: [.medium]
        case .heatmap, .habitMap, .contributions, .song: [.small, .medium, .large]
        case .calendar, .list, .deadlines, .moods: [.medium, .large]
        default: [.small, .medium]
        }
    }
}

/// What the app shows on the lock screen and where. At first nothing, because everybody near a locked Mac can
/// read it. Widgets stand on a grid that is stretched over any display, and never cover each other.
public struct LockScreenSettings: Codable, Equatable, Sendable {
    public static let columns = 12
    public static let rows = 8

    public struct Item: Codable, Equatable, Identifiable, Sendable {
        public let kind: StudioKind
        public fileprivate(set) var size: CardSize
        /// The cell in the top left corner.
        public fileprivate(set) var column: Int
        public fileprivate(set) var row: Int
        public var id: StudioKind { kind }
        fileprivate var area: Area { Area(size, column: column, row: row) }
    }

    /// A block of cells.
    public struct Area: Equatable, Sendable {
        public let columns: Range<Int>
        public let rows: Range<Int>

        fileprivate init(columns: Range<Int>, rows: Range<Int>) {
            self.columns = columns
            self.rows = rows
        }

        public init(_ size: CardSize, column: Int, row: Int) {
            self.init(columns: column..<column + size.columns, rows: row..<row + size.rows)
        }

        fileprivate func overlaps(_ other: Area) -> Bool { columns.overlaps(other.columns) && rows.overlaps(other.rows) }
    }

    /// Here macOS draws its clock, and the picture and the name of the person.
    public static let taken = [Area(columns: 4..<8, rows: 0..<2), Area(columns: 5..<7, rows: 6..<8)]

    public var isOn = true
    public private(set) var items: [Item] = []
    /// Of the screen saver, which the app also starts behind the clock when the Mac is locked, if the person wants that.
    public var scene = SnowScene.night
    public var hasPicture = false
    public var hasSnow = false
    /// Everything else can only be read while the Mac is locked.
    public var hasMusicButtons = true

    public var widgets: [StudioKind] { items.map(\.kind) }

    public init() {}

    private struct Entry: Decodable { var kind, size: String?; var column, row: Int? }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = LockScreenSettings()
        isOn = values.value(.isOn, or: standard.isOn)
        scene = values.value(.scene, or: standard.scene)
        hasPicture = values.value(.hasPicture, or: standard.hasPicture)
        hasSnow = values.value(.hasSnow, or: standard.hasSnow)
        hasMusicButtons = values.value(.hasMusicButtons, or: standard.hasMusicButtons)
        // Placed one by one, so that not even a broken file can put two widgets in the same place.
        for entry in values.value(.items, or: [Entry]()) {
            guard let kind = entry.kind.flatMap(StudioKind.init), !widgets.contains(kind) else { continue }
            let wanted = entry.size.flatMap(CardSize.init).flatMap { kind.cardSizes.contains($0) ? $0 : nil }
            for size in [wanted].compactMap(\.self) + Self.usualSizes(of: kind) {
                guard let spot = nearestSpot(for: size, column: Double(entry.column ?? 4), row: Double(entry.row ?? 3)) else { continue }
                items.append(Item(kind: kind, size: size, column: spot.column, row: spot.row))
                break
            }
        }
    }

    private static func usualSizes(of kind: StudioKind) -> [CardSize] {
        [.medium, .small].filter(kind.cardSizes.contains)
    }

    // MARK: Places

    private func isFree(_ area: Area, except kind: StudioKind?) -> Bool {
        area.columns.lowerBound >= 0 && area.columns.upperBound <= Self.columns
            && area.rows.lowerBound >= 0 && area.rows.upperBound <= Self.rows
            && !Self.taken.contains(where: area.overlaps)
            && !items.contains { $0.kind != kind && $0.area.overlaps(area) }
    }

    /// The free place that is closest to a wish. The wish can be anywhere, also between two cells.
    public func nearestSpot(for size: CardSize, column: Double, row: Double,
                            except kind: StudioKind? = nil) -> (column: Int, row: Int)? {
        let spots = (0...Self.rows - size.rows).flatMap { row in (0...Self.columns - size.columns).map { (column: $0, row: row) } }
        func distance(_ spot: (column: Int, row: Int)) -> Double {
            pow(Double(spot.column) - column, 2) + pow(Double(spot.row) - row, 2)
        }
        return spots.filter { isFree(Area(size, column: $0.column, row: $0.row), except: kind) }.min { distance($0) < distance($1) }
    }

    private func spotNearTheMiddle(for size: CardSize) -> (column: Int, row: Int)? {
        nearestSpot(for: size, column: Double(Self.columns - size.columns) / 2, row: 2 + Double(4 - size.rows) / 2)
    }

    // MARK: Changes

    /// False when there is no room for it.
    public mutating func add(_ kind: StudioKind) -> Bool {
        guard !widgets.contains(kind) else { return false }
        let nobodyMovedAnything = arranged() == items
        for size in Self.usualSizes(of: kind) {
            if nobodyMovedAnything {
                var next = self
                next.items.append(Item(kind: kind, size: size, column: 0, row: 0))
                if let arranged = next.arranged() {
                    items = arranged
                    return true
                }
            }
            if let spot = spotNearTheMiddle(for: size) {
                items.append(Item(kind: kind, size: size, column: spot.column, row: spot.row))
                return true
            }
        }
        return false
    }

    public mutating func remove(_ kind: StudioKind) { items.removeAll { $0.kind == kind } }

    /// To the closest free place.
    @discardableResult
    public mutating func move(_ kind: StudioKind, toColumn column: Double, row: Double) -> Bool {
        guard let index = items.firstIndex(where: { $0.kind == kind }),
              let spot = nearestSpot(for: items[index].size, column: column, row: row, except: kind) else { return false }
        items[index].column = spot.column
        items[index].row = spot.row
        return true
    }

    /// One step in a direction, or over whatever is in the way.
    @discardableResult
    public mutating func nudge(_ kind: StudioKind, columns: Int, rows: Int) -> Bool {
        guard let index = items.firstIndex(where: { $0.kind == kind }) else { return false }
        let item = items[index]
        for step in 1...max(Self.columns, Self.rows) {
            let column = item.column + columns * step, row = item.row + rows * step
            guard isFree(Area(item.size, column: column, row: row), except: kind) else { continue }
            items[index].column = column
            items[index].row = row
            return true
        }
        return false
    }

    @discardableResult
    public mutating func resize(_ kind: StudioKind, to size: CardSize) -> Bool {
        guard kind.cardSizes.contains(size), let index = items.firstIndex(where: { $0.kind == kind }),
              let spot = nearestSpot(for: size, column: Double(items[index].column), row: Double(items[index].row), except: kind)
        else { return false }
        items[index].size = size
        items[index].column = spot.column
        items[index].row = spot.row
        return true
    }

    public var canTidyUp: Bool { arranged().map { $0 != items } ?? false }

    public mutating func tidyUp() { items = arranged() ?? items }

    /// Even rows in the middle. With more widgets close together around it, and with many without any gap.
    private func arranged() -> [Item]? {
        inRows() ?? oneByOne { $0.spotNearTheMiddle(for: $1) } ?? oneByOne { settings, size in
            // From the top, each time in the first free place.
            (0..<Self.rows).lazy.flatMap { row in (0..<Self.columns).lazy.map { (column: $0, row: row) } }
                .first { settings.isFree(Area(size, column: $0.column, row: $0.row), except: nil) }
        }
    }

    private func inRows() -> [Item]? {
        let perRow = items.count == 4 ? 2 : items.count > 6 ? 6 : 3
        let lines = stride(from: 0, to: items.count, by: perRow).map { Array(items[$0..<min(items.count, $0 + perRow)]) }
        let heights = lines.map { $0.map(\.size.rows).max() ?? 0 }
        var result: [Item] = [], row = 2 + (4 - heights.reduce(0, +)) / 2
        for (line, height) in zip(lines, heights) {
            var column = (Self.columns - line.reduce(0) { $0 + $1.size.columns }) / 2
            for var item in line {
                item.column = column
                item.row = row + (height - item.size.rows) / 2
                column += item.size.columns
                result.append(item)
            }
            row += height
        }
        return placed(result)
    }

    private func oneByOne(_ spot: (LockScreenSettings, CardSize) -> (column: Int, row: Int)?) -> [Item]? {
        var next = self
        next.items = []
        for var item in items {
            guard let spot = spot(next, item.size) else { return nil }
            item.column = spot.column
            item.row = spot.row
            next.items.append(item)
        }
        return next.items
    }

    /// Nil when something would be covered.
    private func placed(_ wanted: [Item]) -> [Item]? {
        var next = self
        next.items = []
        for item in wanted {
            guard next.isFree(item.area, except: nil) else { return nil }
            next.items.append(item)
        }
        return next.items
    }
}
