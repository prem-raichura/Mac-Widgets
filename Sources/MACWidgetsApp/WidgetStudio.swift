import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

struct WidgetStudio: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    @Environment(WeatherService.self) private var weatherService: WeatherService?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var settings: StudioSettings
    @State private var kind: StudioKind
    @State private var size = WidgetFamily.systemMedium
    @State private var contentTab: Bool
    @State private var imports: [UUID: Data] = [:]
    @State private var image: CGImage?
    @State private var photoError = false
    @State private var tomorrow = false
    @State private var sample = false
    @State private var sampleData = AppData.sample

    init(model: AppModel, gitHub: GitHubAccount, songs: SongWatcher, kind: StudioKind = .heatmap) {
        self.model = model
        self.gitHub = gitHub
        self.songs = songs
        _kind = State(initialValue: kind)
        _contentTab = State(initialValue: kind.isGitHub)
        _settings = State(initialValue: model.data.studio)
    }

    private var look: Binding<WidgetLook> {
        Binding(get: { settings.look(kind) }, set: { settings.setLook($0, for: kind) })
    }

    private var motion: Animation? {
        reduce || settings.look(kind).motion == .off ? nil : .smooth(duration: 0.3)
    }

    private var hasContent: Bool { ![.today, .year, .list, .deadlines, .song, .greeting].contains(kind) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                preview
                Divider()
                VStack(spacing: 0) {
                    if hasContent {
                        Picker("Customize", selection: $contentTab) {
                            Text("Style").tag(false)
                            Text("Content").tag(true)
                        }
                        .pickerStyle(.segmented).labelsHidden().padding(.horizontal, 22).padding(.top, 18)
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            if contentTab && kind.isGitHub {
                                GitHubPanel(account: gitHub, goal: $settings.github, showsGoal: kind == .commits)
                            } else if contentTab && hasContent {
                                StudioContent(data: model.data, kind: kind, settings: $settings)
                            } else { appearance }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(22)
                    }.scrollBounceBehavior(.basedOnSize)
                    .id("\(kind.rawValue)-\(contentTab)")
                }
                .frame(width: 342)
            }
            Divider()
            footer
        }
        .frame(width: 742, height: 574)
        .onAppear { refreshImage() }
        .onChange(of: kind) {
            if !kind.sizes.contains(size) { size = kind.sizes[0] }
            if !hasContent { contentTab = false }
            // Without a connection there is nothing to style yet.
            if kind.isGitHub && gitHub.state != .connected { contentTab = true }
            tomorrow = false
            refreshImage()
        }
        .onChange(of: settings.look(kind).photo) { refreshImage() }
        .alert("Couldn’t open this photo", isPresented: $photoError) {
            Button("OK") {}
        } message: { Text("Choose a readable JPEG, PNG or HEIC file.") }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "slider.horizontal.3").font(.title3).foregroundStyle(.planner)
            Text("Widget Studio").font(.system(size: 17, weight: .semibold))
            Spacer()
            Picker("Widget", selection: $kind) {
                ForEach(StudioKind.allCases) { widget in Text(widget.name).tag(widget) }
            }.frame(width: 236)
        }.padding(.horizontal, 22).frame(height: 60)
    }

    /// Day widgets are shown at the start of the day; the Greeting at the time, as on the desktop.
    static func previewDate(kind: StudioKind, today: Day, tomorrow: Bool, now: Date, calendar: Calendar = .current) -> Date {
        if kind == .greeting { return tomorrow ? calendar.date(byAdding: .day, value: 1, to: now) ?? now : now }
        return (tomorrow ? today.adding(1) : today).startOfDay(calendar: calendar)
    }

    private var preview: some View {
        let style = settings.look(kind)
        var data = sample ? sampleData : model.data
        data.studio = settings
        let date = Self.previewDate(kind: kind, today: model.today, tomorrow: tomorrow, now: .now)
        let entry = GoalEntry(date: date, data: data, photo: image, github: sample ? .sample : gitHub.activity,
                              song: sample ? .sample : songs.song, cover: sample ? nil : model.cover(songs.song),
                              weather: sample ? .sample : weatherService?.weather ?? Store().loadWeather())
        let family = kind.sizes.contains(size) ? size : kind.sizes[0]
        return VStack(spacing: 8) {
            HStack {
                Picker("Preview data", selection: $sample) {
                    Text("My data").tag(false)
                    Text("Sample").tag(true)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 158)
                Spacer()
                Picker("Preview day", selection: $tomorrow.animation(motion)) {
                    Text("Today").tag(false)
                    Text("Tomorrow").tag(true)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 164)
                .help("Preview the next day without changing your data")
            }
            .padding(.horizontal, 24)
            ZStack {
                WidgetCard(kind: kind, entry: entry, family: family, preview: true)
                    .id(kind)
                    .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.primary.opacity(0.08)) }
                    .shadow(color: .black.opacity(0.14), radius: 16, y: 9)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(motion, value: kind)
            .animation(motion, value: size)
            .animation(motion, value: style)
            .animation(motion, value: sample)
            if kind.sizes.count > 1 {
                Picker("Preview size", selection: Binding(get: { family }, set: { size = $0 })) {
                    ForEach(kind.sizes, id: \.self) { s in
                        Text(s == .systemSmall ? "Small" : s == .systemMedium ? "Medium" : "Large").tag(s)
                    }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: kind.sizes.count == 3 ? 246 : 174)
            } else { Text(kind.sizes[0] == .systemMedium ? "Medium" : "Small").font(.callout).foregroundStyle(.quiet) }
            Text(sample ? "Sample preview only" : "All copies of \(kind.name) share these settings.")
                .font(.caption).foregroundStyle(.quiet)
            if kind == .greeting {
                HStack(spacing: 8) {
                    TextField("Name", text: Binding(get: { settings.greetingName ?? "" }, set: { settings.greetingName = $0 }))
                        .textFieldStyle(.roundedBorder).frame(width: 180)
                    Text("Shown after “hi”. It stays on this Mac.").font(.caption).foregroundStyle(.quiet)
                }
            }
        }
        .padding(.vertical, 13)
        .background {
            ZStack {
                Color(nsColor: .underPageBackgroundColor)
                RadialGradient(colors: [style.accent.color(dark: true).opacity(0.28), .clear],
                               center: .topLeading, startRadius: 0, endRadius: 460)
                RadialGradient(colors: [style.accent.color(dark: false).opacity(0.14), .clear],
                               center: .bottomTrailing, startRadius: 0, endRadius: 350)
            }
        }
    }

    @ViewBuilder private var appearance: some View {
        let value = look.wrappedValue
        if kind.hasSentence {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading(title: "Layout")
                Picker("Layout", selection: look.layout) {
                    Text("Standard").tag(WidgetLook.Layout.standard)
                    Text("Sentence").tag(WidgetLook.Layout.sentence)
                }
                .pickerStyle(.segmented).labelsHidden()
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: "Typeface")
            HStack(spacing: 6) {
                ForEach(WidgetLook.Face.allCases, id: \.self) { face in
                    let chosen = face == value.font
                    Button { look.font.wrappedValue = face } label: {
                        VStack(spacing: 3) {
                            Text("Aa").font(face.font(size: 21, weight: .regular))
                            Text(face.rawValue.capitalized).font(.system(size: 11, weight: .medium))
                        }
                        .frame(maxWidth: .infinity, minHeight: 53)
                        .background(chosen ? Color.plannerFill.opacity(0.1) : Color.primary.opacity(0.045),
                                    in: .rect(cornerRadius: 11))
                        .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(chosen ? AnyShapeStyle(.planner) : AnyShapeStyle(.clear), lineWidth: 1.5) }
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    .accessibilityLabel(face.rawValue.capitalized)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
            Picker("Weight", selection: look.weight) {
                ForEach(WidgetLook.Weight.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }.labelsHidden().pickerStyle(.segmented)
        }
        HStack {
            SectionHeading(title: "Accent")
            Spacer()
            ForEach(WidgetLook.Accent.allCases, id: \.self) { color in
                Button { look.accent.wrappedValue = color } label: {
                    Circle().fill(color.color(dark: false))
                        .overlay {
                            if value.accent == color {
                                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                            }
                        }
                        .frame(width: 22, height: 22).padding(3).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(color.rawValue.capitalized).accessibilityLabel(color.rawValue.capitalized)
                .accessibilityAddTraits(value.accent == color ? .isSelected : [])
            }
        }
        Divider()
        VStack(alignment: .leading, spacing: 9) {
            SectionHeading(title: "Background")
            Picker("Background", selection: Binding(get: { value.background }, set: { surface in
                // The panel waits until SwiftUI has finished with the click: opened inside it, the panel never shows
                // and the app waits for it.
                if surface == .photo && (image == nil || value.photo == nil) { DispatchQueue.main.async { pickPhoto() } }
                else { look.background.wrappedValue = surface }
            })) {
                ForEach(WidgetLook.Surface.allCases.filter { ($0 != .theme || settings.vibe.shows(.widgets)) && ($0 != .cover || kind == .song) }, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }.pickerStyle(.segmented).labelsHidden()
            if value.background == .photo {
                HStack {
                    Button("Choose photo…", systemImage: "photo", action: pickPhoto)
                    Spacer()
                    Button("Remove") { look.background.wrappedValue = .plain }
                }
                if image == nil { Text("Photo unavailable. Choose a replacement.").font(.caption) }
                Picker("Crop", selection: look.position) {
                    Text("Start").tag(WidgetLook.Position.start)
                    Text("Center").tag(WidgetLook.Position.center)
                    Text("End").tag(WidgetLook.Position.end)
                }.pickerStyle(.segmented)
                Slider(value: look.dim, in: WidgetLook.dimmingRange) { Text("Dim") }
                Text("Saved locally. Full-colour widgets can show photos.").font(.caption).foregroundStyle(.quiet)
            }
        }
        if [.heatmap, .habitMap, .contributions].contains(kind) {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Cells", selection: look.shape) {
                    Text("Squares").tag(WidgetLook.Cell.squares)
                    Text("Dots").tag(WidgetLook.Cell.dots)
                }.pickerStyle(.segmented)
                Slider(value: look.spacing, in: 0.06...0.35) { Text("Spacing") }
            }
        }
        Picker("Motion", selection: look.motion) {
            ForEach(WidgetLook.Motion.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
        }.pickerStyle(.segmented)
        if reduce {
            Text("Reduce Motion is on.").font(.caption).foregroundStyle(.quiet)
        }
    }

    private var footer: some View {
        HStack {
            Menu("Copy style from") {
                ForEach(StudioKind.allCases.filter { $0 != kind }) { source in
                    Button(source.name) { settings.setLook(settings.look(source), for: kind) }
                }
            }.fixedSize()
            Button("Reset style") { settings.resetLook(kind) }
            Spacer()
            Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
            Button("Save") {
                if model.saveStudio(settings, imports: imports) { dismiss() }
            }
            .buttonStyle(.glassProminent)
            .tint(.plannerFill)
            .keyboardShortcut(.defaultAction)
        }.padding(.horizontal, 22).frame(height: 58)
    }

    private func refreshImage() {
        let id = settings.look(kind).photo
        image = id.flatMap { imports[$0] }.flatMap(BackgroundPhoto.decode) ?? model.photo(id)
    }

    private func pickPhoto() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.jpeg, .png, .heic]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let bytes = try BackgroundPhoto.prepare(url)
            let id = UUID()
            imports[id] = bytes
            var style = look.wrappedValue
            style.photo = id
            style.background = .photo
            look.wrappedValue = style
            refreshImage()
            imports = imports.filter { settings.photos.contains($0.key) }
        } catch { photoError = true }
    }
}
