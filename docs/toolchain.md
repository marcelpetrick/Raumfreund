# Toolchain

The pinned Flutter stable release was checked against the official release
manifest on **2026-12-22**. Updates arrive as reviewed, green commits (weekly
proposals come from [`dependabot.yml`](../.github/dependabot.yml)).

## Versions

| Component | Version | Pinned in | Source |
| --- | --- | --- | --- |
| Flutter (stable) | 3.50.4 (released 2026-12-21, framework fd84ba6) | `.flutter-version` | [releases_linux.json](https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json), [archive](https://docs.flutter.dev/install/archive) |
| Dart | 3.14.4 (bundled with Flutter 3.50.4) | `pubspec.yaml` `environment.sdk` | same |
| Android Gradle Plugin | 9.3.3 | `android/settings.gradle.kts` | Flutter 3.50.4 template line 9.3, latest patch |
| Kotlin Gradle Plugin | 2.4.21 | `android/settings.gradle.kts` | Flutter 3.50.4 app template line 2.4, newest patch release |
| Gradle | 9.9.4 | wrapper properties, distribution checksum and regenerated wrapper JAR/scripts | newest 9.x release; AGP 9.3.3 needs Gradle 9.5 or newer (template: 9.5.0) |
| JDK (build) | Temurin 21.0.13.1+2 (`setup-java` needs its exact Adoptium SemVer `21.0.13+100000002.0.LTS`) | `.github/actions/setup`, pinned Docker digest | AGP 9 requires JDK 17+; 21 is the current LTS supported by Gradle 9.9 |
| Node.js (tooling) | 24.x; CI 24.24.0 | `tool/node/package.json`, `.github/actions/setup` | npm lint tools support the active Node 24 LTS line |
| Java/Kotlin bytecode target | 17 | `android/app/build.gradle.kts` | Flutter template default |
| compileSdk | 36 | Flutter default (`flutter.compileSdkVersion`) | Flutter 3.50.4 `FlutterExtension.kt` |
| targetSdk | 36 (Android 16) | Flutter default | meets Play requirement "new apps and updates must target API 36 from 2026-08-31" ([target-sdk](https://developer.android.com/google/play/requirements/target-sdk)) |
| minSdk | 24 (Android 7.0) | Flutter default | Flutter 3.50.4 minimum supported Android version |
| NDK | 28.2.13676358 | Flutter default | Flutter 3.50.4 `FlutterExtension.kt` |
| CMake (Android SDK) | 3.22.1 | `docker/Dockerfile` | pinned CMake for the JNI build, used for the native `libdartjni.so` of the `jni` package (via `shared_preferences_android` 2.5); outside the image, Gradle installs it on demand where it is missing |
| ABIs | arm64-v8a, armeabi-v7a, x86_64 | Flutter release defaults | Flutter Android release builds |

AGP, Kotlin and Gradle follow the release lines of the template that
Flutter 3.50.4 generates, because that is the combination the Flutter team
tests; a newer minor or major release of AGP or Kotlin is not adopted ahead of
Flutter. Bug-fix releases within the template's line are adopted once the full
pipeline is green: Kotlin 2.4.21 is a patch release of the template's 2.4.20.
`android/gradle.properties` deviates from the template in one point: it sets
`android.builtInKotlin` and `android.newDsl` to `true` instead of `false`,
because the opt-outs are deprecated and AGP 10 removes them. The lines must
stay, because `flutter build` adds a missing flag again as `false`.
The Gradle build cache and parallel projects stay off as in the template.
Flutter's own compile task cannot use the cache, a gain has not been measured,
and a release build would take compiled classes from earlier builds.
Gradle follows the newest release of the major version the pinned AGP
supports (9.x for AGP 9.3.3), again only after a green pipeline.
For this reason the proposals for AGP 9.5.3 and Kotlin 2.5.0 (pull
requests #25 and #26) wait for a stable Flutter release that uses these lines.
AGP 9.5.3 also fails the Android lint of the `shared_preferences_android` plugin.

ktlint stays at 1.8.0: the native binary of 2.0.0 crashed while linting this
code, and its JVM build needs Java 26, while the build uses the LTS release 21.

The Kotlin Gradle plugin also adds `kotlin-stdlib` of its own version to the
app, so a Kotlin update changes a shipped library. The privacy step therefore
fails until the Android rows of `docs/third-party-licenses.md` name the new
`kotlin-stdlib` version; update the inventory in the same commit.

The SPDX validator `spdx-tools` 0.8.5 and the CycloneDX validator
`cyclonedx-python-lib[json-validation]` 11.14.0 are part of the hash-locked
Python tools (`tool/requirements-dev.txt`). The SBOM generator itself needs only
the system Python 3.11 or newer.

The Gradle distribution has a pinned SHA-256 and CI validates the committed
wrapper before executing it. Android release verification uses exactly
build-tools 36.0.0 instead of whichever SDK directory sorts newest.

The Docker base images and downloaded Android command-line-tools are fixed by
digests/checksums. Ubuntu packages installed inside the already digest-pinned
base remain repository-resolved security packages; pinning their versions would
block patched rebuilds.

The image contains every Android SDK package the build needs, in fixed
versions: platforms 35 (for the `jni` package) and 36, each at revision 2,
build-tools 36.0.0, platform-tools 37.0.4 (from its versioned archive with a
checksum), the NDK and CMake. `android.builder.sdkDownload=false` keeps Gradle
from adding packages in whatever version is current, so a missing package
fails the image build. A new platform revision fails it too: check it, then
change the expected revision in `docker/Dockerfile`.

## Published image

The Docker workflow builds and checks the image, then waits until the CI
workflow has succeeded for the same commit (`tool/wait_for_ci.sh`). If CI fails
or is missing, nothing is published. The build therefore skips the Dart gates,
which CI runs (`DART_GATES=skip`). The wait also holds for a version tag, whose
commit is on `main`; its image does not depend on the signed release.

The workflow then pushes the version and commit tags, attests their
digest and only after that moves `latest`. `latest` is the newest verified build of
`main`: a re-run for an older commit leaves it alone, and a version tag never
moves it, because a tag on an older commit would turn it back. Use the version
tag to get a certain release. A version tag must match `pubspec.yaml` and
`CHANGELOG.md` before its image is built.

Only the `toolchain` stage is kept in the build cache. Every commit changes the
version in `pubspec.yaml` and so invalidates all later layers.

## Proposals for the Python tools

`tool/requirements-dev.txt` is locked with `uv pip compile`, so Dependabot uses
its `uv` ecosystem for `/tool`. Accept a proposal only if it changes
`requirements-dev.in` and `requirements-dev.txt` together and keeps the hashes
and the `--universal` option in the header. Otherwise change the `.in` file and
run the command from [`tool/README.md`](../tool/README.md#python-tooling).

## Why a project-local Flutter SDK

`tool/flutter.sh` downloads the official release archive of the pinned version
into `.toolchain/flutter` (git-ignored) and runs it. A globally installed
Flutter is neither used nor modified, so every checkout, CI job and the Docker
build use the identical SDK. In Docker/CI the SDK can be provided via
`RAUMFREUND_FLUTTER_ROOT` if it has exactly the pinned version.

## Lint profile

`analysis_options.yaml` = `flutter_lints` 6.0.0 + strict language modes
(`strict-casts`, `strict-inference`, `strict-raw-types`) + a curated list of
stricter rules (API docs, trailing commas, futures handling, no dynamic calls,
no empty catches …). Style rules that contradict each other (e.g.
`always_specify_types` vs. `omit_local_variable_types`) are intentionally not
combined. `flutter analyze --fatal-infos --fatal-warnings` must report nothing.

## Fresh checkout (Linux)

```sh
git clone https://github.com/marcelpetrick/Raumfreund.git
cd Raumfreund
./localPipeline.sh            # installs the pinned SDK on first run
```

Requirements and host support are listed in `docs/building.md`. The Docker
image can build without a host Android SDK.
