import MACWidgetsCore
import SwiftUI

struct StudioContent: View {
    let data: AppData
    let kind: StudioKind
    @Binding var settings: StudioSettings

    private var pin: Binding<UUID?> {
        Binding(get: { settings.pin(for: kind) }, set: { settings.pin($0, for: kind) })
    }

    private var selectedHabit: Habit? { data.habits.leading(pin.wrappedValue).first }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            selection
            if kind == .study {
                Divider()
                SectionHeading(title: "Study days")
                HStack(spacing: 5) {
                    ForEach(0..<7, id: \.self) { offset in
                        let day = (settings.weekStart.weekday - 1 + offset) % 7 + 1
                        let chosen = settings.study.weekdays.contains(day)
                        Button {
                            if chosen { settings.study.weekdays.remove(day) }
                            else { settings.study.weekdays.insert(day) }
                        } label: {
                            Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day - 1])
                                .font(.system(size: 13, weight: .medium))
                                .frame(maxWidth: .infinity, minHeight: 33)
                                .foregroundStyle(chosen ? Color.white : Color.primary)
                                .background(chosen ? Color.plannerFill : Color.primary.opacity(0.07), in: .rect(cornerRadius: 11))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(chosen && settings.study.weekdays.count == 1)
                        .help(Calendar.current.weekdaySymbols[day - 1])
                        .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                        .accessibilityAddTraits(chosen ? .isSelected : [])
                    }
                }
                Toggle("Include today if scheduled", isOn: $settings.study.includeToday)
                Text("Only scheduled days from the start date through the day before the deadline count.")
                    .font(.callout).foregroundStyle(.quiet)
                Toggle("Show study days on Today", isOn: $settings.showStudy)
            }
            if kind == .weekly {
                Divider()
                if let habit = selectedHabit {
                    let target = Binding<Int>(get: { settings.target(for: habit.id) },
                                              set: { settings.setTarget($0, for: habit.id) })
                    Stepper("Target · \(target.wrappedValue.days) a week", value: target, in: 1...7)
                    Text("Each habit keeps its own target. Click the desktop widget to check in once per day.")
                        .font(.callout).foregroundStyle(.quiet)
                } else {
                    Text("Add a habit in Habits to set its weekly target.").foregroundStyle(.quiet)
                }
                Picker("Week starts", selection: $settings.weekStart) {
                    ForEach(StudioSettings.WeekStart.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                Toggle("Show weekly progress on Today", isOn: $settings.showWeekly)
            }
        }
        .toggleStyle(.switch)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var selection: some View {
        switch kind {
        case .goal1, .goal2, .goal3, .heatmap, .study:
            selector("Date goal", items: data.dateGoals, title: \.title,
                     automatic: kind == .study ? "Follow main goal" : "Automatic · list order")
            if kind == .heatmap {
                Text("The selected goal also leads on Today and in the menu bar.").foregroundStyle(.quiet)
            }
        case .streak, .habitMap, .calendar, .weekly:
            selector("Habit", items: data.habits, title: \.title,
                     automatic: kind == .habitMap ? "All habits" : "Automatic · first habit")
        case .number:
            selector("Number goal", items: data.numberGoals, title: \.title, automatic: "Automatic · first goal")
        case .milestone:
            selector("Milestone", items: data.milestones, title: \.title, automatic: "Automatic · first milestone")
        default: EmptyView()
        }
    }

    private func selector<Item: Identifiable>(_ label: String, items: [Item], title: KeyPath<Item, String>,
                                               automatic: String) -> some View where Item.ID == UUID {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title: label)
            Picker(label, selection: pin) {
                Text(automatic).tag(nil as UUID?)
                ForEach(items) { item in Text(item[keyPath: title]).tag(Optional(item.id)) }
            }
            .labelsHidden().frame(maxWidth: .infinity)
            if items.isEmpty {
                Text("Use the main window to add a \(label.lowercased()).")
                    .font(.callout).foregroundStyle(.quiet)
            } else {
                Text("A pinned item stays selected when you reorder your list.").font(.callout).foregroundStyle(.quiet)
            }
        }
    }
}
