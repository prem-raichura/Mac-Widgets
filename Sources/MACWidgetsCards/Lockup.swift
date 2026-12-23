import MACWidgetsCore
import SwiftUI

/// The mark next to the name of the app (D-014), in the colours for light or dark glass.
public struct Lockup: View {
    private let detail: String
    @Environment(\.designAppearance) private var appearance

    /// `detail` stands under the name, such as the version.
    public init(detail: String) { self.detail = detail }

    public var body: some View {
        HStack(spacing: 12) {
            Canvas { context, size in
                context.withCGContext { cg in
                    RingMark.full.draw(in: cg, rect: CGRect(origin: .zero, size: size), pane: ColorToken.brandBlue.value(in: appearance).cgColor,
                                       companion: ColorToken.brandPeach.value(in: appearance).cgColor)
                }
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("MAC Widgets").designType(.title).foregroundStyle(Color.token(.textPrimary, in: appearance))
                Text(detail).designType(.callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

private extension RGBA {
    var cgColor: CGColor { CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha) }
}
