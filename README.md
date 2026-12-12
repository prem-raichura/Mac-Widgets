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

MAC Widgets counts the days to what matters to you and keeps it on your desktop. It is a small native app with 13 widgets. It needs no account, sends nothing over the network, and uses no third-party code.

## Contents

- [Features](#features)
- [Install](#install)
- [Use](#use)
- [Widgets](#widgets)
- [Your data](#your-data)
- [Troubleshooting](#troubleshooting)
- [Update or uninstall](#update-or-uninstall)
- [Development](#development)
- [License](#license)

## Features

- **Date goals:** days left to a date, with one square for every day on the way.
- **Number goals:** progress to a number, such as 40 of 100 problems, and the pace you need to finish on time.
- **Habits:** daily check-ins, streaks and a heatmap of the last 26 weeks.
- **Milestones:** days since something happened.
- **Year and month progress:** how much is gone and how many days are left.
- **Menu bar panel:** check in and update numbers without opening the app.
- **Widgets that stay right:** they are planned ahead, so day counts change at midnight even when the app is closed.
- **Light and dark mode,** VoiceOver labels, and support for Reduce Transparency.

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
| Choose the main goal | In **Dates**, drag a goal to the top. It leads on **Today** and in the Goal Heatmap widget. |
| Check in a habit | Click it on **Today**, in the menu bar panel, or in the Habit streak widget. |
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

**Goal heatmap:** filled squares are days that have passed, the outlined square is today, and grey squares are days still to come. Goals longer than 1,096 days use one square for several days, and the widget says how many.

**Habit heatmap:** each column is a week. A stronger square means you did more of your habits that day.

<br clear="right">

## Widgets

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Support/WidgetsDark.png">
  <img src="Support/WidgetsLight.png" width="640" alt="Small and medium widgets with sample data">
</picture>

| Widget | Small | Medium | Large |
|---|---|---|---|
| **Today** | Next deadline and habits done | The same, with a progress ring | |
| **Goal Heatmap** | First date goal | First date goal with its date | Up to three date goals |
| **Goal 1, Goal 2, Goal 3** | Countdown to that date goal | | |
| **Goal list** | | Three nearest date goals | Eight nearest date goals |
| **Weekly Deadlines** | | Next three in seven days | Next eight in seven days |
| **Number goal** | First number goal | Up to three | |
| **Habit streak** | First habit | Up to three | |
| **Habit Heatmap** | All habits, 7 weeks | All habits, 16 weeks | Up to three habits, one by one |
| **Habit Calendar** | | First habit, this month | First habit, this month |
| **Days Since** | First milestone | First two milestones | |
| **Year and month** | Year | Year and month | |

Widgets show your items in the order of the app's lists, so drag an item up to bring it onto a widget. Clicking a habit in the Habit streak widget marks it done for today. A second click changes nothing, so you cannot undo it by accident. Clicking any other widget opens the app.

### Limits

- You cannot choose an item for a single widget. That needs a tool that only comes with Xcode, so the order of your lists decides.
- The app is signed for the Mac that built it. To give a ready-made copy to others, you need an Apple Developer account. Anyone can build their own copy from this repository.

## Your data

Everything stays in one readable file on your Mac:

```
~/Library/Application Support/MAC Widgets/data.json
```

- **Back up:** quit the app and copy the file.
- **Restore:** quit the app, put the copy back, and open the app again.
- **Damaged file:** the app keeps it beside the new one as `data.broken-<date>-<time>.json` and tells you, instead of overwriting it.

The widgets can read this file but not change it.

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

To delete your goals, habits and milestones too, run this as well. It cannot be undone:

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
| `Sources/MACWidgetsExtension` | The 13 widgets |
| `Support` | Logo, pictures, property lists and the widget's permissions |
| `scripts` | Build and install |
| `Formula` | The Homebrew formula |

The app writes `data.json`. The widgets run in a sandbox and only read it. Each time you change something, the app saves the file and asks macOS to redraw the widgets.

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
