<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Raumfreund

[![CI](https://github.com/marcelpetrick/Raumfreund/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/marcelpetrick/Raumfreund/actions/workflows/ci.yml)
[![Docker](https://github.com/marcelpetrick/Raumfreund/actions/workflows/docker.yml/badge.svg?branch=main)](https://github.com/marcelpetrick/Raumfreund/actions/workflows/docker.yml)
[![Latest debug APK](https://img.shields.io/github/v/release/marcelpetrick/Raumfreund?label=debug%20APK&color=brightgreen)](https://github.com/marcelpetrick/Raumfreund/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/marcelpetrick/Raumfreund/total?label=downloads)](https://github.com/marcelpetrick/Raumfreund/releases)
[![License: GPL-3.0-only](https://img.shields.io/badge/license-GPL--3.0--only-blue.svg)](LICENSE)
[![Flutter 3.50.4](https://img.shields.io/badge/Flutter-3.50.4-02569B.svg)](https://docs.flutter.dev/install/archive)
[![Dart 3.14.4](https://img.shields.io/badge/Dart-3.14.4-0175C2.svg)](https://dart.dev/)
[![Android 7+](https://img.shields.io/badge/Android-7.0%2B-3DDC84.svg)](docs/toolchain.md)
[![Line coverage gate: 99%](https://img.shields.io/badge/line%20coverage-%E2%89%A5%2099%25-brightgreen.svg)](docs/testing.md#coverage)
[![Branch coverage gate: 99%](https://img.shields.io/badge/branch%20coverage-%E2%89%A5%2099%25-brightgreen.svg)](docs/testing.md#coverage)
[![Privacy: no Internet permission](https://img.shields.io/badge/privacy-no%20Internet%20permission-brightgreen.svg)](docs/privacy.md)
[![Languages: German, English, Croatian, Chinese](https://img.shields.io/badge/languages-de%20%7C%20en%20%7C%20hr%20%7C%20zh-blue.svg)](docs/adr/0006-ui-languages.md)
[![Status: release candidate](https://img.shields.io/badge/status-release%20candidate-blue.svg)](docs/plan.md)

Raumfreund is a child-friendly Android noise traffic light for shared rooms.
It estimates the current sound level locally, shows an accessible green,
yellow or red state, and uses Mia the cat, unlockable Flocke the husky and, in
December, Rudi the reindeer to encourage a quieter room. It is an offline
Flutter app for Android phones and tablets: no account, advertising, tracking,
audio archive or upload.

**Author:** Marcel Petrick <mail@marcelpetrick.it>

**License:** GPL-3.0-only; see [`LICENSE`](LICENSE).

**Note:** this project is generated with AI and reviewed through the repository
quality gates.

## Project status

Current development version: see [`pubspec.yaml`](pubspec.yaml). The latest
installable debug build is listed on the [releases
page](https://github.com/marcelpetrick/Raumfreund/releases/latest).

Raumfreund is a code-complete release candidate. The repository contains the
Flutter UI, Kotlin `AudioRecord` implementation, lifecycle-safe controller,
settings persistence, automated quality tooling, CI, Docker packaging and
release workflow. A public production release additionally requires the
owner's Android signing secrets and physical-device acceptance evidence. The
living status and external blockers are in [`docs/plan.md`](docs/plan.md).

The coverage badges show the enforced minimum of 99% line and 99% branch
coverage for the first-party Dart code, the Kotlin host code, the Python
tooling and the Dart function-length checker; `./localPipeline.sh` prints the
measured values (Dart app 99.96% of lines and 99.63% of branches with 1208
tests, 104 of them end to end; Kotlin host 100% and 99.58% with 120 tests,
measured 2026-12-26).
Neither is a claim that every platform path or product requirement is already
covered. Real microphone and lifecycle tests on two Android devices remain
mandatory before a production release.

![Raumfreund ready, in green, yellow and red, Mia hiding after the alarm, asleep in the background, waking up, and an error](docs/screenshots/overview.png)

Top row: ready, green, yellow, red. Bottom row: Mia hides after the alarm,
sleeps while the app is in the background, yawns while she wakes up and the
measurement resumes, and an error with its explanation.

![The language choice in Settings, and Raumfreund in English, Croatian and Chinese](docs/screenshots/languages.png)

Languages: Settings with the language choice, then the app in English
(green), Croatian (yellow) and Chinese (red). The screenshots are rendered
from the real widgets with `tool/render_screenshots.sh`.

![The winter edition: Rudi, Mia and Flocke in the decorated winter night, and the star shop in December](docs/screenshots/winter.png)

Winter edition (1 to 31 December): Rudi the reindeer, Mia and Flocke with
their Christmas things in the fully decorated scene, and the star shop.

Earlier demo videos (4:5, 1080x1350, under 30 s, for social media): a chronological
[walkthrough](docs/video/raumfreund_A_story_4x5.mp4) and a
[hook-first cut](docs/video/raumfreund_B_hook_4x5.mp4). They show the real
app with scripted noise levels instead of the microphone
(`tool/demo/demo_main.dart`) and were recorded and cut with
`tool/demo/record_demo.sh` and `tool/demo/cut_demo_video.py`.

The earlier design mockups are kept in [`docs/mockups/`](docs/mockups/README.md).

**Download:** the newest installable APK is always the
[latest GitHub release](https://github.com/marcelpetrick/Raumfreund/releases/latest).
It is a debug-signed build for sideloading (Android 7.0+), not a Google Play
build.

## Major features

- Local microphone-level estimation: audio is processed briefly in RAM and
  never saved or transmitted.
- Accessible green/yellow/red feedback using text, icons and the selected
  companion's expression and animation rather than colour alone.
- Mia or Flocke is happy in green, uneasy in yellow and scared in red. Once
  the alarm has fired and the room is red, the companion hides until the room
  is calm again or the measurement ends.
- A winter edition returns every December: Rudi the reindeer visits for free,
  and stars buy Christmas clothes and toys, falling snow, a winter night, a
  nativity scene, candles and a Christmas tree with its own decorations.
  Purchases stay owned for the next December
  ([ADR 0007](docs/adr/0007-seasonal-content.md)).
- Zone hysteresis: peaks switch the light quickly, but it cools down slowly,
  so the colour does not flicker at a threshold and the text does not jump.
- Configurable alarm delay (3–60 s, default 10 s): the countdown runs through
  yellow and red alike, the alarm never comes before the delay and is
  protected against retriggering on the app's own sound. Each alarm with sound
  or vibration starts the count over, so a room that stays loud gets it again
  after another delay; with both off, or with only vibration on a device that
  cannot vibrate, it is only shown, once per loud phase
  ([ADR 0004](docs/adr/0004-zone-hysteresis.md)).
- A 10-minute RAM-only timeline (one smoothed point per 10 s; peaks rise fast
  and cool down slowly) and quiet-minute stars (one per full minute of green
  in a row). While a measurement runs, the star line counts its stars next
  to the Sternenladen total; otherwise it shows only the total.
- Earned stars stay in the classroom's local wallet through noise, stops and
  restarts. A Settings test mode, off by default, shortens only the next-star
  interval from 60 seconds to 5 seconds.
- An alarm children understand without words: a short whistle, then a hushing
  "sch-sch-schhh" ([CC0 recordings](docs/third-party-licenses.md#alarm-sound)).
- Configurable thresholds, alarm delay, calibration correction, alarm tone and
  vibration, persisted locally with validated schema migration.
- Dedicated Settings and About views; navigating away safely stops measurement.
- German, English, Croatian and Mandarin (Simplified Chinese) texts, switched
  live in Settings and remembered; German is the default
  ([ADR 0006](docs/adr/0006-ui-languages.md)).
- Reduced-motion support and responsive phone/tablet UI.
- Reproducible pinned toolchain, hundreds of automated tests, 99% line and
  branch coverage gates,
  Android lint, secret/vulnerability scans, Docker packaging and tag releases.

## Interaction

The main view provides one large start/stop action, an estimated 0–130 dB
gauge, status text, the selected companion's matching expression, a 10-minute
heartbeat timeline and quiet-minute stars. Colour is never the only state indicator.
Opening another page always stops an active measurement safely; returning does
not restart it automatically. Leaving the app (home button, app switcher,
screen lock) pauses a running measurement instead: nothing records in the
background; the companion falls asleep and wakes when the app returns, and the
measurement continues by itself
([ADR 0005](docs/adr/0005-sleep-in-background.md)).

The **Settings** button in the top app bar opens a separate view for the
yellow and red thresholds, the alarm delay (how long it may be too loud before
the alarm), calibration correction, alarm sound, vibration and the optional
**Schneller Stern-Testmodus**. That mode is off by default and awards a star
after 5 seconds in green instead of 60, without resetting stars already
earned; its stars land in the star shop like any other. While it is on, the
star line on the monitor says so. The view edits a working copy:
**Speichern** validates and persists it, **Abbrechen** discards it, and
**Standardwerte** restores the proposed defaults (German labels; the other
languages use their own words). Going back with unsaved changes asks whether
to save or drop them.
Measurement stays stopped while settings are open and after returning.
The **language** at the top of Settings (Deutsch, English, Hrvatski,
中文（简体）) is the exception to the working copy: it switches the whole app
at once and is stored immediately.

The **About** button opens a read-only view with app/version/build details,
author and project links, the privacy summary, GPL notice and Flutter's
open-source license view. Opening and closing About follows the same stop and
no-auto-restart rule.

The **Sternenladen** button (shop icon) opens the star shop: the star balance,
a preview of the selected companion with equipped items, and five items (bow,
scarf, party hat, cushion, toy mouse) with their prices. Buying asks for a
short confirmation; with too few stars the button shows how many are missing.
The shop lists only what the selected companion can wear, in December plus the
shared decorations. Bought items can be put on and taken off at any time. If
the stars cannot be stored, the shop says so and keeps working in memory. If
they cannot be loaded, it says so at the top and shows no balance.
Opening and closing the shop follows the same stop and no-auto-restart rule.

Version 0.12.8 starts everyone afresh once: stars, levels, bought items and
Flocke's unlock from earlier versions are gone, all other settings stay.

Every five earned stars the companions gain a shared level. Spending stars does
not lower it; the shop shows progress and unlocks a replayable dance at level 2.
Quick-star test mode advances levels too. At level 3 (10 earned stars), Flocke
the husky unlocks for free. The shop lets you select Mia or Flocke; the choice
and shared accessories persist across restarts. The monitor announces a new
level when it is reached during a measurement.

Flocke has matching blue eyes, a wagging tail and her own playful dance. Her
response to the room follows the same measurement and alarm rules as Mia's.

For a quick phone test, turn on **Schneller Stern-Testmodus** in Settings and
save. Start measuring in a quiet room: ten consecutive green intervals of five
seconds unlock Flocke at level 3 (about 50 seconds after green is confirmed).
Open the star shop, select Flocke and return to the monitor. Turn the test mode
off again in Settings when finished.

Teachers can clear all stars, levels and bought items in **Settings** under
**Für Lehrkräfte** (**Sterne zurücksetzen**, with a confirmation). Reset also
selects Mia. This acts
immediately and is not part of Speichern/Abbrechen.

## Build and test

The repository pins Flutter `3.50.4` and its bundled Dart `3.14.4`. On supported
Linux x86-64 development hosts, the single quality gate is:

```sh
git clone https://github.com/marcelpetrick/Raumfreund.git
cd Raumfreund
./localPipeline.sh
```

It installs or verifies the pinned project-local tools, formats and analyzes
the code, checks the 100-line function limit, runs tooling and Flutter tests,
enforces the 99% line and branch coverage floors, scans Markdown/YAML/workflows,
checks secrets and known vulnerabilities, builds an Android debug APK and
verifies the Docker image. Everything it installs or generates stays in
ignored directories (`.toolchain/`, `tool/node/node_modules/`, build, coverage
and report output), apart from the Docker image and the usual caches in your
home directory, such as those of Gradle, Maven, pub, npm and uv.

Individual steps can be selected while developing:

```sh
./localPipeline.sh --list
./localPipeline.sh --only format,analyze,test,coverage
```

Large hosts run independent steps side by side; `--sequential` turns this off.

Prerequisites, host limitations, Docker use and artifact locations are in
[`docs/building.md`](docs/building.md). Only commands actually run count as
evidence; the presence of this script is not proof of a green result.

## Documentation

- [`docs/c4-architecture.md`](docs/c4-architecture.md) — C4 views, runtime flows
  and the build and release process
- [`docs/architecture.md`](docs/architecture.md) — layers, data flow and state
  ownership
- [`docs/measurement.md`](docs/measurement.md) — dBFS conversion, calibration,
  smoothing and alarm input
- [`docs/privacy.md`](docs/privacy.md) — microphone and data-handling guarantees
- [`docs/testing.md`](docs/testing.md) — automated tests, coverage and device checklist
- [`docs/building.md`](docs/building.md) — local and Docker builds
- [`docs/releasing.md`](docs/releasing.md) — signing, tags, artifacts and rollback
- [`docs/toolchain.md`](docs/toolchain.md) — pinned versions and why they were chosen
- [`docs/platform-channels.md`](docs/platform-channels.md) — protocol between the
  Dart code and the Kotlin host
- [`docs/play-store.md`](docs/play-store.md) — late-stage Play readiness
- [`docs/third-party-licenses.md`](docs/third-party-licenses.md) — inventory of
  third-party dependencies and their licenses
- [`docs/adr/`](docs/adr/) — accepted architecture decisions
- [`CHANGELOG.md`](CHANGELOG.md) — one line per version

Contributor workflow and security reporting are documented in
[`CONTRIBUTING.md`](.github/CONTRIBUTING.md) and [`SECURITY.md`](.github/SECURITY.md).

## Privacy and accuracy in one minute

Raumfreund processes short PCM windows in RAM and discards them immediately.
It must never write or transmit audio, and the release manifest must not request
Internet access. A phone microphone measures digital amplitude (dBFS), not a
calibrated sound-pressure level. The displayed value is therefore always marked
as estimated and is not suitable for occupational safety, legal evidence or
certified acoustic measurement. See [`docs/privacy.md`](docs/privacy.md) and
[`docs/measurement.md`](docs/measurement.md).

## Releases

Debug APK releases are published with one command from a clean, pushed
`main`:

```sh
tool/release_debug.sh --dry-run   # build, verify and print the notes only
tool/release_debug.sh             # tag debug-vX.Y.Z-buildN and publish
```

The script verifies checksum, version, permissions (no Internet) and the debug
certificate, and lists every changelog entry since the previous release. It
builds locally on purpose: all debug releases share this machine's debug
certificate, so a new release installs over the previous one.

Every release contains a validated software bill of materials with all shipped
components and their licenses, as SPDX 2.3 (`raumfreund-X.Y.Z.spdx.json`) and
CycloneDX 1.6 (`raumfreund-X.Y.Z.cdx.json`).

Production releases require a matching `vX.Y.Z` tag, a green pipeline on that
exact commit, verified release signing, checksums, an SBOM, license inventory
and release notes. See [`docs/releasing.md`](docs/releasing.md).
