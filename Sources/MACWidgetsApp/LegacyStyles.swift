import MACWidgetsCore
import SwiftUI

// What the pages that still wait for their new design use. Goes away with stage 5 to 8.

/// A quiet link with room around its text to click.
struct AddLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.planner)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .padding(.vertical, -5)
    }
}
