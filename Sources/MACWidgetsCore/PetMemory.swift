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
