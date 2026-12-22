import Foundation

/// Everything the app saves and the widgets show.
public struct AppData: Codable, Equatable, Sendable {
    public var version = 1
    public var studio = StudioSettings()
    /// Without an open window, the app leaves the Dock and stays in the menu bar.
    public var runsInBackground = false
    /// Off until somebody wants it, because titles say a lot about a person.
    public var showsSongs = false
    public var lockScreen = LockScreenSettings()
    public var weather = WeatherSettings()
    public var focusSettings = FocusSettings()
    public var focusTimer = FocusTimer()
    public var pet = PetSettings()
    public var appearance = AppearanceSettings()
    /// "yyyy-MM-dd" to a mood from 1 to 5. Read through mood(on:).
    public internal(set) var moodLog: [String: Int] = [:]
    /// A notification in the evening of days without a mood.
    public var remindsOfMood = false
    public var checksForUpdates = true
    /// Off means that only the app itself tells about a new version.
    public var notifiesAboutUpdates = true
    /// Every new version is announced once.
    public var announcedVersion: String?
    public var dateGoals: [DateGoal]
    public var numberGoals: [NumberGoal]
    public var habits: [Habit]
    public var milestones: [Milestone]

    public init(dateGoals: [DateGoal] = [], numberGoals: [NumberGoal] = [],
                habits: [Habit] = [], milestones: [Milestone] = []) {
        self.dateGoals = dateGoals
        self.numberGoals = numberGoals
        self.habits = habits
        self.milestones = milestones
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        // Optional settings must never prevent older goals from loading.
        studio = (try? values.decode(StudioSettings.self, forKey: .studio)) ?? StudioSettings()
        runsInBackground = (try? values.decode(Bool.self, forKey: .runsInBackground)) ?? false
        showsSongs = (try? values.decode(Bool.self, forKey: .showsSongs)) ?? false
        lockScreen = (try? values.decode(LockScreenSettings.self, forKey: .lockScreen)) ?? LockScreenSettings()
        weather = (try? values.decode(WeatherSettings.self, forKey: .weather)) ?? WeatherSettings()
        focusSettings = (try? values.decode(FocusSettings.self, forKey: .focusSettings)) ?? FocusSettings()
        focusTimer = (try? values.decode(FocusTimer.self, forKey: .focusTimer)) ?? FocusTimer()
        pet = (try? values.decode(PetSettings.self, forKey: .pet)) ?? PetSettings()
        appearance = (try? values.decode(AppearanceSettings.self, forKey: .appearance)) ?? AppearanceSettings()
        moodLog = Self.readMoodLog(values, key: .moodLog)
        remindsOfMood = (try? values.decode(Bool.self, forKey: .remindsOfMood)) ?? false
        checksForUpdates = (try? values.decode(Bool.self, forKey: .checksForUpdates)) ?? true
        notifiesAboutUpdates = (try? values.decode(Bool.self, forKey: .notifiesAboutUpdates)) ?? true
        announcedVersion = try? values.decode(String.self, forKey: .announcedVersion)
        version = try values.decode(Int.self, forKey: .version)
        dateGoals = try values.decode([DateGoal].self, forKey: .dateGoals)
        numberGoals = try values.decode([NumberGoal].self, forKey: .numberGoals)
        habits = try values.decode([Habit].self, forKey: .habits)
        milestones = try values.decodeIfPresent([Milestone].self, forKey: .milestones) ?? []
    }
}

/// Reads and writes `data.json`. The app writes it; the sandboxed widgets may only read it.
public struct Store: Sendable {
    public let directory: URL
    public var fileURL: URL { directory.appending(path: "data.json") }

    public init(directory: URL = Store.defaultDirectory) {
        self.directory = directory
    }

    /// Looks up the home folder in the user database, because inside the widget's sandbox
    /// `NSHomeDirectory()` points to the widget's own container.
    public static var defaultDirectory: URL {
        let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        return URL(filePath: home, directoryHint: .isDirectory)
            .appending(path: "Library/Application Support/MAC Widgets", directoryHint: .isDirectory)
    }

    private var legacyDirectory: URL {
        directory.deletingLastPathComponent().appending(path: "GoalWidgets", directoryHint: .isDirectory)
    }

    /// The old folder still waits to be moved here. Until then nothing may create this one, or the move is skipped.
    public var legacyDirectoryIsWaiting: Bool {
        FileManager.default.fileExists(atPath: legacyDirectory.path) && !FileManager.default.fileExists(atPath: directory.path)
    }

    /// Only the app performs this move. The extension always reads the new directory.
    public func migrateLegacyDirectory() throws {
        guard legacyDirectoryIsWaiting else { return }
        try FileManager.default.moveItem(at: legacyDirectory, to: directory)
    }

    /// A missing file means nothing has been added yet. A broken one throws and stays untouched.
    public func load() throws -> AppData {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch CocoaError.fileReadNoSuchFile {
            return AppData()
        }
        return try JSONDecoder().decode(AppData.self, from: data)
    }

    public func save(_ data: AppData) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(data).write(to: fileURL, options: .atomic)
    }

    /// Moves an unreadable file aside, so that saving cannot destroy it. Returns where it went.
    public func backUpBrokenFile() throws -> URL {
        let stamp = Date.now.formatted(.verbatim(
            "\(year: .defaultDigits)\(month: .twoDigits)\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: Calendar(identifier: .gregorian)))
        let backup = directory.appending(path: "data.broken-\(stamp).json")
        try FileManager.default.moveItem(at: fileURL, to: backup)
        return backup
    }
}

extension AppData {
    /// Ticks the habit for this day. Doing it twice changes nothing, and unknown ids are ignored.
    public mutating func markHabitDone(_ id: Habit.ID, on day: Day) {
        guard let index = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[index].doneDays.insert(day)
    }

    public mutating func toggleHabit(_ id: Habit.ID, on day: Day, through today: Day = Day(.now)) {
        guard day <= today else { return }
        guard let index = habits.firstIndex(where: { $0.id == id }) else { return }
        if habits[index].doneDays.remove(day) == nil { habits[index].doneDays.insert(day) }
    }
}
