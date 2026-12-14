<p align="center">
  <img src="LogoCandidates/AppIcon-1024.png" width="140" alt="Daymark app icon: a friendly hourglass" />
</p>

<h1 align="center">Daymark</h1>

<p align="center"><strong>Time, made friendly.</strong><br />
Native macOS countdowns in your menu bar and desktop widgets, for exams, deadlines, birthdays and anything with a date.</p>

<p align="center">
  <img alt="macOS 15 or later" src="https://img.shields.io/badge/macOS-15%2B-blue" />
  <img alt="SwiftUI and WidgetKit" src="https://img.shields.io/badge/SwiftUI-%2B%20WidgetKit-indigo" />
  <img alt="Liquid Glass ready" src="https://img.shields.io/badge/Liquid%20Glass-ready-purple" />
  <img alt="Private by design" src="https://img.shields.io/badge/private-local%20only-green" />
</p>

Daymark is a small native Mac utility. It starts completely clean, with no sample events forced on you. Add a countdown in seconds, then choose where it lives: the menu bar, a desktop widget, or both. Everything stays on your Mac. There is no account, no network code, and no ads.

## Features

**You choose where it appears.** Turn the menu bar countdown on or off in Settings, and pick what it shows: title and days left, days only, or icon only. Desktop widgets come in Small, Medium and Large. Each widget can show a different countdown: right-click it and choose Edit Widget.

**The editor asks for almost nothing.** A title and a day is all you need. There is no time-of-day selector and no seconds setting to fiddle with. The editor shows a live "in X days" preview as you pick the date. Subtitle, note, icon, colour and widget style (Detailed or Minimal) sit one tap deeper.

**It looks like macOS.** Daymark uses the system font (SF Pro), respects Light and Dark mode, and uses Liquid Glass materials on macOS 26 or later with a frosted material fallback on macOS 15. Detailed countdowns tick live; Minimal ones simply show days left and stay calm.

**It stays organised.** Search, pin a countdown so the widget and menu bar follow it, duplicate, hide past events, and see what is coming up next.

## Install

### From the DMG

1. Download `Daymark.dmg` from the [latest release](https://github.com/nomandhoni-cs/Daymark/releases/latest), open it, and drag **Daymark** to Applications.
2. Launch Daymark from Launchpad. It also appears in your menu bar.
3. Click the date and time in the menu bar, scroll down, choose Edit Widgets, and add a Daymark widget size.

The DMG is ad-hoc signed for local use. It launches fine, but for the widget to stay in sync with your edits you will want a signed build from source with a free Personal Team. See below.

### From source

Requirements: macOS 15 or later, Xcode 16 or later. XcodeGen is optional because the project file is committed.

1. Open `Daymark.xcodeproj`.
2. For both the DaymarkApp and DaymarkWidget targets, open Signing and Capabilities, enable Automatically manage signing, and select your Personal Team.
3. Press Command R to run. Add the widget from Notification Center as described above.

`project.yml` is the source of truth for the project. Run `xcodegen --spec project.yml` after adding files. One exception: XcodeGen ignores `.icon` bundles. The committed project file already has `AppIcon.icon` wired into the DaymarkApp target. If you regenerate the project, drag `AppIcon.icon` into the Xcode project navigator onto the DaymarkApp target to re-wire it, or simply keep the committed project file.

## Make it yours

First run shows a short welcome screen. Create your first countdown, or load the optional sample exam routine (one tap, in Settings as well). Nothing is loaded unless you ask for it.

Settings (Command comma) controls placement: menu bar on or off, what the menu bar shows, whether past countdowns stay in the list, and Light, Dark or System appearance. Per countdown, the editor controls icon, colour, note and widget style.

## Sample data (optional)

Settings contains a button that loads a sample exam routine: 9 Honours 4th Year Accounting exams, first exam 10 January 2027 at 1:00 PM. It is only a starting point. Delete any item, or use Delete all countdowns in Settings to return to a clean slate.

## Brand and design

The icon is a friendly hourglass character: deep navy `#1E2642` and warm amber `#E3973C` on dusty periwinkle `#7F90A8`. The final artwork was generated from the prompt in [`IconGenerationPrompt.md`](IconGenerationPrompt.md), traced into separate colour layers with VTracer, and built as a Liquid Glass layered icon (`AppIcon.icon`) that Xcode compiles for macOS 26 and earlier. Earlier logo candidates are kept in [`LogoCandidates/`](LogoCandidates/), with notes in [`LogoCandidates/REPORT.md`](LogoCandidates/REPORT.md).

Typography is SF Pro throughout, with the rounded design for numerals. Nothing custom. The app honours macOS text sizing, Increase Contrast and Reduce Motion through system materials and fonts.

## Architecture

```
App/      SwiftUI app: sidebar, dashboard, editor, menu bar, settings
Shared/   CountdownItem model, CountdownStore (App Group), DisplayPreferences, Brand
Widget/   AppIntentTimelineProvider: per-widget configuration (countdown, colour)
project.yml  XcodeGen spec. Bundle id com.nomandhoni.daymark
```

Edits save to the shared App Group container, then the app asks WidgetKit to reload timelines. Unconfigured widgets follow the pinned countdown, or the next upcoming one. Signed builds use the App Group. Direct DMG builds are not provisioned for App Groups, so they run unsandboxed and mirror saves to `~/Library/Application Support/Daymark/countdowns.json`, which the widget reads as a fallback.

## Privacy

Daymark has no network code, no analytics and no accounts. Countdowns are stored locally in the app's App Group container and never leave your Mac.

## License

MIT. See [LICENSE](LICENSE).
