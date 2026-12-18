import MACWidgetsCore
import SwiftUI

enum PetSection: String, CaseIterable {
    case look = "Look", character = "Character", world = "World"
    case reactions = "Reactions", privacy = "Privacy", power = "Power"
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

struct PetPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    @State private var section: PetSection
    @State private var draft = ""
    @FocusState private var editingName: Bool
    @State private var activity: PetActivity?
    @State private var paused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var pet: PetSettings { model.data.pet }

    init(model: AppModel, gitHub: GitHubAccount, initial: PetSection = .look) {
        self.model = model
        self.gitHub = gitHub
        _section = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Picker("Pet settings", selection: $section) {
                ForEach(PetSection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().controlSize(.large)
            HStack(alignment: .top, spacing: 28) {
                gallery.frame(width: 330)
                VStack(alignment: .leading, spacing: 16) {
                    switch section {
                    case .look: appearance
                    case .character: character
                    case .world: world
                    case .reactions: reactions
                    case .privacy: privacy
                    case .power: power
                    }
                }
                .toggleStyle(.switch)
                .frame(maxWidth: .infinity, alignment: .leading)
                .vibePanel(model.data.studio.vibe)
            }
        }
        .frame(maxWidth: 836, alignment: .leading)
        .onAppear { draft = pet.name }
        .onChange(of: section) { _, _ in if editingName { saveName() } }
        .background(PetWindowReporter { frame in NotificationCenter.default.post(name: PetScreen.petPageOpened, object: NSValue(rect: frame)) })
    }

    private var gallery: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                LinearGradient(colors: [Color(red: 0.10, green: 0.16, blue: 0.35), Color(red: 0.31, green: 0.42, blue: 0.70)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Canvas { context, size in
                    for i in 0..<44 {
                        let x = CGFloat((i * 73 + 9) % 101) / 101, y = CGFloat((i * i * 11 + i * 7 + 2) % 97) / 97
                        let d: CGFloat = i.isMultiple(of: 5) ? 2.6 : 1.3
                        context.fill(Path(ellipseIn: CGRect(x: x * size.width, y: y * size.height, width: d, height: d)), with: .color(.white.opacity(0.55)))
                    }
                }.accessibilityHidden(true)
                NimbusPreview(look: pet.look, shape: pet.shape, action: activity, paused: paused,
                              reduced: reduceMotion, intensity: pet.intensity, saving: pet.batterySaving)
                    .frame(width: 272, height: 272).accessibilityHidden(true)
            }
            .frame(height: 268).clipShape(.rect(cornerRadius: 22))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(pet.name) preview")
            .accessibilityValue(activity.map(PetGallery.name) ?? "Automatic")
            HStack {
                Text("Movement gallery").font(.headline)
                Spacer()
                if !reduceMotion {
                    Button { paused.toggle() } label: {
                        Label(paused ? "Play preview" : "Pause preview", systemImage: paused ? "play.fill" : "pause.fill")
                            .labelStyle(.iconOnly).frame(width: 24, height: 22)
                    }
                    .help(paused ? "Play preview" : "Pause preview")
                }
            }
            HStack(spacing: 8) {
                stepButton(-1)
                Picker("Preview movement", selection: $activity) {
                    Text("Automatic").tag(PetActivity?.none)
                    Divider()
                    ForEach(PetGallery.activities, id: \.self) { item in
                        Text(PetGallery.name(item)).tag(Optional(item))
                    }
                }.labelsHidden()
                stepButton(1)
            }.controlSize(.large)
            hint(reduceMotion ? "Reduce Motion shows a still pose for each movement." :
                "Try any of \(PetGallery.activities.count) movements here. Your desktop pet keeps doing its own thing.")
        }
    }

    private func stepButton(_ delta: Int) -> some View {
        Button { activity = PetGallery.step(activity, by: delta) } label: {
            Label(delta < 0 ? "Previous movement" : "Next movement", systemImage: delta < 0 ? "chevron.left" : "chevron.right")
                .labelStyle(.iconOnly).frame(width: 18, height: 22)
        }.help(delta < 0 ? "Previous movement" : "Next movement")
    }

    @ViewBuilder private var appearance: some View {
        option("Show \(pet.name) on my desktop", \.roams)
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
        }.pickerStyle(.segmented)
        Picker("Shape", selection: binding(\.shape)) {
            Text("Automatic").tag(PetShape?.none)
            ForEach(PetShape.allCases) { shape in Text(shape.name).tag(Optional(shape)) }
        }
        Picker("Look", selection: binding(\.look)) {
            Text("Automatic").tag(PetLook?.none)
            ForEach(PetLook.allCases) { look in Text(look.name).tag(Optional(look)) }
        }
        Picker("Desktop entrance", selection: binding(\.entrance)) {
            Text("Random").tag(PetEntrance?.none)
            ForEach(PetEntrance.allCases, id: \.self) { Text($0.name).tag(Optional($0)) }
        }
        Divider()
        hint("Drag \(pet.name) to place it. Click to play, or double-click to open this page.")
    }

    @ViewBuilder private var character: some View {
        Picker("Personality", selection: binding(\.personality)) {
            ForEach(PetPersonality.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        hint(pet.personality.blurb)
        slider("Movement frequency", \.movement)
        slider("Expression intensity", \.intensity)
        option("Calm", \.calm)
        hint("Limits lively moves to about two minutes in ten.")
        option("Quiet mode", \.quietMode)
        hint("Rest quietly and pause automatic reactions.")
        option("Soft sound when clicked", \.sounds)
            .disabled(pet.quietMode)
    }

    @ViewBuilder private var world: some View {
        Picker("Explore", selection: binding(\.range)) {
            Text("Current display").tag(PetRange.oneDisplay)
            Text("All displays").tag(PetRange.all)
        }
        slider("Gravity", \.gravity, range: 0.5...1.5)
        option("Walk on windows", \.usesWindows)
        option("Sit on widgets", \.usesWidgets)
        option("Climb walls and hang from the top", \.climbs)
        Picker("Resting place", selection: binding(\.restingPlace)) {
            Text("Anywhere").tag(PetRest.anywhere)
            Text("Favourite places").tag(PetRest.favourite).disabled(pet.privacyMode)
            Text("A nearby corner").tag(PetRest.corner)
        }
        Button("Forget favourite places") { model.forgetFavourites() }
        hint("Favourite places stay on this Mac. Privacy mode pauses learning and visits.")
        option("Show what \(pet.name) sees", \.showsWhatItSees)
    }

    @ViewBuilder private var reactions: some View {
        Group {
            option("Play with the pointer", \.cursorPlay)
            option("Type along with me", \.typingReactions)
            option("React to apps", \.appReactions)
        }.disabled(pet.privacyMode || pet.quietMode)
        if pet.privacyMode || pet.quietMode { hint("Turn off Privacy mode and Quiet mode to enable these reactions.") }
        hint("Typing uses timing and changes in the total key count. Keys and text stay private.")
        Divider()
        option("Stay still while I focus", \.quietFocus)
        if pet.quietFocus {
            hint("For macOS Focus, use these links in Shortcuts automations when Focus turns on and off.")
            HStack {
                Button("Copy “on” link") { copy(DeepLink.petFocus(true).url) }
                Button("Copy “off” link") { copy(DeepLink.petFocus(false).url) }
            }
        }
        option("Remind me to take a break after 90 minutes", \.breakReminder)
    }

    @ViewBuilder private var privacy: some View {
        option("Privacy mode", \.privacyMode)
        hint("Pauses typing checks, pointer play, app reactions and favourite places. Presentation hiding still works.")
        option("Hide while I share my screen", \.hidesWhileSharing)
        hint("Switch this on before sharing. Switch it off to bring \(pet.name) back.")
        Picker("Presentations", selection: binding(\.visibility)) {
            Text("Hide during presentations").tag(PetVisibility.contextual)
            Text("Keep visible").tag(PetVisibility.always)
        }
        option("See the Dock and text cursor", \.seesSystem)
            .disabled(pet.privacyMode)
        hint("Uses optional Accessibility access for positions only. No text is read.")
    }

    @ViewBuilder private var power: some View {
        option("Battery saving", \.batterySaving)
        hint("Limit animation to 30 frames per second and hide particles. This also happens automatically in Low Power Mode, when the Mac is hot or on battery at 20% or less.")
        Divider()
        option("Sleep on the screen saver and lock screen", \.sleepsOnSaver)
        option("Follow a sleep schedule", \.sleepsAtNight)
        if pet.sleepsAtNight {
            HStack {
                hour("Sleep", \.sleepSchedule.start)
                hour("Wake", \.sleepSchedule.end)
            }
            hint(pet.sleepSchedule.start == pet.sleepSchedule.end ? "Choose different hours to schedule sleep." :
                "Uses your Mac’s local time. A bedtime after the wake hour continues overnight.")
        }
    }

    private func hour(_ title: String, _ path: WritableKeyPath<PetSettings, Int>) -> some View {
        Picker(title, selection: binding(path)) {
            ForEach(0..<24, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) }
        }
    }

    private func option(_ title: String, _ path: WritableKeyPath<PetSettings, Bool>) -> some View {
        Toggle(isOn: binding(path)) { Text(title).frame(maxWidth: .infinity, alignment: .leading) }
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func slider(_ title: String, _ path: WritableKeyPath<PetSettings, Double>, range: ClosedRange<Double> = 0...1) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(pet[keyPath: path], format: .percent.precision(.fractionLength(0))).monospacedDigit()
            }
            Slider(value: binding(path), in: range, step: 0.05)
                .accessibilityLabel(title).accessibilityValue(Text(pet[keyPath: path], format: .percent.precision(.fractionLength(0))))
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
