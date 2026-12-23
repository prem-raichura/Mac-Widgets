import CoreGraphics
import MACWidgetsCore
import SwiftUI

/// The colours of the retro and festival pictures, brought closer to the app's own (D-032). Each keeps its hue, because
/// marigolds stay orange and Navratri has its nine colours. It loses a little of its force, and leans towards peach when
/// it is warm and towards dusk blue when it is cool.
enum CalmColour {
    static func parts(_ red: Double, _ green: Double, _ blue: Double) -> (Double, Double, Double) {
        let own = [red, green, blue]
        // Greys have no hue to keep, and tinted ones would look dirty.
        guard let high = own.max(), let low = own.min(), high - low > 0.04 else { return (red, green, blue) }
        let grey = 0.2126 * red + 0.7152 * green + 0.0722 * blue
        let lean = (red >= blue ? RGBA(hex: 0xE0916B) : RGBA(hex: 0x8FA9D6))
        // As bright as the colour itself, so that a dark one does not become lighter.
        let ease = high / max(lean.red, lean.green, lean.blue)
        let towards = [lean.red * ease, lean.green * ease, lean.blue * ease]
        let calm = zip(own, towards).map { $0 * 0.72 + grey * 0.12 + $1 * 0.16 }
        return (calm[0], calm[1], calm[2])
    }
}

extension Color {
    init(calm red: Double, _ green: Double, _ blue: Double) {
        let c = CalmColour.parts(red, green, blue)
        self.init(red: c.0, green: c.1, blue: c.2)
    }
}

extension CGContext {
    func setCalmFill(_ red: Double, _ green: Double, _ blue: Double, alpha: Double = 1) {
        let c = CalmColour.parts(red, green, blue)
        setFillColor(red: c.0, green: c.1, blue: c.2, alpha: alpha)
    }
}
