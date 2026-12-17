import MACWidgetsCards
import MACWidgetsCore
import MACWidgetsScenes
import SceneKit
import SwiftUI

/// Tells which window the page is in, once it has one: Nimbus walks to that window.
final class PetWindowReader: NSView {
    private let found: (CGRect) -> Void
    init(found: @escaping (CGRect) -> Void) { self.found = found; super.init(frame: .zero) }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window { found(window.frame) }
    }
}

struct PetWindowReporter: NSViewRepresentable {
    let found: (CGRect) -> Void
    func makeNSView(context: Context) -> PetWindowReader { PetWindowReader(found: found) }
    func updateNSView(_ view: PetWindowReader, context: Context) {}
}

struct PetPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    @State private var draft = ""
    @FocusState private var editingName: Bool

    private var pet: PetSettings { model.data.pet }

    var body: some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 12) {
                NimbusPreview(look: pet.look, shape: pet.shape)
                    .frame(width: 344, height: 300)
                    .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 24))
                    .accessibilityLabel("\(pet.name), your desktop pet")
                Text("\(pet.name) walks on your windows, floats, and reacts to what happens. Click it, drag it, or double-click it to come here.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 344)
            panel.frame(maxWidth: 400, alignment: .leading).vibePanel(model.data.studio.vibe)
        }
        .onAppear { draft = pet.name }
        .background(PetWindowReporter { frame in NotificationCenter.default.post(name: PetScreen.petPageOpened, object: NSValue(rect: frame)) })
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: binding(\.roams)) { Text("\(pet.name) walks on my screen").frame(maxWidth: .infinity, alignment: .leading) }
                .toggleStyle(.switch)
            if let until = pet.hiddenUntil, until > .now {
                HStack {
                    Text("Hidden until \(until.formatted(date: .omitted, time: .shortened))").foregroundStyle(.secondary)
                    Button("Show now") { model.showPet() }
                }
            }
            LabeledContent("Name") {
                TextField("Name", text: $draft, prompt: Text(PetSettings.standardName))
                    .focused($editingName).onSubmit(saveName).frame(maxWidth: 200)
            }
            .onChange(of: editingName) { _, editing in if !editing { saveName() } }
            Picker("Size", selection: binding(\.size)) {
                Text("Small").tag(PetSize.small); Text("Medium").tag(PetSize.medium); Text("Large").tag(PetSize.large)
            }
            .pickerStyle(.segmented)
            Picker("Shape", selection: binding(\.shape)) {
                Text("Automatic").tag(PetShape?.none)
                ForEach(PetShape.allCases) { shape in Text(shape.name).tag(Optional(shape)) }
            }
            Picker("Look", selection: binding(\.look)) {
                Text("Automatic").tag(PetLook?.none)
                ForEach(PetLook.allCases) { look in Text(look.name).tag(Optional(look)) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Picker("Personality", selection: binding(\.personality)) {
                    ForEach(PetPersonality.allCases, id: \.self) { personality in Text(personality.title).tag(personality) }
                }
                Text(pet.personality.blurb).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Text("Nimbus remembers where it likes to rest, on this Mac only.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Forget favourite places") { model.forgetFavourites() }
            }
            Picker("Arrives on another desktop", selection: binding(\.entrance)) {
                Text("Random").tag(PetEntrance?.none)
                ForEach(PetEntrance.allCases, id: \.self) { entrance in Text(entrance.name).tag(Optional(entrance)) }
            }
            Toggle(isOn: binding(\.quietFocus)) { Text("Stay still while I focus").frame(maxWidth: .infinity, alignment: .leading) }
                .toggleStyle(.switch)
            if pet.quietFocus {
                VStack(alignment: .leading, spacing: 6) {
                    Text("To read during macOS Focus too, add two automations in Shortcuts › Automation: When Focus turns on, Open URL; when it turns off, Open URL. Paste these links:")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button("Copy “on” link") { copy(DeepLink.petFocus(true).url) }
                        Button("Copy “off” link") { copy(DeepLink.petFocus(false).url) }
                    }
                    .controlSize(.small)
                }
            }
            Toggle(isOn: binding(\.sleepsOnSaver)) { Text("Sleeps on the screen saver and lock screen").frame(maxWidth: .infinity, alignment: .leading) }
                .toggleStyle(.switch)
            Toggle(isOn: binding(\.sleepsAtNight)) { Text("Sleeps at night (23:00–7:00)").frame(maxWidth: .infinity, alignment: .leading) }
                .toggleStyle(.switch)
            Toggle(isOn: binding(\.breakReminder)) { Text("Reminds me to take a break after 90 minutes").frame(maxWidth: .infinity, alignment: .leading) }
                .toggleStyle(.switch)
            Toggle(isOn: binding(\.hidesWhileSharing)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hide while I share my screen")
                    Text("\(pet.name) stays hidden until you switch this off.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            Toggle(isOn: binding(\.calm)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Calm")
                    Text("Moves about two minutes in every ten, and keeps still the rest. Saves battery.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Text("Where \(pet.name) goes").font(.headline)
                Toggle(isOn: binding(\.usesWindows)) { Text("Walks on windows").frame(maxWidth: .infinity, alignment: .leading) }
                Toggle(isOn: binding(\.usesWidgets)) { Text("Sits on desktop widgets").frame(maxWidth: .infinity, alignment: .leading) }
                Toggle(isOn: binding(\.climbs)) { Text("Climbs walls and hangs from the top").frame(maxWidth: .infinity, alignment: .leading) }
                Toggle(isOn: binding(\.seesSystem)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sees the Dock and text cursor")
                        Text("macOS asks for Accessibility when you switch this on. Only positions are read, never any text.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .toggleStyle(.switch)
        }
    }

    private func binding<Value>(_ path: WritableKeyPath<PetSettings, Value>) -> Binding<Value> {
        Binding(get: { pet[keyPath: path] }, set: { value in model.update { $0.pet[keyPath: path] = value } })
    }

    private func copy(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }

    private func saveName() {
        model.update { $0.pet.name = draft }
        draft = model.data.pet.name
    }
}

/// Nimbus alive in the page: its own small mind, staying in place.
struct NimbusPreview: NSViewRepresentable {
    let look: PetLook?
    let shape: PetShape?

    func makeCoordinator() -> Driver { Driver() }
    func makeNSView(context: Context) -> NSView {
        let host = NSView()
        context.coordinator.attach(host)
        return host
    }
    func updateNSView(_ view: NSView, context: Context) { context.coordinator.fixedLook = look; context.coordinator.fixedShape = shape }
    static func dismantleNSView(_ view: NSView, coordinator: Driver) { coordinator.stop() }

    /// Nimbus's own small mind, in place. A new picture only when something visible changed.
    @MainActor final class Driver {
        static func shouldAnimate(_ view: NSView, windowVisible: Bool) -> Bool {
            guard windowVisible, !view.visibleRect.isEmpty,
                  let content = view.window?.contentView else { return false }
            return content.bounds.intersects(view.convert(view.bounds, to: content))
        }

        var fixedLook: PetLook?, fixedShape: PetShape?
        private var view: NimbusView?, timer: Timer?
        private var preparation: Task<Void, Never>?
        private var brain = PetBrain(seed: UInt64.random(in: 1...UInt64.max)), random = SeededRandom(seed: UInt64.random(in: 1...UInt64.max))
        private var motion = PetMotion(rig: PetRig()), blinker = Blinker()
        private var plan = PetPlan(activity: .wave, seconds: 2, direction: 1, speed: 1), age = 0.0, time = 0.0
        /// SceneKit finishes its shaders in the background, so the first seconds are drawn in full.
        private var gate = PetDrawGate(), appliedAt = 0.0

        func attach(_ host: NSView) {
            preparation = Task { [weak self, weak host] in
                await NimbusNode.prepare(PetShape.allCases)
                guard !Task.isCancelled, let self, let host else { return }
                let view = NimbusView(stage: NimbusStage(shape: fixedShape ?? .cloud, look: fixedLook ?? .pearl))
                view.frame = host.bounds
                view.autoresizingMask = [.width, .height]
                host.addSubview(view)
                self.view = view
                timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.step(1.0 / 30) } }
            }
        }

        func stop() {
            preparation?.cancel()
            preparation = nil
            timer?.invalidate()
            timer = nil
        }

        private func step(_ dt: Double) {
            guard let view, let window = view.window, !NSApp.isHidden, window.isOnActiveSpace,
                  Self.shouldAnimate(view, windowVisible: window.isVisible && !window.isMiniaturized && window.occlusionState.contains(.visible)) else {
                timer?.fireDate = Date(timeIntervalSinceNow: 0.25)
                return
            }
            time += dt; age += dt
            let hour = Calendar.current.component(.hour, from: .now)
            let calm = PetSignals(habitsDone: 0, habitsTotal: 0, goalsReached: 0, commitsToday: 0, songPlaying: false, focus: .idle, paused: false,
                                  focusLeft: nil, feeling: nil, weather: .clear, temperature: nil, hour: hour, snowTheme: false, awaySeconds: 0,
                                  battery: nil, charging: false)
            if age >= plan.seconds {
                // Stays in place: actions that travel are shown on the spot.
                plan = brain.next(calm, quietFocus: true, reduceMotion: false, busy: false); age = 0
                plan.seconds = min(plan.seconds, 6)
            }
            motion.step(toward: PetRig.target(for: plan.activity, phase: age, signals: calm), spring: .gentle, dt: dt)
            let look = fixedLook ?? PetLook.automatic(calm, action: plan.activity), shape = fixedShape ?? .cloud
            let frame = PetFrame(rig: motion.rig, blink: blinker.step(dt: dt, random: &random), look: look, shape: shape,
                                 size: view.bounds.height, still: !plan.activity.moves)
            view.breathe(frame.breathing)
            guard gate.shouldDraw(frame, dt: dt, visible: true, surfaceChanged: view.wantsPicture) else { return }
            view.stage.reshape(shape, look: look)
            view.stage.nimbus.apply(frame.rig, blink: frame.blink, look: look, dt: time - appliedAt, time: time)
            appliedAt = time
            view.draw(time: time)
        }
    }
}

struct MoodsPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    @State private var chosenDay: Day?
    @State private var year: Int?
    @Environment(\.colorScheme) private var scheme

    private var today: Day { model.today }
    private var day: Day { chosenDay.map { $0 <= today ? $0 : today } ?? today }
    private var shownYear: Int { min(max(year ?? today.year, firstYear), today.year) }
    /// Back to the first year with a mood, or this year when there is none.
    private var firstYear: Int { min(model.data.firstMoodYear ?? today.year, today.year) }

    var body: some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 18) {
                LiveCard(kind: .moods, family: .systemLarge, model: model, gitHub: gitHub)
                LiveCard(kind: .moods, family: .systemMedium, model: model, gitHub: gitHub)
                Button("Style these widgets", systemImage: "slider.horizontal.3") { model.openStudio(.moods) }
                    .buttonStyle(AddLinkStyle())
            }
            .frame(width: 344)
            panel.frame(maxWidth: 560, alignment: .leading).vibePanel(model.data.studio.vibe)
        }
    }

    private func label(_ day: Day) -> String {
        day == today ? "today" : day.startOfDay().formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private var panel: some View {
        let mood = model.data.mood(on: day)
        return VStack(alignment: .leading, spacing: 16) {
            Text("How was \(label(day))?").font(.title3.weight(.semibold))
            HStack(spacing: 8) {
                ForEach(MoodLevel.allCases) { level in
                    Button { model.setMood(level, on: day) } label: {
                        VStack(spacing: 4) {
                            Image(systemName: level.symbol).symbolRenderingMode(.hierarchical).font(.system(size: 20))
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(level.color(dark: scheme == .dark)).opacity(mood == level ? 1 : 0.3))
                                .overlay(Circle().strokeBorder(Color.primary.opacity(mood == level ? 0.85 : 0), lineWidth: 2))
                            Text(level.name).font(.callout)
                        }
                        .frame(minWidth: 56).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(KeyEquivalent(Character(String(level.rawValue))), modifiers: [])
                    .accessibilityLabel(level.name)
                    .accessibilityAddTraits(mood == level ? .isSelected : [])
                    .help("\(level.name) (key \(level.rawValue))")
                }
            }
            HStack {
                if mood != nil { Button("Remove this mood") { model.setMood(nil, on: day) } }
                if day != today { Button("Back to today") { chosenDay = nil } }
            }
            .controlSize(.small)
            Divider()
            HStack {
                Button { year = shownYear - 1 } label: { Image(systemName: "chevron.left") }
                    .disabled(shownYear <= firstYear).accessibilityLabel("Year before")
                Text(String(shownYear)).font(.headline).monospacedDigit()
                Button { year = shownYear + 1 } label: { Image(systemName: "chevron.right") }
                    .disabled(shownYear >= today.year).accessibilityLabel("Next year")
                Spacer()
                Text("Click a day to change it.").font(.callout).foregroundStyle(.quiet)
            }
            .buttonStyle(.borderless)
            grid
            counts
            Text("Moods stay on this Mac and are never sent anywhere.").font(.callout).foregroundStyle(.quiet)
        }
    }

    private static let months = Calendar.current.veryShortMonthSymbols

    private var grid: some View {
        let moods = model.data.moods(in: shownYear)
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(1...12, id: \.self) { month in
                HStack(spacing: 2) {
                    Text(Self.months[month - 1]).font(.caption2).foregroundStyle(.quiet).frame(width: 14, alignment: .leading)
                    ForEach((1...31).compactMap { Day(String(format: "%04d-%02d-%02d", shownYear, month, $0)) }, id: \.self) { cellDay in
                        cell(cellDay, moods[cellDay])
                    }
                }
            }
        }
    }

    private func cell(_ cellDay: Day, _ mood: MoodLevel?) -> some View {
        let isFuture = cellDay > today
        return Button { chosenDay = cellDay } label: {
            RoundedRectangle(cornerRadius: 3)
                .fill(mood.map { AnyShapeStyle($0.color(dark: scheme == .dark)) } ?? AnyShapeStyle(Color.primary.opacity(isFuture ? 0.04 : 0.1)))
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.primary.opacity(cellDay == day ? 0.9 : 0), lineWidth: 1.5))
                .frame(width: 13, height: 13)
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityLabel("\(cellDay.startOfDay().formatted(.dateTime.day().month(.wide))): \(mood?.name ?? "no mood")")
        .help(cellDay.startOfDay().formatted(.dateTime.day().month(.wide)) + (mood.map { ": \($0.name)" } ?? ""))
    }

    /// The same numbers as the colours, as text.
    private var counts: some View {
        let counts = model.data.moodCounts(in: shownYear)
        return HStack(spacing: 18) {
            ForEach(MoodLevel.allCases.reversed()) { level in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3).fill(level.color(dark: scheme == .dark)).frame(width: 12, height: 12)
                    Text("\(level.name) \(counts[level] ?? 0)").font(.callout).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
