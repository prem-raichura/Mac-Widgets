import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The live thing on top of a Live page: a song, today's weather, today's mood, today's commits (D-021).
struct HeroBlock<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        let blue = ColorToken.brandBlue.value(dark: appearance.dark)
        HStack(spacing: 18) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                LinearGradient(colors: [Color(blue.opacity(HeroWash.strength)), Color(blue.opacity(0))], startPoint: .top, endPoint: .bottom)
            }
            .glass(.reading, cornerRadius: RadiusToken.tile.rawValue)
            .accessibilityElement(children: .contain)
    }
}

/// One sentence and at most one action: inside the hero when there is nothing else to show, otherwise a row under it.
struct LiveLineView: View {
    let line: LiveLine
    let inHero: Bool
    let other: LiveAction?
    let isOff: Bool
    let perform: (LiveAction) -> Void
    @State private var news = ProblemNews()
    @Environment(\.designAppearance) private var appearance

    /// `other` is a second way beside the first. `isOff` is for an action that has to wait.
    init(_ line: LiveLine, inHero: Bool, other: LiveAction? = nil, isOff: Bool = false, perform: @escaping (LiveAction) -> Void) {
        self.line = line
        self.inHero = inHero
        self.other = other
        self.isOff = isOff
        self.perform = perform
    }

    var body: some View {
        Group {
            if inHero {
                VStack(alignment: .leading, spacing: 14) {
                    words(.headline)
                    if line.action != nil || other != nil { HStack(spacing: 8) { buttons(.primary, small: false) } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 12) {
                    words(.body)
                    Spacer(minLength: 0)
                    buttons(.secondary, small: true)
                }
                .row()
            }
        }
        .onChange(of: line.isProblem ? line.text : nil, initial: true) { _, new in
            if let new = news.next(new) { AccessibilityNotification.Announcement(new).post() }
        }
    }

    private func words(_ type: TypeToken) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // A sign as well as a colour. On the hero's blue the red would be too faint, so there it is the sign alone.
            if line.isProblem { Image(systemName: "exclamationmark.circle").designType(type).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 4) {
                Text(line.text).designType(type)
                if let detail = line.detail {
                    Text(detail).designType(inHero ? .body : .callout).foregroundStyle(Color.token(.textSecondary, in: appearance))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.token(line.isProblem && !inHero ? .urgentText : .textPrimary, in: appearance))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func buttons(_ kind: ButtonKind, small: Bool) -> some View {
        if let action = line.action { Button(action.title) { press(action) }.crystalButton(kind, small: small).fixedSize().disabled(isOff) }
        if let other { Button(other.title) { press(other) }.crystalButton(.secondary, small: small).fixedSize() }
    }

    private func press(_ action: LiveAction) {
        news.pressed()
        perform(action)
    }
}

/// A line under a switch, in the same row: what it means, or why it did not work.
struct RowNote: View {
    let line: LiveLine
    let perform: (LiveAction) -> Void
    @Environment(\.designAppearance) private var appearance

    var body: some View {
        HStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if line.isProblem { Image(systemName: "exclamationmark.circle").accessibilityHidden(true) }
                Text(line.text).fixedSize(horizontal: false, vertical: true)
            }
            .designType(.callout)
            .foregroundStyle(Color.token(line.isProblem ? .urgentText : .textSecondary, in: appearance))
            Spacer(minLength: 0)
            if let action = line.action { Button(action.title) { perform(action) }.crystalButton(.secondary, small: true).fixedSize() }
        }
        .onChange(of: line.isProblem ? line.text : nil, initial: true) { _, new in
            if let new { AccessibilityNotification.Announcement(new).post() }
        }
    }
}
