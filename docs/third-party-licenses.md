<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Third-party licenses

This is the inventory of third-party software in Raumfreund
(Flutter `3.50.4`, Dart `3.14.4`). Raumfreund itself is GPL-3.0-only. All
listed licenses are permissive (BSD-3-Clause, Apache-2.0, MIT for the
`yaml` package, CC-BY-4.0 for the Material Icons font, CC0 1.0 for the two
alarm-sound recordings) and compatible with
distribution under GPLv3 (see [GPL compatibility](#gpl-compatibility)).

How it was determined (so it can be reproduced and re-checked):

- Dart packages and versions come from `pubspec.lock`; main versus dev
  membership from `flutter pub deps --style=compact`.
- Dart licenses were read from the `LICENSE` files in the pub cache
  (`~/.pub-cache/hosted/pub.dev/<package>-<version>/`) and classified by their
  text (BSD-3-Clause: "Redistribution and use ... Neither the name of ...";
  Apache-2.0: "Apache License, Version 2.0"). SDK packages use the Flutter
  SDK `LICENSE` (BSD-3-Clause).
- Android libraries come from the `sdkDependencies.txt` that the Android
  Gradle Plugin generates for the release variant
  (`build/app/outputs/sdk-dependencies/release/`) and from the APK's
  `META-INF/*.version` files. Their licenses (Apache-2.0 for AndroidX, Kotlin,
  kotlinx.coroutines, kotlinx.serialization, Okio, JetBrains annotations,
  Guava `listenablefuture`, ReLinker, JSpecify; BSD-3-Clause for the Flutter
  embedding) are the publicly documented licenses of those artifacts and were
  **not** re-verified from the POM/jar files in this pass.
- The inventory must be regenerated whenever `pubspec.lock`, the Flutter pin
  or an Android dependency changes; the pipeline step `licenses` fails when
  the Dart tables or the Flutter version drift from the lockfile and pin, and
  the `privacy` step fails when the Android table drifts from the release
  build's `sdkDependencies.txt`.

The licence cells of shipped components are SPDX licence expressions:
`tool/build_sbom.sh` copies them into the
[SBOMs](releasing.md#software-bill-of-materials) of every build and fails when
one is missing or invalid. The pipeline step `sbom` also fails when the
runtime packages below differ from the resolved ones.

## What ships in the release APK

Only `dependencies` (and their transitive closure) are part of the app; the
`dev_dependencies` closure is used for tests and analysis only.

### Flutter engine and framework

| Component | Version | License | Source |
| --- | --- | --- | --- |
| Flutter framework (`flutter`, `flutter_localizations`, `sky_engine`) | 3.50.4 | BSD-3-Clause | [flutter/flutter](https://github.com/flutter/flutter), `LICENSE` of the SDK |
| Flutter engine (`libflutter.so`, per ABI) | `9cd60c2018612c4602571f959abc20236181c996` | BSD-3-Clause AND LicenseRef-Flutter-Engine-Notices | [flutter/flutter `engine/`](https://github.com/flutter/flutter/tree/3.50.4/engine) |
| Dart runtime (inside `libflutter.so` / `libapp.so`) | 3.14.4 | BSD-3-Clause | [dart-lang/sdk](https://github.com/dart-lang/sdk) |
| Material Icons font (`MaterialIcons-Regular.otf`) | 3.50.4 | CC-BY-4.0 | bundled with the Flutter SDK, licence file `bin/cache/artifacts/material_fonts/MaterialIcons_LICENSE.txt` |
| Fragment shaders (`ink_sparkle.frag`, `stretch_effect.frag`) | 3.50.4 | BSD-3-Clause | bundled with the Flutter SDK |

The engine statically bundles further third-party code (Skia, ICU, FreeType,
HarfBuzz, libpng, libjpeg-turbo, libwebp, zlib, BoringSSL, Impeller
dependencies and others) under their own licenses (BSD-style, MIT, ICU,
FreeType License, Apache-2.0 and similar). Flutter collects these notices
itself in the APK asset `assets/flutter_assets/NOTICES.Z`
(about 1.3 MB of text in the inspected build). The licence expressions name
them as `LicenseRef-Flutter-Engine-Notices`.

The inspected release APK is a locally built, debug-signed artifact. The
Material Icons font license text is not part of `NOTICES.Z`; the app adds it
itself (see below).

### Dart packages (main, ships)

Direct dependencies (`pubspec.yaml`):

| Package | Version | License | Source | In Android build |
| --- | --- | --- | --- | --- |
| `ffi` | 2.2.0 | BSD-3-Clause | [pub.dev/packages/ffi](https://pub.dev/packages/ffi/versions/2.2.0) | compiled |
| `flutter` | 0.0.0 | BSD-3-Clause | Flutter SDK (`sdk: flutter`) | compiled |
| `flutter_localizations` | 0.0.0 | BSD-3-Clause | Flutter SDK (`sdk: flutter`) | compiled |
| `intl` | 0.20.3 | BSD-3-Clause | [pub.dev/packages/intl](https://pub.dev/packages/intl/versions/0.20.3) | compiled |
| `material_ui` | 1.14.0 | BSD-3-Clause | [pub.dev/packages/material_ui](https://pub.dev/packages/material_ui/versions/1.14.0) | compiled |
| `shared_preferences` | 2.5.6 | BSD-3-Clause | [pub.dev/packages/shared_preferences](https://pub.dev/packages/shared_preferences/versions/2.5.6) | compiled |

Transitive main dependencies. "compiled" means the package is part of the
Dart code path used on Android (inferred from the import graph and the
Android federated plugin, not from decompiling `libapp.so`); "graph only"
means pub resolves it because `shared_preferences` or `flutter` lists
platform implementations for other platforms (iOS, Linux, Windows, Web), but
it is not used by an Android build. They are listed anyway because Flutter
still includes their notices in `NOTICES.Z` and the conservative reading is
to treat them as part of the distribution. "graph only (build hook)" marks
packages that only the build hook of `objective_c` (the iOS/macOS
implementation of `shared_preferences`) uses while Flutter assembles the
build; they are not compiled into the app.

Since `shared_preferences_android` 2.5.0 the plugin talks to Android through
`jni` (Pigeon JNI). `jni` builds the native library `libdartjni.so` for every
ABI from its own C sources (BSD-3-Clause) and the JNI header of the Android
Open Source Project it bundles (`third_party/jni.h`, Apache-2.0).

| Package | Version | License | Source | In Android build |
| --- | --- | --- | --- | --- |
| `args` | 2.7.0 | BSD-3-Clause | [pub.dev/packages/args](https://pub.dev/packages/args/versions/2.7.0) | graph only |
| `characters` | 1.4.1 | BSD-3-Clause | [pub.dev/packages/characters](https://pub.dev/packages/characters/versions/1.4.1) | compiled |
| `cli_util` | 0.6.2 | BSD-3-Clause | [pub.dev/packages/cli_util](https://pub.dev/packages/cli_util/versions/0.6.2) | graph only (build hook) |
| `clock` | 1.1.3 | Apache-2.0 | [pub.dev/packages/clock](https://pub.dev/packages/clock/versions/1.1.3) | compiled |
| `code_assets` | 2.2.0 | BSD-3-Clause | [pub.dev/packages/code_assets](https://pub.dev/packages/code_assets/versions/2.2.0) | graph only (build hook) |
| `collection` | 1.19.1 | BSD-3-Clause | [pub.dev/packages/collection](https://pub.dev/packages/collection/versions/1.19.1) | compiled |
| `crypto` | 3.0.8 | BSD-3-Clause | [pub.dev/packages/crypto](https://pub.dev/packages/crypto/versions/3.0.8) | graph only (build hook) |
| `cupertino_ui` | 1.1.8 | BSD-3-Clause | [pub.dev/packages/cupertino_ui](https://pub.dev/packages/cupertino_ui/versions/1.1.8) | compiled |
| `file` | 7.0.1 | BSD-3-Clause | [pub.dev/packages/file](https://pub.dev/packages/file/versions/7.0.1) | graph only |
| `flutter_web_plugins` | 0.0.0 | BSD-3-Clause | Flutter SDK (`sdk: flutter`) | graph only |
| `hooks` | 2.2.0 | BSD-3-Clause | [pub.dev/packages/hooks](https://pub.dev/packages/hooks/versions/2.2.0) | graph only (build hook) |
| `jni` | 1.3.0 | BSD-3-Clause AND Apache-2.0 | [pub.dev/packages/jni](https://pub.dev/packages/jni/versions/1.3.0) | compiled |
| `listen` | 1.0.1 | BSD-3-Clause | [pub.dev/packages/listen](https://pub.dev/packages/listen/versions/1.0.1) | compiled |
| `jni_util` | 1.0.1 | BSD-3-Clause | [pub.dev/packages/jni_util](https://pub.dev/packages/jni_util/versions/1.0.1) | compiled |
| `logging` | 1.3.0 | BSD-3-Clause | [pub.dev/packages/logging](https://pub.dev/packages/logging/versions/1.3.0) | graph only (build hook) |
| `material_color_utilities` | 0.13.0 | Apache-2.0 | [pub.dev/packages/material_color_utilities](https://pub.dev/packages/material_color_utilities/versions/0.13.0) | compiled |
| `meta` | 1.19.0 | BSD-3-Clause | [pub.dev/packages/meta](https://pub.dev/packages/meta/versions/1.19.0) | compiled |
| `objective_c` | 9.6.4 | BSD-3-Clause | [pub.dev/packages/objective_c](https://pub.dev/packages/objective_c/versions/9.6.4) | graph only |
| `package_config` | 3.0.0 | BSD-3-Clause | [pub.dev/packages/package_config](https://pub.dev/packages/package_config/versions/3.0.0) | graph only |
| `path` | 1.9.1 | BSD-3-Clause | [pub.dev/packages/path](https://pub.dev/packages/path/versions/1.9.1) | compiled |
| `path_provider_linux` | 2.2.3 | BSD-3-Clause | [pub.dev/packages/path_provider_linux](https://pub.dev/packages/path_provider_linux/versions/2.2.3) | graph only |
| `path_provider_platform_interface` | 2.1.3 | BSD-3-Clause | [pub.dev/packages/path_provider_platform_interface](https://pub.dev/packages/path_provider_platform_interface/versions/2.1.3) | graph only |
| `path_provider_windows` | 2.3.1 | BSD-3-Clause | [pub.dev/packages/path_provider_windows](https://pub.dev/packages/path_provider_windows/versions/2.3.1) | graph only |
| `platform` | 3.2.0 | BSD-3-Clause | [pub.dev/packages/platform](https://pub.dev/packages/platform/versions/3.2.0) | graph only |
| `plugin_platform_interface` | 2.1.8 | BSD-3-Clause | [pub.dev/packages/plugin_platform_interface](https://pub.dev/packages/plugin_platform_interface/versions/2.1.8) | compiled |
| `pub_semver` | 2.2.1 | BSD-3-Clause | [pub.dev/packages/pub_semver](https://pub.dev/packages/pub_semver/versions/2.2.1) | graph only (build hook) |
| `record_use` | 1.1.1 | BSD-3-Clause | [pub.dev/packages/record_use](https://pub.dev/packages/record_use/versions/1.1.1) | graph only (build hook) |
| `shared_preferences_android` | 2.5.5 | BSD-3-Clause | [pub.dev/packages/shared_preferences_android](https://pub.dev/packages/shared_preferences_android/versions/2.5.5) | compiled |
| `shared_preferences_foundation` | 2.6.2 | BSD-3-Clause | [pub.dev/packages/shared_preferences_foundation](https://pub.dev/packages/shared_preferences_foundation/versions/2.6.2) | graph only |
| `shared_preferences_linux` | 2.4.1 | BSD-3-Clause | [pub.dev/packages/shared_preferences_linux](https://pub.dev/packages/shared_preferences_linux/versions/2.4.1) | graph only |
| `shared_preferences_platform_interface` | 2.4.2 | BSD-3-Clause | [pub.dev/packages/shared_preferences_platform_interface](https://pub.dev/packages/shared_preferences_platform_interface/versions/2.4.2) | compiled |
| `shared_preferences_web` | 2.4.3 | BSD-3-Clause | [pub.dev/packages/shared_preferences_web](https://pub.dev/packages/shared_preferences_web/versions/2.4.3) | graph only |
| `shared_preferences_windows` | 2.4.1 | BSD-3-Clause | [pub.dev/packages/shared_preferences_windows](https://pub.dev/packages/shared_preferences_windows/versions/2.4.1) | graph only |
| `sky_engine` | 0.0.0 | BSD-3-Clause | Flutter SDK (`sdk: flutter`) | compiled |
| `source_span` | 1.10.2 | BSD-3-Clause | [pub.dev/packages/source_span](https://pub.dev/packages/source_span/versions/1.10.2) | graph only (build hook) |
| `string_scanner` | 1.4.1 | BSD-3-Clause | [pub.dev/packages/string_scanner](https://pub.dev/packages/string_scanner/versions/1.4.1) | graph only (build hook) |
| `term_glyph` | 1.2.2 | BSD-3-Clause | [pub.dev/packages/term_glyph](https://pub.dev/packages/term_glyph/versions/1.2.2) | graph only (build hook) |
| `vector_math` | 2.4.4 | BSD-3-Clause | [pub.dev/packages/vector_math](https://pub.dev/packages/vector_math/versions/2.4.4) | compiled |
| `web` | 1.1.2 | BSD-3-Clause | [pub.dev/packages/web](https://pub.dev/packages/web/versions/1.1.2) | graph only |
| `xdg_directories` | 1.1.0 | BSD-3-Clause | [pub.dev/packages/xdg_directories](https://pub.dev/packages/xdg_directories/versions/1.1.0) | graph only |
| `yaml` | 3.1.4 | MIT | [pub.dev/packages/yaml](https://pub.dev/packages/yaml/versions/3.1.4) | graph only (build hook) |

### Android and Gradle libraries (main, ships)

Resolved release runtime dependencies of the Android app (89 artifacts), from
the AGP SDK dependency report. The main sources are the Flutter
embedding and engine (`io.flutter`) and the `shared_preferences_android`
plugin (AndroidX DataStore 1.2.1, AndroidX Preference 1.2.1); the Kotlin
standard library and everything else is pulled in transitively.

| Group | Artifact | Version | License | Source |
| --- | --- | --- | --- | --- |
| `org.jetbrains.kotlin` | `kotlin-stdlib` | 2.4.21 | Apache-2.0 | Maven Central |
| `org.jetbrains` | `annotations` | 23.0.0 | Apache-2.0 | Maven Central |
| `io.flutter` | `armeabi_v7a_release` | 1.0.0-9cd60c2018612c4602571f959abc20236181c996 | BSD-3-Clause AND LicenseRef-Flutter-Engine-Notices | Flutter engine Maven repository |
| `io.flutter` | `arm64_v8a_release` | 1.0.0-9cd60c2018612c4602571f959abc20236181c996 | BSD-3-Clause AND LicenseRef-Flutter-Engine-Notices | Flutter engine Maven repository |
| `io.flutter` | `x86_64_release` | 1.0.0-9cd60c2018612c4602571f959abc20236181c996 | BSD-3-Clause AND LicenseRef-Flutter-Engine-Notices | Flutter engine Maven repository |
| `io.flutter` | `flutter_embedding_release` | 1.0.0-9cd60c2018612c4602571f959abc20236181c996 | BSD-3-Clause | Flutter engine Maven repository |
| `androidx.lifecycle` | `lifecycle-common` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.annotation` | `annotation` | 1.9.1 | Apache-2.0 | Google Maven |
| `androidx.annotation` | `annotation-jvm` | 1.9.1 | Apache-2.0 | Google Maven |
| `org.jetbrains.kotlinx` | `kotlinx-coroutines-android` | 1.9.0 | Apache-2.0 | Maven Central |
| `org.jetbrains.kotlinx` | `kotlinx-coroutines-core` | 1.9.0 | Apache-2.0 | Maven Central |
| `org.jetbrains.kotlinx` | `kotlinx-coroutines-core-jvm` | 1.9.0 | Apache-2.0 | Maven Central |
| `org.jetbrains.kotlinx` | `kotlinx-coroutines-bom` | 1.9.0 | Apache-2.0 | Maven Central |
| `androidx.lifecycle` | `lifecycle-common-java8` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-process` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-runtime` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.arch.core` | `core-common` | 2.2.0 | Apache-2.0 | Google Maven |
| `androidx.arch.core` | `core-runtime` | 2.2.0 | Apache-2.0 | Google Maven |
| `androidx.profileinstaller` | `profileinstaller` | 1.3.1 | Apache-2.0 | Google Maven |
| `androidx.concurrent` | `concurrent-futures` | 1.1.0 | Apache-2.0 | Google Maven |
| `com.google.guava` | `listenablefuture` | 1.0 | Apache-2.0 | Maven Central |
| `androidx.startup` | `startup-runtime` | 1.1.1 | Apache-2.0 | Google Maven |
| `androidx.tracing` | `tracing` | 1.2.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-livedata-core` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-livedata` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-livedata-core-ktx` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-runtime-ktx` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-viewmodel` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-viewmodel-ktx` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.lifecycle` | `lifecycle-viewmodel-savedstate` | 2.7.0 | Apache-2.0 | Google Maven |
| `androidx.core` | `core-ktx` | 1.13.1 | Apache-2.0 | Google Maven |
| `androidx.core` | `core` | 1.13.1 | Apache-2.0 | Google Maven |
| `androidx.annotation` | `annotation-experimental` | 1.4.0 | Apache-2.0 | Google Maven |
| `androidx.collection` | `collection` | 1.1.0 | Apache-2.0 | Google Maven |
| `androidx.interpolator` | `interpolator` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.versionedparcelable` | `versionedparcelable` | 1.1.1 | Apache-2.0 | Google Maven |
| `androidx.savedstate` | `savedstate` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.savedstate` | `savedstate-ktx` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.fragment` | `fragment` | 1.7.1 | Apache-2.0 | Google Maven |
| `androidx.activity` | `activity` | 1.8.1 | Apache-2.0 | Google Maven |
| `androidx.activity` | `activity-ktx` | 1.8.1 | Apache-2.0 | Google Maven |
| `androidx.loader` | `loader` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.viewpager` | `viewpager` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.customview` | `customview` | 1.1.0 | Apache-2.0 | Google Maven |
| `androidx.fragment` | `fragment-ktx` | 1.7.1 | Apache-2.0 | Google Maven |
| `androidx.collection` | `collection-ktx` | 1.1.0 | Apache-2.0 | Google Maven |
| `androidx.window` | `window-java` | 1.2.0 | Apache-2.0 | Google Maven |
| `androidx.window` | `window` | 1.2.0 | Apache-2.0 | Google Maven |
| `androidx.window.extensions.core` | `core` | 1.0.0 | Apache-2.0 | Google Maven |
| `com.getkeepsafe.relinker` | `relinker` | 1.4.5 | Apache-2.0 | Maven Central |
| `androidx.exifinterface` | `exifinterface` | 1.4.1 | Apache-2.0 | Google Maven |
| `org.jspecify` | `jspecify` | 1.0.0 | Apache-2.0 | Maven Central |
| `androidx.datastore` | `datastore` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-android` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-core` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-core-android` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-core-okio` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-core-okio-jvm` | 1.2.1 | Apache-2.0 | Google Maven |
| `com.squareup.okio` | `okio` | 3.9.1 | Apache-2.0 | Maven Central |
| `com.squareup.okio` | `okio-jvm` | 3.9.1 | Apache-2.0 | Maven Central |
| `org.jetbrains.kotlinx` | `kotlinx-serialization-json` | 1.7.3 | Apache-2.0 | Maven Central |
| `org.jetbrains.kotlinx` | `kotlinx-serialization-json-jvm` | 1.7.3 | Apache-2.0 | Maven Central |
| `org.jetbrains.kotlinx` | `kotlinx-serialization-bom` | 1.7.3 | Apache-2.0 | Maven Central |
| `org.jetbrains.kotlinx` | `kotlinx-serialization-core` | 1.7.3 | Apache-2.0 | Maven Central |
| `org.jetbrains.kotlinx` | `kotlinx-serialization-core-jvm` | 1.7.3 | Apache-2.0 | Maven Central |
| `androidx.datastore` | `datastore-preferences` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-preferences-android` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-preferences-core` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-preferences-core-android` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-preferences-proto` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.datastore` | `datastore-preferences-external-protobuf` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.preference` | `preference` | 1.2.1 | Apache-2.0 | Google Maven |
| `androidx.appcompat` | `appcompat` | 1.1.0 | Apache-2.0 | Google Maven |
| `androidx.cursoradapter` | `cursoradapter` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.appcompat` | `appcompat-resources` | 1.1.0 | Apache-2.0 | Google Maven |
| `androidx.vectordrawable` | `vectordrawable` | 1.1.0 | Apache-2.0 | Google Maven |
| `androidx.vectordrawable` | `vectordrawable-animated` | 1.1.0 | Apache-2.0 | Google Maven |
| `androidx.drawerlayout` | `drawerlayout` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.recyclerview` | `recyclerview` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.legacy` | `legacy-support-core-ui` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.legacy` | `legacy-support-core-utils` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.documentfile` | `documentfile` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.localbroadcastmanager` | `localbroadcastmanager` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.print` | `print` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.coordinatorlayout` | `coordinatorlayout` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.slidingpanelayout` | `slidingpanelayout` | 1.2.0 | Apache-2.0 | Google Maven |
| `androidx.transition` | `transition` | 1.4.1 | Apache-2.0 | Google Maven |
| `androidx.swiperefreshlayout` | `swiperefreshlayout` | 1.0.0 | Apache-2.0 | Google Maven |
| `androidx.asynclayoutinflater` | `asynclayoutinflater` | 1.0.0 | Apache-2.0 | Google Maven |

The `android/` build files themselves declare only `junit:junit:4.13.2`
(EPL-1.0) and `org.robolectric:robolectric:4.18.1` (MIT) for the JVM tests
(`testImplementation`, not shipped); their coverage is measured by JaCoCo
(EPL-2.0), which the Android Gradle Plugin brings. The pinned plugin versions are Android
Gradle Plugin 9.3.3 and Kotlin Gradle plugin 2.4.21 (`android/settings.gradle.kts`).

## Not shipped: dev and build-only tools

### Dart dev dependencies (tests and analysis)

These are in `pubspec.lock` but are not compiled into the app.

| Package | Version | License | Source |
| --- | --- | --- | --- |
| `async` | 2.13.1 | BSD-3-Clause | [pub.dev/packages/async](https://pub.dev/packages/async/versions/2.13.1) |
| `boolean_selector` | 2.1.2 | BSD-3-Clause | [pub.dev/packages/boolean_selector](https://pub.dev/packages/boolean_selector/versions/2.1.2) |
| `fake_async` | 1.3.3 | Apache-2.0 | [pub.dev/packages/fake_async](https://pub.dev/packages/fake_async/versions/1.3.3) |
| `flutter_lints` | 6.0.0 | BSD-3-Clause | [pub.dev/packages/flutter_lints](https://pub.dev/packages/flutter_lints/versions/6.0.0) |
| `flutter_test` | 0.0.0 | BSD-3-Clause | Flutter SDK (`sdk: flutter`) |
| `leak_tracker` | 11.0.2 | BSD-3-Clause | [pub.dev/packages/leak_tracker](https://pub.dev/packages/leak_tracker/versions/11.0.2) |
| `leak_tracker_flutter_testing` | 3.0.10 | BSD-3-Clause | [pub.dev/packages/leak_tracker_flutter_testing](https://pub.dev/packages/leak_tracker_flutter_testing/versions/3.0.10) |
| `leak_tracker_testing` | 3.0.2 | BSD-3-Clause | [pub.dev/packages/leak_tracker_testing](https://pub.dev/packages/leak_tracker_testing/versions/3.0.2) |
| `lints` | 6.1.0 | BSD-3-Clause | [pub.dev/packages/lints](https://pub.dev/packages/lints/versions/6.1.0) |
| `matcher` | 0.12.20 | BSD-3-Clause | [pub.dev/packages/matcher](https://pub.dev/packages/matcher/versions/0.12.20) |
| `stack_trace` | 1.12.2 | BSD-3-Clause | [pub.dev/packages/stack_trace](https://pub.dev/packages/stack_trace/versions/1.12.2) |
| `stream_channel` | 2.1.4 | BSD-3-Clause | [pub.dev/packages/stream_channel](https://pub.dev/packages/stream_channel/versions/2.1.4) |
| `test_api` | 0.7.14 | BSD-3-Clause | [pub.dev/packages/test_api](https://pub.dev/packages/test_api/versions/0.7.14) |
| `vm_service` | 15.4.0 | BSD-3-Clause | [pub.dev/packages/vm_service](https://pub.dev/packages/vm_service/versions/15.4.0) |

Note that Flutter's `NOTICES.Z` in the inspected build also contains notices
for several of these packages (for example `flutter_lints`, `leak_tracker`,
`matcher`), because the Flutter tool collects notices from every package in
the resolved package graph. The in-app list is therefore a superset of what
strictly ships.

### Build toolchain

| Tool | Version | License | Where pinned |
| --- | --- | --- | --- |
| Flutter SDK / Dart SDK | 3.50.4 / 3.14.4 | BSD-3-Clause | `.flutter-version`, `.flutter-sha256` |
| Gradle (wrapper) | 9.9.4 | Apache-2.0 | `android/gradle/wrapper/gradle-wrapper.properties` |
| Android Gradle Plugin | 9.3.3 | Apache-2.0 | `android/settings.gradle.kts` |
| Kotlin Gradle plugin and compiler | 2.4.21 | Apache-2.0 | `android/settings.gradle.kts` |
| JDK (Eclipse Temurin 21 in Docker; Java 17 bytecode target) | 21 | GPL-2.0-with-classpath-exception | `docker/Dockerfile` |
| Docker base image `eclipse-temurin:21-jdk-noble` (build stage) | digest-pinned | OS packages under their own licenses (Ubuntu 24.04 base, JDK GPL-2.0 with Classpath Exception) | `docker/Dockerfile` |
| Docker base image `nginxinc/nginx-unprivileged:1-alpine` (runtime stage that serves the APK download page, not part of the APK) | digest-pinned | BSD-2-Clause (nginx) plus Alpine packages | `docker/Dockerfile` |
| SPDX validator (`spdx-tools`) | 0.8.5 | Apache-2.0 | `tool/requirements-dev.txt` |
| CycloneDX validator (`cyclonedx-python-lib`) | 11.14.0 | Apache-2.0 | `tool/requirements-dev.txt` |
| Lint, security and test tooling (ktlint, detekt, shellcheck, shfmt, markdownlint, yamllint, actionlint, gitleaks, osv-scanner, ruff, mypy, pytest) | see `tool/install_tools.sh`, `tool/requirements-dev.txt` | various OSS licenses | `tool/` |

None of these are linked into or redistributed inside the APK. Their licenses
are listed for completeness; per-tool license verification for the
lint/security tooling is an open point.

## Alarm sound

`android/app/src/main/res/raw/alarm_too_loud.ogg` is cut and mixed by
`tool/build_alarm_sound.sh` from two recordings by Joseph Sardin, released
under CC0 1.0 (public domain, no attribution required) and downloaded on
2026-12-21:

| Part | Source | License | SHA-256 of the FLAC file |
| --- | --- | --- | --- |
| whistle | [Plastic Whistle #1](https://bigsoundbank.com/plastic-whistle-s1017.html) | CC0-1.0 | `90e5a14ae2ab860a003f533a04a5e044b132c22cc60fdc1f329854d8e7fcf9f3` |
| hush | [Hush, long man](https://bigsoundbank.com/hush-long-man-s1077.html) | CC0-1.0 | `30b20c9eeccee94d2b18c30b5ef75ae44ac75bf914cac6bb4e8722e1d3982e7b` |

## How the app shows licenses to users

The About page (`lib/features/about/presentation/about_page.dart`) shows the
app license ("GNU GPL v3.0 (GPL-3.0-only)") and a button "Open-Source-Lizenzen"
that calls Flutter's `showLicensePage` with the app name, version and the
GPL legalese. Flutter's `LicenseRegistry` is fed from the bundled
`NOTICES.Z`, so the page lists:

- the Flutter framework and engine with their bundled third-party code,
- every Dart package of the resolved package graph (see the note above that
  this includes dev-only packages),
- the app itself (`raumfreund`).

`NOTICES.Z` does not contain the native Android libraries (AndroidX, Kotlin
stdlib, kotlinx.coroutines, kotlinx.serialization, Okio, JetBrains
annotations, Guava `listenablefuture`, ReLinker, JSpecify), the AOSP JNI
header compiled into `libdartjni.so`, or the Material Icons font licence.
`lib/app/native_licenses.dart` therefore registers two extra
`LicenseRegistry` entries at start-up: the Apache License 2.0
(`assets/licenses/apache-2.0.txt`, satisfying section 4(a)) for those
libraries, and the CC-BY-4.0 text the Flutter SDK ships for Material Icons
(`assets/licenses/material-icons-cc-by-4.0.txt`). Its package list must change
together with the Android table above;
`test/app/native_licenses_inventory_test.dart` fails when an Apache-2.0
library has no name in the list or a listed name has no table row.

## GPL compatibility

- CC-BY-4.0 (Material Icons font) is compatible with GPLv3 according to the
  FSF; its attribution is shown on the licence page.
- BSD-3-Clause, MIT (`yaml`) and the other permissive licenses of the Dart
  packages and the Flutter engine are compatible with GPL-3.0-only.
- Apache-2.0 is compatible with GPLv3 (but not GPLv2-only; the app is GPLv3).
  This covers AndroidX, Kotlin, kotlinx.coroutines, kotlinx.serialization,
  Okio, the AOSP JNI header and the other Apache-2.0 components.
- The Android build toolchain (JDK under GPL-2.0 with Classpath Exception,
  Gradle, AGP) is not distributed in the APK, so it imposes no
  redistribution obligations on the app.
- No LGPL, GPL-only, AGPL, SSPL, proprietary or non-commercial license was
  found among the packages above. The Android SDK platform (`android.jar`)
  is the compile target and is not shipped. Google Play Services and other
  proprietary Google libraries are not dependencies.
- Not verified: the license of third-party code inside the engine beyond what
  Flutter's own `NOTICES.Z` states, and the transitive Android POM licenses
  noted above.

## Open points

1. Verify Android artifact licenses from their POM files; the pipeline checks
   artifacts and versions, not the licenses themselves.
2. Re-run this inventory for every release; `docs/releasing.md` requires a
   license inventory in each production release.
