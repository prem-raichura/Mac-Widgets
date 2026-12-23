import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SwiftUI

/// The lock screen in small. A click on a tile chooses what is there; full widgets are dragged to their place, or moved with
/// the arrow keys.
struct LockScreenEditor: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    let isResting: Bool
    /// The picture behind the clock, or nil for the wallpaper of the Mac.
    let scene: SnowScene?
    let wallpaper: URL?
    let display: CGSize
    @Binding var selection: StudioKind?
    let change: ((inout LockScreenSettings) -> Void) -> Void

    /// What is being dragged, and how far.
    @State private var drag: (kind: StudioKind, distance: CGSize)?
    /// Goes back to false by itself, also when macOS ends a drag without a drop.
    @GestureState private var isDragging = false
    @FocusState private var focus: StudioKind?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// What the key really sends. `KeyEquivalent.delete` is another character.
    private static let deleteKey = KeyEquivalent("\u{7F}")

    private var settings: LockScreenSettings { model.data.lockScreen }
    /// The other layouts find the places themselves.
    private var canMove: Bool { settings.layout == .calm }

    var body: some View {
        GeometryReader { proxy in
            let grid = LockScreenGrid(size: proxy.size), zoom = proxy.size.width / display.width
            ZStack(alignment: .topLeading) {
                Group {
                    if let scene {
                        // Drawn in the size of the display, so that the hills and trees are the same.
                        ThemeArt(.snow, scene: scene, day: model.today, showsFlakes: false)
                            .frame(width: display.width, height: display.height).scaleEffect(zoom, anchor: .topLeading)
                            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    } else {
                        Wallpaper(file: wallpaper)
                    }
                }
                .allowsHitTesting(false).accessibilityHidden(true)
                if settings.hasSnow {
                    SceneView(theme: .snow, intensity: model.data.studio.vibe.intensity, isPaused: isResting)
                }
                Color.clear.contentShape(Rectangle()).onTapGesture { select(nil) }
                MacOSParts(zoom: zoom).allowsHitTesting(false).accessibilityHidden(true)
                if let drag { target(of: drag.kind, on: grid) }
                if settings.layout == .sentence, !settings.items.isEmpty {
                    part(LockScreenSettings.sentenceArea, on: grid) { LiveSentence(model: model, gitHub: gitHub, scale: grid.scale) }.allowsHitTesting(false)
                }
                if !settings.tiles.isEmpty { part(settings.tilesArea, on: grid) { LiveTiles(model: model, gitHub: gitHub, scale: grid.scale, tile: slot) } }
                if settings.hasPill {
                    part(settings.pillArea, on: grid) { LivePill(model: model, songs: songs, scale: grid.scale, wrap: pillMenu) }
                }
                ForEach(settings.shown) { card($0, on: grid) }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .onChange(of: isDragging) { if !isDragging { drag = nil } }
        // Removed with the keyboard in the middle of a drag.
        .onChange(of: settings.widgets) { if let drag, !settings.widgets.contains(drag.kind) { self.drag = nil } }
        // The keys belong to the widget that is marked. A button outside keeps the keyboard.
        .onChange(of: selection) { if focus != nil { focus = selection } }
        .aspectRatio(display.width / display.height, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.16)).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your lock screen")
    }

    private func select(_ kind: StudioKind?) {
        selection = kind
        focus = kind
    }

    private func part(_ area: LockScreenSettings.Area, on grid: LockScreenGrid, @ViewBuilder _ content: () -> some View) -> some View {
        let frame = grid.frame(of: area)
        return content().frame(width: frame.width, height: frame.height).position(x: frame.midX, y: frame.midY)
    }

    // MARK: Tiles

    /// A tile, with what else could be there behind it (D-026).
    private func slot(_ tile: LockTile, scale: Double, width: Double?) -> some View {
        let kind = tile.kind, isColumn = settings.layout == .corner, order = settings.tiles
        return Menu {
            Picker("Show here", selection: Binding(get: { kind }, set: { new in change { $0.replace(kind, with: new) } })) {
                ForEach(LockScreenPage.choices.filter { $0 == kind || ($0 != .song && !settings.widgets.contains($0)) }) { Text($0.name).tag($0) }
            }
            .pickerStyle(.inline)
            Divider()
            Button(isColumn ? "Move up" : "Move left") { change { $0.reorder(kind, by: -1) } }.disabled(order.first == kind)
            Button(isColumn ? "Move down" : "Move right") { change { $0.reorder(kind, by: 1) } }.disabled(order.last == kind)
            Button("Remove") { change { $0.remove(kind) } }
        } label: {
            LockTileView(tile, scale: scale, width: width, textSize: model.data.appearance.textSize)
        }
        .menuIndicator(.hidden).menuStyle(.button).buttonStyle(TileButtonStyle(cornerRadius: 20 * scale))
        .accessibilityLabel("\(kind.name): \(tile.label), \(tile.value)")
        .help("Change, move or remove \(kind.name)")
    }

    /// The music, with its buttons to choose behind it.
    private func pillMenu(_ pill: LockPill, scale: Double) -> AnyView {
        AnyView(Menu {
            Picker("Buttons", selection: Binding(get: { settings.musicButtons }, set: { new in change { $0.musicButtons = new } })) {
                ForEach(LockScreenSettings.MusicButtons.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .pickerStyle(.inline)
            Divider()
            Button("Remove") { change { $0.remove(.song) } }
        } label: { pill }
        .menuIndicator(.hidden).menuStyle(.button).buttonStyle(TileButtonStyle(cornerRadius: 25 * scale))
        .accessibilityLabel("Music, buttons: \(settings.musicButtons.name)")
        .help("Choose the buttons, or remove the music"))
    }

    // MARK: Full widgets

    private func card(_ item: LockScreenSettings.Item, on grid: LockScreenGrid) -> some View {
        let frame = grid.frame(of: item), isChosen = selection == item.kind
        let distance = drag?.kind == item.kind ? drag?.distance ?? .zero : .zero
        return LiveCard(kind: item.kind, family: item.size.family, model: model, gitHub: gitHub, songs: songs, scale: grid.scale,
                        isOnPicture: true, hasMusicButtons: settings.hasMusicButtons)
            .environment(\.colorScheme, .dark)
            .allowsHitTesting(false)
            .overlay {
                if isChosen { RoundedRectangle(cornerRadius: 24 * grid.scale + 3).strokeBorder(.planner, lineWidth: 2).padding(-3) }
            }
            .shadow(color: .black.opacity(distance == .zero ? 0 : 0.5), radius: 12, y: 6)
            .contentShape(Rectangle())
            .focusable()
            .focused($focus, equals: item.kind)
            .focusEffectDisabled()
            .onChange(of: focus) { if focus == item.kind { selection = item.kind } }
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow, .escape, .deleteForward, Self.deleteKey]) { press($0.key, on: item) }
            .gesture(DragGesture(minimumDistance: canMove ? 3 : .infinity, coordinateSpace: .global)
                .updating($isDragging) { _, state, _ in state = true }
                .onChanged {
                    select(item.kind)
                    drag = (item.kind, $0.translation)
                }
                .onEnded { drop(item, after: $0.translation, on: grid) })
            .simultaneousGesture(TapGesture().onEnded { select(item.kind) })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.kind.name)
            .accessibilityValue("\(item.size.name), column \(item.column + 1), row \(item.row + 1)")
            .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { select(item.kind) }
            .accessibilityActions {
                if canMove {
                    Button("Move left") { move(item.kind, -1, 0) }
                    Button("Move right") { move(item.kind, 1, 0) }
                    Button("Move up") { move(item.kind, 0, -1) }
                    Button("Move down") { move(item.kind, 0, 1) }
                }
            }
            .accessibilityAction(named: "Remove") { change { $0.remove(item.kind) } }
            .position(x: frame.midX + distance.width, y: frame.midY + distance.height)
            .zIndex(distance == .zero ? 0 : 1)
    }

    /// Where the widget will land.
    @ViewBuilder private func target(of kind: StudioKind, on grid: LockScreenGrid) -> some View {
        ForEach(Array(LockScreenSettings.taken.enumerated()), id: \.offset) { _, area in
            let frame = grid.frame(of: area)
            RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.08)).frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
        }
        if let item = settings.items.first(where: { $0.kind == kind }), let wish = drag.map({ wish(for: item, after: $0.distance, on: grid) }),
           let spot = settings.nearestSpot(for: item.size, column: wish.column, row: wish.row, except: kind) {
            let frame = grid.frame(item.size, column: spot.column, row: spot.row)
            RoundedRectangle(cornerRadius: 24 * grid.scale)
                .strokeBorder(.white.opacity(0.85), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                .background(.white.opacity(0.12), in: .rect(cornerRadius: 24 * grid.scale))
                .frame(width: frame.width, height: frame.height).position(x: frame.midX, y: frame.midY)
        }
    }

    private func wish(for item: LockScreenSettings.Item, after distance: CGSize, on grid: LockScreenGrid) -> (column: Double, row: Double) {
        (Double(item.column) + distance.width / grid.cell.width, Double(item.row) + distance.height / grid.cell.height)
    }

    private func drop(_ item: LockScreenSettings.Item, after distance: CGSize, on grid: LockScreenGrid) {
        let wish = wish(for: item, after: distance, on: grid)
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
            drag = nil
            change { $0.move(item.kind, toColumn: wish.column, row: wish.row) }
        }
    }

    private func move(_ kind: StudioKind, _ columns: Int, _ rows: Int) {
        guard canMove else { return }
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { change { $0.nudge(kind, columns: columns, rows: rows) } }
    }

    private func press(_ key: KeyEquivalent, on item: LockScreenSettings.Item) -> KeyPress.Result {
        switch key {
        case .leftArrow: move(item.kind, -1, 0)
        case .rightArrow: move(item.kind, 1, 0)
        case .upArrow: move(item.kind, 0, -1)
        case .downArrow: move(item.kind, 0, 1)
        case .escape: select(nil)
        default:
            select(nil)
            change { $0.remove(item.kind) }
        }
        return .handled
    }
}

/// A tile that can be clicked: a ring for the pointer and for the keyboard.
private struct TileButtonStyle: ButtonStyle {
    let cornerRadius: Double
    @State private var isHovered = false
    @Environment(\.isFocused) private var isFocused

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay { RoundedRectangle(cornerRadius: cornerRadius + 2, style: .continuous).strokeBorder(.white.opacity(isFocused ? 0.95 : isHovered ? 0.6 : 0), lineWidth: isFocused ? 2 : 1).padding(-2) }
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
            .onHover { isHovered = $0 }
    }
}

/// The wallpaper of the Mac, which is also on its lock screen. Only Apple's and the app's are shown here, because
/// macOS would ask for permission before the app may open a picture in somebody's folders.
struct Wallpaper: View {
    let file: URL?
    @State private var picture: CGImage?

    var body: some View {
        Color.clear.overlay {
            if let picture {
                Image(decorative: picture, scale: 1).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color(red: 0.16, green: 0.2, blue: 0.34), Color(red: 0.42, green: 0.34, blue: 0.46)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
        .clipped()
        .task(id: file) { picture = await Self.load(file) }
    }

    static var current: URL? { NSScreen.main.flatMap(NSWorkspace.shared.desktopImageURL) }

    private static func load(_ file: URL?) async -> CGImage? {
        guard let url = file,
              MacWallpaper().scene(of: url) != nil || ["/System/", "/Library/"].contains(where: url.path.hasPrefix) else { return nil }
        return await Task.detached {
            CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { source in
                CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                kCGImageSourceThumbnailMaxPixelSize: 1800] as CFDictionary)
            }
        }.value
    }
}

/// The clock and the picture that macOS will draw, in their real places.
private struct MacOSParts: View {
    let zoom: Double

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.everyMinute) { time in
                VStack(spacing: 0) {
                    Text(time.date, format: .dateTime.weekday().day().month()).font(.system(size: 25 * zoom, weight: .semibold))
                    Text(time.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                        .font(.system(size: 116 * zoom, weight: .semibold)).lineLimit(1)
                }
                .position(x: proxy.size.width / 2, y: proxy.size.height * 0.165)
            }
            Image(systemName: "person.crop.circle.fill").font(.system(size: 46 * zoom))
                .position(x: proxy.size.width / 2, y: proxy.size.height * 0.853)
        }
        .foregroundStyle(.white.opacity(0.6))
    }
}
