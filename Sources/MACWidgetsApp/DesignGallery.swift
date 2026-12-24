import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

/// A page of every redesign token, for checking the design system. It opens only when the app starts with
/// `--args -designGallery YES`; nobody using the app normally ever sees it.
@MainActor enum DesignGallery {
    static let defaultsKey = "designGallery"
    private static var window: NSWindow?

    static func isRequested(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: defaultsKey) }

    static func openWindow() {
        if let window { window.makeKeyAndOrderFront(nil); return }
        let shown = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 720),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        shown.title = "Design gallery"
        shown.isReleasedWhenClosed = false
        shown.contentView = NSHostingView(rootView: DesignGalleryView())
        shown.center()
        shown.makeKeyAndOrderFront(nil)
        NSApp.activate()
        window = shown
    }
}

/// The gallery with its controls: every appearance setting can be tried without changing the Mac's own settings.
struct DesignGalleryView: View {
    @State private var dark = false
    @State private var reduceTransparency = false
    @State private var increaseContrast = false
    @State private var highContrastGlass = false
    @State private var lowPower = false
    @State private var textSize = TextSize.standard

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Toggle("Dark", isOn: $dark)
                Toggle("Reduce Transparency", isOn: $reduceTransparency)
                Toggle("Increase Contrast", isOn: $increaseContrast)
                Toggle("High-contrast glass", isOn: $highContrastGlass)
                Toggle("Low Power", isOn: $lowPower)
                Picker("Text size", selection: $textSize) {
                    ForEach(TextSize.allCases, id: \.self) { Text(DesignGalleryContent.label(for: $0)).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 280)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .padding(12)
            Divider()
            ScrollView { DesignGalleryContent() }
        }
        .environment(\.designAppearanceOverride, DesignAppearance(dark: dark, reduceTransparency: reduceTransparency,
                                                                  increaseContrast: increaseContrast, highContrastGlass: highContrastGlass, lowPower: lowPower))
        .environment(\.designTextSize, textSize)
        .environment(\.colorScheme, dark ? .dark : .light)
    }
}

/// Every section of the gallery. Appearance and text size come from the environment.
struct DesignGalleryContent: View {
    enum Backdrop: String, CaseIterable { case gradient = "Gradient", white = "White", black = "Black" }

    @Environment(\.designAppearance) private var appearance
    @Environment(\.designTextSize) private var textSize
    @State private var backdrop = Backdrop.gradient
    @State private var moved: Set<String> = []
    @State private var fieldText = "GATE exam"
    @State private var dateText = "31 Feb"
    @State private var showOnDesktop = true
    @State private var hideWhileSharing = false
    @State private var look = 2
    @State private var water = 5
    @State private var sheetOpen = false

    static func label(for size: TextSize) -> String {
        switch size {
        case .smaller: "Smaller"
        case .standard: "Default"
        case .larger: "Larger"
        case .largest: "Largest"
        }
    }

    private var dark: Bool { appearance.dark }
    private var primary: Color { .token(.textPrimary, dark: dark) }
    private var secondary: Color { .token(.textSecondary, dark: dark) }

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            section("Colours") { colours }
            section("Glass") { glass }
            section("Type") { type }
            section("Space, corners and icons") { shapes }
            section("Elevation") { elevation }
            section("Motion") { motion }
            section("Components") { components }
            section("Live pages") { live }
        }
        .padding(32)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.token(.base, dark: dark))
        .environment(\.colorScheme, dark ? .dark : .light)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).designType(.title).foregroundStyle(primary)
            content()
        }
    }

    private func hex(_ rgba: RGBA) -> String { String(format: "#%06X", rgba.hex) + (rgba.alpha < 1 ? String(format: " at %.0f%%", rgba.alpha * 100) : "") }

    private var colours: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(ColorToken.allCases, id: \.self) { token in
                HStack(spacing: 12) {
                    Text(String(describing: token)).designType(.body).foregroundStyle(primary).frame(width: 170, alignment: .leading)
                    ForEach([false, true], id: \.self) { night in
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 6).fill(Color.token(token, dark: night)).frame(width: 44, height: 26)
                                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.gray.opacity(0.3)))
                            Text(hex(token.value(dark: night))).designType(.callout).foregroundStyle(secondary)
                        }
                        .frame(width: 220, alignment: .leading)
                    }
                }
            }
        }
    }

    private var glass: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Behind the glass", selection: $backdrop) {
                ForEach(Backdrop.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 320)
            HStack(spacing: 16) {
                ForEach(GlassLevel.allCases, id: \.self) { level in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(describing: level).capitalized).designType(.headline).foregroundStyle(primary)
                        Text("GATE is 47 days away.").designType(.callout).foregroundStyle(secondary)
                    }
                    .padding(16)
                    .frame(width: 190, height: 110, alignment: .topLeading)
                    .glass(level, cornerRadius: RadiusToken.sheet.rawValue)
                }
            }
            .padding(24)
            .background(backdropView)
            .environment(\.designBackdrop, backdropColor)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var backdropColor: RGBA {
        switch backdrop {
        // The gradient's brightest colour: the worst case for light text, so the legibility floor shows.
        case .gradient: RGBA(hex: 0xF2B38F)
        case .white: RGBA(hex: 0xFFFFFF)
        case .black: RGBA(hex: 0x000000)
        }
    }

    @ViewBuilder private var backdropView: some View {
        switch backdrop {
        case .gradient:
            LinearGradient(colors: [Color(RGBA(hex: 0xF2B38F)), Color(RGBA(hex: 0x8FA9D6)), Color(RGBA(hex: 0x4A5E86))], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .white: Color.white
        case .black: Color.black
        }
    }

    private var type: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(TypeToken.allCases, id: \.self) { token in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text("\(String(describing: token)) \(Int(token.size(textSize).rounded())) pt").designType(.caption).foregroundStyle(secondary).frame(width: 110, alignment: .leading)
                    Text("Good morning, Maya. 47 days").designType(token).foregroundStyle(primary)
                }
            }
        }
    }

    private var shapes: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(SpaceToken.allCases, id: \.self) { space in
                HStack(spacing: 12) {
                    Text("\(Int(space.rawValue)) pt").designType(.caption).foregroundStyle(secondary).frame(width: 60, alignment: .leading)
                    RoundedRectangle(cornerRadius: 2).fill(Color.token(.brandBlue, dark: dark)).frame(width: space.rawValue * 4, height: 8)
                }
            }
            HStack(spacing: 16) {
                ForEach(RadiusToken.allCases, id: \.self) { radius in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: min(radius.rawValue, 30), style: .continuous).fill(Color.token(.brandPeach, dark: dark)).frame(width: 60, height: 60)
                        Text(String(describing: radius)).designType(.caption).foregroundStyle(secondary)
                    }
                }
            }
            HStack(spacing: 20) {
                ForEach(IconSize.allCases, id: \.self) { size in
                    VStack(spacing: 6) {
                        Image(systemName: "calendar").font(.system(size: size.rawValue)).foregroundStyle(Color.token(.brandBlue, dark: dark))
                        Text("\(String(describing: size)) \(Int(size.rawValue)) pt").designType(.caption).foregroundStyle(secondary)
                    }
                }
            }
        }
    }

    private var elevation: some View {
        HStack(spacing: 24) {
            ForEach(Elevation.allCases.filter { $0 != .e0 }, id: \.self) { level in
                Text(String(describing: level)).designType(.headline).foregroundStyle(primary)
                    .frame(width: 140, height: 80)
                    .background(RoundedRectangle(cornerRadius: RadiusToken.sheet.rawValue).fill(Color.token(.base, dark: dark)))
                    .elevation(level)
            }
        }
        .padding(.vertical, 12)
    }

    private var components: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Button("Start focus") {}.crystalButton(.primary)
                Button("Cancel") {}.crystalButton(.secondary)
                Button("Delete goal") {}.crystalButton(.destructive)
                Button {} label: { Image(systemName: "plus") }.crystalButton(.icon).accessibilityLabel("Add")
                Button("Save") {}.crystalButton(.primary).disabled(true)
            }
            HStack(spacing: 10) {
                Button("Add") {}.crystalButton(.secondary, small: true)
                Button("Save") {}.crystalButton(.primary).buttonFeedback(.loading)
                Button("Save") {}.crystalButton(.primary).buttonFeedback(.success("Saved"))
            }
            HStack(alignment: .top, spacing: 16) {
                CrystalField("Title", text: $fieldText).frame(width: 240)
                CrystalField("Date", text: $dateText, error: "Pick a real date, like 7 Feb.").frame(width: 240)
                CrystalField("Locked", text: .constant("Not editable")).disabled(true).frame(width: 200)
            }
            VStack(spacing: 8) {
                Toggle("Show on desktop", isOn: $showOnDesktop).toggleStyle(CrystalToggleStyle())
                Toggle("Hide while I share my screen", isOn: $hideWhileSharing).toggleStyle(CrystalToggleStyle())
            }
            .frame(width: 360)
            HStack(spacing: 20) {
                CrystalSegmented("Look", selection: $look, options: [(0, "Light"), (1, "Dark"), (2, "Automatic")]).frame(width: 280)
                CrystalStepper("Water", value: $water, range: 0...8)
            }
            HStack(spacing: 8) {
                ForEach(ChipTone.allCases, id: \.self) { CrystalChip(String(describing: $0), tone: $0) }
            }
            VStack(spacing: 8) {
                componentRow("GATE", detail: "Sun, 7 Feb", chip: CrystalChip("47 days"))
                componentRow("Final report", detail: "Sun, 27 Dec", chip: CrystalChip("5 days", tone: .urgent))
            }
            .frame(width: 480)
            Toast("Final report deleted.", actionTitle: "Undo") {}
            Button("Erase all data") { sheetOpen = true }.crystalButton(.destructive)
        }
        .frame(maxWidth: .infinity, minHeight: 440, alignment: .leading)
        .glassSheet(isPresented: $sheetOpen, title: "Erase all data?", takesFocus: false) {
            ConfirmationContent(question: "Your goals, habits and moods on this Mac will be gone.", actionTitle: "Erase all data",
                                onConfirm: { sheetOpen = false }, onCancel: { sheetOpen = false })
        }
    }

    private func componentRow(_ title: String, detail: String, chip: CrystalChip) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).designType(.headline).foregroundStyle(primary)
                Text(detail).designType(.callout).foregroundStyle(secondary)
            }
            Spacer()
            chip
        }
        .row()
    }

    /// On calm glass, and over a flake that is as white as it gets.
    private var live: some View {
        HStack(alignment: .top, spacing: 16) {
            liveColumn
            if dark { liveColumn.padding(16).background(Color.white).environment(\.designBackdrop, RGBA(hex: 0xFFFFFF)) }
        }
    }

    private var liveColumn: some View {
        VStack(spacing: 8) {
            HeroBlock {
                VStack(alignment: .leading, spacing: 4) {
                    Text("3 commits today").designType(.display).foregroundStyle(primary)
                    Text("5 days in a row. Target 2 a day.").designType(.body).foregroundStyle(secondary)
                }
            }
            HeroBlock { LiveLineView(LiveLine("Connect GitHub to count your commits.", detail: "Your sign-in stays in the Keychain of this Mac.", action: .connectGitHub), inHero: true) { _ in } }
            HeroBlock { LiveLineView(LiveLine("GitHub needs your access again.", action: .reconnectGitHub, isProblem: true), inHero: true) { _ in } }
            LiveLineView(LiveLine("No internet connection. The counts are from 09:35.", action: .syncGitHub, isProblem: true), inHero: false) { _ in }
            ValueRow("Player", value: "Music")
            SettingRow("Daily target") { CrystalStepper("Daily target", value: $water, range: 1...100, unit: "commits", one: "commit", repeats: true) }
            SettingRow("Units") { CrystalSegmented("Units", selection: $look, options: [(0, "Celsius"), (2, "Fahrenheit")]).frame(width: 200) }
        }
        .frame(width: 430)
    }

    private var motion: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(MotionToken.allCases, id: \.self) { token in
                let name = String(describing: token)
                HStack(spacing: 16) {
                    Button(name.capitalized) {
                        withAnimation(.token(token, lowPower: appearance.lowPower)) {
                            if moved.contains(name) { moved.remove(name) } else { moved.insert(name) }
                        }
                    }
                    .frame(width: 90, alignment: .leading)
                    Text("47 days").designType(.chip).foregroundStyle(Color.token(.onAccent, dark: dark))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(Color.token(.brandBlue, dark: dark)))
                        .offset(x: moved.contains(name) ? 240 : 0)
                }
            }
        }
    }
}
