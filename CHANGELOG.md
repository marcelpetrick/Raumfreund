# Changelog

One line per version, newest at the bottom. Release notes are generated from
these lines (see docs/releasing.md).

* v0.0.1 adds the pinned Flutter 3.47.6 toolchain wrapper, the Android project skeleton, GPL-3.0 license and strict analysis options
* v0.0.2 adds tool/bump_version.sh for SemVer + monotonic build numbers with tests
* v0.0.3 adds localPipeline.sh (format, analyze, shellcheck, tool tests, flutter tests, 95 % coverage gate, debug APK)
* v0.0.4 adds shared interfaces: monotonic clock, zones/thresholds, platform ports, settings model, app info, channel protocol
* v0.0.5 untracks local agent worktrees accidentally recorded as gitlink
* v0.0.6 extends plan.md with work packages, mockups and Google Play readiness tasks
* v0.0.7 adds GitHub Actions CI mirroring localPipeline.sh (static, tests+coverage, Android build) with SHA-pinned actions
* v0.0.8 documents the verified toolchain (docs/toolchain.md) and the architecture decision (ADR 0002)
* v0.0.9 fixes nondeterministic coverage of const constructors in CI
* v0.0.10 verifies the downloaded Flutter archive against a pinned SHA-256
* v0.0.11 adds three neon artwork mockups with Mia the kitty (happy, walking out when too loud, peeking back in)
* v0.1.0 ships the offline Android monitor, Mia UI, Settings/About, native audio, tests, CI, Docker and signed-release automation
* v0.1.1 closes final review findings in settings persistence, startup/navigation, feedback, charts and release gating
* v0.1.2 documents verified debug APK prereleases alongside signed production releases
* v0.1.3 updates pinned CI and Docker build tooling
* v0.1.4 regroups plan.md around the verified state and current packages; AGENTS.md adds model tiers, worktree toolchain and commit-body rules
* v0.1.5 shows the author email `mail@marcelpetrick.it` on the About page
* v0.1.6 regenerates the coverage import test before analysis so a stale copy cannot fail the analyze step
* v0.1.7 keeps the status panel height stable across zone, alarm and star text changes
* v0.1.8 adds tool/release_debug.sh, a checked one-command debug APK release with notes covering every change since the previous one
* v0.2.0 shows the last 10 minutes as smoothed 10 s points with fast-attack, slow-release peaks and a calmer gauge
* v0.2.1 makes Mia visibly scared in red and lets her run away after the red alarm, walking back calmly when it is quiet again
* v0.2.2 records the package status, the hysteresis decisions and the open steps in plan.md
* v0.2.3 fixes the minimum Android API in debug release notes (aapt2 reports minSdkVersion)
* v0.3.0 adds zone hysteresis (fast attack, slow release) so the light no longer flickers and loud rooms still alarm after the delay; Mia stays away after the red alarm until green is settled (ADR 0004)
* v0.3.1 shows real screenshots in the README, documents the release command and records the emulator smoke test
* v0.4.0 makes the alarm delay configurable in Settings (3–60 s, default 10 s); settings schema v2 migrates older data to 10 s, and older app versions reading v2 data fall back to defaults
* v0.4.1 brings docs/architecture.md in line with the zone hysteresis, envelope and configurable delay
* v0.4.2 keeps the reserved status text height correct with Android's bold text setting
* v0.4.3 shows "Alarm gleich" instead of a stuck "0 s", speaks the countdown in full words and explains that short pauses count towards the alarm delay
* v0.4.4 removes the pushed tag again when creating the GitHub release fails, so the release command can simply be retried
* v0.4.5 updates the Docker base images (Temurin 21 JDK, unprivileged nginx) to their current digests
* v0.4.6 records the 0.4.5 debug release, its smoke test and the finished review and dependency steps in plan.md
* v0.4.7 adds a privacy gate to the pipeline and CI: the release APK may only request microphone and vibration, and app code may not use audio-writing or network APIs
* v0.4.8 shows "Messung gestört" when readings arrive too sparsely to judge, with its own hysteresis so stalls and irregular rates do not make it flicker
* v0.4.9 adds the KittyAccessory catalog contract and the star-shop plan
* v0.4.10 draws Mia's shop accessories (bow, scarf, party hat, cushion, toy mouse) in every mood and mentions them to screen readers
* v0.4.11 adds the persistent star wallet and shop logic: quiet-minute stars are kept on the device, items can be bought once and worn for free, and a failed load never overwrites stored stars
* v0.5.0 adds the star shop: kids spend quiet-minute stars on a bow, scarf, party hat, cushion or toy mouse for Mia, and teachers can reset all stars in Settings
* v0.5.1 documents the emulator smoke tests and the emulator crash seen on the development host
* v0.5.2 shows the Sternenladen total next to today's stars on the monitor
* v0.5.3 never overwrites stored stars after a failed or newer-version load, retries failed saves on resume and when the shop opens, and confirms the teacher reset only after it was saved
* v0.5.4 updates shared_preferences and pinned Node transitive dependencies, repairs the Gradle 9.3.1 wrapper with checksum validation, and pins the CI JDK and Android build tools
* v0.5.5 keeps ignoring microphone readings while an earlier alarm tone still plays, even after a quick stop and restart
* v0.6.0 adds an off-by-default Schneller Stern-Testmodus in Settings (one star after 5 s of green instead of 60 s), keeps earned stars across mode changes, and disables shop purchases until stored stars have loaded
* v0.6.1 adds a third-party license inventory of everything that ships in the APK
* v0.6.2 lists the Android libraries (Apache-2.0) and the Material Icons font (CC-BY-4.0) on the open-source licence page
* v0.6.3 ends a measurement with a clear message when the microphone delivers no values (5 s without a first, 3 s without a further reading)
* v0.6.4 records the 0.6.3 emulator smoke test and the repeated emulator crash at microphone start
* v0.6.5 treats an all-silent (muted) microphone as no measurement, so it ends with a clear message instead of a calm green room that earns stars, and names the Android microphone toggle in the error texts
* v0.6.6 shows on the monitor when the Stern-Testmodus is on
* v0.6.7 bounds the wait for the alarm output to 2 s so a lost answer can never freeze later measurements
* v0.6.8 fixes the JDK pin of the GitHub CI setup, which had kept CI red since 0.5.4
* v0.6.9 uses the exact Adoptium version string for the pinned CI JDK
* v0.6.10 records the debug-v0.6.9-build54 release check and the completed acceptance-pass packages
* v0.6.11 adds the pipeline step licenses, which fails when the license inventory drifts from pubspec.lock or the Flutter pin
* v0.6.12 names the cause in the headline of every measurement error, for example Mikrofon belegt or Keine Messwerte
* v0.6.13 adds a demo entry point with scripted noise levels for screen recordings (never part of a release)
* v0.6.14 adds the scripts that record and cut the demo video
* v0.6.15 checks the Android libraries of the license inventory against the release build
* v0.6.16 records the 30-minute emulator soak and the end-to-end check of the muted-microphone error
* v0.6.17 offers Erneut versuchen next to Einstellungen öffnen after a permanent microphone denial, so measuring can start once access was granted
* v0.6.18 records the emulator rotation checks
* v0.6.19 runs the license inventory check with the system python3, which fixes the CI Android job
* v0.6.20 records the debug-v0.6.19-build64 release check
* v0.6.21 adds the two 4:5 demo videos to docs/video
* v0.6.22 makes the alarm vibration noticeable: three pulses with alarm usage, so silent mode and the system's vibration handling no longer swallow it
* v0.6.23 records the debug-v0.6.22-build67 release check
* v0.6.24 adds ten facts for a LinkedIn post next to the demo videos
* v0.6.25 makes the LinkedIn post draft pass the Markdown lint
* v0.6.26 records the debug-v0.6.25-build70 release
* v0.6.27 records the owner decision to stop emulator testing
* v0.6.28 documents the GitHub branch protection and the tag-only release environment
* v0.6.29 updates analyzer, the katex override and three GitHub Actions
* v0.6.30 updates the Kotlin Gradle plugin to 2.4.21 (kotlin-stdlib 2.4.21 in the APK) and lists the new kotlin-stdlib in the license inventory
* v0.6.31 updates the Gradle wrapper to 9.8.1 (distribution and wrapper JAR checksums verified)
* v0.6.32 updates Flutter to 3.47.7, the pub lockfile (shared_preferences_android 2.5.1 now uses jni with a native libdartjni.so), test 1.33.0, ruff 0.17.1, osv-scanner 2.7.0, setup-java v6.1.0, Node 24.22.0, Docker images and npm overrides, and pins CMake 3.22.1 in Docker; license inventory updated
* v0.6.33 pins markdown-it 14.3.3 in the markdownlint tooling (GHSA-vfgh-jcmw-g37q, dev only)
* v0.7.0 lets Mia sleep while the app is in the background and wake up on return, when the measurement resumes by itself (issue #7, ADR 0005); nothing records in the background
* v0.7.1 renders README screenshots of every monitor state, including Mia sleeping and waking up, with tool/render_screenshots.sh
* v0.7.2 records the debug-v0.7.1-build80 release
* v0.7.3 tests the phone layout, the app wiring of About, settings save, star reset and Android settings, and settings edge cases
* v0.7.4 records a green fresh-checkout build and lists the sleeping state in the architecture docs
* v0.7.5 gives the release build job the release environment so it receives the signing secrets, and documents creating the upload key
* v0.7.6 tests that every workflow job using the signing secrets names the release environment
* v0.7.7 moves the vision, plan, prototype archive, CONTRIBUTING/SECURITY, linter configs and the Dockerfile out of the repository root
* v0.8.0 adds English, Croatian and Mandarin texts with a live, persisted language switch in Settings (German stays the default) and corrects the red-teamed alarm, privacy, calibration and star texts
* v0.8.1 records the 0.8.0 debug release
* v0.8.2 updates the documentation for the languages, the repeating alarm, calibration and the star texts
* v0.8.3 counts a measurement's stars only while it runs and otherwise shows the Sternenladen total, explains that a silent alarm is shown once per phase, and gives step-by-step calibration with a worked example
* v0.8.4 Update stable Flutter, build tools, and pinned development dependencies.
* v0.8.5 Fix clipped gauge and Mia artwork (issue #8).
* v0.9.0 Add Mia level progression and a replayable dance (issue #9).
* v0.9.1 Document the issue workflow for Raumfreund.
* v0.9.2 Update the Docker registry login action to v4.8.0.
* v0.9.3 Add husky concept art and ticket assignment guidance.
* v0.9.4 Document GitHub assignment and reviewer preferences.
* v0.9.5 Fix settings persistence in minified Android release builds.
* v0.9.6 Keep the execution plan restart-safe and record release status.
* v0.9.7 Add the owner's step-by-step Google Play guide (docs/toTheMoonAkaPlaystore.md).
* v0.10.0 Add Flocke the husky as an unlockable companion (issue #17).
* v0.10.1 Fix microphone permission cancellation on detach and prevent overlapping permission requests.
* v0.10.2 Explain the five-second star test: earn 10 stars in green to unlock Flocke in about 50 seconds.
* v0.10.3 Document the reviewed Flocke husky redesign concepts.
* v0.11.0 Redesign Flocke with matching blue eyes and a dog-like dance.
* v0.11.1 Refresh documentation, screenshots and C4 architecture guide.
* v0.11.2 Record whole-project review and clarify release guidance.
* v0.11.3 Protect unread and newer settings from being overwritten.
* v0.11.4 Update the Markdown tooling glob matcher to fix security advisories.
* v0.11.5 Refresh pinned stable dependencies and record the open work plan.
* v0.11.6 Record requirement, evidence and commit message rules.
* v0.11.7 Preserve the winter edition requirements as supplied.
* v0.11.8 Repair Markdown and Mermaid rendering and record maintenance deferrals.
* v0.11.9 Add the reindeer design concepts and select the fawn.
* v0.12.0 adds the winter edition for December: Rudi the reindeer, Christmas items for all companions, a decorated winter scene and a Christmas tree with its own ornaments
* v0.12.1 fixes stars from sparse readings, overlapping stops, and a timeline that showed old points as current or joined them across pauses
* v0.12.2 hardens the release scripts: pinned debug certificate, no notes without changelog entries, honest recovery after a failed push, and a dirty marker in local builds
* v0.12.3 fixes a leaked level subscription when a measurement is stopped at the very moment it starts
* v0.12.4 raises the coverage gates to 99 % of lines and branches for the app, the Python tooling and the function-length checker
* v0.12.5 updates Flutter to 3.50.3, Gradle to 9.9.4 and the pinned packages and tools to their newest stable releases
* v0.12.6 fixes the alarm countdown: it keeps running when the room changes between yellow and red instead of starting over
* v0.12.7 shows only the items of the selected companion in the star shop, plus the shared winter decorations in December
* v0.12.8 starts the star shop afresh once: stars, levels, items and unlocks of earlier versions are reset, all other settings stay
* v0.13.0 replaces the alarm beep with a sound children understand: a short whistle, then a hushing "sch-sch-schhh"
* v0.13.1 protects settings after failed writes, heals damaged settings, keeps the language switch usable, bounds the threshold controls and treats an interrupted microphone request as retryable
* v0.13.2 adds tests that lower the red threshold in every way the settings page offers
* v0.13.3 lets the alarm sound play to its real end before the microphone listens again; a lost answer counts as failed after 2.5 s instead of 2 s
* v0.13.4 records that the owner reset stars once and that the bundled CC0 sound is allowed
* v0.13.5 runs the Android host code in JVM tests and holds it to 99 % line and branch coverage as well
* v0.13.6 corrects the alarm rule in Settings: switching between yellow and red no longer restarts the time; names the whistle and hush
* v0.13.7 brings all documents in line with the current behaviour, versions and coverage gates
* v0.13.8 waits for the whole vibration when the alarm sound fails, and tightens the host code tests
* v0.13.9 asks before leaving Settings with unsaved changes; the back arrow used to drop them silently
* v0.13.10 keeps every dialog and the About headings readable at doubled text size on small phones
* v0.13.11 shows "Neuer Stern!" for four seconds instead of a tenth of a second
* v0.13.12 uses one name for Mia in all Chinese texts
* v0.13.13 tags exactly the commit a debug release was built from and stops when the checkout changes during the build
* v0.13.14 ends the alarm vibration before the microphone listens again, also when the sound takes long to prepare
* v0.13.15 checks the Dart tools, the whole Git history for secrets and every push to main
* v0.13.16 puts the license inventory into every production release
* v0.13.17 corrects the Chinese hint for too few measurements
* v0.13.18 lets the demo recording put the hat on again after the button was renamed
* v0.13.19 lets screen readers announce a new star or level once instead of with every progress step
* v0.13.20 corrects 16 places where the documents and the code disagreed
* v0.13.21 installs every Android SDK package of the Docker image in a fixed version and stops Gradle from downloading others
* v0.13.22 corrects the security contact, outdated issue states and the list of known build warnings in the documents
* v0.13.23 adds a complete security policy with a private way to report vulnerabilities
* v0.13.24 updates the README: live release and download badges, privacy and language badges, Rudi in the introduction and missing document links
* v0.13.25 updates the pinned toolchain: Flutter 3.50.4 with Dart 3.14.4, OSV-Scanner 2.8.1, and in the Docker image platform-tools 37.0.4 and the current JDK base image
* v0.13.26 makes the Docker publication safe: pushes are retried, latest moves only for the newest commit and after the attestation, version tags are checked first, and update proposals also cover the setup action, the Docker images and the Python tools
* v0.13.27 lets screen readers say the star count once, checks the height of every shop button, ties the silence level of Kotlin and Dart together, and removes unused code
* v0.13.28 adds an SPDX 2.3 SBOM of every release, checked with the official SPDX validator, pins the certificate of production releases, and lets CI fail when it misses a pipeline step
* v0.13.29 adds 88 end-to-end tests that drive the real app from its entry point against a simulated Android side
* v0.13.30 updates Robolectric to 4.18.1 for the Android host tests
* v0.13.31 names the calibration slider for screen readers, stops the SBOM on unknown bundled files, and corrects documents after the second review round
* v0.13.32 drops the old curve after the phone has slept, explains how to allow the microphone when the Android settings do not open, and lets the end-to-end tests run the production composition
* v0.13.33 puts the labels of the About page above their values at large text sizes, compares the native channel names on both sides, repairs the demo recording, and corrects comments and documents after the third review round
* v0.13.34 keeps the new-star message visible, shows one notice at a time, repeats a failed load before a star reset, ends an outdated alarm warning and keeps the dB value inside its ring
* v0.13.35 publishes the Docker image only after CI has succeeded for the same commit, and closes gaps in the privacy and Markdown checks
* v0.13.36 adds tests for the wait for CI and for a late alarm failure, and more file APIs to the privacy check
* v0.13.37 keeps the alarm shown on devices without a vibrator when only vibration is switched on, and completes the list of tools the local pipeline needs
* v0.13.38 announces failed measurements to screen readers, names limits the correction makes unreachable, hides an unknown star balance in the shop and moves the winter candles off the toys
* v0.13.39 updates four packages of the lint tools (pygments, markdown-it, minimatch, re2js)
* v0.13.40 fixes limits that changed without notice when the Settings page was scrolled with a finger on a slider; sliders now move only when dragged (#21)
* v0.13.41 builds with built-in Kotlin and the new Android Gradle DSL, so the deprecated opt-outs and their warnings are gone
* v0.13.42 adds tests for what the release, signing, build and download scripts must refuse, and records why shell coverage is not measured
* v0.13.43 corrects eleven English, Croatian and Chinese texts and lets screen readers read the star shop and the About page in order, with headings and named values
* v0.13.44 adds minus and plus buttons to the microphone correction, like those of the limits
* v0.13.45 adds a CycloneDX 1.6 software bill of materials beside the SPDX one to every release, checked with the official validator
* v0.13.46 updates three packages of the lint tools (katex, minimatch, re2js)
* v0.13.47 runs independent steps of the local pipeline side by side on large hosts and no longer repeats the Dart checks inside the Docker image
* v0.13.48 corrects outdated statements in the build, tool and maintenance documents
