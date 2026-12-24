# Changelog

All notable changes to MAC Widgets. Versions follow [Semantic Versioning](https://semver.org): the first number changes when something stops working as before, the second when something is added, and the third when something is fixed.

## Unreleased

## 3.0.2 (2026-12-25)

### Changed

- As wallpaper, Snow, Blossoms, Rain and Leaves have the same colours as on the Themes page, also when the app is light and the Mac is dark.

## 3.0.1 (2026-12-24)

### Added

- Keys for the small buttons in the menu bar panel: S stops the session or skips the break, N and P change the song.

### Fixed

- Today and the lock screen name the same part of the day: afternoon until 18:00, evening until 5:00.

## 3.0.0 (2026-12-24)

### Added

- A new window with a page for everything in its sidebar: Today, Dates, Numbers, Habits, Milestones, Focus, Music, Weather, Moods, GitHub, Themes, Widgets, Lock screen, Nimbus and Settings.
- Nimbus tells you news in a speech bubble. While it is hidden, asleep or in Quiet mode, the window or the menu bar panel does.
- Undo after you delete a date, number, habit or milestone.
- **Count by** for a number: + and − then change it by 5, 10 or whatever you choose.
- On the Nimbus page: how much Nimbus says, and whether it hops for big wins.
- A floating timer while you focus, and an evening reminder on days without a mood. Both are off until you turn them on.
- Three layouts for the lock screen: Calm clock, Sentence and Corner. Your widgets are small glass tiles or one sentence, and the music is a slim pill with the buttons you choose. Click a tile or the music in the preview to change it. The full widgets are still there under Show widgets as. The screen saver now shows the same widgets.
- Settings for light or dark colours, text size and high-contrast glass.
- On the Widgets page: the margin of every widget, and how much a colour, theme or cover behind it is dimmed.

### Changed

- A new icon, and a new mark in the menu bar, in dusk blue and peach. A second peach dot appears at its lower right while something waits for you.
- Work and Vibe are gone. Songs is now Music, Pet is Nimbus, and Widget Studio is the Widgets page. Command-comma now opens Settings.
- Widgets look like crystal glass, with bold, rounded numbers. Greetings and the words of a sentence are written by hand. A typeface, photo or colour that you chose stays.
- Now playing starts as crystal glass too, and says whether the song is playing or paused. For the colour of the cover, choose **Cover** under **Background** on the Widgets page.
- **Automatic** in Themes also shows the festivals on their days. Choose which ones in the strip, or turn them all off in **Options**.
- A new date goes to its place by day. Widgets that show the first dates follow; **Study days** keeps the date it had.
- The pictures of the themes and the colours of the widgets are calmer. In light mode Snow, Blossoms, Rain and Leaves now show by day.
- Widgets stay crystal glass while a theme is on. To have its picture there again, turn on **On widgets** in Themes › **Options**.
- Nimbus climbs hand over hand, and no two climbs in a row look the same. It follows its mood: steady, in springy two-handed leaps, or half asleep with a yawn. Now and then it waves at you, slips and catches itself, or takes a breather. At the top it swings over the edge, turns a somersault or flops down flat. With Reduce Motion, battery saving or the Minimal character it climbs plainly.
- Nimbus's rosy cheeks are solid pink. Before, the window behind shone through them.
- Widgets have clearer names: Goal 1 is now Date 1, Goal Heatmap is Date heatmap, Goal list is Date list, Number goal is Number and Weekly Deadlines is Next 7 days. Widgets on your desktop stay as they are.
- The menu bar panel has tiles for up to six habits and numbers, Focus, the theme and the song. Its other switches moved: Run in background is in Settings, and where a theme shows is in Themes › Options.

### Removed

- Today no longer has the squares of your main date, buttons for your numbers, the list of the next dates and how much of the year is gone. The Date heatmap widget, Numbers, Dates and the Year and month widget show them. The cards for music, weather, focus, moods and GitHub are on their own pages and as widgets.

## 2.21.0 (2026-12-22)

### Added

- Sentence layout in Widget Studio: countdowns, Days Since, habit streak, number goal, weekly target, study days, Today, Year, GitHub Commits, Now Playing, weather, moon and focus can read as one sentence with coloured chips, on any background, keeping their buttons. Now Playing's sentence stands on the song's cover. Every widget starts as before; choose Layout › Sentence for the ones you want.

### Fixed

- In dark mode, the coloured chips of the Greeting widget are easier to read.

## 2.20.0 (2026-12-21)

### Added

- Greeting widget: says hi with your name, the date, a small clock with the time, the weather and your next goal or focus, as one sentence on the background you choose in Widget Studio. Your first name comes from your Mac account; change it in Widget Studio. It stays on your Mac.
- Caveat, a handwriting typeface, is now the default for widgets. Widgets whose typeface you chose in Widget Studio keep it, and Caveat is one more choice under Typeface.

### Fixed

- Choosing Photo as a widget background in Widget Studio no longer leaves the app waiting for a photo panel that never appears.

## 2.19.1 (2026-12-21)

### Fixed

- When widgets are dimmed on the desktop, the bar in Now Playing shows how far the song has played instead of looking full. It moves on every few seconds there; in full colour it still moves smoothly.

## 2.19.0 (2026-12-21)

### Fixed

- Security: widget buttons that change something (habits, songs, the focus timer, today's mood) now carry a secret key made once on each Mac, so another app or a web page can no longer press them through a macwidgets:// link. Links that only open a page, and the Shortcuts links for Nimbus's Focus, work as before.
- Security: the Now Playing helper starts only while the installed app is exactly as it was signed, so a program that swaps the helper cannot borrow the app's permissions.
- A broken answer from the weather service can no longer crash the weather widget: impossible temperatures are left out.
- A damaged song file can no longer crash the Now Playing widget.

## 2.18.0 (2026-12-21)

### Added

- Retro in Vibe › Themes: Vinyl (a turntable whose record spins, with music notes drifting down), Cassette (a synthwave sunset with a cassette whose reels turn) and Pixel (an 8-bit landscape with falling pixels). While a retro theme shows, the song cover in the Now Playing widget and on the Songs page matches it: the label of a record, a cassette's label, or big pixels.

## 2.17.0 (2026-12-21)

### Added

- Festivals in Vibe › Themes: Christmas, New Year, Diwali, Holi, Ganesh Chaturthi, Navratri and Raksha Bandhan. Switch Festivals on and tick the ones you want: on each festival's days its picture replaces your theme in Vibe, widgets, the desktop and the screen saver, and your own theme comes back the day after. Diwali lasts five days, Holi two, Ganesh Chaturthi until Anant Chaturdashi, and Navratri nine nights plus Dussehra, each night in its own colour. Dates that move every year are built in to 2035, for New Delhi. Festivals are off until you switch them on. Preview shows each festival's picture before its days.

## 2.16.0 (2026-12-21)

### Added

- In Vibe › Themes, choose Stars, Northern lights or Sunset. Adjust the brightness of the moving effects or save a still picture. Sky works in Vibe, on the desktop, in widgets and in the screen saver.

## 2.15.0 (2026-12-21)

### Added

- In Vibe › Themes, choose Blossoms, Rain, Leaves or Snow. Turn on Automatic seasons to follow the calendar in your hemisphere. Turn it off to keep the current scene.
- The screen saver can follow your theme independently of the lock screen picture.

## 2.14.1 (2026-12-20)

### Changed

- Nimbus stops recalculating settled movements and reuses free picture buffers when the display is still using the oldest one.

## 2.14.0 (2026-12-19)

### Added

- In Vibe › Pet, browse 93 movements, pause the preview or use the arrows to try another. With Reduce Motion, the gallery shows still poses.
- Choose how often Nimbus moves, how expressive it is, how strongly gravity pulls, where it explores and rests, and when it sleeps. A soft click sound is optional and starts off.
- Control typing, pointer and app reactions separately. Quiet mode pauses automatic reactions. Privacy mode also stops keyboard checks, Dock and text cursor lookups, and learning favourite places. Presentation hiding has its own switch.

### Changed

- Nimbus saves power when the Mac is hot, in Low Power Mode or running on 20% battery or less. Battery saving limits animation to 30 frames per second, reduces edge smoothing on supported Macs and hides particles. You can turn it on anytime in Vibe › Pet › Power.
- Nimbus raises a hand when following the pointer and reaches out when chasing it.

### Fixed

- Nimbus’s rounded arms stay attached to its shoulders as it stretches to climb.
- Rearranging displays releases clicks on the previous display. Desktop changes while Nimbus is hidden no longer trigger a window scan.
- Turning off typing reactions leaves pointer play working. Nimbus reaches left when chasing the pointer to the left.
- Nimbus can finish a ceiling walk in battery saving mode. A long Spin in the gallery settles without spinning backwards.
- Quiet mode uses a fade on desktop changes. Reduce Motion keeps automatic walks on the current display.

## 2.13.0 (2026-12-17)

### Added

- Nimbus puts on glasses and types along after three detected presses in two seconds, even during a short message. It takes coffee breaks during long sessions. When the keyboard timer misses presses, Nimbus uses the change in the system’s total key-press count. It never reads or saves what you type.
- Nimbus briefly brings out a notebook for notes or a brush for design. It stays quiet for calls and video and hides while Keynote or PowerPoint is in front. Other full-screen apps keep their desktop entrances.
- Nimbus follows the pointer with its eyes and turns when it comes close. Curious occasionally approaches, Playful and Explorer chase and catch, and three close passes make it step aside. A click makes it tumble in place. While you type, it looks toward the front window or, with Accessibility enabled, the text cursor.

### Changed

- Nimbus uses less CPU when walking, typing and climbing by showing previously drawn poses again and reusing their buffers once the display is finished with them. It pauses its settings preview off screen and checks fewer windows while resting. It still follows a moving window every frame.

## 2.12.0 (2026-12-16)

### Added

- Nimbus changes shape for what it does, smoothly and back: it rolls as a ball, naps and dreams as a flat cloud (under its blanket it stays round, as on the lock screen), floats down under a parachute, slides down walls as a droplet, rests between widgets as a hammock, charges as a little capsule, stretches tall to climb, spreads wings when flung, bounces like a spring, puffs up into a balloon, spins as a small saucer, sneaks like a ghost and shivers in a shell. With Reduce Motion the shapes simply cross-fade.
- Nimbus has moods that drift back over about twenty minutes and are lifted by what happens: commits and habits make it happier, music more playful, the night sleepier. Pick its personality in Vibe › Pet: Calm, Curious (the default), Playful, Sleepy, Explorer or Minimal, which barely moves and only reacts quietly. It never asks to be cared for.
- How Nimbus feels shows: it blinks and breathes slowly when tired and quickly when excited, tilts its head when curious or puzzled, blushes when happy, and looks down while it concentrates. New moves come from its feelings: dreaming, hugging itself, laughing, meditating and a puzzled look.
- Nimbus remembers where it likes to rest (on this Mac only) and now and then walks back there for a rest. Clear them with Forget favourite places in Vibe › Pet.

### Fixed

- Nimbus now appears over full-screen apps and plays its entrance where you placed it when you switch Spaces. Locking the Mac, hiding Nimbus and turning on “Hide while I share my screen” still hide the desktop pet.

## 2.11.1 (2026-12-15)

### Changed

- Switching to another desktop, Nimbus now stays exactly where it is and its entrance plays right there. Put in the air, or on a window that is not on the new desktop, it stays hovering where you put it. If it had walked onto such a window by itself, it holds still through the entrance and then comes down.

## 2.11.0 (2026-12-15)

### Added

- Nimbus reacts to the Mac itself: it glows when the charger goes in, stretches when the battery is full, gets sleepy and saves energy in Low Power Mode or on a low battery, sits by a little lamp in dark mode, looks round when an app opens, is surprised when one quits, explores a new display and rolls over when its display goes, walks over when Vibe > Pet opens, and cheers once after an update. New switches in Vibe > Pet: a break reminder after 90 minutes of work, and Hide while I share my screen (both off).
- When the Mac locks, Nimbus remembers where it was. Before the Mac sleeps it curls up under a blanket, and after you unlock it wakes there from a small dot, stretches, looks round, and waves if you were away half an hour or more. On the lock screen and screen saver it sleeps under its blanket.
- Switching to another desktop, Nimbus arrives through a door, a portal, an elevator, a cloud, a tunnel, a fold, a curtain, as a rolling ball or as a paper plane: chosen in Vibe > Pet, or at random and never the same twice in a row. With Reduce Motion it simply fades in.

## 2.10.0 (2026-12-15)

### Added

- Nimbus treats your Mac as its room. It climbs the sides of windows and the screen, hangs and swings from the top of the screen, sits on window edges with its legs dangling, lies down on wide windows, and rides a window you drag. When a window under it closes or is minimized, it falls and lands on the next thing below.
- Desktop widgets are furniture: Nimbus hops between them, rests in the gap between two, slides off their rounded edges, and hides behind windows in front, peeking out.
- Nimbus leans on the screen's sides, sits in corners, peeks in from outside the screen edge, rolls on the floor, skates along the Dock, rests under the menu bar and peeks round the notch. When the Dock shows under it, it steps off.
- Put Nimbus down anywhere and it stays there, hovering. Let go just above a window or widget, and it stands on it. A fast fling still throws it.
- Small round arms and legs come out of Nimbus when it climbs, hangs or sits on an edge, and go back in afterwards. It casts a soft shadow on what it stands on.
- With more than one display, Nimbus walks across from one to the other, and hides only on the display where an app is full screen.
- Nimbus reads during macOS Focus too, through two Shortcuts automations. Vibe > Pet explains them and copies the links.
- New switches in Vibe > Pet: walk on windows, sit on desktop widgets, climb walls and hang from the top, see the Dock and text cursor, and Show what Nimbus sees (an outline of its room for checking).

## 2.9.1 (2026-12-14)

### Fixed

- Nimbus puts its book away when a focus round is paused. Before, it kept reading quietly and held back its reactions, such as dancing to a song.

## 2.9.0 (2026-12-14)

### Added

- Nimbus: a fluffy 3D cloud that lives on your screen, above all windows. It walks on windows and the Dock, floats, and does what it likes, never in the same pattern. It reacts to focus (glasses and a book), habits, goals, commits, songs, moods, weather, the time of day, being away, the battery, your pointer and closing windows. Drag it, click it, or hide it for an hour. Choose its name, size, shape (cloud or snowball) and look in Vibe > Pet.
- Nimbus sleeps and drifts across the screen saver and the lock screen, with its own switch.
- Year in Pixels: one coloured square for each day's mood, in two sizes. Set today's mood with one click from the widget, and any past day in Vibe > Moods.

### Removed

- The Vibe Pet widget. Nimbus now lives on the screen instead. If it is still on your desktop, remove it in Edit Widgets.

### Fixed

- Now Playing keeps the song you played last when its player closes. Before, it could jump to an old paused tab or app that macOS handed "Now Playing" to.

## 2.8.0 (2026-12-13)

### Added

- Weather: the weather of your city now, in the next hours and the next days, in two sizes. Weather data by Open-Meteo.com.
- Moon: the phase of the moon and the next full or new moon, worked out on your Mac.
- Focus: focus rounds with rests, with buttons in the widget and in the menu bar panel. Each finished round can add 1 to a number goal, and the app tells you when a round ends.

## 2.7.0 (2026-12-13)

### Added

- Lock Screen in Vibe: your widgets on the lock screen of your Mac. Choose from all 18, drag them where you want them and change their size. Nothing covers the clock or your picture.
- Music buttons on the lock screen.
- Falling snow on the lock screen, and five snow pictures that become your wallpaper on every desktop, so they are also behind the clock of the lock screen.
- A screen saver with the same picture and snow. The app installs it, keeps it up to date and removes it again.

## 2.6.0 (2026-12-13)

### Added

- Now Playing: cover, title, progress and buttons for every music and media player, in an app or in the browser. In three sizes, in Vibe and in the menu bar panel.
- The background of Now Playing takes its colour from the cover.

### Fixed

- A build from source with the same version number now also shows its new widgets in Edit Widgets.

## 2.5.0 (2026-12-13)

### Added

- The app looks for a new version once a day and tells you with a notification, a line in the window and one in the menu bar panel. It shows the right command for Homebrew or Git. You can switch off only the notification, or the whole check.
- Check for Updates in the app menu.

### Changed

- A shorter README. Everything about development moved to CONTRIBUTING.md.

## 2.4.0 (2026-12-13)

### Added

- Two areas in the title bar: Work for your plans, and Vibe for live and fun widgets. Command-1 and Command-2 switch between them.
- Vibe opens with your live widgets, and has pages for GitHub and Themes.
- Themes, starting with Snow: in the Vibe area, as a still picture on widgets, and falling on the desktop behind your windows.
- Five pictures for the snow theme: Dusk, Starry night, Dawn, Northern lights and Forest. Any of them can cover your wallpaper, or be saved as a file.

### Changed

- The app has a Dock icon, and its window opens on the desktop you are using. With Run in background, the icon is there only while the window is open.
- Open at login is in the menu bar panel too.
- The pages Today, Dates, Numbers, Habits and Milestones moved from the title bar to a row below it.
- GitHub is connected in Vibe. Its widgets open that page.

## 2.3.0 (2026-12-13)

### Added

- GitHub Commits: your commits today and this week, next to a daily and a weekly goal.
- GitHub Contributions: your year on GitHub as a heatmap, in three sizes.
- An optional GitHub connection in Widget Studio. It asks for no access to repositories, and the app stays offline without it.
- A switch to open the app at login.

### Fixed

- One setting that cannot be read no longer resets the other settings in Widget Studio.

## 2.2.0 (2026-12-12)

### Added

- Widget Studio with live previews, pinned items, per-widget fonts, weights, accents, gradients, local photos and motion controls.
- Study Days with selectable weekdays and Weekly Target with per-habit goals, plus optional progress on Today.
- Adjustable dots, squares and spacing for both heatmaps. Styles can be copied between widgets and reset individually.
- Commands in the README to remove the app.

## 2.1.0 (2026-12-12)

The first public version.

### Added

- A new design for the app and all 13 widgets, with one blue colour in light and dark mode.
- Tabs in the title bar, and a Today screen that leads with your main goal.
- A calendar for choosing dates, with common choices and keyboard control.
- A heatmap of the last 26 weeks of habits.
- A new logo and menu bar icon.
- Installation with one Git or Homebrew command.

### Changed

- The first goal in Dates now leads on Today, as it does in the Goal Heatmap widget.
- Numbers are saved while you type.
- The app builds with any macOS 26 SDK.

### Fixed

- Progress recorded from the menu bar is no longer lost when you save a number goal that was open at the time.
- A data file that cannot be opened for a moment stays in place. Only a damaged one is moved aside.
- A link from a widget no longer closes a form you are filling in.
- A check-in just after midnight can no longer change the day before.
- A slow pace reads "1 every 30 days" instead of "0 per day".
- Widgets refresh when the app starts.
