import MACWidgetsCore
import SwiftUI
import WidgetKit

public struct GoalEntry: TimelineEntry {
    public let date: Date
    /// Nil when the data file exists but cannot be read.
    let data: AppData?
    let photo: CGImage?
    /// Nil until GitHub is connected.
    let github: GitHubActivity?
    /// Nil while nothing plays.
    let song: Song?
    let cover: CGImage?
    /// Nil until a city was chosen and its weather arrived.
    let weather: Weather?

    public init(date: Date, data: AppData?, photo: CGImage? = nil, github: GitHubActivity? = nil,
                song: Song? = nil, cover: CGImage? = nil, weather: Weather? = nil) {
        self.date = date
        self.data = data
        self.photo = photo
        self.github = github
        self.song = song
        self.cover = cover
        self.weather = weather
    }

    var today: Day { Day(date) }
}

public extension AppData {
    static var sample: AppData {
        var data = sampleGoals
        data.showsSongs = true
        data.weather.place = WeatherPlace(id: 0, name: "Pune", region: nil, country: "India", latitude: 18.5, longitude: 73.9, timezone: "Asia/Kolkata")
        return data
    }

    private static var sampleGoals: AppData {
        let today = Day(.now)
        let activity = Set((0..<190).filter { $0 < 10 || $0 % 4 != 2 }.map { today.adding(-$0) })
        return AppData(
            dateGoals: [
                DateGoal(title: "Launch", start: today.adding(-54), target: today.adding(36), color: .blue),
                DateGoal(title: "Exam", start: today.adding(-20), target: today.adding(39), color: .pink),
                DateGoal(title: "Trip", start: today.adding(-7), target: today.adding(3), color: .teal),
            ],
            numberGoals: [
                NumberGoal(title: "Problems solved", unit: "", current: 40, target: 100, deadline: today.adding(5)),
                NumberGoal(title: "Books read", unit: "", current: 9, target: 12),
            ],
            habits: [
                Habit(title: "Exercise", doneDays: activity),
                Habit(title: "Read", doneDays: Set((1...190).filter { $0 % 3 != 0 }.map { today.adding(-$0) })),
                Habit(title: "Walk", doneDays: Set((0..<190).filter { $0 % 5 < 2 }.map { today.adding(-$0) })),
            ],
            milestones: [Milestone(title: "First run", date: today.adding(-42))])
    }
}

public extension GitHubActivity {
    /// A made-up year for the widget gallery and the Studio.
    static var sample: GitHubActivity {
        let today = Day(.now)
        let days = (0..<364).reversed().map { age in
            let level = age < 4 ? [4, 2, 3, 1][age] : (age * 7 + age / 5 * 3 + age / 31) % 9 % 5
            let count = [0, 2, 5, 8, 12][level]
            return DayCount(day: today.adding(-age), contributions: count, level: level, commits: count * 3 / 4)
        }
        return GitHubActivity(login: "octocat", days: days, syncedAt: .now)
    }
}

public extension Song {
    /// A made-up song for the widget gallery and the Studio.
    static var sample: Song {
        Song(title: "Winter Lights", artist: "The Made-up Band", album: nil, player: "Music", isPlaying: true, duration: 214,
             position: 76, measured: .now, tint: 0x3A2A52)
    }
}

public extension Weather {
    /// Made-up weather for the widget gallery and the Studio.
    static var sample: Weather {
        let now = Date.now, hour = 3600.0, start = Calendar.current.startOfDay(for: now)
        let codes = [1, 2, 2, 3, 61, 2, 1, 0]
        return Weather(place: "Pune", placeID: 0, timezone: TimeZone.current.identifier, unit: .celsius, fetchedAt: now, temperature: 24, code: 2, isDay: true,
                       hours: (1...8).map { Hour(time: now.addingTimeInterval(Double($0) * hour), temperature: 24 + Double($0 % 3), code: codes[$0 - 1], isDay: true) },
                       days: (0..<4).map { Forecast(date: start.addingTimeInterval(Double($0) * 86400), high: 29 - Double($0), low: 17 + Double($0 % 2),
                                                    code: [2, 61, 3, 1][$0], sunrise: nil, sunset: nil) })
    }
}
