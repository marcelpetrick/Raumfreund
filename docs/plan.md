<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Raumfreund – execution plan

This is the restart-safe plan for the Android app. The product specification
is [`vision.md`](vision.md); the binding workflow is
[`AGENTS.md`](../AGENTS.md). Every package lands as an atomic Conventional Commit,
versioned with `tool/bump_version.sh`, after a green `./localPipeline.sh`.

## Completed: maintenance and faster pipelines (2026-12-26)

Owner request of 2026-12-26: a maintenance cycle and faster pipelines. Mutation
testing stays out of scope (owner decision). At the start CI, the Docker
workflow and the latest release were green, and no security alert was open.

| Work | Owner | Status |
| --- | --- | --- |
| Compare every pinned version with its registry | Coordinator | done in 0.13.46: katex 0.19.2, minimatch 11.0.27, re2js 2.13.1; all else current except the deferred AGP 9.5.3 (#25), Kotlin 2.5.0 (#26) and ktlint 2.0.0, see [`toolchain.md`](toolchain.md) |
| Shorten the local pipeline and the workflows without losing a check | Pipeline package | done in 0.13.47: independent steps run side by side on large hosts, and the image no longer repeats Dart checks that the same run or CI has made. The full local gate took 1082 s instead of 2044 s on the same machine, with the same tests and coverage; at least 3.9 GB of memory stayed available |
| Review of the pipeline change in a fresh context | Review package | one high (a failed step could be reported as passed when two runs overlapped), one medium and three low findings, all fixed; every safeguard has a test that fails without it |
| Check links, diagrams and statements of all documents | Documentation package | done in 0.13.48: 134 local links and 98 external addresses work, all six diagrams were rendered; four outdated statements corrected |
| Full gate, push, CI | Coordinator | the full local gate passed for every commit; CI and Docker workflow green for `2bd156f` (0.13.46) |

The app is the same as in 0.13.45, so there is no new APK release. Mutation
testing remains an open owner decision
([MR-2026-12-09-02](maintenance-deferrals.md)).

## Completed: SBOM formats of the releases (2026-12-25)

Owner request of 2026-12-25: check that the release page has a proper SBOM, in
SPDX and also in CycloneDX format. Finding: every release had a validated SPDX
2.3 document that is covered by `SHA256SUMS`; CycloneDX was missing.

| Work | Owner | Status |
| --- | --- | --- |
| Write and validate CycloneDX 1.6 from the same data, for debug and production releases | Tooling package | done in 0.13.45 |
| Review in a fresh context | Review package | two medium and three low findings, all fixed: nested components that Trivy drops, unknown dependencies written as none, a modified checkout not visible, Maven group inside the name, sound recordings listed as shipped |
| Full gate, push, CI, debug release of 0.13.45 with both files | Coordinator | done: CI and Docker workflow green for `bbaa516`, published as `debug-v0.13.45-build169`; the downloaded files match `SHA256SUMS` and pass both validators |

Open: the file was not tried in Trivy, Grype or Dependency-Track. The
dependencies between Android libraries are in neither document.

## Completed: remaining work without owner input (2026-12-24)

Owner request of 2026-12-24: get everything done that is left and integrate
it. Four packages run in isolated worktrees with separate file scopes; the
coordinator integrates, runs the full gate and pushes. Out of scope: device
checks, production signing, mutation testing (owner) and #25/#26 (Flutter).

| Work | Owner | Status |
| --- | --- | --- |
| Remove the AGP opt-outs, or record what blocks it (MR-2026-12-09-01) | Android package | done in 0.13.41: both flags are `true`; the warnings that are left come from Flutter and AGP |
| Reproduce #21 again and check that the fix covers it | Settings package | a second cause found and fixed in 0.13.40: scrolling to Save with a finger on a slider changed the limit (79 became 113 in the test); a tap on the track no longer sets a value; the correction got minus and plus buttons in 0.13.44; #21 stays open until the owner confirms |
| Line coverage of the shell scripts (part of MR-2026-12-09-02) | Tooling package | not measurable reliably with a bash trace, reason recorded; 0.13.42 adds tests for the refusals of the release, signing, build and download scripts |
| Check the four languages and the screen reader labels | Language package | done in 0.13.43: eleven texts corrected; shop and About are read in order, with headings and named values; native speakers and TalkBack stay open for the owner |
| Review in a fresh context, full gate, push, CI | Coordinator | one medium and four low findings, all fixed before the commits; the full local gate passed for every commit. CI for `168f06a` stopped at the JDK setup, because Adoptium had taken its download API offline while it investigated a security incident. It was back on 2026-12-25: CI and the Docker workflow for `3eca320` are green on the second attempt, the image is published. 0.13.44 is published as `debug-v0.13.44-build168` |

## Completed: release and maintenance (2026-12-24)

- `93ac2f2` (0.13.38): CI and Docker workflow green; published on the owner's
  request as `debug-v0.13.38-build162`, with checksums and SBOM verified.
- Every pinned version was compared with its registry on 2026-12-24. Only four
  packages of the lint tools were outdated: pygments 2.21.1, markdown-it
  15.2.1, minimatch 11.0.22 and re2js 2.13.0, updated in 0.13.39.
- Unchanged and still deferred: AGP 9.5.3 (#25), Kotlin 2.5.0 (#26) and ktlint
  2.0.0, see [`toolchain.md`](toolchain.md); mutation testing (owner).
- No open security alert. The app is the same as in 0.13.38, so there is no
  new APK release.

## Completed: fifth review of code and documents (2026-12-23)

Owner request of 2026-12-23: finish what is left, review again and fix all
findings. No task was left except those that wait for the owner, a real phone
or Flutter. Four reviews in a fresh context read the state at `5b4f8a3`
(0.13.36, CI and Docker green): 1 medium and 7 low findings.

| Finding | Status |
| --- | --- |
| Without a vibrator, with only vibration on, the alarm text vanished at once and the countdown began again (medium) | fixed in 0.13.37: the alarm stays shown, as with both outputs off |
| The prerequisites did not name `jq`, `unzip` and Python 3.11 | fixed in 0.13.37 |
| A failed measurement was not announced to screen readers | fixed in 0.13.38 |
| The star progress was spoken twice | fixed in 0.13.38 |
| The winter candles stood on the toy mouse, the cushion and the tree | fixed in 0.13.38 |
| The hint of the star test mode did not say that the quiet time must be uninterrupted | fixed in 0.13.38 |
| Settings accepted limits that the correction makes unreachable, without a word | fixed in 0.13.38: a hint names the highest reachable value |
| After a failed load the shop showed an empty wallet, as if the stars were gone | fixed in 0.13.38 |
| Review of these fixes in a fresh context: no regression; two low findings: two documents still named the old alarm rule, and the hint about unreachable limits moved the slider being dragged | fixed in 0.13.37 and 0.13.38 |

CI and the Docker workflow were green for `5b4f8a3`. Open for the owner: a
tablet without a vibrator, what TalkBack says about errors, and the new
Croatian and Chinese text.

## Completed: fourth review of code and architecture (2026-12-23)

Owner request of 2026-12-23: check for leftover tasks, then review code and
architecture again and fix all findings. The leftover check found only the open
points named in this plan: they wait for the owner, a real phone or Flutter.
Four reviews in a fresh context read the whole code at `823a20e`, split into
measuring and shop logic, user interface, Android host with tooling, and
architecture: 1 medium and 11 low findings.

| Finding | Status |
| --- | --- |
| The Docker image was published even when CI failed for the same commit (medium) | fixed in 0.13.35: the Docker workflow waits for CI (`tool/wait_for_ci.sh`) |
| "Neuer Stern!" got lost when several readings arrived before one frame, and star and level messages when the phone was turned | fixed in 0.13.34 |
| Notices queued up and followed the user to other pages | fixed in 0.13.34: a new notice replaces every earlier one |
| After a failed load the star reset claimed that the stars were still loading | fixed in 0.13.34: it loads again first, and says so if that fails |
| The warning about a failed alarm sound stayed after stopping and after a later alarm that worked | fixed in 0.13.34 |
| At large text sizes the dB value covered the ring of the gauge | fixed in 0.13.34 |
| The English star hints did not say that the quiet time must be uninterrupted | fixed in 0.13.34 |
| The repaint test of the timeline skipped thresholds and time | fixed in 0.13.34 |
| Settings code that only tests used | removed in 0.13.34 |
| The privacy gate missed usual Kotlin ways to write a file | fixed in 0.13.35; the sources contain none |
| Markdown files below `.github/` were never linted | fixed in 0.13.35 |
| Review of these fixes in a fresh context (`823a20e` to `8962f5d`): no regression; four low findings: missing file APIs in the privacy gate, two rules without a test, outdated numbers | fixed in 0.13.36 |

Checks of `8962f5d`: CI green; the image was published after the wait for CI,
which had already finished, so real waiting has not been seen yet.

## Completed: reviews, end-to-end tests, SBOM, updates, release (2026-12-22)

Owner requests of 2026-12-22: three review rounds of code, architecture and
documents with up to twenty findings each, fix all; many end-to-end tests; a
valid SPDX SBOM; pipeline and GitHub Actions reviewed and current; then a new
debug release. Emulator tests stay excluded, so the end-to-end tests run on the
host against the real `main()` with a simulated Android channel.

| Work | Owner | Status |
| --- | --- | --- |
| Refresh description, topics and README badges; release 0.13.24 | Coordinator | done: `debug-v0.13.24-build148` on `6e4eada`, CI and Docker green |
| Update Flutter, OSV-Scanner and the Docker inputs; check all GitHub Actions | Coordinator | done in 0.13.25; every action already is the newest release; full gate passed, published in `b214f2c` |
| Review of the pipeline and GitHub Actions | One reviewer | 3 medium and 5 low findings; Docker publication, version tags, update proposals, download retries and build cache fixed in 0.13.26, step lists, linter pin and Gradle cache in 0.13.28 |
| Review round 1: code, architecture, documents | Three reviewers | 1 medium and 13 low findings; app findings fixed in 0.13.27, tooling findings in 0.13.28 |
| Review round 2 | Three reviewers | 2 medium and 10 low findings; documents, calibration slider and SBOM check fixed in 0.13.31, app findings (time during device sleep, test composition, licence names, settings button) in 0.13.32; the sleep needs a check on a real phone ([`testing.md`](testing.md), check 9) |
| Review round 3 | Three reviewers | 7 low findings, all fixed in 0.13.33: About labels, channel names compared on both sides, shared stage geometry, demo recording (not yet recorded on an emulator), coverage numbers, comments, this plan |
| End-to-end tests through the real entry point | Test package | done in 0.13.29, 101 tests since 0.13.34 in `test/e2e/`, see [`testing.md`](testing.md) |
| SPDX SBOM, validated in the pipeline and attached to every release | Tooling package | done in 0.13.28: `tool/build_sbom.sh`, pipeline step `sbom`, attached by `release_debug.sh` |
| Full gate, CI, Docker, debug release | Coordinator | done for 0.13.29: published as `debug-v0.13.29-build153` on `b4b8642` with the SBOM attached, CI and image publication green; Robolectric 4.18.1 in 0.13.30; 0.13.33 published as `debug-v0.13.33-build157` on `823a20e` after the review rounds, CI and image publication green |

## Completed: Docker SDK pinning, documents, release (2026-12-22)

Owner decisions of 2026-12-22: pin the Android SDK in the Docker image, remove
the old stash and the leftover Dependabot branch, check and fix all documents,
publish a debug release. The production signing key comes later, mutation
testing not now; the answers on #21 and on the alarm on a real phone are
postponed.

| Work | Owner | Status |
| --- | --- | --- |
| Pin the SDK packages of the Docker image and forbid Gradle to download others (review finding 10) | Coordinator | done in 0.13.21; image built and checked locally, and a build without platform 35 fails as intended |
| Old stash and merged branches | Coordinator | removed; the stash's teardown fix had already landed as `77c335d` |
| Check all Markdown files: lint, links, anchors, named files, issue states, versions | Coordinator | done in 0.13.22: stale issue states in this plan, a security contact that did not work, the diagnostics entry in the deferrals |
| Full gate, push, CI, debug release | Coordinator | done: gate with 958 tests, CI and Docker green on `cca63aa`, published as `debug-v0.13.22-build146` |
| Owner request: private vulnerability reporting and a complete security policy | Coordinator | done in 0.13.23; the GitHub form was switched on on 2026-12-22 |
| Owner request: public debug release of 0.13.23 | Coordinator | done: `debug-v0.13.23-build147` on `7a014d5`, CI and Docker green |
| Owner request: review the README and its badges, refresh the GitHub description and topics, then another debug release | Coordinator | done in 0.13.24, published as `debug-v0.13.24-build148` |

## Completed: third review of code and documents (2026-12-22)

Owner instruction: another round of reviews, fix the findings, then review and
fix the documents, then publish a new debug release. Two reviews in a fresh
context read the whole current code at `d3ba467` (app; Android host, tooling
and CI). No defect in the alarm countdown, the session lifecycle, the star
reset, the shop filter or the recorder.

| Finding | Status |
| --- | --- |
| Going back from Settings dropped edits silently, for example a lowered red limit; a likely cause of #21 | fixed in 0.13.9: a question offers to save or discard; #21 stays open until the owner confirms |
| At doubled text size on a small phone the reset warning, a purchase button and the About headings were cut off | fixed in 0.13.9 and 0.13.10, tested in all four languages; the About labels still broke inside words, fixed in 0.13.33 |
| "Neuer Stern!" was shown for one reading (0.1 s) | fixed in 0.13.11: four seconds, announced to screen readers |
| Chinese texts used two names for Mia | fixed in 0.13.12 |
| `release_debug.sh` tagged whatever was checked out after the build, not what was built (medium) | fixed in 0.13.13; no published release was affected |
| After a slow sound preparation the microphone listened while the phone still vibrated | fixed in 0.13.14 |
| CI skipped waiting runs of quick pushes, scanned only the newest commit for secrets, and left Dart code below `tool/` unchecked | fixed in 0.13.15 |
| The production release workflow silently left out the promised license inventory (medium) | fixed in 0.13.16; no production release exists yet |
| Chinese hint for too few readings said something else than the other languages | fixed in 0.13.17 |
| The demo recording tapped a button that was renamed | fixed in 0.13.18 |
| Review of these fixes in a fresh context (`d3ba467` to `fc9fe53`): mergeable; screen readers could repeat the star message, and one alarm test missed the order of vibration and preparation | fixed in 0.13.19 |
| All documents compared with the code in a fresh context: 2 medium and 14 low mismatches (golden tests claimed but absent, stale plan rows, missing relations in the C4 diagrams, tool tables, linter commands, wrapping) | fixed in 0.13.16, 0.13.17 and 0.13.20; all six diagrams render |

## Completed: maintenance continuation and open work (2026-12-21)

Owner instruction, final order of 2026-12-21: the winter edition comes first,
starting with its design. Everything else is secondary. Skip mutation testing
and Docker. Publish a debug release before 2026-12-22 07:10. At most two
subagents run at the same time, in isolated worktrees with separate file
scopes. Local `main` was fast-forwarded to `1073715` and the uncommitted
dependency refresh reconciled with it.

| Work | Owner | Status |
| --- | --- | --- |
| Land the dependency refresh, working rules and raw winter requirements | Coordinator | done: `ca2ac5c`, `9a3cd1d`, `dca4f61`. Full gate without Docker passed (715 tests, 99.75 % lines) |
| Land the prepared Markdown and Mermaid fixes of 2026-12-09 and the [deferrals register](maintenance-deferrals.md) | Coordinator | done in this update |
| Enforce 99 % line and branch coverage where it can be measured | Subagent, then review in a fresh context | done, `6235184` (0.12.4): app 99.96 % lines and 99.62 % branches, Python tooling and function-length checker 100 %; five review findings fixed |
| Review everything since 0.11.0 (`12162e6` to `138e274`) in the main session | Coordinator | two findings: a level subscription leaked when a listener stopped a starting session (fixed in 0.12.3, `e467122`), and corrupt stored settings lock the Settings page (fixed in 0.13.1) |
| Update to releases published after 2026-12-08 | Coordinator and owner | done in 0.12.5: Flutter 3.50.3, Gradle 9.9.4, uv 0.14.0, OSV-Scanner 2.8.0 and their package updates; full gate without Docker passed. AGP, Kotlin and ktlint stay as recorded in [`toolchain.md`](toolchain.md) |
| Review findings 4, 5, 15, 16 (monitor and timeline) | Subagent, then review in a fresh context | done, `77c335d`; the review's layout-switch defect and test gap are fixed |
| Review findings 7, 8, 12, 13, 14, 20 (release tooling) | Subagent, then review in a fresh context | done, `138e274`; five review defects fixed; published as 0.12.2 |
| Review findings 3, 11, 17, 19 and issue #21 (settings, permission, labels) | Subagent, then review in a fresh context | done in 0.13.1; five low review findings fixed; finding 18 is fixed with the winter edition. #21 could not be reproduced (tests in 0.13.2), it needs the owner's steps; interrupted permission requests need a device check |
| Winter edition: rules and persistence in one package, concepts and scene in another | see the next section | done, `bb0bbd7`; CI and Docker passed; published as [0.12.2](https://github.com/marcelpetrick/Raumfreund/releases/tag/debug-v0.12.2-build117) |
| Owner request of 2026-12-21: crossing the other threshold must not restart the countdown | Coordinator, then review in a fresh context | done in 0.12.6. Review of `6eecf20` to `f72d053` in a fresh context: countdown correct in 21,288 simulated alarms; two medium and three low findings on the sound's end and the documents, fixed in 0.13.3. The fix was reviewed again in a fresh context: the time margin and an unguarded start are fixed in 0.13.3, the missing tests of the player follow with the Kotlin package in 0.13.5. The rule against audio data in `AGENTS.md` now names recorded audio, because the owner approved the bundled CC0 sound |
| Owner request: the shop offers only what fits the selected companion | Coordinator | done in 0.12.7 |
| Owner request: all stars start afresh with this release (stars, levels, items and unlocks) | Coordinator | done in 0.12.8, wallet schema 5; replaces winter acceptance P02 for stars |
| Owner request: a real CC0 warning sound instead of the beep | Coordinator | done in 0.13.0: whistle and hush; listening on a device is open for the owner; 0.13.3 answers after the real end of the sound |
| Kotlin host code to 99 % lines and branches with a gate | Coordinator, then review in a fresh context | done in 0.13.5: 100 % lines, 99.58 % branches (from 32 % and 42 %), gated in the `native` step. Review in a fresh context: mergeable, eight low notes, fixed in 0.13.8. One of them: `AlarmStateMachine` relies on the zone debouncer entering a loud zone only on a loud sample (`loudSince!`), checked in both reviews |
| Second review of code and documentation since 0.12.2 | Coordinator | done. In the main session and in fresh contexts: the findings on the alarm are listed above; a comparison of all documents with the code found 17 mismatches, fixed in 0.13.6 (the alarm rule shown in Settings) and 0.13.7 |
| Repository-wide coverage gates, production signing, real-device checks | Owner decisions | open, see the [maintenance deferrals](maintenance-deferrals.md) |

## Completed: winter edition and working rules (2026-12-08)

Owner inputs: update this plan and `AGENTS.md` first, preserve the
[winter requirements](christmas-winter-edition-requirements.md) byte for byte
in the first winter commit, then store three reviewed reindeer designs for
the owner to choose from. Proceed with work independent of that choice.
Google Play remains deferred.

| Work | Owner | Status |
| --- | --- | --- |
| Reconcile the supplied instructions with project rules and record the queue | Coordinator | done, `9a3cd1d` |
| Complete the existing dependency refresh and verify it | Coordinator and agents | done, `ca2ac5c` |
| Commit the raw winter requirements without edits | Coordinator | done, `dca4f61` |
| Challenge and record the implementation and acceptance plan | Coordinator and reviewer | done, see the acceptance evidence below |
| Generate, review and save three labeled concept options | Coordinator | done, see the [concept sheets](design/reindeer/README.md) |
| Select the final reindeer appearance | Owner | done 2026-12-21: option B, Kitz |
| Implement date, wallet and catalog rules with tests | Subagent | done, [ADR 0007](adr/0007-seasonal-content.md) |
| Integrate the seasonal shop, translations and scene controls | Coordinator | done |
| Implement approved reindeer and winter rendering | Coordinator | done, see [`winter.png`](screenshots/winter.png) |
| Measure strict gates, review, bump minor and verify combined build | Coordinator and reviewers | done except mutation testing, which the owner excluded; see the [acceptance evidence](reviews/2026-12-21-winter-edition-acceptance.md). A fresh-context review found two medium and six low defects, all fixed |
| Check seasonal visuals, accessibility and performance on hardware | Owner | open |

Guidance reconciliation: retain GPL-3.0-only, the approved local debug signing
process, Ruff as the Python formatter and the no-emulator rule. The
repository-wide floor is 99% line and branch coverage since 2026-12-21. Apply
the winter specification's 100% line, branch and mutation gates to its own
changed production code. Report any gaps and keep physical Android acceptance
open until tested.

Implementation decisions for the winter edition:

- Capture the local calendar date once in app composition. Inject the date
  for tests. Reconcile before publishing loaded wallet state. Keep December
  ownership on disk year-round and clear expired or stale-year selections.
- Add seasonal ownership, equipment and the prior pet to the serialized wallet
  snapshot. Migrate schemas 1–3 (superseded in 0.12.8: schemas 1–4 load empty)
  and preserve future-schema write protection. Keep purchases and balance
  updates atomic. Preserve Mia and Flocke eligibility, saved cosmetics and the
  existing star rate.
- Use a data-driven catalog. Provide winter night, snow, Bethlehem star,
  nativity and standalone candles, plus tree candles, lights and topper.
  Keep the nativity compatible with the reindeer. Use the existing 3–12-star
  range for ordinary items, 40 stars for the tree and 5–12 for upgrades.
  Implement two seasonal accessories each for Mia and Flocke and three for
  the reindeer. Validate compatibility and slots in the domain.
- Use existing alarm and recovery inputs for the monitor character. Have
  distinct reindeer expressions and attachment points for the hat, scarf
  and sweater. Reduced motion keeps decorations and characters readable.
  Review three concept sheets before selecting the final appearance.
- Use production entry points in tests for date boundaries, legacy wallet
  migration, failed saves, pet selection and purchase restrictions. Capture
  changed-code line and branch LCOV with Flutter's branch coverage option.
  Evaluate a pinned Dart mutation runner in an isolated checkout and retain
  separate reports. Record counts, failures and limitations before release.

Proposed commit order: raw specification, reviewed concepts and acceptance
map, seasonal rules and persistence, shop and scene integration, then final
art and verification. Combine packages that cannot build independently.
Stop a commit if the full local gate fails. A rollback must retain wallet data
and respect the existing newer-schema write protection.

Winter acceptance groups: S01–S09 cover a single local startup date snapshot,
December boundaries and stale-year cleanup without loss of ownership. A01–A05
cover the free reindeer, existing reaction timing, compatibility and layered
items. T01–T06 cover the premium tree and dependent purchase and placement.
P01–P03 protect saved data and existing behavior. V01 covers scene layering
and real-device performance. The detailed implementation plan follows the
raw commit and will map these IDs to exact tests and evidence. Use the minor
version bump for the integrated winter feature. Never claim a gate passed
without measured results.

## Completed: dependency refresh and repository status (2026-12-08)

Baseline: clean `main` at `9077bce`, version `0.11.3+108`. The latest public
debug APK is `debug-v0.11.0-build105`. Google Play remains deferred.

| Work | Owner | Status |
| --- | --- | --- |
| Check stable Flutter and Dart packages, resolve lockfiles and licenses | Coordinator | Flutter 3.50.2, Dart 3.14.2, Material migration and both locks resolved |
| Check Python and Node tooling and regenerate locks | Tooling agent | focused checks passed, including 60 Python tests and all four OSV scans |
| Check Android, Docker and GitHub Actions compatibility | Android agent | native and release build passed, JNI verifier updated for the new plugin ABI |
| Reconcile status, run full gate, bump version and commit | Coordinator | 715 Flutter tests passed, clean analysis after Material migration, landed in `ca2ac5c` |

Use the official stable Flutter release and its bundled Dart. Retain any pin
that is incompatible with the supported toolchain and record the reason.
Commit one dependency refresh after the full local gate passes. Roll back
with a revert if necessary. Real-device acceptance remains open.

Flutter 3.50.2 deprecates the SDK Material import. Use the official
`material_ui` 1.13.0 package to keep strict analysis green. The upgraded
preferences plugin changes its JNI call descriptors. The verifier checks the
new methods against a minified release APK. Retain ktlint 1.8.0 because the
2.0.0 native binary crashes during lint and its JVM artifact needs Java 26.
Keep AGP and Kotlin within the Flutter template's supported release lines.

## Completed: repository maintenance (2026-12-09)

Continued and finished in the section of 2026-12-21 above; the rows show the
result. Mutation testing was excluded by the owner.

Verdict: repair the confirmed npm advisory against committed `main` first.
The winter feature work remains in its existing checkout and worktrees.
Local and remote started at `9077bce`, version `0.11.3+108`. CI and Docker
passed on that SHA. The latest public debug release is `debug-v0.11.0-build105`
from `12162e6`, with the APK, checksums and version file.

| Package | Owner | Status |
| --- | --- | --- |
| Pipeline and security | Coordinator | done, `1073715`: three minimatch advisories reproduced and closed with the 11.0.12 lockfile |
| Stable dependency updates | Coordinator | done in `ca2ac5c` and 0.12.5 |
| Markdown, Mermaid and README | Documentation reviewer | done: seven Markdown violations and a Mermaid parse failure fixed, all diagrams render |
| Coverage and mutation | Metrics reviewer | coverage done: 99 % line and branch gates since 0.12.4, Kotlin since 0.13.5; mutation testing excluded by the owner |
| Production publication | Coordinator and owner | Requires passing maintenance gates, device acceptance and the four release environment signing secrets. |
| Run artifacts | Coordinator | removed on 2026-12-22 |

Check the current remote before pushing. If a candidate fails the gate, keep
it local. Roll back a pushed regression with a corrective commit.

## Completed: whole-project review and fixes (2026-11-07)

Verdict: review the complete current app, native host, tooling, CI,
documentation and architecture at `7241b91`, rank up to twenty independently
verified findings, document evidence and fix confirmed issues in priority
order. The owner explicitly requested current state, so an empty branch diff
does not limit the review. Do not invent findings to fill the list.

| Package | Owner | Status |
| --- | --- | --- |
| Monitor domain, session lifecycle and alarms | Domain reviewer | done; teardown fix in `77c335d` |
| Android recorder, permissions, channels and alarm | Native reviewer | done; permission finding fixed in 0.13.1 |
| UI, settings, shop and persistence | UI reviewer | reviewed; settings protection independently reviewed and locally gated (715 tests, 99.75% coverage) |
| Tooling, CI, documentation, architecture and integration | Coordinator and reviewers | reviewed; Docker notice implemented and reviewed, documentation corrected |
| Verify, rank and document findings | Coordinator | twenty ranked findings plus two additional documentation corrections in `docs/reviews/2026-11-07-current-state.md` |
| Fix confirmed findings, test, independently review critical logic | Coordinator and reviewers | done; the last one, finding 10 (Android SDK packages in the Docker image), in 0.13.21, see the [review](reviews/2026-11-07-current-state.md) |
| Full gate, atomic versioned commits, push and verify CI | Coordinator | done, last fixes in 0.13.1 |
| Physical device behaviour and production acceptance | Owner | open |

Baseline: `main` and `origin/main` at `7241b91`, `0.11.1+106`; CI and Docker
passed. Four old Git worktree records are marked prunable; do not remove them
without a reason. Document each finding with a reproducible cause and fix
status, preserve the review baseline, and keep real-device tests explicitly
open. Stop before committing if the full local gate fails; rollback is a revert.

## Completed: documentation audit and architecture guide (2026-11-07)

Verdict: bring current documentation into line with the shipped app and add a
C4 guide explaining its structure, runtime flows and build process. Preserve
dated historical evidence and explicitly identify untested device behaviour.

| Work | Owner | Status |
| --- | --- | --- |
| Audit README and remaining documentation against code and release | Review agents | done; findings reconciled |
| Create C4 architecture views, flows and build explanation | Architecture agent | done; independently reviewed |
| Reconcile README, product documentation and this plan | Coordinator | done; screenshots regenerated and inspected |
| Review, bump patch version, run full gate, commit, push and verify CI | Coordinator | done, `7241b91`; full gate, CI and Docker passed |
| Real-device acceptance | Owner | open |

Baseline: clean `main` at `12162e6`, version `0.11.0+105` and published
`debug-v0.11.0-build105`. Its full local gate passed (713 tests, 99.86%
coverage), as did CI and Docker; downloaded APK checksum and debug signing
certificate were verified. This documentation-only change does not authorize
another debug release. Stop on failed checks; rollback by reverting the commit.
The screenshot rendering test and documentation lint passed. Independent
review corrected the companion return rule and a diagram arrow. Official
Flutter Linux release metadata on 2026-11-07 still lists stable Flutter 3.47.9
with Dart 3.13.7, matching the pin.

## Completed: Flocke redesign and public debug release (2026-11-06)

Verdict: make Flocke unmistakably a cute husky, with matching natural blue
eyes and dog-specific movements, while preserving Mia's cuddly character and
the existing measurement, alarm and sleep behavior. The owner explicitly
requested a minor feature-version bump and a public debug release. Google Play
publication remains deferred.

The owner found the first implementation too cat-like and requested new
visual ideas, their documentation as an intermediate step, a review of those
ideas, and a more suitable dance. The original issue #17 concept sheets are
references, not a constraint to keep different-coloured eyes. Siberian huskies
can naturally have blue or brown eyes; matching blue eyes are the chosen design.

| Work | Owner | Status |
| --- | --- | --- |
| Review existing artwork, dance, source and natural husky features | Coordinator and reviewers | done |
| Generate, compare and review new design ideas | Coordinator and reviewer | done; mood sheet selected, play sheet informs movement |
| Save concepts and decisions in the repository and commit | Coordinator | done, `a9b0617` |
| Implement selected appearance, dog behavior and dance with tests | Art/UI agents and coordinator | integrated; focused tests passed |
| Independent review, full gate, minor version bump, push and verify CI | Coordinator/reviewer | done, `12162e6`; 713 tests, 99.86% coverage, CI and Docker passed |
| Publish and verify public debug APK from the checked commit | Coordinator | done, `debug-v0.11.0-build105`; checksum, certificate and source tag verified |
| Check visual design, dance, accessibility and persistence on a real device | Owner | open after release |

Design decision after independent review: use the first sheet's broad nose,
panting smile, sturdy paws and full tail; take the second sheet's play bow and
wag as movement ideas. Avoid relying on an upright paw pose alone, which can
still look feline. The illustrations are concepts, not final raster assets.

Design criteria: clearly canine muzzle and nose, rounded puppy proportions,
upright husky ears, full tail, two matching blue eyes, matching the warm neon
visual style; make happy tail wag, alert ears and playful paws feel like a dog.
Keep the stage and toy still during Flocke's dance, respect reduced motion and
keep all accessories visible. Mia's existing behaviour remains unchanged.

Before each commit update this plan, bump the version with `tool/bump_version.sh`
and pass the complete local gate. The intermediate design commit uses a patch
bump; the implemented feature uses a minor bump. Verify GitHub checks for the
release commit, preview and publish only with `tool/release_debug.sh`, then
verify the downloaded APK, checksum, signing certificate and source commit.
Stop and fix failures. Rollback is a revert; the previous debug release remains
available. Real-device checks remain open and no production signing is implied.

## Completed: post-release review and lifecycle fix (2026-11-06)

Verdict: correct the confirmed detached-during-permission race and verify the
Flocke selection flow end to end. The owner requested a review of the current
code, focused on the new Flocke work, fixes for confirmed issues, updates to
this plan and AGENTS.md, and a public debug release. Issue #17 stayed open
until 2026-11-08.
The owner also asked to verify quick-star mode for testing Flocke on a phone.

At that review, the `0.10.0+101` debug release was `debug-v0.10.0-build101` at
`4c93985`; local gate (696 tests, 99.75% coverage), GitHub CI and Docker passed.
Review found that `detached` is ignored while permission is pending: a later
permission grant can put the session to sleep and resume recording on return,
contrary to ADR 0005. Stop on detach even during the dialog; ordinary hidden and
paused permission-dialog transitions still keep the request alive. Reject stale
status results before opening a dialog, and share an already-pending request
with a later explicit start to avoid Android reporting a second request as busy.
Verify late results, foreground return and teardown races stay safe.

| Work | Owner | Status |
| --- | --- | --- |
| Review Flocke persistence, UI, animation and localization | Independent reviewers | done; no confirmed feature defect |
| Update review guidance and restart-safe plan | Coordinator | done |
| Fix detach/permission race and add regression tests | Lifecycle agent | integrated; 72 focused session and sleep tests passed |
| Test Flocke selection, stopped navigation and restart persistence together | UI test agent | integrated; focused test passed |
| Independently review critical fix and integrate | Coordinator/reviewer | independent final review found no blocking race; 73 integrated focused tests passed |
| Verify five-second quick-star mode can unlock Flocke | Test agent | passed: 50 focused tests, including 9 stars at 49.9 s and unlock at 50 s |
| Document quick phone test and prepare release | Coordinator | done |
| Full local gate, version bump, commit, push and check GitHub | Coordinator | done; fix `1179db3`, later release commit `12162e6` |
| Publish and verify public debug APK | Coordinator | done in `debug-v0.11.0-build105` |
| Real-device permissions, lifecycle and Flocke accessibility checks | Owner | open |

Stop before commit if regression tests or `./localPipeline.sh` fail. Preserve
permission-dialog handling for hidden/paused events; rollback is a revert. The
physical-device behavior and production signing remain unverified. Publish only
through `tool/release_debug.sh`, after a dry run and green local and remote
checks; verify the downloaded APK checksum, debug certificate and source tag.

## Completed: Flocke the husky (issue #17, 2026-11-06)

Verdict: implement Flocke as a selectable second companion with the same
measurement, alarm, background and accessibility behavior as Mia. The owner
chose the name Flocke and approved the concept art in issue #17. The owner
also requested a public debug release; Google Play publication remains
deferred.

Decisions and assumptions:

- D1: Flocke unlocks for free at shared level 3 (10 earned stars); this is a
  practical initial threshold because the owner did not specify one. Earning
  stars never auto-switches pets. The shop explicitly selects Mia or Flocke.
- D2: Store the selected pet with the wallet in schema 3. Migrate schema 1/2
  to Mia without changing stars or purchases; reject newer schemas and repair
  unknown or locked selections to Mia. Reset returns to Mia. Never overwrite
  an unavailable wallet; merge stars earned before loading as before.
- D3: Recreate the approved husky design in the existing vector painter style,
  with matching blue eyes (owner's later redesign decision),
  happy/uneasy/scared/sleeping moods, alarm escape, return and wake-up. Use
  the same controller and motion semantics as Mia; no microphone, alarm, or
  background-recording rules change.
- D4: Existing levels, earned stars and shop items are shared. Pet selection
  stops measurement like the shop already does; it never restarts implicitly.
  Text and accessibility labels must identify the selected companion in all
  four languages. Reduced motion and large text must remain usable.
- D5: This request authorizes implementation on `main` and a debug release,
  not a Play release; keep issues #9 and #17 open unless the owner explicitly
  requests closure (both were closed on 2026-11-08).

| Package | Owner | Status |
| --- | --- | --- |
| Plan, independent challenge and coordination | Coordinator and review agent | done |
| Persistent pet selection, schema migration and domain tests | Domain agent / coordinator | recovered and integrated; independent review found no blocking defect |
| Flocke artwork, animation and rendering tests | Art agent | integrated; 9 focused tests and independent source review passed |
| Shop selection, monitor composition, localization and widget tests | UI agent | integrated; focused shop and delayed-load app tests passed |
| Integrate, independent review, docs and full local gate | Coordinator/reviewer | done |
| Commit with version bump, push, verify GitHub checks and publish debug APK | Coordinator | done; latest follow-up release `debug-v0.11.0-build105` |
| Real-device pet, accessibility and persistence checks | Owner | open after implementation |

Expected checks: migration/reset and failed-load races; unlock boundary and
restart persistence; every pet mood, red-alarm departure and return, sleep and
wake; all languages and text sizes; no privacy or lifecycle regression. Stop
and fix any failed gate. Rollback is a revert; older app versions must refuse
to overwrite the newer wallet schema. Record each commit's work and current
status here so another agent can resume without duplicating work.

Independent review found and fixed the away-state toy accessibility label; the
first Flocke frame after a delayed wallet load is tested while away or asleep.
Real-device visual, native-language and accessibility review remain open.

Independent challenge: render all five shared accessories on Flocke and
describe only visible accessories. A saved selection can load during a
measurement, so the first Flocke frame must reflect an already-away or asleep
state without restarting the recorder. Monitor text, semantics and level-up
messages must identify the selected pet in every language.

## Previous handover and public debug release (2026-11-06)

Historical update: `debug-v0.9.6-build99` was published from `2acfa67` and
includes the settings fix. At that time `main` at `c1b159f` had green CI and
Docker checks. The local debug certificate matches the previous release.
Flutter 3.47.9 is the newest stable release in the official Linux release
manifest (checked 2026-11-06).

Verdict: publish the independently checked preferences fix as a public debug
APK so the owner can retest settings on a real phone. The owner explicitly
requested this release. It is not a production or Google Play release.

- Last verified main before this documentation update: `abea6bd`, version
  `0.9.5+98`; GitHub CI and Docker checks passed and the working tree was clean.
- The public debug release `debug-v0.9.1-build94` predates the settings fix.
  Its minified APK has broken preferences JNI descriptors. The updated plugin
  and release-DEX gate are in `abea6bd`; 666 tests and 99.97% coverage passed.
- PRs #15 and #16 were merged, issue #8 closed, and parent issue #9 stayed
  open until 2026-11-08. Child [#17](https://github.com/marcelpetrick/Raumfreund/issues/17)
  contains the husky concepts, was assigned to the owner and closed the same day.
- Docker login v4.8.0 is in `7e1a792`, with green GitHub checks; superseded
  Dependabot PR #13 is closed. GitHub issues and PRs are assigned to the owner;
  GitHub cannot request an author as reviewer of their own PR.

| Work | Owner | Status |
| --- | --- | --- |
| Reconcile this plan and require an update in every commit | Coordinator | included in this commit |
| Run full local gate, commit and push plan update | Coordinator | done |
| Verify CI and Docker on the exact pushed commit | Coordinator | done |
| Preview and publish the matching debug release using `tool/release_debug.sh` | Coordinator | done |
| Verify release assets, checksum, signature and source commit | Coordinator | done |
| Retest settings save and restart on a physical Android device | Owner | open after release |

Continue after a restart by checking `git status`, the current version,
GitHub checks and the latest release before repeating any action. Use
`tool/bump_version.sh` for this documentation commit, then the full local gate
and push. Stop publication if a gate, certificate, checksum or version check
fails. Do not create a production tag or use production signing. The local
debug keystore must match the previous debug release to allow in-place updates.
The plan is updated before each commit; post-commit check results are recorded
at the next legitimate change rather than by an endless chain of status commits.

## Product direction (first release)

- One offline Flutter/Dart Android app for phones and tablets. Microphone
  samples are processed in RAM and never stored or transmitted.
- **Mia the kitty** shows the room's state: happy in green, uneasy in yellow,
  **scared** in red (trembling, wide eyes, whimpering). If it stays red until
  the alarm fires, Mia **runs away**; she comes back only once the room is
  confirmed green again.
- **Hysteresis is the key concept** against flicker: a zone is entered
  when it covers 50 % of the last second and left only below 15 % of the last
  3 s. One alarm phase covers yellow and red and runs from the first sample of
  the loud run that led to it, so the alarm delay stays exact.
- The alarm delay ("how long it may be too loud", default 10 s) is
  configurable in Settings.
- The timeline shows the **last 10 minutes** as one point per 10 s. A
  fast-attack/slow-release envelope lifts peaks immediately and lets them cool
  down slowly; the open point refreshes at most once per second.
- The status panel keeps a stable height, so text does not jump on zone change.
- State is never communicated by colour alone; text, icon and Mia's expression
  always accompany the colour. Reduced motion, large text and TalkBack work.
- App bar actions **Settings** and **About**; opening either stops measurement
  without auto-restart. About lists author, email `mail@marcelpetrick.it`,
  version/build/commit, project link, privacy and licences.
- Leaving the app pauses a running measurement: nothing records in the
  background, Mia sleeps, and on return she wakes up while the measurement
  resumes by itself (owner request, issue #7, ADR 0005).

## Verified state (2026-10-21, `0.8.0+87`)

- [x] Domain, controller, native `AudioRecord` recorder, platform channels,
  UI in four languages, Settings, About, persistence, docs and ADRs
  0001–0006 exist.
- [x] GitHub Actions CI and Docker workflows are green on `604aee0` (CI was
  red from `16e84b9` to `0f7529b` because of the JDK pin, fixed in CI1,
  from `2384ae8` to `0ee855f` because of the venv Python, fixed in CI2, and
  on `0d6f6b2` because a markdown-it advisory appeared between the local
  run and CI, fixed in `1739d07`).
- [x] A fresh `git clone` of `9a40b8b` passes `./localPipeline.sh` as the
  README describes (2026-10-20, all 21 steps, 577 tests, 99.97 % line
  coverage, Docker check included). The clone downloaded its own Flutter
  SDK and project tools; the host's Android SDK, Gradle, pub and Docker
  caches already existed.
- [x] Dependabot PRs #1–#3 and #6 are closed; the pinned tooling was updated
  by hand.
- [x] Debug release `debug-v0.1.2-build14` was GitHub's latest release then. Its APK
  checksum matches, the signature is Android Debug
  (`C5:55:29:…:4F:49`, this machine's debug keystore), it requests only
  `RECORD_AUDIO` and `VIBRATE`, and it installs and launches without crashes
  on an Android 16 (API 36) emulator.
- [x] README badges resolve (HTTP 200) and CI/Docker badges show passing.
- [x] README shows real screenshots (`docs/screenshots/`) of every monitor
  state, rendered from the real widgets by `tool/render_screenshots.sh`
  (since `0.7.1`; earlier: an emulator capture plus rendered loud states).
- [x] Debug release `debug-v0.3.0-build25` (commit `fa5ad56`) is published as
  latest via `tool/release_debug.sh`; checksum verified after download. On an
  Android 16 emulator it updates over 0.2.x in place, starts a measurement and
  shows the confirmed green zone. The emulator process itself crashed
  (SIGSEGV) twice around microphone start/stop, once with `-no-audio` and
  once with audio; a guest app cannot do that, so it is treated as an
  emulator audio-backend defect. Real-device microphone tests remain open.
- [x] All parked agent worktrees, their branches and the old stash are removed
  (W1); the repository has only `main`.

## Completed feature packages

Each package has an exclusive file area and its own worktree; the coordinator
integrates, bumps the version, runs the full pipeline and commits.

| ID | Package | Agent tier | Status |
| --- | --- | --- | --- |
| E | Author email on the About page | Haiku | done, `2056f27` |
| — | Regenerate coverage imports before analysis | Coordinator | done, `0078143` |
| C | Stable status-panel height across zones and text scales | Sonnet | done, `f674e87` |
| D | `tool/release_debug.sh`: one-command debug release with checks | Sonnet | done, `2b726f0` (not yet used for a real release) |
| T | 10-minute timeline, 10 s buckets, attack/release envelope, calmer gauge | Opus | done, `1e54efa` (reviewed) |
| B | Scared Mia in red, runs away after the alarm, walks back when green | Sonnet | done, `9338322` |
| A | Zone hysteresis (fast attack, slow release), "Mia away" latch, ADR 0004 | Opus | done in `0.3.0`, four independent review rounds, judged releasable |
| S | Configurable alarm delay in Settings (3–60 s, default 10 s) | Opus | done in `0.4.0` |
| R | Independent review of A (4 rounds) and T | Opus | done; no blocking findings |
| P | README with real screenshots, vision/docs sync | Coordinator | done in `0.3.1` |
| Q | Publish the next debug release with `tool/release_debug.sh` | Coordinator | done: `debug-v0.4.5-build32` was the latest release then |
| — | Run `/reviewBranch` over all changes since `c40ec1a` and fix findings | Coordinator | done: 3 findings plus 4 reviewer notes fixed (`9a490b9`, `cf5e1f0`, `b386f3c`, `605e688`) |
| — | `/updateDependencies` | Coordinator | done: Docker base digests updated (`e7b4533`); everything else current or held on purpose |

### Hysteresis decisions (package A)

Four review rounds with probe tests shaped the rule; details are in
[ADR 0004](adr/0004-zone-hysteresis.md):

- A zone is entered when at least 50 % of the last 1 s is at or above it, and
  left only when it falls below 15 % of the last 3 s (and below 50 % of the
  last 1 s): peaks rise fast and cool down slowly.
- The alarm phase starts at the first sample of the loud run that led to the
  zone, counts dips inside the phase, but not a quiet tail after the last loud
  sample; it fires only on a loud sample, never before the delay.
- Repeated shouts (for example 0.5 s every 3 s) hold red and alarm; sparse
  clicks of 14 % or less do not.
- Sample weights are capped at 200 ms; windows covered less than half decide
  nothing, and a long thin stretch counts as a gap.
- Readings during the app's own alarm tone are ignored entirely.
- Mia leaves after the red alarm and returns only on settled green.

### Accepted hysteresis behaviour (review round 4)

- Readings slower than one per 0.5 s never alarm (stalled recorder; the
  recorder normally delivers every 100 ms). The implemented "measurement
  disturbed" hint makes sparse input visible.
- Pauses of up to about 2.5 s inside a loud phase count towards the delay.
- The countdown may wait just above zero until the next loud sample.

### Historical release check (2026-10-21)

`debug-v0.8.0-build87` (commit `604aee0`) was GitHub's latest release then,
published with `tool/release_debug.sh` after green local pipeline, CI and
Docker runs for that exact commit; the downloaded APK matches `SHA256SUMS`.
It adds English, Croatian and Mandarin with the live language switch, the
red-teamed text corrections and the release-environment fix of the signing
job to `debug-v0.7.1-build80`. A production `v*` release stays blocked: no
production keystore and no signing secrets exist (checked 2026-10-21).

## Star shop (implemented 2026-10-05)

The implemented first-release behaviour is:

- Quiet-minute stars are still earned only while measuring (one per minute
  of confirmed green). Earned stars also go into a **persistent wallet** on
  the device (schema-versioned `shared_preferences`, no account, no network,
  no money, no ads).
- A **shop page** (app bar action, stops measurement like Settings/About)
  lists five cosmetic items from `KittyAccessory`: bow 3, scarf 5, hat 8,
  cushion 10, toy mouse 12 stars. Buying is one-time; owned items can be given
  to Mia and taken back for free. Items never affect zones or alarms.
- Settings gets **"Sterne zurücksetzen"** with a confirmation dialog for the
  teacher; it clears the wallet and the owned items.
- Mia draws one painter layer per equipped item in every mood, including
  while running away.

| ID | Package | Agent tier | Status |
| --- | --- | --- | --- |
| W | Wallet, inventory, persistence, shop controller, star wiring from the monitor | Sonnet | done, `9d73eb9` |
| K1 | Accessory painter layers for Mia | Sonnet | done, `7da90e8` |
| K2 | Shop page, Settings reset, app composition (after W and K1) | Sonnet | done in `0.5.0` |

## Languages (implemented 2026-10-21)

Owner request: German, English, Croatian and Mandarin (Simplified Chinese)
texts, switched live in Settings, persisted, German by default (ADR 0006).

| ID | Package | Owner | Status |
| --- | --- | --- | --- |
| L10N1 | `AppLanguage`, persisted language repository and controller (own key, independent of the settings snapshot), live `MaterialApp.locale` | Coordinator | done in `0.8.0` |
| L10N2 | Language section in Settings (immediate, independent of Save/Cancel like the star reset), save-failure notice | Coordinator | done in `0.8.0` |
| L10N3 | `app_en.arb`, `app_hr.arb`, `app_zh.arb`; ARB consistency test (keys, placeholders, plural forms); layout tests in every language | Coordinator | done in `0.8.0` |
| L10N4 | Red-team review of all four languages (meaning, tone for children, factual claims vs. behaviour, plurals, truncation) by an independent agent; findings fixed | Opus reviewer + coordinator | done in `0.8.0` |
| L10N5 | Docs: ADR 0006, README, architecture, AGENTS rule "UI is German", screenshots | Coordinator | done in `0.8.0` |

Red-team result (L10N4): the review found errors in the German source that
the translations had copied. All of them are fixed in every language:

- **Alarm rule:** it is not "once per phase" while sound or vibration is on;
  yellow and red time do not add up, and the alarm repeats while the room
  stays loud. With both off it is only shown, once per phase (`0.8.3`).
- **Privacy:** "nothing is recorded" contradicted Android's permission
  dialog, which asks to record audio. The text now says the sound is
  analysed briefly and never saved or sent.
- **Calibration:** the text described a live value, but the measurement is
  stopped while Settings is open.
- **Stars:** "today" was false, and "every quiet minute" is really one
  minute of green in a row.
- **Equip:** a cushion and a toy mouse are given to Mia, not worn.

Chinese now says 提醒 instead of 报警 ("call the police"); Croatian uses
"ovjereni" instead of "umjereni".

Open for the owner:

- a native-speaker read-through on a device;
- ~~whether the teacher's star reset should also clear the session's
  new-star counter~~ resolved in `0.8.3`: the star line counts a
  measurement's stars only while it runs ("2 Sterne in dieser Messung ·
  7 im Sternenladen") and otherwise shows only the Sternenladen total, so a
  reset (Settings stops the measurement) can no longer disagree with it.

## Completed: automated quality evidence

Work packages for the current acceptance pass (re-planned 2026-10-06 after a
session restart; the earlier A1/N1/I1 agents had stopped):

| ID | Package | Owner | Status |
| --- | --- | --- | --- |
| G | Finish pinned dependency/toolchain update | Coordinator | done, `16e84b9`; local pipeline green, GitHub CI red until CI1 |
| A1 | Suppress readings across alarm-output/session boundaries | Coordinator (finished the stopped agent's diff) | done in `0.5.5` |
| S1 | Owner-confirmed quick-star test mode (5 s) from the parked stash | Coordinator | done in `0.6.0` |
| N1 | Detect a recorder that produces no samples | Opus sub-agent, own worktree | done in `0.6.3`; ends the session with "Messung nicht möglich" after 5 s without a first or 3 s without a further reading |
| L1 | Complete third-party dependency/license inventory | Sonnet sub-agent, docs only | done in `0.6.1`, `docs/third-party-licenses.md` |
| L2 | Show Android library and Material Icons notices in the app licence page (gap found by L1) | Coordinator | done in `0.6.2` |
| R1 | Independent review of A1, S1, N1 and L2 | Opus reviewer (read-only) | done: no blocking finding, 1 major and 4 minor findings (F1–F5) |
| F1 | Major: an all-zero (digitally silenced) microphone reads as calm green and earns stars | Coordinator | done in `0.6.5`: windows at the -100 dBFS floor are invalid, so a muted microphone trips the no-reading watchdog |
| F2/F3 | Error texts name the wrong cause; unused "Keine Messwerte" title vs. docs | Coordinator | done in `0.6.5`: texts name the privacy toggle, docs name the shown headline; error titles stay unused like the existing ones |
| F4 | Quick-star mode is not visible on the monitor | Coordinator | done in `0.6.6`: the star hint reads "Stern-Testmodus: alle 5 ruhigen Sekunden ein Stern" |
| F5 | Dart-side safety timeout for an alarm output that never completes | Coordinator | done in `0.6.7`: 2 s timeout, then the output counts as failed |
| CI1 | GitHub CI red since `16e84b9`: `setup-java` rejects the JDK pin `21.0.12.1+1` (the local pipeline does not run `setup-java`) | Coordinator | done in `0.6.9`: pinned as `21.0.12+101.0.LTS`; CI green on `4755d27` |
| Q2 | Publish the next debug release with `tool/release_debug.sh` | Coordinator | done: `debug-v0.6.9-build54`, checksum verified after download |
| I1/E1 | Emulator acceptance harness, matrix and 30-minute soak | Coordinator | soak and permission/lifecycle/rotation matrix done 2026-10-07 (see `docs/testing.md`); found and fixed: no retry after a permanent denial (`0.6.17`); remaining emulator items dropped by owner decision 2026-10-08 |
| D1 | Reconcile plan, testing evidence and release readiness | Coordinator | done in `0.6.10` |
| L3 | Pipeline check: license inventory vs. `pubspec.lock` and `.flutter-version` | Coordinator | done in `0.6.11`: pipeline step `licenses` |
| U1 | Error headline names the cause ("Mikrofon belegt", "Keine Messwerte", …) instead of the generic "Messung nicht möglich"; uses the so far unused error titles | Coordinator | done in `0.6.12` |
| V1 | LinkedIn demo video (owner request 2026-10-07): two 4:5 candidates, max. 30 s, from the emulator with scripted (fake) noise input; Settings, measuring, stars, alarm, shop purchase, rerun with accessory, graph, About | Coordinator | done: `tool/demo/demo_main.dart` (scripted levels, never released); candidates A "Story" (29.9 s) and B "Hook" (28.0 s), 1080x1350, 30 fps, stored in `docs/video/` (owner request); recorded with the emulator's host GPU, which stayed stable where the software renderer crashed |
| V2 | Commit the video tooling (`tool/demo/record_demo.sh`, `tool/demo/cut_demo_video.py`) so candidates can be re-cut, e.g. in English or after owner references | Coordinator | done in `0.6.14`; reproduces both candidates from the recorded take |
| L4 | Pipeline check of the Android license rows against the release build's `sdkDependencies.txt` | Coordinator | done in `0.6.15` (step `privacy`) |
| CI2 | CI Android job red since `2384ae8`: the license check called the venv Python, which that job never creates | Coordinator | done in `0.6.19`: system `python3` (stdlib-only checker) |
| VB1 | Owner never noticed the alarm vibration: single 300 ms pulse without usage attributes | Coordinator | done in `0.6.22`: three pulses (1.14 s) with alarm usage (`VibrationAttributes` API 33+, `AudioAttributes` API 26-32); device check recipe in `docs/testing.md`; on-device confirmation open |
| D2 | `/updateDependencies` (2026-10-08) | Coordinator | done in `0.6.29`: analyzer 14.5.0, katex override 0.19.0, download-artifact v8.0.2, setup-node v7.1.0, upload-artifact v7.0.2; Flutter, Dart, pub app packages, Python tools, binaries, Docker digests and Android command-line tools already current; AGP/Kotlin/Gradle held at the Flutter 3.47.6 template and tree-sitter at 0.25.2 on purpose |
| D3 | Dependabot Kotlin 2.4.21 PR red in step `privacy`: the Kotlin Gradle plugin ships `kotlin-stdlib` of its own version, the license inventory still listed 2.4.0 | Coordinator | done in `0.6.30`: plugin 2.4.21, inventory and `docs/toolchain.md` updated (patch releases within the template line are adopted) |
| D4 | Dependabot Gradle wrapper 9.8.1 PR | Coordinator | done in `0.6.31`: wrapper JAR and distribution SHA-256 match services.gradle.org; toolchain and license docs updated |
| D5 | `/updateDependencies` (2026-10-20) and Dependabot PR #6 (`test` 1.33.0) | Coordinator | done in `0.6.32`: Flutter 3.47.7, test 1.33.0, ruff 0.17.1, osv-scanner 2.7.0, setup-java v6.1.0, Node 24.22.0, dockerfile 1.28.0, Temurin/nginx digests, js-yaml 5.5.0 and smol-toml 1.9.1 overrides; locked pub updates bring `shared_preferences_android` 2.5.1 (Pigeon JNI: `jni` builds `libdartjni.so`, CMake 3.22.1 now pinned in Docker), 16 new transitive packages (MIT `yaml` among them), DataStore 1.2.1 and kotlinx.serialization 1.7.3 in the APK; license inventory and in-app notices updated; AGP/Kotlin/Gradle unchanged (template unchanged) and tree-sitter held at 0.25.2 |
| B1 | Issue #7: pause in the background, Mia sleeps and wakes up measuring on return | Coordinator (own worktree) | done in `0.7.0`: controller status `sleeping`, automatic wake session, sleeping and wake-up animation, ADR 0005, device checks in `docs/testing.md` (open for the owner) |
| R2 | Independent review of B1 (lifecycle) | Opus reviewer (read-only) | done: 1 major (explicit stop during the sleep teardown was lost and could restart behind Settings), 4 minor (wake-up on failure, hard cut, invisible sleep phase, device cases, test gaps); all fixed or documented in `0.7.0` |
| V3 | Screenshots of every monitor state, including sleeping and waking up | Coordinator | done in `0.7.1`: `tool/render_screenshots.sh` renders them from the real widgets |
| W1 | Remove all parked agent worktrees and their branches (owner request 2026-10-07), after archiving their unmerged work | Coordinator | done: 19 worktrees and 20 local branches removed; only `main` remains locally and on GitHub |

Owner decision 2026-10-08: no further emulator work (see AGENTS.md
section 6). The prototype runs and works; the remaining emulator items are
dropped, not open:

- Dropped: further emulator tests (stale events, stream failures,
  persistence, missing vibrator). The permission, lifecycle and rotation
  matrix ran on 2026-10-07 and is recorded in `docs/testing.md`.
- Dropped: native instrumented/UiAutomator suites.
- Dropped: occupied/silenced microphone and interrupted recording on an
  emulator; the owner checks these on real devices.
- Covered without an emulator: the alarm tone cannot retrigger itself
  (controller and alarm state machine tests), and the privacy gate blocks
  network permissions, network APIs and audio-saving code in every build.
- [x] 30-minute emulator soak with crash and resource-cleanup inspection
  (2026-10-07, see `docs/testing.md`).

## Open: owner/external blockers

These cannot be truthfully completed by repository automation alone:

- two physical Android devices from different manufacturers; real-device
  microphone, thermal and endurance tests; five-day RC soak before `v1.0.0`;
- creation and backup of the production keystore and GitHub signing secrets
  (debug releases do not need them);
- Play Console app, developer verification, questionnaires, content rating,
  public privacy-policy URL and the decision to publish through Play;
- confirmation on a device that the alarm vibration is noticeable (VB1) and
  that the old curve is gone after the phone slept ([`testing.md`](testing.md),
  check 9).

GitHub branch protection and the `release` environment are configured since
2026-10-08 (see `docs/releasing.md`).

Until then the repository may publish clearly labelled debug APK releases but
must not claim a production-signed release or completed device certification.

## Later ideas (not in the first release)

- No later feature is committed to the first release. New product ideas require
  a separate owner decision and plan entry.

## Dependency refresh (2026-11-04)

Verdict: completed in `67aac6f`; local and GitHub checks passed.

| Work | Owner | State |
| --- | --- | --- |
| Python and Node tooling | Tooling agent | Updates and focused checks passed. |
| Android build toolchain | Android agent | Gradle 9.8.2 and Android checks passed. |
| Flutter, Dart and application dependencies | Coordinator | Flutter 3.47.9 and Dart 3.13.7 pass 649 tests and 99.97% coverage. |
| Integrate, run the full gate and verify CI | Coordinator | done, `67aac6f` |

The full local gate passed with Flutter 3.47.9, Gradle 9.8.2, 649 tests and
99.97% coverage; GitHub CI and Docker passed on the committed update.

## Docker login action update (2026-11-06)

Verdict: replace Dependabot PR #13's stale v4.7.0 proposal with the current
stable v4.8.0, pinned to the official tag's commit. The action is used to log
in to the container registry on non-PR Docker workflow runs.

| Work | Owner | Status |
| --- | --- | --- |
| Verify upstream release and commit | Coordinator | done |
| Update action pin and version, run local quality gate | Coordinator | done, `7e1a792` |
| Push, verify GitHub CI and Docker login, close superseded PR #13 | Coordinator | done |

If the local gate or GitHub checks fail, stop and investigate before closing
the PR. Rollback is a revert of the pinned action and its version bump.

## Issue 8: artwork clipping (2026-11-05)

Verdict: correct the clipped monitor artwork in a pull request. The dependency
refresh was committed as `67aac6f`;
its GitHub CI and Docker workflows passed.

| Work | Owner | Status |
| --- | --- | --- |
| Inspect issue, screenshot and existing work; identify clipping | Reviewer agent | done |
| Fix artwork bounds and add focused regression coverage | Coordinator | done, PR #15 merged |
| Review changes, run local pipeline, commit, push and check CI | Coordinator | done, issue #8 closed |

Verify the gauge and Mia at narrow and wide sizes, including accessories and
animation. Keep intentional clipping when Mia leaves the stage. Record any
remaining real-device checks as open. Abort a commit if the local gate fails;
revert the change if a regression cannot be resolved.

## Issue 9: Mia levels up (2026-11-05)

Verdict: make earned stars grow Mia's level, independent of spending, and
unlock a playful dance in the shop. Keep the existing cat, offline wallet and
quiet-star rules; no second pet or consumable economy is needed for this first
increment. PR #16 was merged after PR #15; issue #9 was closed on 2026-11-08.

- D1: Persist lifetime earned stars with the wallet, independent of spending.
  Migrate existing wallets from the balance plus owned item prices; items were
  bought once and could not be sold. Reset clears progress with the wallet.
- D2: One level per five earned stars, starting at level 1. Level 2 unlocks a
  replayable dance; show level and progress towards the next level in the shop.
  Respect reduced motion and localize every visible string in four languages.
- D3: Adapt the requested six-stage issue workflow to GitHub and this project's
  existing pipeline and versioning in `AGENTS.md`.
- Q1: Real-device visual and accessibility checks remain open for the owner.

| Work | Owner | Status |
| --- | --- | --- |
| Challenge level and wallet design | Review agent | done |
| Wallet level calculations and persistence | Domain agent | done |
| Shop level display, dance and localizations | UI agent | done |
| Integrate tests, docs and independent review | Coordinator | done |
| Adapt issue workflow in `AGENTS.md` | Coordinator | done |
| Run full gate, commit, push and verify checks | Coordinator | done, PR #16 merged |

Checks: prove progress survives purchases, reload and failed-load merging;
verify reset, boundaries, translations, layout and reduced motion. Stop before
commit if any gate fails. Rollback requires preserving the newer wallet schema;
an older app will refuse to overwrite it rather than lose earned progress.

## Husky concept and child issue (2026-11-06)

Verdict: propose a friendly husky as a future level-based unlock, with two
concept sheets and ten possible names. These are design references, not a
commitment to a level, price, final name, or implementation of a second pet.

| Work | Owner | Status |
| --- | --- | --- |
| Create visual concepts in Mia's style | Coordinator | done |
| Save concepts, name ideas and design assumptions in the repo | Coordinator | done, `5763a7e` |
| Create assigned GitHub child issue under #9 with the designs | Coordinator | done, #17 |
| Verify, commit and push project workflow and design documentation | Coordinator | done; image URLs returned HTTP 200 |

Verify the linked images render in the issue, and leave the parent open.
Rollback by reverting the documentation and images; no app behavior changes.

## Release settings persistence regression (2026-11-06)

Verdict: update `shared_preferences_android` to the upstream-fixed 2.5.4 and
check the minified release APK for the JNI symbols used by preferences. The
published 0.9.1 APK has an obfuscated method descriptor; this explains a
release-only save failure, but the owner's device retest remains open.

| Work | Owner | Status |
| --- | --- | --- |
| Diagnose the published APK and upstream issue | Two independent reviewers | done |
| Update plugin and add release-DEX regression gate | Settings agent | done and independently reviewed |
| Integrate, run full gate, commit and verify remote checks | Coordinator | done, `abea6bd` |

The checker must fail against the old APK and pass against the fixed release
APK. Stop on a failed gate. Rollback by reverting the plugin and verifier;
that restores the known broken release behavior and is not recommended.
