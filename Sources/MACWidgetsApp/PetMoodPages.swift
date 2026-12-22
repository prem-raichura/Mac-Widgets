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

/// Nimbus alive in the page: its own small mind, staying in place.
struct NimbusPreview: NSViewRepresentable {
    let look: PetLook?
    let shape: PetShape?
    let action: PetActivity?
    let paused: Bool
    let reduced: Bool
    let intensity: Double
    var saving = false

    func makeCoordinator() -> Driver { Driver() }
    func makeNSView(context: Context) -> NSView {
        let host = NSView()
        context.coordinator.attach(host)
        return host
    }
    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.update(self)
    }
    static func dismantleNSView(_ view: NSView, coordinator: Driver) { coordinator.stop() }

    /// Nimbus's own small mind, in place. A new picture only when something visible changed.
    @MainActor final class Driver {
        static func shouldAnimate(_ view: NSView, windowVisible: Bool) -> Bool {
            guard windowVisible, !view.visibleRect.isEmpty,
                  let content = view.window?.contentView else { return false }
            return content.bounds.intersects(view.convert(view.bounds, to: content))
        }

        private var fixedLook: PetLook?, fixedShape: PetShape?
        private var selected: PetActivity?
        private var stopped = false, intensity = 1.0, refresh = true
        private var lastBlink = 1.0
        private var saving = false, automaticQuality = PetQuality.Level.full
        private var nextPowerCheck = 0.0

        func update(_ settings: NimbusPreview) {
            let freeze = settings.paused || settings.reduced
            guard selected != settings.action || fixedLook != settings.look || fixedShape != settings.shape ||
                  stopped != freeze || intensity != settings.intensity || saving != settings.saving else { return }
            saving = settings.saving
            refresh = true
            if selected != settings.action || settings.reduced {
                age = freeze ? 0.5 : 0
                plan = PetPlan(activity: settings.action ?? .wave, seconds: 2, direction: 1, speed: 1)
            }
            stopped = freeze
            intensity = settings.intensity
            selected = settings.action
            fixedLook = settings.look
            fixedShape = settings.shape
        }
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
            render(in: view, dt: dt)
        }

        func render(in view: NimbusView, dt: Double) {
            guard !stopped || refresh || view.wantsPicture else {
                timer?.fireDate = Date(timeIntervalSinceNow: 0.25)
                return
            }
            if !stopped { time += dt; age += dt }
            let hour = Calendar.current.component(.hour, from: .now)
            let calm = PetSignals(habitsDone: 0, habitsTotal: 0, goalsReached: 0, commitsToday: 0, songPlaying: false, focus: .idle, paused: false,
                                  focusLeft: nil, feeling: nil, weather: .clear, temperature: nil, hour: hour, snowTheme: false, awaySeconds: 0,
                                  battery: nil, charging: false)
            if !stopped && selected == nil && age >= plan.seconds {
                // Stays in place: actions that travel are shown on the spot.
                plan = brain.next(calm, quietFocus: true, reduceMotion: false, busy: false); age = 0
                plan.seconds = min(plan.seconds, 6)
            }
            var pose = PetRig.target(for: plan.activity, phase: age, signals: calm)
            pose.scaleExpression(intensity)
            if stopped {
                motion = PetMotion(rig: pose)
                lastBlink = 1
            } else {
                motion.step(toward: pose, spring: .gentle, dt: dt)
                lastBlink = blinker.step(dt: dt, random: &random)
            }
            let look = fixedLook ?? PetLook.automatic(calm, action: plan.activity), shape = fixedShape ?? .cloud
            if time >= nextPowerCheck {
                let battery = PetSenses.readBattery(), system = ProcessInfo.processInfo
                automaticQuality = PetQuality.choose(thermal: system.thermalState.rawValue, lowPower: system.isLowPowerModeEnabled,
                                                      battery: battery.level, charging: battery.charging)
                nextPowerCheck = time + 1
            }
            view.quality = saving ? .saving : automaticQuality
            let frame = PetFrame(rig: view.quality.pose(motion.rig), blink: lastBlink, look: look, shape: shape,
                                 size: view.bounds.height, still: !plan.activity.moves)
            view.breathe(stopped ? nil : frame.breathing)
            guard gate.shouldDraw(frame, dt: dt, visible: true, surfaceChanged: refresh || view.wantsPicture) else { return }
            refresh = false
            view.draw(time: time, reusing: gate.canReusePicture ? frame : nil) {
                view.stage.reshape(shape, look: look)
                view.stage.nimbus.apply(frame.rig, blink: frame.blink, look: look, dt: stopped ? 10 : time - appliedAt, time: time)
                appliedAt = time
            }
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
        // Next to each other where there is room, otherwise the picker first.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 36) {
                cards
                picker
            }
            VStack(alignment: .leading, spacing: 28) {
                picker
                cards
            }
        }
    }

    private var picker: some View {
        panel.frame(maxWidth: 560, alignment: .leading).vibePanel(model.data.studio.vibe)
    }

    private var cards: some View {
        VStack(alignment: .leading, spacing: 18) {
            LiveCard(kind: .moods, family: .systemLarge, model: model, gitHub: gitHub)
            LiveCard(kind: .moods, family: .systemMedium, model: model, gitHub: gitHub)
            Button("Style these widgets", systemImage: "slider.horizontal.3") { model.openStudio(.moods) }
                .buttonStyle(AddLinkStyle())
        }
        .frame(width: 344)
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
