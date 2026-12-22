import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// The pillar sidebar (D-017): Today, the four pillars, and Settings at the bottom. Folded, only the icons stay.
struct Sidebar: View {
    let page: AppPage
    let folded: Bool
    let open: (AppPage) -> Void
    @State private var hovered: AppPage?
    @FocusState private var focused: Bool
    @Namespace private var pill
    @Environment(\.designAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The page whose name floats next to the folded sidebar: under the pointer, or chosen with the keyboard.
    private var named: AppPage? { folded ? hovered ?? (focused ? page : nil) : nil }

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
            .scrollIndicators(folded ? .never : .automatic)
            // Pages opened with the arrow keys or a link can be out of view in a low window.
            .onChange(of: page, initial: true) { scroll.scrollTo(page) }
            }
            item(.settings, look).padding(.top, 6)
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
        // One stop for the Tab key; the arrow keys move between the pages.
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onMoveCommand { direction in
            switch direction {
            case .up: open(page.stepped(by: -1))
            case .down: open(page.stepped(by: 1))
            default: break
            }
        }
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
        .animation(reduceMotion ? .linear(duration: MotionTiming.reducedFade) : .token(.pop, lowPower: appearance.lowPower), value: folded)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pages")
    }

    private func item(_ item: AppPage, _ look: SidebarLook) -> some View {
        let isOpen = item == page
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Button { open(item) } label: {
            HStack(spacing: 9) {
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
            .padding(.horizontal, folded ? 0 : 10)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background {
                if isOpen {
                    shape.fill(Color(look.selection))
                        .matchedGeometryEffect(id: reduceMotion ? item.rawValue : "selection", in: pill)
                } else if hovered == item {
                    shape.fill(Color(look.hover))
                }
            }
            .overlay {
                if isOpen, focused {
                    let ring = ButtonLook.focusRing(dark: appearance.dark)
                    shape.strokeBorder(Color(ring.color), lineWidth: 2)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .id(item)
        .onHover { inside in
            if inside { hovered = item } else if hovered == item { hovered = nil }
        }
        .accessibilityLabel(item.label)
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .anchorPreference(key: ItemBounds.self, value: .bounds) { [item: $0] }
    }
}

private struct ItemBounds: PreferenceKey {
    static let defaultValue: [AppPage: Anchor<CGRect>] = [:]
    static func reduce(value: inout [AppPage: Anchor<CGRect>], nextValue: () -> [AppPage: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}
