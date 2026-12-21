import AppKit
import MACWidgetsCore
import Observation
import WidgetKit

/// Holds the saved data for the menu and the editor. Every change is saved at once and sent to the widgets.
@MainActor @Observable
final class AppModel {
    private(set) var data = AppData()
    private(set) var today: Day
    private(set) var page = AppPage.work(.today)
    @ObservationIgnored private var lastPages: [AppArea: AppPage] = [:]
    var pendingAddition: PlannerSection?
    /// The widget that the window should open in Widget Studio next.
    var pendingStudio: StudioKind?
    /// True while a form is open. Leaving its section would throw away what was typed.
    @ObservationIgnored var isEditing = false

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
            return blockSaving("Your goals could not be moved from the old GoalWidgets folder. "
                + "\(error.localizedDescription) Nothing was changed. Reopen the app to try again.")
        }
        do {
            data = try store.load()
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
        alert("Your goals could not be loaded", startupProblem)
    }

    /// The open list in Work. Today while Vibe is open.
    var section: PlannerSection {
        if case .work(let section) = page { section } else { .today }
    }

    func show(_ section: PlannerSection) { show(.work(section)) }

    func show(_ page: AppPage) {
        guard !isEditing else { return }
        self.page = page
        lastPages[page.area] = page
    }

    /// Goes back to the page that was open in this area before.
    func show(area: AppArea) {
        show(lastPages[area] ?? AppPage.pages(in: area)[0])
    }

    func beginAdding(_ section: PlannerSection) {
        guard !isEditing else { return }
        pendingAddition = section
        show(section)
    }

    func openStudio(_ kind: StudioKind) {
        guard !isEditing else { return }
        pendingStudio = kind
    }

    /// `quietly` is for changes that nobody made by hand. They must not interrupt anyone when they fail.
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
            data = next
            reloadWidgets()
            return true
        } catch {
            if !quietly { alert("The change was not saved", error.localizedDescription) }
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

    private static func showAlert(_ title: String, _ text: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.runModal()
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
            alert("Could not save the background", error.localizedDescription)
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
