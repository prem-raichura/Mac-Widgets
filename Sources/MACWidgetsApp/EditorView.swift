import AppKit
import MACWidgetsCore
import SwiftUI

extension PlannerSection {
    var label: String {
        switch self {
        case .today: "Today"
        case .dates: "Dates"
        case .numbers: "Numbers"
        case .habits: "Habits"
        case .milestones: "Milestones"
        }
    }

    /// What the section's list holds. Today has no list of its own.
    var itemName: String {
        switch self {
        case .today: "item"
        case .dates: "date goal"
        case .numbers: "number goal"
        case .habits: "habit"
        case .milestones: "milestone"
        }
    }
}

struct EditorView: View {
    let model: AppModel
    let gitHub: GitHubAccount
    @State private var studio: StudioKind?

    /// A native window with a standard toolbar, so that the close button, the tabs and Add share one bar.
    static func makeWindow(for model: AppModel, gitHub: GitHubAccount) -> NSWindow {
        let content = NSHostingController(rootView: EditorView(model: model, gitHub: gitHub))
        content.sceneBridgingOptions = [.toolbars]
        let window = NSWindow(contentViewController: content)
        window.title = "MAC Widgets"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.titleVisibility = .hidden
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .line
        window.setContentSize(NSSize(width: 940, height: 560))
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    var body: some View {
        TrackerList(model: model)
            .frame(minWidth: 760, maxWidth: .infinity, minHeight: 460, maxHeight: .infinity)
            .background { PlannerBackdrop() }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Section", selection: Binding(get: { model.section }, set: { model.show($0) })) {
                        ForEach(PlannerSection.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Widget Studio", systemImage: "slider.horizontal.3") { model.openStudio(.heatmap) }
                    .help("Widget Studio · Customize your widgets")
                    .keyboardShortcut(",", modifiers: .command)
                }
                ToolbarItem(placement: .primaryAction) { addControl }
            }
            .onChange(of: model.pendingStudio, initial: true) {
                guard let kind = model.pendingStudio else { return }
                model.pendingStudio = nil
                model.isEditing = true
                studio = kind
            }
            .sheet(item: $studio, onDismiss: { model.isEditing = false }) { kind in
                WidgetStudio(model: model, gitHub: gitHub, kind: kind)
            }
            .onAppear { model.refreshToday() }
    }

    @ViewBuilder private var addControl: some View {
        if model.section == .today {
            Menu("Add", systemImage: "plus") {
                ForEach(PlannerSection.allCases.filter { $0 != .today }, id: \.self) { section in
                    Button(section.itemName.capitalizedFirst) { model.beginAdding(section) }
                }
            }
            .menuIndicator(.hidden)
            .help("Add a goal, habit or milestone")
        } else {
            Button("Add \(model.section.itemName)", systemImage: "plus") { model.beginAdding(model.section) }
                .keyboardShortcut("n", modifiers: .command)
                .help("Add a \(model.section.itemName)")
        }
    }
}

extension String {
    fileprivate var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// The window colour with a trace of blue and green, or the plain colour when transparency is reduced.
struct PlannerBackdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            if !reduceTransparency {
                let strength = scheme == .dark ? 0.10 : 0.09
                RadialGradient(colors: [.blue.opacity(strength), .clear], center: .topTrailing,
                               startRadius: 0, endRadius: 520)
                RadialGradient(colors: [.mint.opacity(strength), .clear], center: .bottomLeading,
                               startRadius: 0, endRadius: 460)
            }
        }
        .ignoresSafeArea()
    }
}

struct SectionHeading: View {
    let title: String

    var body: some View {
        Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.quiet)
    }
}

extension Int {
    /// Such as "3 days".
    var days: String { self == 1 ? "1 day" : "\(self) days" }
}
