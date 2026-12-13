import MACWidgetsCards
import MACWidgetsCore
import SwiftUI

struct PetPage: View {
    let model: AppModel
    let gitHub: GitHubAccount
    @State private var draft = ""
    @FocusState private var editingName: Bool

    private var pet: PetSettings { model.data.pet }

    var body: some View {
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 18) {
                LiveCard(kind: .pet, family: .systemMedium, model: model, gitHub: gitHub)
                LiveCard(kind: .pet, family: .systemSmall, model: model, gitHub: gitHub)
                Button("Style these widgets", systemImage: "slider.horizontal.3") { model.openStudio(.pet) }
                    .buttonStyle(AddLinkStyle())
            }
            .frame(width: 344)
            panel.frame(maxWidth: 380, alignment: .leading).vibePanel(model.data.studio.vibe)
        }
        .onAppear { draft = pet.name }
    }

    private var panel: some View {
        let day = model.data.petDay(at: .now, github: gitHub.activity)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                PetCreature(color: pet.color, mood: day.mood, wearsScarf: model.data.studio.vibe.theme == .snow, moves: true)
                    .frame(width: 96, height: 96)
                VStack(alignment: .leading, spacing: 4) {
                    Text(pet.name).font(.title2.weight(.semibold))
                    Text(day.line).foregroundStyle(.secondary)
                }
            }
            Divider()
            LabeledContent("Name") {
                TextField("Name", text: $draft, prompt: Text(PetSettings.standardName))
                    .focused($editingName)
                    .onSubmit(saveName)
                    .frame(maxWidth: 200)
            }
            .onChange(of: editingName) { _, editing in if !editing { saveName() } }
            LabeledContent("Colour") {
                HStack(spacing: 8) {
                    ForEach(PetColor.allCases) { color in
                        Button { model.update { $0.pet.color = color } } label: {
                            Circle().fill(color.color).frame(width: 24, height: 24)
                                .overlay(Circle().strokeBorder(Color.primary.opacity(pet.color == color ? 0.9 : 0.15), lineWidth: pet.color == color ? 2 : 1))
                        }
                        .buttonStyle(.plain)
                        .help(color.name)
                        .accessibilityLabel(color.name)
                        .accessibilityAddTraits(pet.color == color ? .isSelected : [])
                    }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text("What \(pet.name) feels").font(.headline)
                Text("It celebrates when all your habits are done, your daily GitHub goal is reached, or you finish 4 focus rounds.")
                Text("It is happy as soon as something has started, while you focus, or when you feel good.")
                Text("It sleeps from 23:00 to 7:00. It is never sad: on a hard day it stays with you.")
            }
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func saveName() {
        model.update { $0.pet.name = draft }
        draft = model.data.pet.name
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
