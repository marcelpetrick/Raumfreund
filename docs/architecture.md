<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Architecture

This document describes the implemented architecture. The product scope is one
offline Flutter/Dart application for Android phones and tablets. The vision
remains the source of truth.

## Status and principles

The domain, controllers, native adapters, persistence and presentation are
implemented. Physical-device acceptance and public signing remain release
activities rather than architecture work.

The design follows these rules:

- Domain decisions are pure Dart and do not import Flutter or Android APIs.
- Application controllers own sessions and orchestration, not widgets.
- Platform and persistence access happens only through narrow ports.
- Time relevant to alarm continuity and to the age of readings comes from an
  injected monotonic clock that also counts the time the device is suspended;
  timeouts come from an injected timer scheduler and stand still meanwhile.
- Immutable state moves toward the UI; callbacks and commands move inward.
- Cleanup is idempotent, and late events are rejected by session id.
- Audio samples are transient input, never application data.

For C4 views, runtime sequences and the build and release flow, see
[`c4-architecture.md`](c4-architecture.md).

ADR 0002 records the layer and state-management choice. ADR 0001 chooses the
native recorder, and ADR 0003 fixes lifecycle and alarm semantics.

## Layers and dependency direction

```text
presentation (Flutter widgets, localized strings in four languages)
       |
       v
application (controller, immutable view state, ports)
       |
       v
domain (thresholds, zones, alarm/history rules)

infrastructure implements application ports
  |- Dart MethodChannel/EventChannel adapters
  |- shared_preferences repository
  `- Android Kotlin recorder/permission/alarm services

lib/app is the composition root; lib/core contains cross-cutting primitives.
```

Presentation may depend on application and domain view types. Application may
depend on domain and port abstractions. Domain depends on neither Flutter nor
infrastructure. Infrastructure depends inward to implement ports; domain code
must never import it.

## Repository map

| Area | Responsibility | Current state |
| --- | --- | --- |
| `lib/core/` | Monotonic clock (`CLOCK_BOOTTIME` through `dart:ffi`) and timer scheduler with their abstractions | Implemented and unit-tested |
| `lib/shared/` | Shared background and panel widgets and the one helper that shows short notices | Implemented and widget-tested |
| `lib/features/monitor/domain/` | Zones, zone hysteresis, validated thresholds, peak envelope, history and alarm rules | Implemented and unit-tested |
| `lib/features/monitor/application/` | Permission/start/stop/session controller and platform ports | Implemented and unit-tested |
| `lib/features/monitor/infrastructure/` | Channel adapters | Implemented with protocol tests |
| `lib/features/monitor/presentation/` | Main monitor, gauge, companions and timeline | Implemented for phone/tablet layouts |
| `lib/features/settings/` | Valid settings, persistence and Settings view | Implemented with schema validation |
| `lib/features/shop/` | Accessory and winter catalogs, star wallet and inventory, persistence, shop controller and shop page | Implemented with schema validation |
| `lib/features/about/` | App information and About view | Implemented |
| `lib/l10n/` | All user-visible strings: German template plus English, Croatian and Simplified Chinese ([ADR 0006](adr/0006-ui-languages.md)) | ARB files, generated code, consistency test |
| `android/app/src/main/kotlin/` | Recorder, permission, alarm and channel host | Implemented with JVM tests |
| `config/` | Linter configuration (detekt, markdownlint, yamllint) and the fingerprint of the debug release certificate | Passed explicitly by the pipeline scripts; read by `tool/release_debug.sh` |
| `docker/` | `Dockerfile`, its `.dockerignore` and the nginx download page | Built from the repository root as context |
| `docs/` | Vision, plan, architecture, ADRs and guides; `docs/prototype/` keeps the unvalidated prototype archive | Maintained with every change |

The repository root keeps only what tools expect there (Flutter and pub
files, `localPipeline.sh`, `AGENTS.md`) and the files a visitor needs first
(`README.md`, `CHANGELOG.md`, `LICENSE`). This deviates from the root layout
listed in section 7 of the vision on purpose: `CONTRIBUTING.md` and
`SECURITY.md` live in `.github/`, where GitHub still shows them, and the
vision and plan live in `docs/`.

## Measurement data flow

```text
Android AudioRecord
  -> approximately 100 ms PCM window
  -> RMS and dBFS on a native worker
  -> EventChannel {sessionId, dbfs}
  -> session-id filter
  -> calibration (raw estimated level)
  -> alarm state machine
       -> zone hysteresis: raw zone per sample -> confirmed zone
       -> phases, countdown and at most one alarm per phase
  -> peak envelope -> calmer gauge value and 10-minute timeline
  -> immutable monitor state (confirmed zone drives UI, stars and the selected companion)
  -> Flutter widgets
```

The raw PCM window is released immediately after its level is calculated. Only
numeric levels may cross the platform channel. Display smoothing and the
timeline envelope must never feed back into the alarm timer; the alarm works on
raw levels through the zone hysteresis only. Exact measurement semantics live in
[`measurement.md`](measurement.md); the wire contract lives in
[`platform-channels.md`](platform-channels.md).

## Measurement session lifecycle

The application controller exposes explicit states equivalent to stopped,
permission pending, starting, measuring, stopping, error and sleeping (paused
in the background, ADR 0005). One increasing session id is allocated for each
start attempt, also a denied one, so gaps in the ids are normal.
Events whose id differs from the active id are ignored.

A start command is serialized so rapid taps cannot create parallel recorders.
Stop is safe in every state and awaits native cleanup. Backgrounding, navigating
to Settings or About, stream failure and disposal all converge on the same
idempotent stop path. Returning to the monitor never starts a new session
without a fresh user action. Backgrounding is the one exception
([ADR 0005](adr/0005-sleep-in-background.md)): a starting or running
measurement ends in the `sleeping` state (the selected companion sleeps), and
when the app is visible again a new session starts and the companion wakes up. Nothing
records while the app is in the background.

Concurrent stop requests share the in-flight session shutdown. Explicit stop
immediately cancels automatic wake-up and completes only after recorder and
screen cleanup, so navigation does not race a background teardown.

Android temporarily pauses the activity while its own permission dialog is
visible. The controller records that a permission request is active and does
not treat that pause as a genuine background stop. After the result, recording
starts only if permission is granted, the request is still current and the app
is foregrounded. ADR 0003 defines the race-resolution rules.

A no-reading watchdog makes a silent recorder visible: a measuring session
that receives no valid reading for 5 s after it started measuring, or for
3 s after the previous valid reading, ends with the error "Keine
Messwerte", which can be retried. It is paused while the own alarm output
makes the controller ignore readings, re-armed when that output completes,
bound to its session id and cancelled by stop, error and disposal. Its
timer comes from the injected `TimerScheduler`, so tests control it with a
fake scheduler (ADR 0003).

## Alarm ownership

The pure domain state machine owns zones, phases and elapsed monotonic time;
the application controller owns the asynchronous alarm output. The machine
first passes every raw zone through the zone hysteresis
([ADR 0004](adr/0004-zone-hysteresis.md)): a zone is entered when at least
50 % of the last second is at or above it and left only when it falls below
15 % of the last 3 s. Only this confirmed zone is exposed, so the traffic
light, quiet stars and the companion never disagree with the alarm phase.
The snapshot also exposes the alarm's evidence rule (a usable release window
and the start of a new zone run), so quiet stars are earned only from readings
dense enough for an alarm.

One phase covers yellow and red: it starts at the first sample of the loud run
that led to the first confirmed loud zone, and a change between yellow and red
keeps its countdown. Dips inside the phase count, a quiet tail does not, and
the alarm fires only on a loud sample once the configured delay (3–60 s,
default 10 s) has passed, at most once per phase. Because the end of the alarm
output resets the machine, a room that stays loud alarms again after another
delay; with sound and vibration both off, or with only vibration on a device
without a vibrator, nothing is played, so the alarm is only shown, once for
the whole phase. A confirmed green zone, gaps over one
second, long stretches of too few samples and session termination reset
continuity.

While the app's own tone/vibration is active, readings are dropped entirely:
they neither advance the alarm nor reach the gauge, timeline or stars.
Completion resets continuity, and a new phase can begin only on a later valid
sample. This keeps the alarm from retriggering on its own sound. The selected
companion leaves once the alarm has fired and the room is red, and returns on
settled green, or when the measurement ends.

## Settings and persistence

`AppSettings` is always valid in memory. Infrastructure must validate every
persisted field independently, carry a schema version and fall back safely for
missing or invalid values. Future migrations are explicit and tested.
If settings storage cannot be read or its schema is unsupported, the app warns
that it is using defaults for the current session. Settings editing and saving
remain blocked until a retry reads the stored data; the repository also checks
the stored schema before writing, so a downgrade cannot overwrite a newer
snapshot. The language stays selectable, because it is stored on its own. A
malformed snapshot (no JSON object or no integer version) is readable by no
version, so it loads defaults like a corrupt star wallet and the next save
replaces it; blocking would lock the settings for good.

The Settings view edits a draft. Save validates and writes atomically; cancel
does not mutate active or persisted settings. Going back with an unsaved draft
asks whether to save or discard it. Threshold changes never affect a
running session because navigation stops measurement first. Settings schema 3
adds the off-by-default quick-star test flag; version 2 data migrates with that
flag disabled. Applying it changes the `QuietStars` interval for the next
measurement from 60 seconds to 5 seconds (or back), resets only partial
progress and keeps every already-earned session and wallet star.

The UI language is the exception to the draft
([ADR 0006](adr/0006-ui-languages.md)): `LanguageController` switches
`MaterialApp.locale` the moment a language is picked and stores its code
under its own key `settings.language`, outside the settings snapshot, so a
Save of an older draft cannot overwrite it. `main()` loads it before the
first frame; anything unreadable means German.

## Star shop

`lib/features/shop/` follows the settings pattern: an immutable, always-valid
`StarWallet` (balance, earned-star total, selected pet, owned and equipped
items; typed `PurchaseResult`), a `ShopRepository` port,
`SharedPreferencesShopRepository` (own `shop.` namespace, one JSON snapshot,
schema version 5, per-field repair, corrupt data loads an empty wallet) and
`ShopController`, which applies changes immediately, saves them serialized and
coalesced, and reports save failures in `saveFailed` instead of throwing.
Unavailable or unreadable storage and data of a newer schema make `load()`
throw; the controller then sets `loadFailed`, keeps earning in memory, never
saves, and merges the earned stars into the stored wallet once a later load
succeeds, so stored stars are never overwritten by a wallet that was not read.
`retryPending()` (called on app resume, when the shop opens and before a
teacher reset of a wallet that is not loaded) retries a failed load or save. The
teacher reset waits for load and save and reports a failure of either; a wallet
that cannot be loaded stays untouched.

Dependency direction: shop domain, application and infrastructure depend on
nothing but the shared `PreferencesStore` abstraction of settings. The only
shop types the monitor feature imports are the `KittyAccessory`, `PetKind` and
`SeasonalItem` contracts, which select its companion, accessories and scene;
the shop page reuses the widgets and item names from the monitor presentation.
Monitor domain and application never import shop. The monitor reports every
earned quiet-minute star through the `StarEarnedSink` port (default no-op),
and the composition root connects it to `ShopController.earn(1)`. Stars of a
session that run before the wallet has loaded are added to it after loading.

`RaumfreundApp` owns the `ShopController` (injectable `shopRepository` and
`monitorFactory` seams for tests), calls `load()` at startup and maps
the selected pet and equipped accessories into the monitor. The monitor's
third app-bar action opens `ShopPage` through the same `_navigate` helper as
Settings and About, so measurement is stopped first and never restarted. The
teacher reset is passed to `SettingsPage` as a plain callback
(`onResetStars: _resetStars`); it acts at once, is deliberately not part of the
Save/Cancel draft, waits for the wallet save and reports storage failure. Until
the wallet has loaded successfully, shop actions are disabled even if stars
were earned in memory, so a button never offers an operation the controller
must refuse. The shop then also shows no balance, missing stars or locks,
because they would come from the empty placeholder wallet.

Five earned stars raise the shared level by one, starting at level 1;
purchases never reduce the stored earned-star total. Wallets of schemas 1–4
load empty: with schema 5 everyone starts afresh (owner decision 2026-12-21),
and the first change replaces the old snapshot. The teacher reset clears
levels along with the wallet. A live crossing after a successful load
announces the new level on the monitor; loading and reset do not emit an
announcement. Stars earned while loading has failed are merged after recovery
without a belated announcement; the resulting level is visible in the shop.
The shop shows progress and offers a silent, replayable dance from level 2;
reduced motion replaces movement with an acknowledgement. Flocke unlocks at
level 3 (ten lifetime earned stars), without spending stars or automatically
changing the selection. Unknown or locked selections also fall back to Mia.
Reset selects Mia. Both companions share levels, accessories and measurement
behavior. Rudi, the December guest, shares levels and measurement behavior but
wears only his own winter items; the accessories of the others stay equipped
for them.

Winter edition ([ADR 0007](adr/0007-seasonal-content.md)): the app reads its
injectable `clock` once at startup into a `SeasonSnapshot` (winter is 1–31
December, `SeasonWindow` is reusable) and hands it to `ShopController`, which
never re-evaluates it. `SeasonalItem` is the data-driven catalog (stable ids,
prices, slot, optional pet and parent). `StarWallet` keeps seasonal ownership
permanently. It also holds the selection (reindeer, `equippedSeasonal`) with
its `seasonYear` and the reindeer's `priorPet`. A load is reconciled before it
is published: off season or for a stale year, the selection is cleared and the
prior pet restored, and the cleanup is saved. Purchases, equipment and the
free reindeer are validated in the wallet against the same snapshot. The
snapshot stores these fields and keeps unknown owned seasonal ids.

Flocke's vector artwork uses matching blue eyes and a canine muzzle, paws and
tail. Her shop dance adds a bounded dog-specific bounce, paw movement and tail
wag inside the character transform; the stage and toy stay still. Mia retains
her own sway. Reduced motion disables the dance, and the dog dance is ignored
while sleeping, waking or away, so it cannot replace monitor state.

### Winter edition

The rules (season window, ownership, selection, clean-up at start) are in
[ADR 0007](adr/0007-seasonal-content.md). The presentation only draws
`StarWallet.visibleSeasonal`; it never looks at the date itself. The shop page
reads `ShopController.season` to show or hide Rudi and `WinterShopSection`,
and lists only items whose `isCompatibleWith` accepts the selected companion.

- `PetCharacter` holds the animation shared by Flocke and Rudi (idle loop,
  running away, walking back, waking up) and hands every frame to the painter
  of the animal. The timing constants are Mia's. `PetTexts` picks the texts
  that name the companion.
- `ReindeerPainter` draws Rudi with the same poses, stage and effects as the
  others, so both noise thresholds trigger the same reactions.
- `winter/winter_wear.dart` draws the clothes and toys of Mia and Flocke. A
  winter item covers the all-year item in the same place
  (`SeasonalItemNames.covers`); that item stays equipped and shows again when
  the winter item comes off. Toys stay on the stage while the animal is away,
  clothes leave with it.
- `WinterSky` replaces the page background (winter night, falling snow).
  `WinterStage` puts tree, nativity scene and star behind the companion and
  the candles in front of it. Both use the companion's design units, so the
  scenery scales with it on phones and tablets.
- Snow, the lights behind the companion and the candles in front of it each
  run their own slow 12-second loop, and only while something in that layer
  moves. The lights are painted 15 times a second in their own layer, so the
  ground and the nativity scene are painted once. Lights fade, they never
  flash. With reduced motion no loop runs.

All artwork is drawn in code for this project; there are no third-party image
files. The design options are kept in
[`design/reindeer/`](design/reindeer/README.md).

## Composition and test seams

The composition root constructs production clocks, repositories and adapters,
then injects them into controllers. Tests replace each port with a deterministic
fake. Widgets receive plain immutable state and callbacks so layout
tests do not need a microphone or real clock. The one exception is the level
timeline: it gets the monitor's clock and derives "now" from it, so old points
age out after measuring stops. A widget timer redraws it every 10 s, and it
redraws at once when the app comes back. Widget tests use a fake clock.

`RaumfreundApp.withTime` replaces the monotonic clock and the date and nothing
else, so the end-to-end tests run the production composition.

Critical state-machine, controller and permission-flow changes require an
independent review in addition to automated tests.

## Privacy boundaries

The release application has no account, analytics, advertising or tracking.
No component may retain PCM data, add audio to logs or introduce a network
permission without a new ADR and privacy-document update. Numeric history is
RAM-only and is cleared when the process exits. See [`privacy.md`](privacy.md).
