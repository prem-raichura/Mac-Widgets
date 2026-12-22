import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The pillar sidebar (D-017): Today, the four pillars, and Settings at the bottom. Folded, only the icons stay.
struct Sidebar: View {
    let page: AppPage
    let folded: Bool
    /// False until the window has opened. While macOS sizes a new window, the sidebar must not be seen folding.
    let isSettled: Bool
    let open: (AppPage) -> Void
    @State private var hovered: AppPage?
    /// The row with the keyboard: always the open page, so that VoiceOver's focus is on its name.
    @FocusState private var focusedRow: AppPage?
    /// Whether the keyboard came here with a key. A click or the opening window need no floating name or ring.
    @State private var byKeyboard = false
    @State private var hasMoreBelow = false
    @Namespace private var pill
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var spring: Animation { reduceMotion ? .linear(duration: MotionTiming.reducedFade) : .token(.pop, lowPower: appearance.lowPower) }

    /// The page whose name floats next to the folded sidebar: under the pointer, or chosen with the keyboard.
    private var named: AppPage? { folded ? hovered ?? (focusedRow != nil && byKeyboard ? page : nil) : nil }

    var body: some View {
        let look = SidebarLook.look(in: appearance)
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
            ScrollView {
                // Without gaps, so that all icons fit into the smallest window.
                VStack(alignment: .leading, spacing: 0) {
                    item(.today, look)
                    ForEach(Pillar.allCases, id: \.self) { pillar in
                        if folded {
                            Color.clear.frame(height: 6)
                        } else {
                            Text(pillar.label).designType(.caption).foregroundStyle(Color(look.group))
                                .padding(.top, 10).padding(.leading, 10)
                                .accessibilityAddTraits(.isHeader)
                        }
                        ForEach(pillar.pages, id: \.self) { item($0, look) }
                    }
                }
                .padding(.bottom, 4)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.never)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.containerSize.height < $0.contentSize.height - 1 } action: { hasMoreBelow = $1 }
            // Pages opened with the arrow keys or a link can be out of view in a low window.
            .onChange(of: page, initial: true) { scroll.scrollTo(page) }
            }
            // In a low window the list goes on under this line.
            Color(look.group).opacity(hasMoreBelow ? 0.35 : 0).frame(height: 1).accessibilityHidden(true)
            item(.settings, look).padding(.top, 5)
        }
        .padding(.horizontal, folded ? 8 : 10)
        .padding(.top, 44)   // Below the window's buttons.
        .padding(.bottom, 12)
        .frame(width: SidebarLayout.width(folded: folded))
        .background {
            LinearGradient(colors: [.fill(look.glass.top, dark: appearance.dark), .fill(look.glass.bottom, dark: appearance.dark)], startPoint: .top, endPoint: .bottom)
                .background(Color(look.glass.floor))
                .overlay(alignment: .trailing) { Color(look.glass.rim).frame(width: look.glass.rimWidth) }
        }
        // One stop for the Tab key, the open page; the arrow keys move between the pages.
        .focusSection()
        .onMoveCommand { direction in
            switch direction {
            case .up: go(to: page.stepped(by: -1))
            case .down: go(to: page.stepped(by: 1))
            default: break
            }
        }
        .onChange(of: focusedRow) { old, new in
            if new == nil { byKeyboard = false } else if old == nil { byKeyboard = isSettled && NSApp.currentEvent?.type == .keyDown }
        }
        // Opened by a link or a card while the keyboard is here.
        .onChange(of: page) { if focusedRow != nil { focusedRow = page } }
        .overlayPreferenceValue(ItemBounds.self) { bounds in
            GeometryReader { space in
                if let named, let anchor = bounds[named] {
                    let row = space[anchor]
                    Text(named.label).designType(.callout).foregroundStyle(Color(look.text))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .fixedSize()
                        .glass(.solid, cornerRadius: RadiusToken.control.rawValue)
                        .elevation(.e2)
                        .frame(height: row.height)
                        .offset(x: space.size.width + 6, y: row.minY)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .animation(isSettled ? spring : nil, value: folded)
        .animation(spring, value: page)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pages")
        .accessibilitySortPriority(1)   // Read before the page.
    }

    private func go(to next: AppPage) {
        byKeyboard = true
        open(next)
        focusedRow = next
    }

    private func item(_ item: AppPage, _ look: SidebarLook) -> some View {
        let isOpen = item == page
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        // Not a Button: one that can also be focused counts as two stops for the Tab key.
        return HStack(spacing: 9) {
            Image(systemName: item.symbol)
                .font(.system(size: IconSize.sidebar.rawValue, weight: .medium))
                // Two tones only for the open page. A palette fills the face of Moods, so that one keeps one tone.
                .symbolRenderingMode(isOpen && item != .moods ? .palette : .monochrome)
                .foregroundStyle(Color(isOpen ? look.selectedIcon : look.text), Color(look.selectedDetail))
                .frame(width: 20)
            if !folded {
                Text(item.label).designType(isOpen ? .button : .body).lineLimit(1)
                    .foregroundStyle(Color(look.text))
                Spacer(minLength: 0)
            }
        }
        .animation(nil, value: page)   // Only the pill moves; the name turns bold at once.
        .padding(.horizontal, folded ? 0 : 10)
        .frame(maxWidth: .infinity, minHeight: 28)
        .background {
            if isOpen {
                // The ring is part of the pill and moves with it. Inside, because a row has no room around it, and in
                // the full blue, because a faint one is lost on the pill.
                shape.fill(Color(look.selection))
                    .overlay {
                        if focusedRow != nil { shape.strokeBorder(Color(look.selectedIcon), lineWidth: ButtonLook.focusRing(dark: appearance.dark).width) }
                    }
                    .matchedGeometryEffect(id: reduceMotion ? item.rawValue : "selection", in: pill)
            } else if hovered == item {
                shape.fill(Color(look.hover))
            }
        }
        .contentShape(shape)
        .focusable(isOpen || focusedRow == item)
        .focused($focusedRow, equals: item)
        .focusEffectDisabled()
        .onTapGesture { open(item) }
        .id(item)
        .accessibilityElement(children: .ignore)   // Some symbols, such as a tick, call themselves selected.
        .accessibilityLabel(item.label)
        .accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { open(item) }
        .anchorPreference(key: ItemBounds.self, value: .bounds) { [item: $0] }
        .onHover { inside in
            if inside { hovered = item } else if hovered == item { hovered = nil }
        }
    }
}

private struct ItemBounds: PreferenceKey {
    static let defaultValue: [AppPage: Anchor<CGRect>] = [:]
    static func reduce(value: inout [AppPage: Anchor<CGRect>], nextValue: () -> [AppPage: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}
