import AppKit
import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

enum PetSection: String, CaseIterable {
    case look = "Look", personality = "Personality", places = "Places", privacy = "Privacy", sleep = "Sleep"
}

enum PetGallery {
    static let activities = PetActivity.allCases.sorted { name($0) < name($1) }
    static func name(_ action: PetActivity) -> String {
        switch action {
        case .sleep: return "Sleep under a blanket"
        case .attentiveWatch: return "Watch quietly"
        case .fallBackPlayfully: return "Tumble"
        case .restBetweenWidgets: return "Rest between widgets"
        case .dockSkate: return "Skate on the Dock"
        case .dockRest: return "Rest on the Dock"
        case .followPointer: return "Follow the pointer"
        case .edgeSit: return "Sit on an edge"
        case .lookOver: return "Look over an edge"
        case .reachTop: return "Reach the top"
        case .rideWindow: return "Ride a window"
        case .tripRecover: return "Trip and recover"
        case .landPuff: return "Land softly"
        case .widgetHop: return "Hop between widgets"
        case .hideBehind: return "Hide behind a window"
        case .peekSide: return "Peek from the side"
        case .slideRoundEdge: return "Slide round an edge"
        case .wallLean: return "Lean on a wall"
        case .wallCling: return "Cling to a wall"
        case .ceilingHang: return "Hang from the ceiling"
        case .ceilingWalk: return "Walk on the ceiling"
        case .dropFromCeiling: return "Drop from the ceiling"
        case .peekEdge: return "Peek past the edge"
        case .rollFloor: return "Roll on the floor"
        case .cornerSit: return "Sit in a corner"
        case .stretchLong: return "Long stretch"
        case .sitUnderMenuBar: return "Sit under the menu bar"
        case .notchPeek: return "Peek round the notch"
        case .hugSelf: return "Hug itself"
        case .confusedLook: return "Look confused"
        case .glassesOn: return "Put on glasses"
        case .coffeeSip: return "Sip coffee"
        case .curiousPause: return "Stop and wonder"
        case .notebookWrite: return "Write in a notebook"
        case .brushPaint: return "Paint"
        case .cinemaSit: return "Watch a film"
        case .musicSway: return "Sway to music"
        case .pointerChase: return "Chase the pointer"
        case .pointerCatch: return "Catch the pointer"
        case .sitBesidePointer: return "Sit by the pointer"
        default:
            let words = action.rawValue.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
            return words.prefix(1).uppercased() + words.dropFirst().lowercased()
        }
    }

    static func step(_ from: PetActivity?, by delta: Int) -> PetActivity {
        guard let from, let i = activities.firstIndex(of: from) else {
            return activities[delta < 0 ? activities.count - 1 : 0]
        }
        return activities[(i + delta + activities.count) % activities.count]
    }
}

/// Nimbus's home: how it is, and its settings in tabs below (D-025).
struct PetPage: View {
    let model: AppModel
    @State private var section: PetSection
    @State private var draft = ""
    /// The movement to try next to the sentence. Nil lets it do what it likes.
    @State private var activity: PetActivity?
    @State private var window = CGRect.zero
    @FocusState private var editingName: Bool
    @FocusState private var focus: Stop?
    @Environment(\.designAppearance) private var appearance
    @Environment(\.designIsSeen) private var isSeen
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Stop: Hashable { case first }
    private var pet: PetSettings { model.data.pet }

    init(model: AppModel, initial: PetSection = .look) {
        self.model = model
        _section = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            hero.arrives(0)
            CrystalSegmented("\(pet.name)’s settings", selection: $section, options: PetSection.allCases.map { ($0, $0.rawValue) }).fixedSize()
                .padding(.vertical, 8).arrives(1)
            Group {
                switch section {
                case .look: look
                case .personality: personality
                case .places: places
                case .privacy: privacy
                case .sleep: sleep
                }
            }
            .arrives(2)
        }
        .onAppear {
            draft = pet.name
            if model.takeTarget(.nimbusPrivacy) { section = .privacy }
        }
        .onDisappear { if draft != pet.name { saveName() } }
        .onChange(of: section) { if draft != pet.name { saveName() } }
        .background(PetWindowReporter { frame in
            window = frame
            NotificationCenter.default.post(name: PetScreen.petPageOpened, object: NSValue(rect: frame))
        })
    }

    // MARK: Hero

    private var hero: some View {
        TimelineView(.everyMinute) { _ in
            let status = NimbusStatus.make(pet, presence: model.nimbus, isFocusing: model.data.focusTimer.phase == .focus && !model.data.focusTimer.isPaused, at: model.date)
            HeroBlock {
                NimbusPreview(look: pet.look, shape: pet.shape, action: activity, paused: !isSeen, reduced: reduceMotion, intensity: pet.intensity, saving: pet.batterySaving)
                    .frame(width: 116, height: 116)
                    .opacity(status.isHidden ? 0.45 : 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isImage)
                    .accessibilityLabel(activity.map { "\(pet.name), \(PetGallery.name($0))" } ?? pet.name)
                VStack(alignment: .leading, spacing: 6) {
                    Text(status.headline).designType(.headline).foregroundStyle(Color.token(.textPrimary, in: appearance)).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    QuietText(status.detail)
                    HStack(spacing: 8) {
                        // One button for both, so that the keyboard has a place to stay when Nimbus hides.
                        Button(status.isHidden ? "Show \(pet.name)" : "Call \(pet.name)") { if status.isHidden { model.bringPetBack() } else { call() } }
                            .crystalButton(.primary, small: true).focused($focus, equals: .first)
                        if !status.isHidden {
                            Button("Hide") {
                                focus = .first
                                model.update { $0.pet.roams = false }
                            }
                            .crystalButton(.secondary, small: true)
                        }
                    }
                    .padding(.top, 6)
                }
            }
        }
    }

    private func call() {
        let name = model.data.studio.greetingName ?? ""
        NotificationCenter.default.post(name: PetScreen.called, object: NSValue(rect: window))
        model.say(Notice(text: name.isEmpty ? "I’m right here." : "Hi \(name). I’m right here."))
    }

    // MARK: Tabs

    @ViewBuilder private var look: some View {
        SettingRow("Name") {
            CrystalField("Name", text: $draft, prompt: PetSettings.standardName, showsLabel: false).focused($editingName).onSubmit(saveName).frame(width: 200)
        }
        .onChange(of: editingName) { _, editing in if !editing { saveName() } }
        SettingRow("Size") { CrystalSegmented("Size", selection: binding(\.size), options: [(.small, "Small"), (.medium, "Medium"), (.large, "Large")]).fixedSize() }
        SettingRow("Shape") { ChoiceMenu("Shape", selection: binding(\.shape), options: [(nil, "Automatic")] + PetShape.allCases.map { ($0, $0.name) }) }
        SettingRow("Colours") { ChoiceMenu("Colours", selection: binding(\.look), options: [(nil, "Automatic")] + PetLook.allCases.map { ($0, $0.name) }) }
        SettingRow("Entrance") { ChoiceMenu("Entrance", selection: binding(\.entrance), options: [(nil, "Random")] + PetEntrance.allCases.map { ($0, $0.name) }) }
        SettingRow("Try a movement", note: reduceMotion ? "Reduce Motion shows a still pose for each." : "Shown above. On your desktop \(pet.name) goes on as it likes.") {
            HStack(spacing: 6) {
                Button("Previous movement", systemImage: "chevron.left") { activity = PetGallery.step(activity, by: -1) }.labelStyle(.iconOnly).crystalButton(.icon)
                ChoiceMenu("Movement", selection: $activity, options: [(nil, "Automatic")] + PetGallery.activities.map { ($0, PetGallery.name($0)) })
                Button("Next movement", systemImage: "chevron.right") { activity = PetGallery.step(activity, by: 1) }.labelStyle(.iconOnly).crystalButton(.icon)
            }
        }
    }

    @ViewBuilder private var personality: some View {
        SettingRow("Personality", note: pet.personality.blurb) {
            ChoiceMenu("Personality", selection: binding(\.personality), options: PetPersonality.allCases.map { ($0, $0.title) })
        }
        slider("Movement", \.movement)
        slider("Expression", \.intensity)
        toggle("Rest most of the time", \.calm, note: "Lively for about two minutes in ten.")
        toggle("Quiet mode", \.quietMode, note: "Rests, and doesn’t react or speak.")
        Group {
            SettingRow("Chattiness", note: pet.chattiness == .needed ? "The rest shows in the window or the menu bar." : nil) {
                CrystalSegmented("Chattiness", selection: binding(\.chattiness), options: [(.everything, "Everything"), (.needed, "Only what needs me")]).fixedSize()
            }
            toggle("Celebrate big wins", \.celebratesWins, note: "A hop for a goal, a streak or your last focus session.")
            toggle("Sound when clicked", \.sounds)
        }
        .disabled(pet.quietMode)
        RowCaption("Reactions")
        Group {
            toggle("Play with the pointer", \.cursorPlay)
            toggle("Type along with me", \.typingReactions, note: "Only sees when keys are pressed, never which.")
            toggle("React to apps", \.appReactions)
        }
        .disabled(pet.privacyMode || pet.quietMode)
        if pet.privacyMode || pet.quietMode { QuietText("These are paused while \(pet.quietMode ? "Quiet mode" : "Privacy mode") is on.").padding(.horizontal, 14) }
        RowCaption("Focus")
        toggle("Stay still while I focus", \.quietFocus)
        if pet.quietFocus {
            SettingRow("Follow macOS Focus", note: "Use these links in Shortcuts automations for when Focus turns on and off.", isSpoken: true) {
                HStack(spacing: 6) {
                    Button("Copy “on” link") { copy(DeepLink.petFocus(true).url) }.crystalButton(.secondary, small: true)
                    Button("Copy “off” link") { copy(DeepLink.petFocus(false).url) }.crystalButton(.secondary, small: true)
                }
                .fixedSize()
            }
        }
        toggle("Remind me to take a break", \.breakReminder, note: "\(pet.name) stretches after 90 minutes of work.")
    }

    @ViewBuilder private var places: some View {
        SettingRow("Explore") { CrystalSegmented("Explore", selection: binding(\.range), options: [(.oneDisplay, "One display"), (.all, "All displays")]).fixedSize() }
        toggle("Walk on windows", \.usesWindows)
        toggle("Sit on widgets", \.usesWidgets)
        toggle("Climb walls and hang from the top", \.climbs)
        slider("Gravity", \.gravity, in: 0.5...1.5)
        SettingRow("Rest", note: pet.privacyMode ? "Favourite places are paused while Privacy mode is on." : "Favourite places stay on this Mac.") {
            ChoiceMenu("Rest", selection: binding(\.restingPlace), options: [(.anywhere, "Anywhere"), (.favourite, "Favourite places"), (.corner, "A nearby corner")])
        }
        SettingRow("Favourite places") { Button("Forget") { model.forgetFavourites() }.crystalButton(.secondary, small: true).accessibilityLabel("Forget favourite places") }
        toggle("Show what \(pet.name) sees", \.showsWhatItSees)
    }

    @ViewBuilder private var privacy: some View {
        toggle("Privacy mode", \.privacyMode, note: "No typing, pointer or app reactions, and no favourite places.")
        toggle("Hide while I share my screen", \.hidesWhileSharing, note: "Turn it on before you share, and off afterwards.")
        SettingRow("During presentations") {
            CrystalSegmented("During presentations", selection: binding(\.visibility), options: [(.contextual, "Hide"), (.always, "Stay")]).fixedSize()
        }
        toggle("See the Dock and the text cursor", \.seesSystem, note: pet.privacyMode ? "Paused while Privacy mode is on." : "Needs Accessibility access in System Settings. Only positions are read, never text.").disabled(pet.privacyMode)
    }

    @ViewBuilder private var sleep: some View {
        toggle("Sleep on the lock screen and screen saver", \.sleepsOnSaver)
        toggle("Sleep at night", \.sleepsAtNight)
        if pet.sleepsAtNight {
            SettingRow("From", note: pet.sleepSchedule.start == pet.sleepSchedule.end ? "Choose two different hours." : nil) {
                HStack(spacing: 8) {
                    hour("Sleeps at", \.sleepSchedule.start)
                    Text("to").designType(.body).foregroundStyle(Color.token(.textSecondary, in: appearance))
                    hour("Wakes at", \.sleepSchedule.end)
                }
            }
        }
        toggle("Save battery", \.batterySaving, note: "Moves less smoothly. Always on in Low Power Mode, when the Mac is hot, and on battery at 20% or less.")
    }

    // MARK: Rows

    private func hour(_ title: String, _ path: WritableKeyPath<PetSettings, Int>) -> some View {
        ChoiceMenu(title, selection: binding(path), options: (0..<24).map { ($0, Date(timeIntervalSinceReferenceDate: Double($0) * 3600).formatted(Date.FormatStyle(timeZone: .gmt).hour().minute())) })
    }

    private func toggle(_ title: String, _ path: WritableKeyPath<PetSettings, Bool>, note: String? = nil) -> some View {
        SettingToggle(title, isOn: binding(path), note: note)
    }

    private func slider(_ title: String, _ path: WritableKeyPath<PetSettings, Double>, in range: ClosedRange<Double> = 0...1) -> some View {
        SettingRow(title) {
            HStack(spacing: 10) {
                CrystalSlider(title, value: binding(path), in: range, step: 0.05).frame(width: 180)
                Text(pet[keyPath: path], format: .percent.precision(.fractionLength(0))).designType(.callout).monospacedDigit()
                    .foregroundStyle(Color.token(.textSecondary, in: appearance)).frame(width: 44, alignment: .trailing).accessibilityHidden(true)
            }
        }
    }

    private func binding<Value>(_ path: WritableKeyPath<PetSettings, Value>) -> Binding<Value> {
        Binding(get: { pet[keyPath: path] }, set: { value in model.update { $0.pet[keyPath: path] = value } })
    }

    private func copy(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        model.say(Notice(text: "Link copied."))
    }

    private func saveName() {
        model.update { $0.pet.name = draft }
        draft = model.data.pet.name
    }
}
