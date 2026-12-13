import MACWidgetsCore
import SwiftUI

extension AppArea {
    var label: String {
        switch self {
        case .work: "Work"
        case .vibe: "Vibe"
        }
    }
}

extension AppPage {
    var label: String {
        switch self {
        case .work(let section): section.label
        case .vibe(.now): "Now"
        case .vibe(.github): "GitHub"
        case .vibe(.songs): "Songs"
        case .vibe(.weather): "Weather"
        case .vibe(.focus): "Focus"
        case .vibe(.pet): "Pet"
        case .vibe(.moods): "Moods"
        case .vibe(.lock): "Lock Screen"
        case .vibe(.themes): "Themes"
        }
    }
}

/// The pages of the open area as one quiet row, with a line under the current one.
struct PageTabs: View {
    let model: AppModel
    @Namespace private var line
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 24) {
            ForEach(AppPage.pages(in: model.page.area), id: \.self) { page in
                let isOpen = page == model.page
                Button { open(page) } label: {
                    Text(page.label)
                        .font(.system(size: 13.5, weight: isOpen ? .semibold : .regular))
                        .foregroundStyle(isOpen ? AnyShapeStyle(.primary) : AnyShapeStyle(.quiet))
                        // Keeps its width when the text turns bold.
                        .background { Text(page.label).font(.system(size: 13.5, weight: .semibold)).hidden() }
                        .frame(height: 36)
                        .overlay(alignment: .bottom) {
                            if isOpen {
                                Capsule().fill(.planner).frame(height: 2).matchedGeometryEffect(id: "line", in: line)
                            }
                        }
                        .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOpen ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 52)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pages in \(model.page.area.label)")
        .onMoveCommand { direction in
            switch direction {
            case .left: step(-1)
            case .right: step(1)
            default: break
            }
        }
    }

    private func step(_ offset: Int) {
        let pages = AppPage.pages(in: model.page.area)
        guard let index = pages.firstIndex(of: model.page), pages.indices.contains(index + offset) else { return }
        open(pages[index + offset])
    }

    private func open(_ page: AppPage) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.22)) { model.show(page) }
    }
}
