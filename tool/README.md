<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# tool/ – development scripts and pinned tooling

All scripts run from any working directory, are documented in their header
comment (purpose, usage, exit codes) and pass ShellCheck and `shfmt -d`.
Downloaded tools live in `.toolchain/` and `tool/node/node_modules/` (both
git-ignored); nothing is installed globally, apart from the usual caches in
your home directory, such as those of Gradle, Maven, pub, npm and uv. Supported
platform for downloads: **Linux x86_64** only.

## Scripts

| Script | Purpose | Exit codes |
| --- | --- | --- |
| `flutter.sh` | Runs the Flutter SDK pinned in `.flutter-version` (downloaded to `.toolchain/flutter`; `RAUMFREUND_FLUTTER_ROOT` reuses an existing SDK of exactly that version). `--ensure` only installs and prints the SDK path. | exit code of `flutter`; 2 on version mismatch or download error |
| `install_tools.sh` | Installs the pinned lint/security tools (table below) into `.toolchain/bin`, the Python venv into `.toolchain/venv` and markdownlint-cli into `tool/node/node_modules`. Idempotent; prints a version table. `--check` only verifies. | 0 ok; 1 `--check` found a missing/wrong version; 2 usage, platform, download or checksum error |
| `check_function_length.sh` | Enforces max. 100 physical lines per function (`--max N` to override) with both parser-based checkers over `lib/`, `test/`, `integration_test/`, `tool/`, `android/app/src/` and every `*.sh`. | 0 ok; 1 violations; 2 usage, setup or parse error |
| `check_secrets.sh` | Scans Git history and the source worktree with gitleaks without copying ignored SDK/build caches. | gitleaks status; 2 if the pinned tool is absent |
| `bump_version.sh` | Bumps the version and build number in `pubspec.yaml` and adds the changelog line. Usage: `bump_version.sh <patch\|minor\|major> "<changelog text>"`; `--current` prints the version. | 0 ok; 2 usage error or unparsable version |
| `generate_coverage_imports.sh` | Writes the git-ignored `test/coverage_imports_test.dart`, which imports every hand-written library below `lib/`, so untested files count in the coverage. Pipeline steps `analyze` and `test`. | 0 ok; 1 write error |
| `coverage_gate.sh` | Fails when line or branch coverage of an LCOV report is below its minimum; lists the files below it. `--include REGEX` selects sources, `--sources DIR` requires every Dart file below a directory to appear. Pipeline steps `coverage`, `python`, `tooltests` and `native`. | 0 both met; 1 a threshold missed or no data; 2 usage or missing file |
| `jacoco_to_lcov.sh` | Converts the JaCoCo XML report of the Kotlin JVM tests to LCOV for `coverage_gate.sh`. Usage: `jacoco_to_lcov.sh <report.xml> <source-root>`. Pipeline step `native`. | 0 converted; 1 no source lines; 2 usage or missing file |
| `kotlin_lint.sh` | Runs pinned ktlint and detekt over the Android Kotlin sources. | 0 clean; 1 findings; 2 usage; 3 a tool is absent |
| `check_privacy.sh` | Privacy gate: release APK permissions against an allowlist (`aapt2 dump badging`), forbidden audio-persisting/network APIs in Kotlin and Dart, network/analytics dependencies in `pubspec.yaml`. `--source-only`, `--apk-only`, `--apk FILE`. Pipeline step `privacy`. | 0 ok; 1 violation; 2 usage/missing APK or aapt2 |
| `license_inventory/check_license_inventory.py` | Checks that `docs/third-party-licenses.md` lists every package of `pubspec.lock` with the locked version, no stale package, and the Flutter version of `.flutter-version`; with `--sdk-dependencies FILE` also the Android table against a release build's AGP report. `--root DIR`. Pipeline steps `licenses` and `privacy`. | 0 consistent; 1 mismatches; 2 usage or missing input |
| `build_sbom.sh` | Writes the SPDX 2.3 SBOM of the last release build and, beside it, `NAME.cdx.json` (CycloneDX 1.6), and validates both with the official validators; both files appear or neither. `--output NAME.spdx.json`, `--artifact FILE` (repeatable: APK, AAB), `--check` only checks the tools. Used by the pipeline step `sbom`, `release_debug.sh` and the Release workflow. | 0 valid; 1 contradictory inputs or invalid SBOM; 2 usage, missing input or tool |
| `license_inventory/validate_cyclonedx.py` | Checks a CycloneDX 1.6 JSON file with the strict validator of `cyclonedx-python-lib` (needs the project venv). `validate_cyclonedx.py FILE`, `--check` only checks the validator. | 0 valid; 1 invalid; 2 usage, unreadable file or missing library |
| `license_inventory/generate_sbom.py` | The generator behind `build_sbom.sh`: versions from the build, licences from `docs/third-party-licenses.md`; every difference or gap is an error, also an unknown asset or font in `pubspec.yaml`. `--cyclonedx FILE` also writes CycloneDX (`license_inventory/cyclonedx_document.py`). Standard library only. | 0 written; 1 incomplete or contradictory inputs; 2 usage or unreadable input |
| `license_inventory/check_jni_symbols.py` | Checks a release APK retains the classes and JNI method descriptors used by the preferences plugin; takes APK and pinned `dexdump` paths. Pipeline step `privacy`. | 0 present; 1 missing symbols; 2 invalid APK or tool failure |
| `demo/demo_main.dart` | Demo entry point for screen recordings: the real app with scripted noise levels (no microphone, no sound, wallet in RAM, pre-filled 10-minute timeline). Never released; build with `tool/flutter.sh build apk --debug -t tool/demo/demo_main.dart`. | – |
| `demo/record_demo.sh` | Drives the demo build on a booted emulator through the video storyboard while `screenrecord` captures it; writes `take.mp4` and `events.log`. Usage: `tool/demo/record_demo.sh <output-dir>`. | 0 recorded; 1 a label was not found, or recording/pull failed; 2 usage |
| `demo/cut_demo_video.py` | Cuts the two 4:5 social-media candidates (1080x1350, 30 fps, at most 29.9 s) from a take, using offsets from its scene marks. Usage: `cut_demo_video.py <take.mp4> <events.log> <output-dir>`. | 0 written; 1 ffmpeg/ImageMagick failed; 2 usage or missing input |
| `build_alarm_sound.sh` | Rebuilds the alarm sound from its two CC0 recordings (whistle and hush), whose checksums it verifies. Only needed to change the sound; needs `ffmpeg`. | 0 built; 1 wrong source or ffmpeg failure; 2 usage |
| `build_apk.sh` | Builds named release-mode APK/AAB artifacts, checksums and version metadata in `dist/`; local builds without a production keystore are debug-signed and named `-debugsigned`. The embedded commit (`HEAD` or `--commit`) gets `-dirty` when the checkout has uncommitted or untracked changes. | 0 success; 1 build failure; 2 usage |
| `render_screenshots.sh` | Renders the README screenshots of every monitor state (ready, green, yellow, red, Mia hiding, sleeping, waking up, error) with an overview, and a language row (Settings language choice, monitor in English, Croatian and Chinese), and the winter edition (`winter.png`), from the real widgets with the pinned SDK fonts plus Noto Sans CJK (`RAUMFREUND_CJK_FONT`), no emulator (`screenshots/screenshots_test.dart`). Optional output directory, default `docs/screenshots`. | exit code of `flutter test` |
| `release_debug.sh` | One-command public debug APK release: preconditions (a failed git query stops it), the `CHANGELOG.md` entries since the previous debug release (missing entry stops it before the build), local build with this machine's debug keystore (CI keystores differ per run and could not update installs), verification including the single signer against the fingerprint pinned in `config/debug-release-certificate.sha256`, validated SBOMs, notes, tag and `gh release create --latest --repo <origin>`; a failed push or release inspects `origin` and deletes a tag only when no release uses it; `--dry-run` skips tag/push/publish. | 0 success; 1 precondition/build/verification/publication failure; 2 usage/tool missing |
| `write_signing_config.sh` | Materializes/removes ignored Android signing files from CI secrets; refuses a key whose certificate is not the one pinned in `config/upload-certificate.sha256`. | 0 success; 1 missing/invalid secret or pin, other certificate; 2 usage |
| `verify_upload_signature.sh` | Checks that a production APK has exactly one signer, the pinned upload certificate. | 0 pinned certificate; 1 other signature or no valid pin; 2 usage/apksigner missing |
| `check_release_version.sh` | Checks tag, pubspec, changelog and monotonic build consistency; only `vX.Y.Z` tags, prerelease tags are rejected. | 0 valid; 1 inconsistent; 2 usage |
| `write_release_notes.sh` | Renders concise notes for a verified artifact directory. | 0 success; 1 missing artifacts; 2 usage |
| `publish_release.sh` | Creates one GitHub Release from verified notes and artifacts; only `vX.Y.Z` tags, prerelease tags (`vX.Y.Z-rc.1`) are rejected before `gh` runs. | `gh` status; 1 missing files; 2 usage/invalid tag/tool missing |
| `wait_for_ci.sh` | Waits until the CI workflow has succeeded on `main` for one commit: `wait_for_ci.sh <full commit SHA>`. Asks GitHub every 30 s for at most 60 minutes; needs `gh` with `GH_TOKEN`. Used by the Docker workflow before it publishes. | 0 CI succeeded; 1 CI failed, is missing, took too long or cannot be read; 2 usage |
| `publish_image.sh` | Pushes the verified Docker image, three attempts per request. `versioned <image>` pushes every tag except `latest` and prints the digest to attest; `latest <image> <commit>` then moves `latest` if the commit is still the head of `main`. Tags come from standard input. Used by the Docker workflow. | 0 published, or `latest` left alone on purpose; 1 request failed or digest unknown; 2 usage or unusable tags |
| `docker_check.sh` | Builds/starts the APK server and verifies health, version, download, checksum and APK structure. `--skip-dart-gates` leaves the Dart gates out of the image build; the pipeline step `docker` passes it after they passed in the same run. | 0 success; 1 failed check; 2 usage/Docker missing |

Typical first run:

```sh
tool/flutter.sh --ensure
tool/install_tools.sh
tool/check_function_length.sh
```

`lib/android_sdk.sh` is a sourced helper (not executable) that requires pinned
Android build-tools 36.0.0; `release_debug.sh`, `check_privacy.sh` and
`verify_upload_signature.sh` share it. `lib/certificate_pin.sh` reads the pinned
fingerprints in `config/` for the debug and the production signature checks.
`lib/release_tag.sh` holds the release-tag policy (`vX.Y.Z` only) shared by
`check_release_version.sh` and `publish_release.sh`. `lib/build_provenance.sh`
appends `-dirty` to a build commit for `build_apk.sh`, `build_sbom.sh` and
`docker_check.sh`.
The tests in `tests/` use fake `git`, `gh`, `flutter`, `curl` and SDK commands
or temporary repositories; they never publish, push, download or install. The
pipeline runs them side by side, so a test may write only to a temporary folder
of its own.

## Pinned binary tools

`install_tools.sh` downloads each artifact, verifies its SHA-256 and refuses
to install on mismatch. The pinned sums were taken from the sources listed
here and cross-checked against the downloaded files.

| Tool | Version | Artifact | Checksum source |
| --- | --- | --- | --- |
| uv | 0.14.0 | GitHub release `astral-sh/uv` `uv-x86_64-unknown-linux-gnu.tar.gz` | GitHub release asset digest |
| ShellCheck | 0.12.0 | GitHub release `koalaman/shellcheck` `shellcheck-v0.12.0.linux.x86_64.tar.gz` | GitHub release asset digest |
| shfmt | 3.15.0 | GitHub release `mvdan/sh` `shfmt_v3.15.0_linux_amd64` | GitHub release asset digest (the project publishes no sums file) |
| actionlint | 1.7.12 | GitHub release `rhysd/actionlint` `actionlint_1.7.12_linux_amd64.tar.gz` | `actionlint_1.7.12_checksums.txt` (matches asset digest) |
| gitleaks | 8.30.1 | GitHub release `gitleaks/gitleaks` `gitleaks_8.30.1_linux_x64.tar.gz` | `gitleaks_8.30.1_checksums.txt` (matches asset digest) |
| osv-scanner | 2.8.1 | GitHub release `google/osv-scanner` `osv-scanner_linux_amd64` | `osv-scanner_SHA256SUMS` (matches asset digest) |
| ktlint | 1.8.0 | GitHub release `ktlint/ktlint` `ktlint` (self-executing jar) | GitHub release asset digest |
| detekt-cli | 1.23.8 | Maven Central `io.gitlab.arturbosch.detekt:detekt-cli:1.23.8:all` | Maven Central `.sha256` file |

detekt is taken from Maven Central because its GitHub release (published
before GitHub computed asset digests) has no checksum, and that jar differs
byte-wise from the Maven Central one. `.toolchain/bin/detekt` is a generated
wrapper (`java -jar …`). ktlint and detekt need `java` on `PATH`.

To update a tool: change version, URL and SHA-256 in the `tools` array of
`install_tools.sh`, taking the sum from the project's published checksum file
(`gh api repos/<owner>/<repo>/releases/tags/<tag>` also lists asset digests).

## Python tooling

- `requirements-dev.in` – direct tools at exact versions: ruff, mypy, pytest,
  pytest-cov, yamllint, tree-sitter, tree-sitter-kotlin, tree-sitter-bash,
  spdx-tools (the official SPDX validator), cyclonedx-python-lib with the
  `json-validation` extra (the official CycloneDX validator).
- `requirements-dev.txt` – generated, hash-locked closure; installed with
  `uv pip sync --require-hashes`. Regenerate after editing the `.in` file:

  ```sh
  uv pip compile --python-version 3.13 --generate-hashes --universal \
    tool/requirements-dev.in -o tool/requirements-dev.txt
  ```

- `pyproject.toml` – ruff (curated rule set), mypy `--strict` and pytest
  configuration (combined coverage floor 99 %; `localPipeline.sh` gates lines
  and branches separately with `coverage_gate.sh`).

```sh
.toolchain/venv/bin/ruff check tool
.toolchain/venv/bin/ruff format --check tool
.toolchain/venv/bin/mypy --config-file tool/pyproject.toml tool/function_length tool/demo tool/license_inventory
.toolchain/venv/bin/pytest -c tool/pyproject.toml
```

## Node tooling

`node/package.json` and `node/package-lock.json` pin markdownlint-cli 0.50.1
(lock file carries integrity hashes; requires Node.js 24). Configuration:
`/config/markdownlint.jsonc` and `/config/markdownlintignore`
(passed explicitly by the `docs` step of `localPipeline.sh`).

```sh
tool/node/node_modules/.bin/markdownlint --config config/markdownlint.jsonc \
  --ignore-path config/markdownlintignore "**/*.md" ".github/**/*.md"
.toolchain/venv/bin/yamllint --strict -c config/yamllint.yaml .
```

## Function-length checkers (`function_length/`)

Both checkers count **physical lines** from the first line of the signature
(annotations, decorators and doc comments before it are not counted) to the
closing brace inclusive, so blank lines and comments count. Nested functions
are reported on their own and also count towards the enclosing function.
Output format: `path:line: <name> has N lines (max M)`; exit codes 0 = ok,
1 = violations, 2 = usage, missing path or parse error. Both are parser-based;
no regular expressions decide what a function is.

| Checker | Languages | Parser | Measured constructs |
| --- | --- | --- | --- |
| `function_length/dart/` (`dart run bin/check.dart --max 100 <paths…>`) | Dart | `package:analyzer` 14.8.0 AST | functions, methods, constructors (incl. factory and primary constructor bodies), getters, setters, local functions, closures (e.g. in widget `build`) |
| `function_length/fnlen.py` (`fnlen.py --max 100 <paths…>`) | Kotlin, Bash, Python | tree-sitter-kotlin 1.1.0, tree-sitter-bash 0.25.1, stdlib `ast` | Kotlin: `fun` (incl. local), lambdas, anonymous functions, `init` blocks, secondary constructors, property accessors; Bash: function definitions; Python: `def`/`async def`, lambdas |

Excluded: `*.g.dart`, `*.freezed.dart`, `lib/l10n/generated/**` and the
directories `.dart_tool`, `.toolchain`, `build`, `node_modules` (plus
`.git`, `.gradle`, `.venv` and Python caches for `fnlen.py`). Python bodies
end on their last statement because Python has no closing brace.

Tests generate their 99/100/101-line and nested fixtures at runtime so that
the repository's own check never sees intentionally oversized functions:

```sh
dart="$(tool/flutter.sh --ensure)/bin/dart"
(cd tool/function_length/dart && "${dart}" pub get --enforce-lockfile && "${dart}" test)
.toolchain/venv/bin/pytest -c tool/pyproject.toml
```

Known limitation: the tree-sitter Kotlin grammar rejects some valid Kotlin,
e.g. class bodies with members on a single line (`class A { fun f() {} }`).
Such files make `fnlen.py` exit with 2 (parse error) instead of passing
silently; format the code across lines (ktlint does this) to resolve it.
