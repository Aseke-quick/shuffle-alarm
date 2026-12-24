# Wakemix

Cross-platform alarm clock that wakes people with a rotating set of different sounds.
Display name Wakemix ("A new mix every morning"; until 2026-10-29 "Shuffle Alarm"). The package `shuffle_alarm`, the app IDs, the database name and the repo names keep the old name (docs/DECISIONS.md, 2.2a).
The roadmap and task checklist live in `PLAN.md`. Run `/next-task` to work on the next task.

## Product rules (never break)
- UI text is in English, Russian and Kazakh (the user's choice, 2026-11-14; before that English only). Every text a person reads is in `lib/l10n/app_en.arb` (the template), `app_ru.arb` and `app_kk.arb`, never a literal in a widget. A new text goes into all three files. The Language setting chooses; by default the app follows the device, and English stands in for any other language.
- One sound plays for at most 30 s. When it ends, the next sound starts immediately.
- The alarm keeps rotating until Stop or Snooze. Total cap: 10 min (setting), then it stops and is logged as "missed".
- Bundled clips are cut to max 29 s, because iOS AlarmKit only accepts alarm sounds shorter than 30 s.
- No copyrighted music. Every bundled audio file needs an entry in `assets/library/manifest.json` (title, artist, license, sourceUrl, attribution).
- Allowed licenses for bundled audio: `original` (made by us), CC0, CC BY 4.0 (credit in the Credits screen), or a license that explicitly allows redistribution inside apps. Never CC BY-NC, CC BY-ND, or "free for videos only" licenses.
- User songs and voice recordings stay on the device. Never upload them anywhere.
- Alarm reliability beats features: any change to scheduling or ringing must pass the alarm test checklist (`PLAN.md` task 4.5) on every affected platform.
- Ask for permissions with a short explanation screen first. No dark patterns.

## Tech stack
- Flutter stable, Dart, Material 3.
- State: flutter_riverpod. Routing: go_router.
- Storage: drift (SQLite, also on web). Simple settings: shared_preferences.
- Audio, behind the `SoundPlayer` interface: the web plays through Web Audio (`lib/platform/web/web_sound_player.dart`, docs/DECISIONS.md 2.4); Android through its own Kotlin (`RingService.kt`, `SoundChannel.kt`, docs/DECISIONS.md 4.3); on iOS AlarmKit plays the ring, and `SoundChannel.swift` follows it and plays the previews (docs/DECISIONS.md 5.3); the Dart side of both phones is `NativeSoundPlayer`; audioplayers (supports all 6 platforms) for the desktop. Recording: record. File import: file_picker.
- Alarm scheduling, always behind the `AlarmScheduler` interface:
  - Android: AlarmManager `setAlarmClock` + foreground service + full-screen intent, in our own Kotlin code (docs/DECISIONS.md, 4.1 to 4.3). Its tests: `cd android && ./gradlew :app:testDebugUnitTest`.
  - iOS 26+: AlarmKit, in our own Swift code in `ios/Runner/` (docs/DECISIONS.md, 5.1 and 5.2). Its tests: `cd ios && xcodebuild test -workspace Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,name=<iPhone>'`. Before iOS 26 nothing rings, and the app says so.
  - Desktop: in-app scheduler + tray icon; the app keeps running in the background.
  - Web: in-tab scheduler, test version only.
- Before adding any package: check pub.dev for platform support, recent releases and license. If it does not cover all 6 platforms, hide it behind an interface with a fallback.

## Architecture
- `lib/core/`: pure Dart, no Flutter imports. Models, `RotationEngine`, clip rules, adaptive weights.
- `lib/data/`: drift database, repositories, library loader for `manifest.json`.
- `lib/platform/`: `AlarmScheduler` and `SoundPlayer` interfaces + `android/`, `ios/`, `desktop/`, `web/` implementations.
- `lib/design/`: the Wakemix design system (structure: ADR-001; look "Vinyl": docs/DECISIONS.md, 2026-12-24): tokens (the only colors in `lib/`), `WakemixTheme`, the bundled fonts and the components. Flutter and `material_ui` only, never `lib/data/` or `lib/features/`; components take plain values. Features take colors and text styles from the theme, never `Color(0x…)`. Pages lay out one column with the tabs at the bottom, or from 1000 px (`Layout.isWide`) two columns beside a side panel, over a `Backdrop` (`PageScaffold`, `TabPage`).
- `lib/l10n/`: the texts in three languages (`app_*.arb`), the classes generated from them, and `tr` (`texts.dart`): the texts of the language the app shows now. Screens and the functions that write a text read `tr`; design components take their texts as values.
- `lib/features/`: `alarms/`, `ringing/`, `library/`, `voice/`, `insights/` (the Analytics tab), `settings/`.
- `assets/library/<genre>/`: audio clips + `manifest.json`. `tool/`: dev scripts. `test/` mirrors `lib/`.
- Features never call platform code directly, only through the interfaces.

## Commands
- `flutter pub get`
- `flutter run -d chrome` (web test version)
- `dart format .`
- `dart run build_runner build` (after changing the drift tables in `lib/data/database.dart`; commit the regenerated `database.g.dart`)
- `flutter gen-l10n` (after changing a text in `lib/l10n/app_*.arb`; `flutter pub get` runs it too; commit the regenerated `app_localizations*.dart`)
- `flutter analyze` (must report 0 issues)
- `flutter test -j 8` (one file: `flutter test test/core/rotation_engine_test.dart`; never two runs at once, as both write `build/native_assets`)
- `TZ=Europe/Berlin flutter test test/core/next_ring_test.dart test/core/bedtime_test.dart test/core/morning_test.dart` (the daylight saving time tests, skipped in other zones; CI also runs them in America/New_York)
- `flutter build web --release --base-href /<repo-name>/ --no-web-resources-cdn` (as the deploy job builds it: the site serves CanvasKit itself)
- `tool/prepare_audio.sh [-s START] [-e END] [-l LUFS] INPUT assets/library/<genre> ID` (a new library clip: an `.mp3`, and in `ios/` a `.caf` for the iPhone; -18, -16 or -14 LUFS for intensity 1, 2 or 3; then its `manifest.json` entry)
- `dart run tool/check_licenses.dart` (audio license check, from Phase 3)

## Workflow
- Follow `PLAN.md` in order. One task per session; `/clear` between tasks.
- If a task touches 2+ files, propose a short plan first and wait for approval.
- Write tests first for everything in `lib/core/`.
- A task is done only when `flutter analyze` is clean, `flutter test` passes, the task's "Done when" check is met with evidence shown, and its checkbox in `PLAN.md` is ticked.
- Commit after each task: `type(scope): summary`, e.g. `feat(rotation): add shuffle bag`.
- Never commit secrets, signing keys or user audio.
- If a requirement is unclear or a platform limit blocks it, stop and ask. Record decisions and limits in `docs/DECISIONS.md`.
- Big, open work (such as the redesign) runs through the 10x-Team process (`/10x-Team:10x-team`): its state is in `.10x/` (status, handoff, specs, ADRs, reviews; see `.10x/README.md`). `docs/DECISIONS.md` stays the main decision log and links to each ADR.

## Work fast and spend few tokens (the user's rule, 2026-11-15)
The project took a month to reach task 2.6, and the user's usage limit ran out several times. Speed and a small token bill come before polish. For every session:
- **Start small.** Read `PLAN.md` only around the task (`grep -n "2\.6" PLAN.md`), and the first section of `.10x/handoff.md`. Never read `docs/DECISIONS.md` whole (140 KB): `grep` for the topic. Read code with `grep` and line ranges, not whole files.
- **Plan in 5 lines, then build.** No brainstorm rounds, no spec, ADR or review files, and no 10x-Team process, unless the user asks for them. Decide what the user delegated ("не трогай меня", "сделай как надо") and say what was chosen.
- **Ask at most one question per task,** and only for what cannot be undone: publishing, deleting, spending money, a rule of the product.
- **Test what can break, once.** Tests first for `lib/core/`; for a screen, one widget test per behavior. No runs with deliberate bugs. While working, run only the test files of the change; `dart format .`, `flutter analyze` and the whole `flutter test` once, at the end.
- **Chrome only for ringing.** A real run in headless Chrome only when the change touches scheduling, ringing or the database, and once. Screenshots only when the look changes: at most 3, on one sheet.
- **Design:** show one proposal, or two side by side, once. No rounds of mockups.
- **Write short.** A Progress log line in `PLAN.md` is one sentence. An entry in `docs/DECISIONS.md` is for a real decision and at most 8 lines. Commit messages: a subject and up to 3 lines. The answer to the user: at most 10 lines, in simple Russian.
- **No side sessions and no subagents** unless the user asks.
- **Stop when the task's "Done when" is met.** Note other ideas in one line each; do not build them.

## Gotchas
- Web: browsers block audio until the user interacts with the page, so alarms need an "Arm alarms" tap. Background tabs are throttled (silent audio does not prevent it), so check the clock on every tick instead of relying on one long timer. A hidden tab ran a ring 21.7 s late in Chrome (docs/DECISIONS.md, 2.4), and Chrome lets sound play after any earlier tap on the site, so the blocked path is tested with widget tests only.
- Web notifications: a page can show one only on a computer's browser: `new Notification` throws in Chrome and Samsung Internet on Android, and Safari on an iPhone has no `Notification` (`docs/DECISIONS.md`, 2.4a). In headless Chrome, `Browser.setPermission` gives the answer to the question, and holds only while that DevTools session lasts.
- Web: a browser's Back and Forward reach the app as a new address, which `PopScope` never hears of. The `redirect` in `lib/router.dart` keeps a ring on its screen (docs/DECISIONS.md, 2.5).
- Web database: `web/sqlite3.wasm` and `web/drift_worker.js` must come from the releases of the drift and sqlite3 versions in `pubspec.lock` (`docs/DECISIONS.md`, 2.1). The Claude app's browser pane cannot open the database (its shared workers cannot fetch), so check it in Chrome with `tool/web_database_check.dart`. Its shared worker keeps the database in memory across a navigation, so test what a new visit reads from IndexedDB in a new browser on the same profile.
- Web database updates: while a tab of an older build is open, a new tab runs on the old tables, as an open database does not migrate. A tab of an older build also takes the version back when it opens the database, so the next visit runs the same migration step again. So each step of `AppDatabase.migration` must be able to run twice (`createTable` can, `addColumn` cannot), and new data goes in a new table where it can (ADR-003).
- iOS: AlarmKit fixes the sound when the alarm is scheduled. Sounds are .caf/.wav/.aiff, under 30 s, in the app bundle (Flutter's assets too, by `FlutterDartProject.lookupKey`) or, for the person's own, in `Library/Sounds` (measured in 5.1). The first `schedule` asks for the permission by itself, so nothing is scheduled before the permission screen got it. The simulators are poor at it: 27.0 refuses the permission without a question, and the home screen of 26.5 crashed when an alarm rang, so check a ring on an iPhone. Rotation = a chain of `.fixed` alarms, one per sound, set only for the next ring of each alarm, with a silent one at the 10-min cap; Stop or Snooze on one ends them all. iOS draws the lock screen of a ring: an app chooses only its title and one more button (Snooze). There is no public API for alarm loudness, so escalation on iOS = ordering clips from gentle to strong.
- Android: use single-fire `setAlarmClock` alarms and reschedule after each ring, reboot and time-zone change. `USE_EXACT_ALARM` and full-screen intents need Play Console declarations (allowed for alarm apps).
- Desktop: alarms ring only while the computer is awake and the app runs in the tray. Windows and Linux apps must be built on those systems (use GitHub Actions runners).
