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

- **23 widgets** for dates, habits, numbers, milestones, GitHub activity, music, weather, focus and moods
- **Greeting** says hi with your name, the date, a small clock with the time, the weather and your next date, as one sentence
- **Nimbus** is a fluffy 3D cloud with moods and a personality you choose. It climbs windows, sits on widgets, changes shape, types along with you and sleeps on the lock screen. It also brings you news in a speech bubble.
- **Reactions to apps:** Nimbus takes out a notebook for notes and a brush for design, and stays quiet during calls and video. It hides while Keynote or PowerPoint is in front, unless you set **Nimbus › Privacy › During presentations** to **Stay**.
- **Now playing** for every player, in an app or in the browser
- **Weather** and the moon, **Focus** sessions with an optional floating timer, and **Year in pixels** for your moods with an optional evening reminder
- **Widget Studio**, on the **Widgets** page, for typefaces, colours and photo backgrounds; widgets start as crystal glass with bold, rounded numbers and handwritten greetings (Caveat), and most can read as one sentence with **Layout › Sentence**
- **Themes** with falling blossoms, rain, leaves or snow, twinkling stars, northern lights and sunset
- **Lock screen and screen saver** with your widgets in three layouts and falling snow, and music buttons on the lock screen
- **GitHub** commits and contributions next to your targets (optional)
- **Menu bar panel** with tiles for your habits, numbers, Focus, the theme and the song that plays
- **Easy to read:** four text sizes, light or dark colours and high-contrast glass, in **Settings › Appearance**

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

Open **Themes**, choose a picture in the strip and click **Use**. **Sky** has twinkling Stars, moving Northern lights and a Sunset with drifting clouds. **Options** sets how bright they are, or how much falls in the other themes. Nothing moves with Reduce Motion or in Low Power Mode, and on battery only if you turn on **Move on battery too**.

**Automatic** follows the season and the festivals. In the north, blossoms start in March, rain in June, leaves in September and snow in December. **Options › Hemisphere › South** shifts them by six months. Turning Automatic off keeps the picture of the season, and using another theme also turns it off. The app uses the month and your choice, never your location.

In light mode the seasons show by day, in dark mode by night. The lock screen, the screen saver and all other themes are always dark.

**Retro** offers Vinyl, Cassette and Pixel; while one shows, the cover of the song matches it on the **Music** page and in the menu bar panel, and in the Now playing widget with **On widgets** turned on: a record label, a cassette label or big pixels.

**Festivals** (off until you turn them on or press **Automatic**, and then on until you turn them off in **Options**) shows Christmas, New Year, Diwali, Holi, Ganesh Chaturthi, Navratri and Raksha Bandhan on their days, then returns to your own theme. Choose one in the strip and click **Show on its days**, or turn them on together with **Options › Festivals on their days**. Dates that move every year are built in to 2035, for New Delhi.

**Options › Show it** sets where the theme appears. Widgets stay crystal glass until you turn on **On widgets**; they then show a still picture, except those with a style of their own. The screen saver shows the last picture chosen on the **Lock screen** page, at first Starry night. Turn on **In the screen saver** to see your theme there instead. Your lock screen widgets show on the screen saver too. **As wallpaper** covers your wallpaper while the app runs and leaves the original in place.

A picture chosen on the **Lock screen** page is different: it becomes the wallpaper of every desktop. To get your old one back, choose it in **System Settings › Wallpaper**.

## Nimbus

Open **Nimbus** to call it, hide it or change it. **Look › Try a movement** shows all 93 movements, one by one, while Nimbus goes on as it likes on your desktop. With Reduce Motion on, each one is a still pose.

- **Look** sets its name, size, shape, colours and entrance.
- **Personality** sets its character, how much it moves and how much it shows. Try Playful or Explorer to see it chase the pointer.
- **Places** sets the displays it explores, gravity and where it rests.
- **Personality › Reactions** has a switch each for the pointer, typing and apps. With **Quiet mode**, Nimbus rests and doesn't react or speak. **Sound when clicked** is off at first.
- **Sleep** sets its hours of sleep. **Save battery** limits drawing to 30 frames per second and hides particles. It also comes on by itself when the Mac is hot, in Low Power Mode, and on battery at 20% or less.

## Update

The app tells you when a new version is out.

```sh
brew update && brew upgrade mac-widgets && mac-widgets   # Homebrew
git pull && ./scripts/build.sh                            # Git, in the Mac-Widgets folder
```

## Privacy

- Your goals, habits, moods, songs and settings stay on your Mac, in `~/Library/Application Support/MAC Widgets`. The GitHub sign-in is in the Keychain. No account, no tracking.
- The app goes online for three things only:
  - **New versions:** once a day it asks GitHub for the newest version number. To stop this, turn off **Settings › Updates › Check for updates every day**.
  - **GitHub**, if you connect it: every half hour it reads your commit and contribution counts, never your code or the names of your repositories. Private totals are included only if you ask for them.
  - **Weather**, if you choose a city: what you type in the search goes to [Open-Meteo](https://open-meteo.com/) to find the city. After that only its position is sent, about once an hour.
- Nimbus uses window positions and the pointer location. For typing, it checks the time since the last key press and the change in macOS’s total key-press count. It never reads which keys you press, typed text, window titles or screen contents.
- When you switch apps, Nimbus uses the app’s category and bundle identifier to choose a reaction. Typing speed and app activity stay in memory. No typing or app history is saved.
- **Nimbus › Privacy › Privacy mode** pauses typing checks, pointer play, app reactions, Dock and text cursor lookups, and use of favourite places. Presentation hiding still works. To delete the saved resting places, click **Forget** in **Nimbus › Places › Favourite places**.
- The optional switch **Nimbus › Privacy › See the Dock and the text cursor** asks for Accessibility access. Only positions are read, never text. With it off, Nimbus looks toward the front window while you type. No Input Monitoring permission is needed.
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
