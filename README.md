<div align="center">

<img src="Support/MACWidgets.png" width="128" alt="MAC Widgets logo">

# MAC Widgets

**Goals, habits and deadlines on your Mac desktop.**

[![Version](https://img.shields.io/github/v/tag/prem-raichura/Mac-Widgets?label=version&sort=semver)](CHANGELOG.md)
![macOS 26 or later](https://img.shields.io/badge/macOS-26%2B-lightgrey)
![Swift 6.2](https://img.shields.io/badge/Swift-6.2-F05138)
![MIT license](https://img.shields.io/badge/license-MIT-blue)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Support/AppDark.png">
  <img src="Support/AppLight.png" width="800" alt="The Today screen: 36 days left to a launch with one square per day, and below it habits, number goals and the next deadlines">
</picture>

</div>

MAC Widgets counts the days to what matters to you and keeps it on your desktop. It is a native app with 15 widgets and 29 size layouts. It needs no account, sends nothing over the network, and uses no third-party code.

## Contents

- [Features](#features)
- [Install](#install)
- [Use](#use)
- [Widget Studio](#widget-studio)
- [Widgets](#widgets)
- [Your data](#your-data)
- [Troubleshooting](#troubleshooting)
- [Update or uninstall](#update-or-uninstall)
- [Development](#development)
- [License](#license)

## Features

- **Widget Studio** lets you preview a widget, change its typeface and colours, or choose a photo from your Mac.
- **Study Days** counts the days you plan to study before a deadline.
- **Weekly Target** shows how many days you checked in this week and how many more you need.
- **Date goals:** days left to a date, with one square for every day on the way.
- **Number goals:** progress to a number, such as 40 of 100 problems, and the pace you need to finish on time.
- **Habits:** daily check-ins, streaks and a heatmap of the last 26 weeks.
- **Milestones:** days since something happened.
- **Year and month progress:** how much is gone and how many days are left.
- **Menu bar panel:** check in and update numbers without opening the app.
- **Widgets that stay right:** they are planned ahead, so day counts change at midnight even when the app is closed.
- **Light and dark mode,** VoiceOver labels, and support for Reduce Motion and Reduce Transparency.

## Install

You need **macOS 26 or later**. Choose one way and paste its command into Terminal. Both build the app on your own Mac, which takes about a minute, and open it when it is ready.

### With Git

```sh
git clone https://github.com/prem-raichura/Mac-Widgets.git && cd Mac-Widgets && ./scripts/build.sh
```

This needs Apple's free Command Line Tools. If your Mac does not have them, run `xcode-select --install` first. Xcode is not needed.

### With Homebrew

```sh
brew tap prem-raichura/mac-widgets https://github.com/prem-raichura/Mac-Widgets
brew install prem-raichura/mac-widgets/mac-widgets && mac-widgets
```

The last word, `mac-widgets`, is a command of its own: it puts the app in Applications and opens it.

Either way, the app is at `/Applications/MAC Widgets.app`.

### Add widgets to your desktop

1. Right-click the desktop and choose **Edit Widgets**.
2. Search for **MAC Widgets**.
3. Drag a widget to the desktop, or click it to add it.

## Use

Open **MAC Widgets** from Applications or from its icon in the menu bar. The app has no Dock icon.

| To do this | Do that |
|---|---|
| Add something | Click **+** and choose what to add. In a list, press Command-N. |
| Edit or delete | Click **…** at the end of a row, or right-click the row. |
| Open Widget Studio | Click the sliders beside **+** or press Command-Comma. |
| Choose the main goal | In **Dates**, drag a goal to the top or pin a goal in **Widget Studio → Goal Heatmap → Content**. It leads on **Today**, in the menu bar and in Goal Heatmap. |
| Check in a habit | Click it on **Today**, in the menu bar panel, or in the Habit streak or Weekly Target widget. |
| Correct a past day | In **Habits**, click the calendar of a habit, then click the day. |
| Update a number | Use **−** and **+**, or click the number and type. It is saved while you type. |

### Pick a date

<img src="Support/DatePicker.png" width="280" align="right" alt="The calendar for choosing a date, with buttons for 1 week, 1 month and 3 months">

Click a date in a form to open its calendar. Click a day to choose it, or use a button below for a common choice. The month and year at the top open lists, for dates that are far away.

With the keyboard:

- **Arrow keys** move by a day or a week.
- **Page Up** and **Page Down** move by a month.
- **Return** confirms.

### Read the heatmaps

**Goal Heatmap** fills in past days, outlines today and leaves future days faint. For goals longer than 1,096 days, the caption tells you how many days each cell represents.

**Habit Heatmap** shows one week per column. Stronger colours mean you completed more of your habits that day.

<br clear="right">

## Widget Studio

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Support/StudioDark.png">
  <img src="Support/StudioLight.png" width="760" alt="Six widget examples including a violet dotted countdown, a serif Study Days card and a Weekly Target with four check-ins">
</picture>

1. Open the main window and click the **sliders** beside **+**. Choose a widget from the menu at the top right.
2. Try the supported sizes. Switch between **My data** and **Sample**, or choose **Tomorrow** to preview the next day. These switches only affect the preview.
3. Under **Style**, choose System, Rounded, Serif or Mono, then adjust the weight and accent. Pick a plain background, a gradient or a local JPEG, PNG or HEIC photo. Use **Crop** to align the photo and **Dim** to keep text readable. Both heatmaps also support dots, squares and adjustable spacing.
4. Choose **Roll** for changing digits, **Fade** for a crossfade or **Off** for still updates. The app respects Reduce Motion. On the desktop, macOS controls when updates animate. Tinted appearances may hide custom backgrounds.
5. Use **Content** where available to pin an item. Switch widgets to edit several at once. **Copy style from** leaves your pinned items alone. **Reset style** restores the selected widget's appearance. **Save** applies all edits and **Cancel** discards them.

### Plan a study week

- In **Study Days → Content**, select a goal or follow your main goal. Choose the weekdays you study and whether to include today. Counting begins no earlier than the goal's start date and excludes the deadline. A Monday-to-Friday schedule with a Friday exam gives you four study days on Monday morning if you include today.
- In **Weekly Target → Content**, choose a habit and set its target from 1 to 7 days. Each habit starts at 5. Use the Mac's first day of the week or choose Monday or Sunday. Clicking the widget checks in once for today. To correct a check-in, use the calendar in **Habits**.
- Both widgets have an option to show their progress on the app's **Today** screen.

## Widgets

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Support/WidgetsDark.png">
  <img src="Support/WidgetsLight.png" width="640" alt="Small and medium widgets with sample data">
</picture>

| Widget | Small | Medium | Large |
|---|---|---|---|
| **Today** | Next deadline and habits done | The same, with a progress ring | |
| **Goal Heatmap** | Main date goal | Main date goal with its date | Up to three date goals |
| **Study Days** | Scheduled days left | Count with weekday schedule | |
| **Weekly Target** | Check-ins and target | Weekly strip and progress bar | |
| **Goal 1, Goal 2, Goal 3** | Countdown to that date goal | | |
| **Goal list** | | Three nearest date goals | Eight nearest date goals |
| **Weekly Deadlines** | | Next three in seven days | Next eight in seven days |
| **Number goal** | First number goal | Up to three | |
| **Habit streak** | First habit | Up to three | |
| **Habit Heatmap** | One or all habits, 7 weeks | One or all habits, 16 weeks | Up to three habits, one by one |
| **Habit Calendar** | | First habit, this month | First habit, this month |
| **Days Since** | First milestone | First two milestones | |
| **Year and month** | Year | Year and month | |

The table shows the default selections. A pin takes priority over list order and follows the item when you reorder it. Deleting the item restores the automatic selection. Clicking Habit streak or Weekly Target checks in for today. A second click leaves the check-in in place. Other widgets open the app.

### Limits

- Copies and sizes of one widget share settings. To show three different countdowns, set up **Goal 1**, **Goal 2** and **Goal 3** separately.
- The app is signed for the Mac that built it. To give a ready-made copy to others, you need an Apple Developer account. Anyone can build their own copy from this repository.

## Your data

Goals and Studio preferences live in `data.json`. The app saves resized copies of your photos in `Backgrounds/` and leaves the originals alone. Both are in the same local folder.

```
~/Library/Application Support/MAC Widgets/
```

- To **back up**, quit the app and copy the entire folder, including any photos.
- To **restore**, quit the app, put the folder back and reopen the app.
- **Damaged file:** the app keeps it beside the new one as `data.broken-<date>-<time>.json` and tells you, instead of overwriting it.

Widgets have read-only access to this folder. A saved photo copy is removed when you save a style change that leaves it unused.

## Troubleshooting

**The build says that the macOS 26 SDK is missing.** Your Command Line Tools are too old or incomplete. Update them in **System Settings > General > Software Update**, or get them from [Apple's download page](https://developer.apple.com/download/all/).

**The build says `SwiftUIMacros.StateMacro` could not be found.** The code was built with the SDK for macOS 27, which needs Xcode. Use `scripts/build.sh` instead of `swift build`. It chooses the right SDK.

**Homebrew refuses to load the formula because the tap is not trusted.** Use the full name, `prem-raichura/mac-widgets/mac-widgets`, as in the install command.

**The widgets are not in the gallery.** Open the app once and wait a moment. Then check that macOS knows them:

```sh
pluginkit -m -p com.apple.widgetkit-extension | grep macwidgets
```

If a line appears but the gallery is still empty, log out and back in.

**A widget still looks old after an update.** Remove it from the desktop and add it again.

**A widget says "Goals could not be read".** Open the app. It explains what is wrong with the file and where it put the old one.

## Update or uninstall

An update keeps your data. [CHANGELOG.md](CHANGELOG.md) lists what is new in each version. To see which version you have, select the app in Finder and press Command-I.

### Update

Update the same way you installed.

With Git, in the `Mac-Widgets` folder:

```sh
git pull && ./scripts/build.sh
```

With Homebrew:

```sh
brew update && brew upgrade mac-widgets && mac-widgets
```

### Uninstall

These commands quit the app and remove it with its widgets. Your goals stay, in case you install it again.

If you installed with Git:

```sh
pkill -x "MAC Widgets"; rm -rf "/Applications/MAC Widgets.app" "$HOME/Library/Caches/MACWidgets"
```

You can then delete the `Mac-Widgets` folder you downloaded.

If you installed with Homebrew:

```sh
pkill -x "MAC Widgets"; brew uninstall mac-widgets && brew untap prem-raichura/mac-widgets; rm -rf "/Applications/MAC Widgets.app"
```

To delete your goals, habits, milestones, settings and saved background copies too, run this as well. It cannot be undone:

```sh
rm -rf "$HOME/Library/Application Support/MAC Widgets"
```

## Development

```sh
scripts/build.sh --no-install   # build and sign without installing
scripts/build.sh                # build, install and open
```

`--no-install` leaves the app in `~/Library/Caches/MACWidgets/stage`.

| Folder | Contents |
|---|---|
| `Sources/MACWidgetsCore` | Dates, goals, habits, saving, and the drawing that the app and the widgets share |
| `Sources/MACWidgetsApp` | The window and the menu bar panel |
| `Sources/MACWidgetsCards` | The SwiftUI views shared by the Studio preview and desktop widgets |
| `Sources/MACWidgetsExtension` | WidgetKit configurations and timelines for all 15 widgets |
| `Support` | Logo, pictures, property lists and the widget's permissions |
| `scripts` | Build and install |
| `Formula` | The Homebrew formula |

The app writes `data.json` and the local background images. The widgets read them in a sandbox. Each time you change something, the app saves the file and asks macOS to redraw the widgets.

### Versions

Versions follow [Semantic Versioning](https://semver.org). The number is in `VERSION` and nowhere else: the build puts it into the app and the widgets.

1. List each change under `## Unreleased` in `CHANGELOG.md`, in the same commit as the change.
2. Run `scripts/release.sh patch` for fixes, `minor` for new features, or `major` when something stops working as before. It builds the app, closes the list, and commits and tags the version.
3. Run `scripts/release.sh publish` to push it and create its page under [Releases](https://github.com/prem-raichura/Mac-Widgets/releases). This needs [GitHub's command line tool](https://cli.github.com).

### Contribute

Bug reports and pull requests are welcome. For a larger change, please open an issue first.

1. Describe the problem or the idea.
2. Run `scripts/build.sh` and try your change in the app and on the desktop.
3. Check the result in light and dark mode.
4. Add a line to `CHANGELOG.md`.

Some rules keep the project building and looking the same:

- No third-party packages, and nothing that needs Xcode, such as App Intents or `#Preview`.
- Widget names and descriptions must be plain strings. With text put together at run time, macOS stops all widgets of the app.
- Use the two colours in `Palette.swift`: `.planner` for progress and `.quiet` for supporting text.
- Keep `data.json` readable for older files. New fields need a default value.

## License

[MIT](LICENSE) © 2026 Prem Raichura
