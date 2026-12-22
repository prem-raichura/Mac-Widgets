import AppKit
import MACWidgetsCore
import SwiftUI

struct TodayView: View {
    let model: AppModel
    let gitHub: GitHubAccount
    let songs: SongWatcher
    @Environment(\.pageMargin) private var margin
    private let scrollBar = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)

    var body: some View {
        GeometryReader { window in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    progress
                    Divider().padding(.vertical, 36)
                    HStack(alignment: .top, spacing: 44) {
                        column("Habits", section: .habits) { habits }
                        column("Numbers", section: .numbers) { numbers }
                        column("Next", section: .dates) { deadlines }
                    }
                    Divider().padding(.vertical, 36)
                    LiveCards(model: model, gitHub: gitHub, songs: songs,
                              width: min(AppPage.today.contentWidth, window.size.width - 2 * margin - scrollBar))
                    Spacer(minLength: 36)
                    footer
                }
                .frame(maxWidth: AppPage.today.contentWidth)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, margin)
                .padding(.top, 24)
                .padding(.bottom, 20)
                .frame(minHeight: window.size.height, alignment: .top)
                .reportsRoom()
            }
        }
    }

    /// Uses the same pin as Goal Heatmap.
    private var hero: some View {
        let goal = model.data.mainGoal ?? .year(of: model.today)
        return HStack(alignment: .center, spacing: 48) {
            VStack(alignment: .leading, spacing: 0) {
                GoalFigure(goal: goal, today: model.today, size: 92)
                if model.data.dateGoals.isEmpty {
                    addButton("Add a date goal", section: .dates).padding(.top, 14)
                }
            }
            .fixedSize()
            GoalSquares(goal: goal, today: model.today, anchor: .trailing)
                .environment(\.widgetLook, model.data.studio.look(.heatmap, themed: false))
                .frame(maxWidth: .infinity, minHeight: 130, maxHeight: 150)
        }
    }

    @ViewBuilder private var progress: some View {
        let data = model.data
        if data.studio.showStudy || data.studio.showWeekly {
            HStack(spacing: 28) {
                if data.studio.showStudy, let goal = data.studyGoal {
                    let days = data.studio.study.remaining(for: goal, on: model.today)
                    Label("\(goal.title) · \(days) study \(days == 1 ? "day" : "days") left", systemImage: "book")
                        .lineLimit(1)
                }
                if data.studio.showWeekly, let habit = data.selectedHabits(for: .weekly).first {
                    let week = data.week(for: habit, on: model.today)
                    Label("\(habit.title) · \(week.completed)/\(week.target) this week", systemImage: "calendar")
                        .lineLimit(1)
                    Meter(week.fraction).frame(maxWidth: 100)
                }
            }
            .font(.callout.weight(.medium))
            .foregroundStyle(.planner)
            .padding(.top, 18)
        }
    }

    @ViewBuilder private var habits: some View {
        ForEach(model.data.habits) { HabitToggle(habit: $0, model: model) }
        if model.data.habits.isEmpty { addButton("Add a habit", section: .habits) }
    }

    @ViewBuilder private var numbers: some View {
        ForEach(model.data.numberGoals) { NumberControl(goal: $0, model: model) }
        if model.data.numberGoals.isEmpty { addButton("Add a number goal", section: .numbers) }
    }

    @ViewBuilder private var deadlines: some View {
        let next = model.data.deadlines(from: model.today).prefix(5)
        ForEach(next) { item in
            Button { model.show(AppPage(item.section)) } label: {
                HStack {
                    Text(item.title).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(item.date == model.today ? "Today" : model.today.days(to: item.date).days)
                        .monospacedDigit().foregroundStyle(.quiet).fixedSize()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(item.date.startOfDay().formatted(date: .complete, time: .omitted))
        }
        if next.isEmpty { Text("No deadlines").foregroundStyle(.quiet) }
    }

    private var footer: some View {
        HStack {
            Text(model.today.startOfDay().formatted(.dateTime.weekday(.wide).day().month(.wide)))
            Spacer()
            Text("\(String(model.today.year)) is \(YearProgress(on: model.today).yearFraction.wholePercent)% gone")
        }
        .font(.callout)
        .foregroundStyle(.quiet)
    }

    private func column(
        _ title: String, section: PlannerSection, @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { model.show(AppPage(section)) } label: { SectionHeading(title: title).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .help("Open \(section.label)")
            content()
        }
        .font(.system(size: 14))
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func addButton(_ title: String, section: PlannerSection) -> some View {
        Button(title, systemImage: "plus") { model.beginAdding(section) }
            .buttonStyle(AddLinkStyle())
    }
}

/// The goal's name, its days as one large number, and its date.
struct GoalFigure: View {
    let goal: DateGoal
    let today: Day
    let size: CGFloat
    var shortDate = false

    private var caption: String {
        let style = Date.FormatStyle.dateTime.day().month(.wide)
        let date = shortDate ? goal.target.shortDate(seenFrom: today)
            : goal.target.startOfDay().formatted(goal.target.year == today.year ? style : style.year())
        return switch goal.status(on: today) {
        case .upcoming: "\(goal.status(on: today).unit), until \(date)"
        case .past: "\(goal.status(on: today).unit), on \(date)"
        case .today: date
        }
    }

    var body: some View {
        let status = goal.status(on: today)
        VStack(alignment: .leading, spacing: 0) {
            Text(goal.title).font(.system(size: 16, weight: .medium)).foregroundStyle(.quiet)
                .lineLimit(1).frame(maxWidth: 260, alignment: .leading)
            Text(status.count.map { $0.formatted(.number.grouping(.never)) } ?? status.unit)
                .font(.system(size: size)).monospacedDigit().tracking(-size * 0.035)
                .padding(.vertical, -size * 0.06)
            Text(caption).font(.system(size: 14)).foregroundStyle(.quiet)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(goal.title), \(status.label)")
    }
}

/// One square per day of a goal, with the scale when a square stands for more.
struct GoalSquares: View {
    let goal: DateGoal
    let today: Day
    var anchor = UnitPoint.center

    var body: some View {
        let grid = GoalDayGrid(goal: goal, today: today)
        GoalHeatmap(grid: grid, anchor: anchor)
            .help(grid.daysPerCell == 1 ? "Filled days have passed. Today is outlined."
                : "Each square is \(grid.daysPerCell) days. Filled squares have passed.")
    }
}
