<div align="center">

<img src="Support/MACWidgets.png" width="112" alt="MAC Widgets logo">

# MAC Widgets

**Goals, habits, music, weather and GitHub activity on your Mac desktop.**

[![Version](https://img.shields.io/github/v/tag/prem-raichura/Mac-Widgets?label=version&sort=semver)](https://github.com/prem-raichura/Mac-Widgets/releases)
![macOS 26 or later](https://img.shields.io/badge/macOS-26%2B-lightgrey)
[![MIT license](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Support/AppDark.png">
  <img src="Support/AppLight.png" width="800" alt="The Today page: a greeting, the days left to a trip, today’s habits, Start focus and the weather">
</picture>

</div>

A free and native macOS app. No account needed, no ads, no tracking.

## Features

- **23 widgets** for dates, habits, numbers, milestones, GitHub, music, weather, focus and moods
- **Nimbus**, a fluffy 3D cloud with moods. It climbs windows, sits on widgets, brings you news and sleeps on the lock screen
- **Now playing** for every player, in an app or in the browser
- **Focus** sessions, **weather** with the moon, and **Year in pixels** for your moods
- **Widget Studio** for typefaces, colours, photo backgrounds and widgets that read as one sentence
- **Themes** with snow, rain, blossoms, leaves, stars, northern lights and sunset
- **Lock screen and screen saver** with your widgets, and music buttons on the lock screen
- **GitHub** commits and contributions next to your targets (optional)
- **Menu bar panel** for your habits, numbers, Focus, the theme and the song
- **Easy to read:** four text sizes, light or dark colours and high-contrast glass

| | |
|:-:|:-:|
| <img src="Support/Snow.png" alt="The GitHub page with today’s commits and a year of contributions, over the Snow theme"> | <picture><source media="(prefers-color-scheme: dark)" srcset="Support/StudioDark.png"><img src="Support/StudioLight.png" alt="Widgets with different typefaces, colours and backgrounds"></picture> |
| The app with the **Snow** theme | **Widget Studio** styles |
| <picture><source media="(prefers-color-scheme: dark)" srcset="Support/GitHubDark.png"><img src="Support/GitHubLight.png" alt="GitHub commits with a bar for each day, and GitHub contributions as a heatmap"></picture> | <img src="Support/Wallpapers.png" alt="Five wallpapers: Dusk, Starry night, Dawn, Northern lights and Forest"> |
| **GitHub** widgets | **Wallpapers** |
| <img src="Support/LockScreen.png" alt="The lock screen: three small glass tiles under the clock, and the song that plays in a pill below"> | <img src="Support/NowPlaying.png" alt="Now playing in three sizes, with covers, titles and buttons"> |
| **Lock screen** | **Now playing** |

## Install

You need macOS 26 or later and Apple's Command Line Tools (`xcode-select --install`). The app is built on your Mac, which takes about a minute.

**Homebrew**

```sh
brew tap prem-raichura/mac-widgets https://github.com/prem-raichura/Mac-Widgets
brew install prem-raichura/mac-widgets/mac-widgets && mac-widgets
```

**Git**

```sh
git clone https://github.com/prem-raichura/Mac-Widgets.git && cd Mac-Widgets && ./scripts/build.sh
```

## Get started

1. Open **MAC Widgets**, choose **Dates**, **Numbers**, **Habits** or **Milestones** in the sidebar and click **Add**.
2. Right-click the desktop, choose **Edit Widgets** and search for **MAC Widgets**.
3. Drag the widgets you like onto the desktop.

**Music**, **Weather**, **GitHub**, **Lock screen** and **Nimbus** each have a page in the sidebar. For the app itself, open **Settings** (Command-comma).

Weather, GitHub, music and the lock screen need the app to run. Turn on **Settings › General › Open at login**, and it starts with your Mac.

## Themes

Open **Themes**, choose a picture and click **Use**. **Options** sets how it looks and where it shows.

**Automatic** follows the season and the festivals. It uses the month, never your location; **Options › Hemisphere › South** shifts the seasons by six months.

Nothing moves with Reduce Motion or in Low Power Mode, and on battery only if you turn on **Move on battery too**.

A picture chosen on the **Lock screen** page becomes the wallpaper of every desktop. To get your old one back, choose it in **System Settings › Wallpaper**.

## Nimbus

Open **Nimbus** to call it, hide it or change its look, character, places and sleep. **Look › Try a movement** shows everything it can do.

It stays quiet during calls and video, and hides while Keynote or PowerPoint is in front. With **Quiet mode** it only rests. **Save battery** makes it draw less, and comes on by itself when the Mac is hot, in Low Power Mode, and on battery at 20% or less.

## Update

The app tells you when a new version is out.

```sh
brew update && brew upgrade mac-widgets && mac-widgets   # Homebrew
git pull && ./scripts/build.sh                            # Git, in the Mac-Widgets folder
```

## Privacy

- Your goals, habits, moods, songs and settings stay on your Mac, in `~/Library/Application Support/MAC Widgets`. The GitHub sign-in is in the Keychain.
- The app goes online for three things only:
  - **New versions:** once a day it asks GitHub for the newest version number. Turn this off in **Settings › Updates**.
  - **GitHub**, if you connect it: it reads your commit and contribution counts, never your code or the names of your repositories. Private totals are included only if you ask for them.
  - **Weather**, if you choose a city: your search goes to [Open-Meteo](https://open-meteo.com/) to find the city, and after that only its position.
- Nimbus uses window positions, the pointer, which app is in front and how fast you type. It never reads which keys you press, typed text, window titles or screen contents, and no typing or app history is saved. **Nimbus › Privacy › Privacy mode** pauses typing checks, pointer play and app reactions.
- **Nimbus › Privacy › See the Dock and the text cursor** is optional and asks for Accessibility access. Only positions are read, never text.
- Music is off until you turn it on. Turning it off deletes the saved title and cover.
- The lock screen shows no widgets until you choose them. Then anybody near your Mac can read them.

## Troubleshooting

<details>
<summary><b>The widgets are not in the gallery</b></summary>

Open the app once and wait a moment. If they are still missing, log out and back in.
</details>

<details>
<summary><b>A widget says "Reconnect GitHub"</b></summary>

Click the widget. If the page has the button **Allow access**, click it, enter your Mac password and choose **Always Allow**. macOS asks for this after each update of the app. Otherwise, click **Reconnect GitHub**.
</details>

<details>
<summary><b>Now playing stays empty</b></summary>

Check that the app is running, and open **Music**. If it is off, click **Turn on music**.
</details>

<details>
<summary><b>My widgets are not on the lock screen</b></summary>

Check that the app is running. On the **Lock screen** page, choose your widgets and turn on **Show this lock screen**.
</details>

## Uninstall

If you installed the screen saver, first click **Remove** under **Screen saver** on the **Lock screen** page. If you chose a picture for the lock screen, it is still your wallpaper. Choose another one in **System Settings › Wallpaper**.

```sh
# Installed with Homebrew
pkill -x "MAC Widgets"; brew uninstall mac-widgets && brew untap prem-raichura/mac-widgets; rm -rf "/Applications/MAC Widgets.app"

# Installed with Git
pkill -x "MAC Widgets"; rm -rf "/Applications/MAC Widgets.app" "$HOME/Library/Caches/MACWidgets"
```

Everything you entered stays on your Mac. To delete all of it and the GitHub sign-in too, which cannot be undone:

```sh
rm -rf "$HOME/Library/Application Support/MAC Widgets"; security delete-generic-password -s "MAC Widgets GitHub"
```

If you connected GitHub, remove the app there too, in **Settings › Applications › Authorized OAuth Apps**.

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE) © 2026 Prem Raichura

The Caveat typeface is © The Caveat Project Authors, under the [SIL Open Font License 1.1](Support/Fonts/Caveat-OFL.txt).
