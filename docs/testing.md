<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Testing

`./localPipeline.sh` is the authoritative gate. It verifies formatting,
analysis, the 100-line function limit, shell/Python/Kotlin tooling, docs and
workflow YAML, secret and vulnerability scans, Dart/JVM/widget tests, at least
99% line and 99% branch coverage (see [Coverage](#coverage)), Android lint,
APK creation,
the privacy gate (`tool/check_privacy.sh`: release-APK permission allowlist
plus a scan for audio-persisting and network APIs, see
[`privacy.md`](privacy.md)), the SPDX and CycloneDX SBOMs of the release APK
and the Docker package.

The SBOM is checked twice: `tool/license_inventory/tests/test_generate_sbom.py`
proves that it lists exactly the shipped components of the inventory, and that
the official SPDX validator rejects a missing field, an invalid licence
expression and a relationship to an unknown element. The same file proves that
the CycloneDX document has the same components, versions, licences, purls,
hashes and relationships without nested components, that the strict CycloneDX
validator rejects broken documents, and that dangling or repeated references
are refused. The step `sbom`
generates and validates the real documents of every release build.
`tool/tests/test_pipeline_steps.sh` fails when CI does not run a pipeline step.

## Order of the pipeline steps

On a host with at least 8 cores and about 24 GB of memory, 12 GiB of it
available, `./localPipeline.sh` runs

1. `toolchain`, `tools`, `deps`, `format`, `analyze` and `secrets`,
2. side by side the static checks, the Flutter tests with their coverage gate,
   and `native`, `apk`, `privacy`, `sbom`,
3. `docker`.

Smaller hosts, GitHub's runners among them, and runs with `--sequential` or
`--verbose` do one step after another. Every step keeps its log and its line in
the summary. A step whose needed step did not pass is not run and reported as
`SKIP`; the run fails. A large host with too little available memory says so and
stays sequential. A checkout allows one run at a time; a second one ends at once
with exit code 3.

`flutter test` and the `flutter assemble` of a Gradle build both write
`.dart_tool/flutter_build/dart_plugin_registrant.dart` without a lock, and
`flutter assemble` rewrites `lib/l10n/generated/`, which the tests compile.
Beside Gradle the tests therefore run in a copy of the sources,
`build/pipeline-test`. Gradle and the image build never run at the same time.

The image build repeats the Dart gates only when they were not selected or did
not all pass in the same run. `tool/tests/test_pipeline_lanes.sh` and
`tool/tests/test_docker_gates.sh` test these rules.

Automated tests cover the alarm state machine, measurement/session races,
permission outcomes, stale events, settings migrations, channel payloads,
phone/tablet widgets, Settings and About. For the four UI languages
(ADR 0006) `test/l10n/arb_consistency_test.dart` compares every translation
with the German template (keys, placeholders, plural forms, nothing left in
German) and `test/l10n/localized_layout_test.dart` renders every page in
every language on a 360 px phone at normal and doubled text size.
`test/l10n/about_label_layout_test.dart` checks with the real Roboto font that
no label of the About page breaks inside a word. There are no golden (image comparison) tests: `test/l10n/small_screen_large_text_test.dart`
and the layout tests check sizes and overflow instead, and the README
screenshots are rendered on request with `tool/render_screenshots.sh`.

## End-to-end tests

`test/e2e/` proves the wired app: every test starts `main()` with the real
controllers, repositories and platform adapters, taps what a user sees, and
checks the screen as well as the native calls or the stored data. The tests run
with `flutter test`, so they are part of the `test` step:

```sh
tool/flutter.sh test test/e2e
```

Only the outer boundary is simulated, in `test/e2e/harness/`:

- `native_host.dart`: the Android side of
  [`platform-channels.md`](platform-channels.md), with the real channel names,
  message encoding, error codes and session rules;
- `device_store.dart`: the stored preferences; the data survives a restart of
  the app. It replaces the Android storage implementation with the
  method-channel fallback of the shared_preferences plugin. On a phone the
  plugin uses JNI instead, which only `check_jni_symbols.py` (are the symbols
  in the APK?) and device checks cover;
- `e2e_app.dart`: the driver (start, restart, room level over time, taps,
  leaving and returning).

Time and date are the one exception. The app measures with the boot-time clock
of the system and reads `DateTime.now()`, which ignore the fake time of widget
tests. The harness therefore replaces these two, and nothing else, in the
widget that `main()` hands to `runApp` (`RaumfreundApp.withTime`). It can also
let the device sleep: the clock goes on, but no timer runs. One test runs
`main()` without this change, so the real clock is covered too.

| File | Topic |
| --- | --- |
| `first_start_test.dart` | defaults, permission, start and stop |
| `light_test.dart` | zones, hysteresis, brief peaks |
| `alarm_test.dart` | countdown, repetition, outputs, companion |
| `settings_test.dart` | saved changes, drafts, limits, test mode |
| `language_test.dart` | four languages, large text, phone and tablet |
| `stars_test.dart` | stars, levels, shop, reset, old wallets |
| `winter_test.dart` | December, January, next December |
| `lifecycle_test.dart` | background, navigation, double taps |
| `suspend_test.dart` | locked phone that sleeps for minutes or hours |
| `failure_test.dart` | recorder, storage and build-information errors |
| `privacy_test.dart` | what a full session stores |

The microphone, the sound, the vibration and the system dialogs themselves stay
device checks.

## Open device checks

Open device acceptance work:

- microphone permission and settings redirection on two manufacturers;
- occupied/interrupted microphone behavior;
- lower the red limit, scroll down to **Speichern** with a finger on a slider,
  save and reopen Settings: the limit is unchanged (issue #21);
- vibration availability and alarm audibility;
- background/foreground behavior and a 30-minute thermal soak, including
  the sleep and wake-up of ADR 0005 (see below);
- TalkBack, large text and reduced-motion checks on real hardware;
- check the level-up announcement and the shop dance, including reduced motion,
  after earning stars and after restoring an existing wallet;
- unlock Flocke at level 3, select each pet and restart; check all moods,
  accessories, alarm departure and return, sleep and wake, TalkBack and
  reduced motion on a physical device;
- winter edition in December: buy, place and remove every item for all three
  companions, with all scene items at once; watch smoothness and battery use on
  an older phone and on a tablet; repeat with TalkBack and reduced motion; then
  start once with the device date in January (Rudi and the scene are gone, the
  earlier companion is back) and once in the next December (items still owned,
  nothing switched on);
- TalkBack on the About page and in the star shop: headings come before their
  text, and a save error is announced alone;
- the four languages on a device (see below), and a read-through of the
  English, Croatian and Chinese texts by native speakers.

These checks are never claimed from an emulator-only run.

## Coverage

`tool/coverage_gate.sh` reads an LCOV report and fails when line or branch
coverage of the selected sources is below its minimum; `./localPipeline.sh`
sets both minimums to 99% for every measured part:

| Part | Collected by | Sources counted |
| --- | --- | --- |
| Flutter app | `flutter test --coverage --branch-coverage` (`test` step) | `lib/` without the generated `lib/l10n/generated/` |
| Python tooling | pytest-cov with `--cov-branch` (`python` step) | `tool/demo`, `tool/function_length`, `tool/license_inventory` |
| Dart function-length checker | `dart test --coverage-path --branch-coverage` (`tooltests` step) | `tool/function_length/dart/lib/` |
| Kotlin host code | JaCoCo report of the JVM unit tests, converted by `tool/jacoco_to_lcov.sh` (`native` step) | `android/app/src/main/kotlin/` |

Flutter writes no BRF/BRH totals, so the gate counts the BRDA records itself;
a branch whose line never ran ("-") counts as missed, and a report without
branch records fails. Files no test loads cannot hide: the app imports every
library, the Python step measures whole directories, and the checker's sources
must all be in its report. Each step deletes its old report first. The Python
step also keeps pytest's own combined `--cov-fail-under=99`. Reports go to
`coverage/` and `reports/coverage/`.

Measured on 2026-12-21 (Dart checker: 148/148 lines, 73/73 branches) and
2026-12-23 (Python tooling: 752/752 lines, 192/192 branches; Kotlin host:
473/473 lines, 239/240 branches; Dart app: 4,997/4,999 lines,
1,606/1,612 branches). The branches still missing in the app are:

- in the settings repository, unreachable with the current rules:
  `save` cannot fail to open the store after its own `load()` succeeded (the
  store future is cached), and `_upgrade` never sees a version newer than the
  schema because `load()` rejects it first;
- in `MonitorController`, second guards behind an earlier one, kept so that a
  later change of the first cannot break the alarm: a suppressed sample and a
  second alarm output while one is active (readings are already dropped before
  both), a watchdog of an older session (ending a session cancels it), and a
  new session during the teardown (a start is ignored while stopping).

The Kotlin classes that use Android APIs run on the JVM with Robolectric,
which simulates the Android 16 platform; the microphone is a scripted fake
(`FakeAudioRecord.kt`), and code for older Android versions runs with a
pretended API level. These tests prove the app's own logic, not the behaviour
of a real microphone, speaker or permission dialog; those stay device checks.
Three tests read the Dart sources, so the two sides cannot drift apart: the
alarm output timeout (`PoliciesTest`), the level of digital silence
(`RmsCalculatorTest`), and the channel names, method names and level failure
codes (`ProtocolTest`).
The one missing Kotlin branch is a null check the compiler adds in
`SessionTracker.isCurrent`: a running session always has a token. The first
run downloads the simulated platform (about 200 MB) to `~/.m2`.

Not gated: the one-line entry point
`tool/function_length/dart/bin/check.dart` (exercised by a test, but
`dart test` reports only `lib/`), and the shell scripts. They have behaviour
tests in `tool/tests/`, but no line or branch coverage figure: no evaluated
tool measures their branches reliably, and line coverage from bash's trace
needs a mapping that has not been built (see
[`maintenance-deferrals.md`](maintenance-deferrals.md), MR-2026-12-09-02).
No shell test runs `build_alarm_sound.sh`, `check_function_length.sh`,
`generate_coverage_imports.sh`, `kotlin_lint.sh`,
`render_screenshots.sh` or `demo/record_demo.sh` (the last one has a pytest
test); of `docker_check.sh` only the arguments of the image build are tested.

## Checking the alarm sound and vibration on a device

The sound is a short whistle and a hushing "sch-sch-schhh" (about 1.2 s) on
the phone's alarm volume, so it plays in silent mode too. Listen once in a
noisy room: the hush must stay audible, and the whistle must not startle.

The alarm vibrates in three pulses (about 1.1 s) with alarm usage, so it
follows the phone's alarm-vibration setting, also in silent mode.

1. In **Einstellungen**, lower **Rot ab** to about 55 dB, set **Alarm nach**
   to 3 seconds, switch **Vibration** on (optionally **Alarmton** off to feel
   only the vibration) and save.
2. Start the measurement and speak loudly or clap for more than three
   seconds until "Alarm läuft" appears and Mia hides.
3. Expected: three distinct pulses. If nothing vibrates, check the Android
   setting for alarm vibration (Settings, Sound and vibration, Vibration and
   haptics) and whether the device has a vibrator at all.
4. On a tablet without a vibrator, with **Alarmton** off: "Alarm ausgelöst"
   stays shown for as long as it is loud (open for the owner).
5. Restore the thresholds with **Standardwerte**.

## Checking sleep and wake-up on a device

ADR 0005 pauses a running measurement in the background and resumes it on
return. Unit, widget and app tests cover the rules with fake ports; these
device checks are open for the owner:

1. Start the measurement, press Home. Android shows no microphone
   indicator while the app is away.
2. Open the app again: Mia is asleep for a moment, then yawns, blinks and
   stretches while the measurement already runs again (stop button, live
   gauge).
3. Repeat with the app switcher, the screen lock (power button) and split
   screen (the app stays measuring while visible next to another app).
4. Return during a phone call or while another app records: "Mikrofon
   belegt" with **Erneut versuchen** after the call.
5. Stop the measurement, press Home and return: it stays stopped.
6. With reduced motion (Android "Remove animations") Mia only crossfades
   between sleeping and awake.
7. Grant the microphone "Nur dieses Mal", measure, leave the app for a few
   minutes and return: Android usually ends the process, so the app starts
   fresh ("Bereit"); if it survives, the permission dialog appears again.
8. Turn the screen off and on without unlocking: some devices resume the
   app behind the lock screen for a moment. The measurement must not keep
   running there (no lasting microphone indicator).
9. Measure for a minute, unplug and lock the phone for at least 15 minutes,
   then unlock it: the old curve is gone. Repeat with a break of about five
   minutes: the old curve has moved to the left and a gap follows. Neither
   return brings an alarm, a star or "Keine Messwerte". Check one 32-bit
   device (armeabi-v7a) too if available; the tests run only on 64 bits.

## Checking the languages on a device

Open for the owner:

1. Fresh install: the app starts in German, whatever the phone's language.
2. In **Einstellungen**, pick **English**: the Settings page and, after going
   back, the whole app are English at once; an edited but unsaved limit is
   still there after the switch.
3. Close the app from the app switcher and start it again: it opens in
   English directly, without German first.
4. Pick **Hrvatski** and **中文（简体）**: the Chinese characters render (no
   boxes), the status headline, buttons and shop cards are not cut off, also
   with Android's largest font size.
5. With TalkBack, the language list reads each language in a way a speaker
   recognizes, and the countdown says "1 second"/"1 sekundu"/"1 秒" at the
   end.

## Emulator smoke tests and a known emulator defect

Manual emulator checks on 2026-10-04/05 (Android 16 / API 36 and Android 14 /
API 34 images, emulator 36.6.11, Linux host) confirmed: in-place update over
earlier debug releases, settings migration and persistence across restarts,
the start of a measurement in the confirmed green zone, and the rendering of
the monitor, Settings and Sternenladen pages.

The emulator process itself (`qemu-system-x86_64-headless`) repeatedly died
with SIGSEGV on this host: around microphone start/stop, while scrolling the
shop page and once during boot before the app was launched, with
`swiftshader_indirect` and with `guest` rendering, with and without host
audio. Core dumps show a smashed host stack, and the crash during boot rules
out the app as the cause. Longer emulator sessions (earning stars, the red
zone, alarms) are therefore not possible on this host; they belong to the
real-device checks above.

On 2026-10-06 the `0.6.3+48` debug build installed over the previous build on
the Android 16 image (`ForkApi36`, headless, `-no-audio`,
`swiftshader_indirect`) and launched to the monitor page with the
Sternenladen total; no app exception was logged. Pressing **Messung starten**
again killed the emulator process itself within two seconds, so the
no-reading watchdog, the quick-star mode and the in-app licence page remain
covered by unit, widget and app tests only and are **open** on devices.

On 2026-10-07 the emulator ran stably with the host GPU (`-gpu host`); the
crashes above occurred with the software renderer. Results on the Android 16
image (`ForkApi36`):

- With `-no-audio` the emulator microphone delivers digital silence. The
  debug build ended the measurement after about five seconds with the
  headline "Keine Messwerte" and its explanation, which confirms the
  digital-silence rule and the no-reading watchdog end to end.
- With host audio, the release build (`0.6.15+60`, AOT) measured real input
  (about 12 dB, green) for a **30-minute soak**: the same process throughout,
  memory (total PSS) flat between 86.8 and 88.5 MB without growth, a constant
  29 threads, no crash or ANR in logcat, exactly 30 quiet-minute stars, all
  kept in the wallet after stopping, and AudioService logged `rec stop` for
  the app's recording right after **Messung stoppen**.
- A local JIT debug build failed to start after an emulator reboot ("Could
  not prepare isolate"); a fresh install of the AOT release build started
  normally. Published debug releases are AOT release builds signed with the
  debug key (`tool/build_apk.sh`), so they are not affected.

Permission and lifecycle matrix on the same emulator (release build, judged
by screenshots; uiautomator dumps of the Flutter tree went stale and are not
used as evidence):

- Deny once: "Mikrofon nicht erlaubt" with **Erneut versuchen**, which shows
  the system dialog again.
- Deny twice: "Mikrofon dauerhaft gesperrt"; **Einstellungen öffnen** opens
  the Android app settings. After granting there and returning, nothing
  starts by itself. This pass found that the panel then offered no way to
  start; it now also offers **Erneut versuchen**, which starts measuring.
- Background (Home) while measuring: stopped, no restart on return, stars
  kept. (Behaviour of that build; since ADR 0005 the measurement sleeps and
  resumes on return.)
- Twelve rapid taps on the start/stop button end stopped; eleven end
  measuring with live readings. No crash or ANR in logcat.

- Rotating to landscape and back while the permission dialog is open keeps
  the dialog and the waiting state; allowing then starts measuring. Rotating
  while measuring keeps the session in both orientations. One earlier run of
  the dialog case ended with "Keine Messwerte" after allowing, and a retry in
  the same process did too; a repeat of the same steps worked. It is a watch
  item for the device tests, not a confirmed defect.

Emulator testing ends here by owner decision (2026-10-08, AGENTS.md
section 6): the prototype runs and works. A missing vibrator, an occupied
microphone and the rotated-dialog watch item are left to the owner's checks
on real devices. Real-device tests remain open
as listed above.
