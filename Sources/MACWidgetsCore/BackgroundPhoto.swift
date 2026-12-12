import Foundation
import ImageIO
import UniformTypeIdentifiers

public extension Store {
    func photoURL(_ id: UUID) -> URL {
        directory.appending(path: "Backgrounds", directoryHint: .isDirectory).appending(path: id.uuidString + ".jpg")
    }

    func photo(_ id: UUID?) -> CGImage? {
        guard let id, let source = CGImageSourceCreateWithURL(photoURL(id) as CFURL, nil) else { return nil }
        return BackgroundPhoto.thumbnail(source)
    }
}

public enum BackgroundPhoto {
    /// Bound memory use for the extension and bake orientation into pixels.
    static func thumbnail(_ source: CGImageSource) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 896
        ] as CFDictionary)
    }

    public static func prepare(_ url: URL) throws -> Data {
        let bytes = NSMutableData()
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = thumbnail(source),
              let destination = CGImageDestinationCreateWithData(bytes, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileReadCorruptFile) }
        // Only the rendered image is kept. Source paths and camera metadata stay out of the app's data.
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        return bytes as Data
    }

    public static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return thumbnail(source)
    }
}
