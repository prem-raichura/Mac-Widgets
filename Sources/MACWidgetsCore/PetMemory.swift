import CoreGraphics
import Foundation

/// What Nimbus remembers when the Mac locks: where it was and how, so it wakes there after unlocking.
/// Kept in the saved settings, so it survives a restart too.
public struct PetMemory: Codable, Equatable, Sendable {
    /// How it was held: standing on something, hanging from the Ceiling, or hovering where the owner put it.
    public enum Hold: String, Codable, Sendable { case standing, upsideDown, hovering }

    public var display: UInt32
    /// Its feet, in screen points.
    public var spot: CGPoint
    public var hold: Hold
    public var mood: PetMood?

    public init(display: UInt32, spot: CGPoint, hold: Hold, mood: PetMood?) {
        self.display = display; self.spot = spot; self.hold = hold; self.mood = mood
    }
}

/// Kept in its own small file next to the app's data: saving it at every lock must not reload the widgets.
extension Store {
    public var petMemoryURL: URL { directory.appending(path: "pet-memory.json") }

    public func loadPetMemory() -> PetMemory? {
        (try? Data(contentsOf: petMemoryURL)).flatMap { try? JSONDecoder().decode(PetMemory.self, from: $0) }
    }

    public func savePetMemory(_ memory: PetMemory) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(memory).write(to: petMemoryURL, options: .atomic)
    }
}

/// Where Nimbus likes to rest: each rest counts for its spot (a Display and a rectangle rounded to 40 pt),
/// the last 200 rests only, kept on this Mac only. Favourites are chosen more often when Nimbus goes somewhere.
public struct FavouriteSpots: Codable, Equatable, Sendable {
    public struct Rest: Codable, Equatable, Sendable {
        public var display: UInt32
        public var rect: CGRect
    }

    public private(set) var rests: [Rest] = []
    public static let grid: CGFloat = 40, kept = 200

    public init() {}

    /// A rest at `rect`: rounded outward to the 40-point grid.
    public mutating func rest(at rect: CGRect, display: UInt32) {
        let g = Self.grid
        let minX = (rect.minX / g).rounded(.down) * g, minY = (rect.minY / g).rounded(.down) * g
        let maxX = (rect.maxX / g).rounded(.up) * g, maxY = (rect.maxY / g).rounded(.up) * g
        rests.append(Rest(display: display, rect: CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)))
        if rests.count > Self.kept { rests.removeFirst(rests.count - Self.kept) }
    }

    /// 1 for a spot never rested at; up to 5 for a favourite.
    public func weight(_ spot: PetSpot, display: UInt32) -> Double {
        let here = rests.filter { $0.display == display && $0.rect.insetBy(dx: -1, dy: -1).contains(spot.point) }.count
        return 1 + min(4, Double(here) * 0.5)
    }

    /// The places rested at `atLeast` times or more on `display`, most rested first.
    public func places(display: UInt32, atLeast: Int = 2) -> [(rect: CGRect, rests: Int)] {
        var counts: [CGRect: Int] = [:]
        for rest in rests where rest.display == display { counts[rest.rect, default: 0] += 1 }
        return counts.filter { $0.value >= atLeast }.map { ($0.key, $0.value) }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : ($0.0.minX, $0.0.minY) < ($1.0.minX, $1.0.minY) }
    }

    public mutating func forget() { rests = [] }
}

extension Store {
    public var favouritesURL: URL { directory.appending(path: "pet-favourites.json") }

    public func loadFavourites() -> FavouriteSpots {
        (try? Data(contentsOf: favouritesURL)).flatMap { try? JSONDecoder().decode(FavouriteSpots.self, from: $0) } ?? FavouriteSpots()
    }

    public func saveFavourites(_ favourites: FavouriteSpots) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(favourites).write(to: favouritesURL, options: .atomic)
    }
}
