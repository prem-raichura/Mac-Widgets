import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum SongAction: String, CaseIterable, Sendable { case playPause, next, previous }

/// What a player on this Mac is playing: a song, a video or a podcast.
public struct Song: Codable, Equatable, Sendable {
    public var title: String
    public var artist: String?
    public var album: String?
    /// The name of the app, such as "Music" or "Google Chrome".
    public var player: String?
    public var isPlaying: Bool
    /// In seconds. Nil for a live stream.
    public var duration: Double?
    /// In seconds, at the moment it was measured.
    public var position: Double
    public var measured: Date
    /// 1 is the normal speed.
    public var rate = 1.0
    public var cover: UUID?
    /// A dark colour from the cover, for a background behind white text.
    public var tint: UInt32?

    public init(title: String, artist: String?, album: String?, player: String?, isPlaying: Bool, duration: Double?,
                position: Double, measured: Date, cover: UUID? = nil, tint: UInt32? = nil) {
        self.title = title
        self.artist = artist
        self.album = album
        self.player = player
        self.isPlaying = isPlaying
        self.duration = duration
        self.position = position
        self.measured = measured
        self.cover = cover
        self.tint = tint
    }

    private var speed: Double { rate.isFinite && rate > 0 ? rate : 1 }
    private var start: Date { measured.addingTimeInterval(-position / speed) }

    /// From its beginning to its end, so that a widget can move the bar by itself.
    public var span: ClosedRange<Date>? {
        guard isPlaying, let duration, duration > 0, duration > position else { return nil }
        return start...start.addingTimeInterval(duration / speed)
    }

    public func position(at date: Date) -> Double {
        guard isPlaying else { return position }
        return min(duration ?? .infinity, position + max(0, date.timeIntervalSince(measured)) * speed)
    }

    /// How far it was when it was measured, from 0 to 1.
    public var fraction: Double? {
        guard let duration, duration > 0 else { return nil }
        return min(1, max(0, position / duration))
    }

    /// The bar under the song. Faded and tinted widgets draw the bar that macOS moves by itself as full, so there it
    /// stands at the point the song had reached when the widget was drawn.
    public func barLook(isPlaying: Bool, isInApp: Bool, isFullColor: Bool, at date: Date) -> SongBarLook? {
        if isPlaying, isInApp, let duration { return .ticking(duration: duration) }
        if isPlaying, let span, let duration {
            return isFullColor ? .moving(span) : .standing(min(1, position(at: date) / duration))
        }
        return fraction.map { .standing($0) }
    }

    /// When a widget draws the song again, so a standing bar keeps up: about thirty steps a song, at least ten seconds apart.
    public func progressDates(from now: Date) -> [Date] {
        guard let span else { return [] }
        let step = max(10, span.upperBound.timeIntervalSince(span.lowerBound) / 30)
        return Array((1...).lazy.map { span.lowerBound.addingTimeInterval(Double($0) * step) }
            .prefix { $0 < span.upperBound }.filter { $0 > now })
    }

    /// When the app has ended, nobody tells the widget that the music stopped. Then it is over after its end.
    public func isPlaying(at date: Date) -> Bool {
        guard isPlaying, duration != nil else { return isPlaying }
        return span.map { date < $0.upperBound.addingTimeInterval(2) } ?? false
    }

    /// False while it simply goes on.
    public func differs(from other: Song?) -> Bool {
        guard let other else { return true }
        guard title == other.title, artist == other.artist, album == other.album, player == other.player,
              isPlaying == other.isPlaying, duration == other.duration, rate == other.rate, cover == other.cover else { return true }
        let jump = isPlaying ? start.timeIntervalSince(other.start) : position - other.position
        return abs(jump) > 4
    }
}

public enum Cover {
    /// A small copy and its colour. Nil when it is not a picture.
    public static func prepare(_ data: Data) -> (picture: Data, tint: UInt32?)? {
        let bytes = NSMutableData()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 440,
              ] as CFDictionary),
              let destination = CGImageDestinationCreateWithData(bytes, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return (bytes as Data, tint(of: image))
    }

    /// The main colour, made so dark that white text is readable on it. Strong colours count more than grey ones.
    static func tint(of image: CGImage) -> UInt32? {
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
            data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))

        var sum = [0.0, 0.0, 0.0], total = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let parts = (0..<3).map { Double(pixels[index + $0]) / 255 }
            let weight = 0.04 + (parts.max()! - parts.min()!)
            for channel in 0..<3 { sum[channel] += linear(parts[channel]) * weight }
            total += weight
        }
        let mean = sum.map { $0 / total }
        let light = 0.2126 * mean[0] + 0.7152 * mean[1] + 0.0722 * mean[2]
        let factor = min(1, 0.054 / max(light, 0.0001))
        return mean.reduce(0) { $0 << 8 | UInt32((encoded($1 * factor) * 255).rounded(.down)) }
    }

    private static func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
    private static func encoded(_ value: Double) -> Double {
        min(1, max(0, value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055))
    }
}

extension Store {
    public var songURL: URL { directory.appending(path: "song.json") }
    var coversURL: URL { directory.appending(path: "Covers", directoryHint: .isDirectory) }
    func coverURL(_ id: UUID) -> URL { coversURL.appending(path: id.uuidString + ".jpg") }

    /// Nil while nothing plays, and while songs are switched off.
    public func loadSong() -> Song? {
        (try? Data(contentsOf: songURL)).flatMap { try? JSONDecoder().decode(Song.self, from: $0) }
    }

    public func cover(_ song: Song?) -> CGImage? {
        guard let id = song?.cover, let source = CGImageSourceCreateWithURL(coverURL(id) as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// Without new cover data, the saved cover stays. Only the cover of the current song is kept.
    public func saveSong(_ song: Song, cover: Data?) throws {
        let manager = FileManager.default
        try migrateLegacyDirectory()
        try manager.createDirectory(at: coversURL, withIntermediateDirectories: true)
        if let id = song.cover, let cover { try cover.write(to: coverURL(id), options: .atomic) }
        try JSONEncoder().encode(song).write(to: songURL, options: .atomic)
        let current = song.cover.map { $0.uuidString + ".jpg" }
        for name in (try? manager.contentsOfDirectory(atPath: coversURL.path)) ?? [] where name != current {
            try? manager.removeItem(at: coversURL.appending(path: name))
        }
    }

    public func deleteSong() throws {
        for url in [songURL, coversURL] {
            do { try FileManager.default.removeItem(at: url) } catch CocoaError.fileNoSuchFile {}
        }
    }
}

/// How the bar under a song moves.
public enum SongBarLook: Equatable, Sendable {
    /// macOS moves it smoothly by itself.
    case moving(ClosedRange<Date>)
    /// Drawn again each second, in the app.
    case ticking(duration: Double)
    /// Stands at this share until the next picture.
    case standing(Double)
}
