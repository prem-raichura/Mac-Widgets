import AppKit
import MACWidgetsCore
import Observation
import WidgetKit

/// Holds the saved data for the menu and the editor. Every change is saved at once and sent to the widgets.
@MainActor @Observable
final class AppModel {
    private(set) var data = AppData()
    private(set) var today: Day
    private(set) var page = AppPage.today
    /// The sheet over the window that adds or changes something.
    private(set) var editor: ItemEditor?
    /// Counts the sheets, so that each one starts with a new form.
    private(set) var openings = 0
    /// Who gets the keyboard now that the sheet has closed. Nil while one is open.
    private(set) var focusReturn: EditorOpener?
    @ObservationIgnored private var opener = EditorOpener.add
    private(set) var notices = NoticeBoard()
    /// Nimbus on the desktop, as its window tells it.
    private(set) var nimbus = NimbusPresence()
    /// Whether anybody can see the window now.
    var windowIsSeen = false
    /// Notices that somebody has seen in the menu bar panel.
    private var seenInMenuBar: Set<Notice.ID> = []
    private(set) var panelIsOpen = false
    /// Keeps its place at the top of the panel. Later ones stand below the tiles, which must not move under the pointer.
    private(set) var noticeAtOpening: Notice?
    /// Goes up when Nimbus should celebrate.
    private(set) var cheers = 0
    @ObservationIgnored private var lastCheer: Date?
    @ObservationIgnored private var celebrated: Set<String> = []
    /// Opens what a notice is about.
    @ObservationIgnored var openNotice: (Notice.Action) -> Void = { _ in }
    @ObservationIgnored private var removal: Removal?
    /// The styles on the Widgets page.
    let style = StudioDraft()
    /// Where somebody wanted to go when the Widgets page still had changes.
    @ObservationIgnored private var leaving: AppPage?
    /// While a form is open, nothing may lead away from it: what was typed would be lost.
    var isEditing: Bool { editor != nil }

    @ObservationIgnored private let store: Store
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let reloadWidgets: () -> Void
    @ObservationIgnored private let alert: @MainActor (_ title: String, _ text: String) -> Void
    /// Set when saving could destroy data that was not read. Says what to do about it.
    @ObservationIgnored private var savingProblem: String?
    @ObservationIgnored private(set) var startupProblem: String?

    init(
        store: Store = Store(), now: @escaping () -> Date = { .now },
        reloadWidgets: @escaping () -> Void = { WidgetCenter.shared.reloadAllTimelines() },
        alert: @escaping @MainActor (_ title: String, _ text: String) -> Void = AppModel.showAlert
    ) {
        self.store = store
        self.now = now
        self.reloadWidgets = reloadWidgets
        self.alert = alert
        today = Day(now())
        load()
        refresh(on: .NSCalendarDayChanged)
        refresh(on: .NSSystemTimeZoneDidChange)
    }

    private func load() {
        do {
            try store.migrateLegacyDirectory()
        } catch {
            return blockSaving("Your data could not be moved from the old GoalWidgets folder. "
                + "\(error.localizedDescription) Nothing was changed. Reopen the app to try again.")
        }
        do {
            data = try store.load()
            style.follow(data.studio)
        } catch is DecodingError {
            do {
                let backup = try store.backUpBrokenFile()
                startupProblem = "The saved data is damaged, so MAC Widgets starts empty. "
                    + "The old file is kept at \(backup.path(percentEncoded: false))."
            } catch {
                return blockSaving("The saved data is damaged and could not be moved. "
                    + "Move this file and reopen the app: \(store.fileURL.path(percentEncoded: false)).")
            }
        } catch {
            return blockSaving("The saved data could not be opened. "
                + "\(error.localizedDescription) Nothing was changed. Reopen the app to try again.")
        }
        // The file may have changed or moved since the widgets last read it.
        reloadWidgets()
    }

    private func blockSaving(_ problem: String) {
        savingProblem = problem
        startupProblem = problem
    }

    func showStartupProblem() {
        guard let startupProblem else { return }
        self.startupProblem = nil
        alert("Your data could not be loaded", startupProblem)
    }

    /// The place on a page that somebody came for.
    enum PageTarget { case update, updateCheck, nimbusPrivacy }
    private(set) var target: PageTarget?
    /// The notice whose button somebody pressed while "Save your changes?" was still to be answered.
    @ObservationIgnored private var answered: Notice.ID?

    func show(_ page: AppPage, at target: PageTarget? = nil) {
        guard !isEditing else { return }
        self.target = target
        answered = nil
        if self.page == .widgets, page != .widgets, style.isChanged {
            leaving = page
            return ask(.unsavedStyle, from: .style)
        }
        self.page = page
    }

    /// The answer to "Save your changes?". Nothing happens when they could not be saved.
    func leaveStyle(saving: Bool) {
        guard editor == .unsavedStyle, let next = leaving else { return }
        if saving { guard saveStyle() else { return } } else { style.revert() }
        leaving = nil
        editor = nil
        page = next
        if let answered { endNotice(answered) }
        answered = nil
    }

    /// True once, on the page that has it.
    @discardableResult
    func takeTarget(_ target: PageTarget) -> Bool {
        guard self.target == target else { return false }
        self.target = nil
        return true
    }

    enum QuitAnswer { case save, discard, cancel }

    /// Styles that nobody has saved would be gone with the app, so `ask` is asked first.
    func mayQuit(_ ask: () -> QuitAnswer) -> Bool {
        guard style.isChanged else { return true }
        switch ask() {
        case .save: return saveStyle()
        case .discard: return true
        case .cancel: return false
        }
    }

    @discardableResult
    func saveStyle() -> Bool {
        guard saveStudio(style.settings, imports: style.imports) else { return false }
        style.revert()
        return true
    }

    /// Goes up when a reminder asks about today.
    private(set) var moodQuestions = 0

    /// Opens Moods at today, also when the page was left at another day.
    func askAboutToday() {
        moodQuestions += 1
        show(.moods)
    }

    /// Opens the page of a link. False for links that press a button instead.
    @discardableResult
    func follow(_ link: DeepLink) -> Bool {
        if link == .open { return true }
        guard let page = link.page else { return false }
        show(page)
        if case .studio(let kind) = link { openStudio(kind) }
        return true
    }

    func openStudio(_ kind: StudioKind) {
        guard !isEditing else { return }
        style.kind = kind
        show(.widgets)
    }

    /// Where Nimbus was at the last lock or sleep. Its own file: saving it reloads no widgets.
    var petMemory: PetMemory? { store.loadPetMemory() }
    func keepPetMemory(_ memory: PetMemory) { try? store.savePetMemory(memory); saveFavourites() }

    /// Where Nimbus likes to rest. Its own file, saved at most once a minute: saving it reloads no widgets.
    @ObservationIgnored private var loadedFavourites: FavouriteSpots?
    @ObservationIgnored private var favouritesSavedAt = Date.distantPast
    var favourites: FavouriteSpots {
        if let loaded = loadedFavourites { return loaded }
        let loaded = store.loadFavourites()
        loadedFavourites = loaded
        return loaded
    }
    func noteRest(at rect: CGRect, display: UInt32) {
        var changed = favourites
        changed.rest(at: rect, display: display)
        loadedFavourites = changed
        if Date().timeIntervalSince(favouritesSavedAt) >= 60 { saveFavourites() }
    }
    /// "Forget favourite places" in Vibe › Pet.
    func forgetFavourites() {
        var changed = favourites
        changed.forget()
        loadedFavourites = changed
        saveFavourites()
    }
    private func saveFavourites() {
        guard let loaded = loadedFavourites else { return }
        favouritesSavedAt = Date()
        try? store.saveFavourites(loaded)
    }

    /// The Greeting says the first name of the Mac's account until the person types another in Widget Studio.
    func fillGreetingName(from fullName: String) {
        guard data.studio.greetingName == nil else { return }
        update(quietly: true) { $0.studio.greetingName = Greeting.firstName(from: fullName) }
    }

    /// `quietly` is for changes that nobody made by hand. They must not interrupt anyone when they fail.
    @discardableResult
    func update(quietly: Bool = false, _ change: (inout AppData) -> Void) -> Bool {
        var next = data
        change(&next)
        next.cleanPins()
        guard next != data else { return true }
        if let savingProblem {
            if !quietly { alert("The change was not saved", savingProblem) }
            return false
        }
        do {
            try store.save(next)
            let win = Win.first(from: data, to: next, on: today)
            data = next
            style.follow(next.studio)
            reloadWidgets()
            if let win { celebrate(win) }
            return true
        } catch {
            if !quietly { alert("The change was not saved", "\(error.localizedDescription) Try again.") }
            return false
        }
    }

    func markHabitDone(_ id: Habit.ID) {
        refreshToday()
        update { $0.markHabitDone(id, on: today) }
    }

    /// Today's mood, from a widget or the Moods page. Nil removes it.
    func setMood(_ level: MoodLevel?, on day: Day? = nil) {
        refreshToday()
        update { $0.setMood(level, on: day ?? today, today: today) }
    }

    /// Hides Nimbus for a while, from its menu or the menu bar panel.
    func hidePet(for seconds: Double) {
        update { $0.pet.hiddenUntil = Date.now.addingTimeInterval(seconds) }
    }

    func showPet() {
        update { $0.pet.hiddenUntil = nil }
    }

    /// Brings Nimbus back, whatever hides it.
    func bringPetBack() {
        update {
            $0.pet.roams = true
            $0.pet.hiddenUntil = nil
            $0.pet.hidesWhileSharing = false
        }
    }

    func toggle(_ id: Habit.ID, on day: Day) {
        refreshToday()
        update { $0.toggleHabit(id, on: day, through: today) }
    }

    /// Ticks or unticks today. A click on a list that still shows yesterday only brings it up to date.
    func toggle(_ id: Habit.ID, shownAsToday day: Day) {
        refreshToday()
        guard day == today else { return }
        update { $0.toggleHabit(id, on: today, through: today) }
    }

    func setCurrent(_ value: Double, for id: NumberGoal.ID) {
        guard value.isFinite else { return }
        update { data in
            guard let index = data.numberGoals.firstIndex(where: { $0.id == id }) else { return }
            data.numberGoals[index].current = max(0, value)
        }
    }

    /// Saves while typing, so that closing the menu or quitting loses nothing. Ignores text that is not a number.
    func setCurrent(typed text: String, for id: NumberGoal.ID) {
        if let value = Double(typed: text) { setCurrent(value, for: id) }
    }

    /// The moment the pages speak about.
    var date: Date { now() }

    func refreshToday() {
        let day = Day(now())
        if day != today { today = day }
    }

    private func refresh(on name: Notification.Name) {
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: name).map({ _ in }) {
                self?.refreshToday()
                self?.reloadWidgets()
            }
        }
    }

    static func showAlert(_ title: String, _ text: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: "Close")
        alert.runModal()
    }
}

/// What the app tells, and who tells it (D-035).
extension AppModel {
    /// The one that shows now. Quick news that only the menu bar has holds nothing back that Nimbus can say.
    var notice: Notice? {
        if let quick = notices.quick, let first = notices.waiting.first, place(quick) == .menuBar, place(first) == .nimbus { return first }
        return notices.shown
    }
    var noticePlace: NoticePlace? { notice.map(place) }
    private func place(_ notice: Notice) -> NoticePlace { .of(notice, nimbusSpeaks: nimbusSays(notice), windowIsSeen: windowIsSeen) }
    /// Whether Nimbus can, and is meant to. What it keeps to itself shows in the window or the menu bar.
    func nimbusSays(_ notice: Notice) -> Bool { nimbus.speaks && (notice.action != nil || data.pet.chattiness == .everything) }
    /// Whether somebody who looks can read it now. A sheet covers those of the window.
    var noticeIsSeen: Bool { noticePlace == .nimbus || noticePlace == .window && !isEditing }
    /// The menu bar icon then has a dot.
    var hasUnseenNotice: Bool { notice.map { noticePlace == .menuBar && !seenInMenuBar.contains($0.id) } ?? false }

    func nimbusIs(_ presence: NimbusPresence) { if nimbus != presence { nimbus = presence } }

    func say(_ notice: Notice) { changeNotices { $0.add(notice) } }

    func clearNotices(_ action: Notice.Action) { changeNotices { $0.clear(action) } }

    func endNotice(_ id: Notice.ID) {
        if notices.quick?.id == id { removal = nil }
        changeNotices { $0.end(id) }
    }

    /// What shows while the panel is open has been seen, whenever it came.
    private func changeNotices(_ change: (inout NoticeBoard) -> Void) {
        change(&notices)
        if panelIsOpen, let notice { seenInMenuBar.insert(notice.id) }
    }

    func act(on notice: Notice) {
        guard let action = notice.action else { return }
        if action == .undo { return undoDelete() }
        openNotice(action)
        // Starts in the background, whatever is open in the window.
        if action == .startFocus { return endNotice(notice.id) }
        // A sheet or a question can be in the way. The notice then waits as well.
        if editor == .unsavedStyle {
            let page: AppPage = switch action { case .update: .settings; case .music: .music; default: .github }
            if leaving == page { answered = notice.id }
        } else if !isEditing {
            endNotice(notice.id)
        }
    }

    func menuBarOpened() {
        panelIsOpen = true
        noticeAtOpening = notice
        if let notice { seenInMenuBar.insert(notice.id) }
    }

    /// Quick news has then been read. In the panel no clock runs for it.
    func menuBarClosed() {
        panelIsOpen = false
        noticeAtOpening = nil
        if let quick = notices.quick, seenInMenuBar.contains(quick.id) { endNotice(quick.id) }
    }

    /// Nimbus celebrates once in ten minutes. What comes sooner is only told.
    private func celebrate(_ win: Win) {
        guard celebrated.insert(win.id).inserted else { return }
        let date = now(), isFree = lastCheer.map { date.timeIntervalSince($0) >= Win.pause } ?? true
        if isFree {
            lastCheer = date
            if data.pet.celebratesWins { cheers += 1 }
        }
        say(Notice(text: win.text, isQuiet: !isFree))
    }
}

/// Dates, numbers, habits and milestones: adding, changing, moving, deleting and undoing.
extension AppModel {
    func beginAdding(_ section: PlannerSection, from opener: EditorOpener = .add) {
        guard !isEditing, let new = ItemEditor.new(section, today: today) else { return }
        open(new, from: opener)
    }

    func edit(_ id: UUID) {
        guard !isEditing, let found = ItemEditor.find(id, in: data) else { return }
        refreshToday()
        open(found, from: .row)
    }

    func chooseFocusGoal(from opener: EditorOpener = .linkedGoal) { ask(.focusGoal, from: opener) }

    /// Opens a sheet that is about no date, number, habit or milestone. One that is open stays.
    func ask(_ editor: ItemEditor, from opener: EditorOpener) {
        guard !isEditing else { return }
        open(editor, from: opener)
    }

    private func open(_ editor: ItemEditor, from opener: EditorOpener) {
        self.opener = opener
        focusReturn = nil
        openings += 1
        self.editor = editor
    }

    func closeEditor() {
        guard let closing = editor else { return }
        editor = nil
        focusReturn = focusReturn(after: closing)
    }

    /// What opened the sheet, or what is left when that has gone with it.
    private func focusReturn(after closing: ItemEditor) -> EditorOpener {
        guard let section = closing.section, let item = closing.item else { return opener == .goalName && data.focusGoalTitle == nil ? .linkedGoal : opener }
        let isSaved = ItemEditor.find(item, in: data) != nil
        if closing.isNew, !isSaved { return opener }
        let others = data.count(of: section) - (closing.isNew ? 1 : 0)
        return others > 0 && (!closing.isNew || page == AppPage(section)) ? .row : .add
    }

    /// False while something in the draft is wrong, or when it could not be saved.
    func save(_ draft: ItemDraft) -> Bool {
        guard draft.errors(today: today).isEmpty, update({ draft.apply(to: &$0) }) else { return false }
        closeEditor()
        // On its own page the new row says it already.
        if draft.editor.isNew, let section = draft.editor.section, page != AppPage(section) {
            say(Notice(text: "\(Notice.name(draft.title)) added."))
        }
        return true
    }

    func setFocusGoal(_ id: UUID?) {
        if update({ $0.focusSettings.goal = id }) { closeEditor() }
    }

    /// At once, because Undo brings everything back.
    func delete(_ id: UUID) {
        var removed: Removal?
        guard update({ removed = $0.remove(id) }), let removed else { return }
        closeEditor()
        say(Notice(text: "\(Notice.name(removed.title)) deleted.", action: .undo))
        removal = removed
    }

    func undoDelete() {
        guard let removal, update({ $0.restore(removal) }) else { return }
        self.removal = nil
        clearNotices(.undo)
        // What came in the meantime is news. That something is back can be seen as well.
        if notices.quick == nil { say(Notice(text: "\(Notice.name(removal.title)) is back.")) }
    }

    /// Moves an item up or down in its list, as far as the list goes.
    func move(_ id: UUID, by offset: Int) {
        func move<Element: Identifiable>(_ list: inout [Element]) where Element.ID == UUID {
            guard let from = list.firstIndex(where: { $0.id == id }) else { return }
            let element = list.remove(at: from)
            list.insert(element, at: min(max(from + offset, 0), list.count))
        }
        update {
            move(&$0.dateGoals)
            move(&$0.numberGoals)
            move(&$0.habits)
            move(&$0.milestones)
        }
    }
}

extension AppModel {
    func photo(_ id: UUID?) -> CGImage? { store.photo(id) }
    func cover(_ song: Song?) -> CGImage? { store.cover(song) }

    /// Commit new files before the JSON. Only discard the old files after a successful save.
    @discardableResult
    func saveStudio(_ settings: StudioSettings, imports: [UUID: Data]) -> Bool {
        let previous = data.studio.photos
        let needed = settings.photos
        var created = Set<UUID>()
        var committed = false
        defer {
            let obsolete = committed ? previous.subtracting(needed) : created
            for id in obsolete { try? FileManager.default.removeItem(at: store.photoURL(id)) }
        }
        do {
            for id in needed.subtracting(previous) {
                guard let bytes = imports[id] else { throw CocoaError(.fileNoSuchFile) }
                let file = store.photoURL(id)
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try bytes.write(to: file, options: .withoutOverwriting)
                created.insert(id)
            }
        } catch {
            alert("Your changes were not saved", "\(error.localizedDescription) Try again, or choose another photo.")
            return false
        }
        committed = update { data in
            // The menu bar may have changed the theme while the Studio was open.
            let vibe = data.studio.vibe
            data.studio = settings
            data.studio.vibe = vibe
        }
        return committed
    }
}
