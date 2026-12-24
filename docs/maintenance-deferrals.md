# Maintenance deferrals

## MR-2026-12-09-01 Android build diagnostics

- **Status** Open for third-party warnings, no exception approved. The
  opt-outs `android.builtInKotlin=false` and `android.newDsl=false` were
  removed on 2026-12-24; both flags are now `true`.
- **Scope** Flutter 3.50.4, Android Gradle Plugin (AGP) 9.3.3, Kotlin 2.4.21,
  Gradle 9.9.4 and `shared_preferences_android` 2.5.5.
- **Evidence** With both flags `true`, the pipeline steps `native`, `apk` and
  `privacy` pass, including the JNI check of the minified APK. The opt-out
  and obsolete variant API warnings are gone. `android.newDsl=true` alone
  fails, because Flutter then applies `org.jetbrains.kotlin.android`, which
  is "not compatible with AGP's 9.0 new DSL".
- **Remaining** A full debug build with `--warning-mode all --rerun-tasks`
  still reports these warnings. None comes from this repository's build files
  or from a plugin package:
  - Flutter's Gradle plugin, compiler warnings: annotation targets in
    `Deeplink.kt`, the deprecated `Project.properties` in `FlutterPlugin.kt`
    and `VersionFetcher.kt`, a condition that is always true in
    `FlutterPluginUtils.kt`.
  - Flutter's Gradle plugin, Gradle 10 errors: `Project` objects as
    dependencies (`PluginHandler.kt`) and `Task.project` at execution time
    (`compileFlutterBuildDebug`).
  - AGP: `Configuration.setVisible`, to be removed in Gradle 11.
- **Impact** The build works with Gradle 9.9.4, but Gradle 10 needs a fixed
  Flutter release. A production release remains blocked under the warning
  policy.
- **Next review** With the next stable Flutter or AGP release, repeat the
  build above and compare `build/reports/problems/problems-report.html`.

## MR-2026-12-09-02 Repository-wide quality measurement

- **Status** Open and release-blocking.
- **Scope** First-party Dart app and tools, Android Kotlin, Python and shell.
  Generated localizations, generated Android glue and dependencies are
  outside the first-party scope.
- **Evidence** Flutter's branch LCOV contains BRDA entries, but no BRF or
  BRH summaries. Aggregate the branch entries directly. Android Gradle
  Plugin supplies a JaCoCo unit-test XML report, including untested app
  sources. Coverage.py can report lines and branches for all five Python
  modules. The pipeline and CI gate 99 % line and branch coverage for the
  Dart app, the Python tooling, the Dart checker and the Kotlin host; shell
  coverage and the 80 % mutation gate remain open.
- **Attempts** Evaluated kcov, Bashcov and coverage-sh for shell branches.
  The first two lack branch counts and coverage-sh tracks branch support as
  an open feature. The evaluated shell mutation runner gives a kill for any
  nonzero test-command exit, including a failed harness. Individual tests
  detecting deliberate regressions do not establish an aggregate score.
- **Shell line coverage, 2026-12-24** No collector or figure: bash 5.3.20
  xtrace `LINENO` is not line-exact. Multi-line assignments, arrays and `[[ ]]`
  report their last line, heredoc substitutions and `EXIT` trap strings report
  other lines, and multi-line `$( )` and `< <( )` report later ones, which can
  mark unrun lines as run. Continuation lines, case labels, array elements,
  heredoc bodies and embedded awk never appear; `render_index.sh` (`sh`) left
  no trace. A later collector must take command spans from a bash parser for
  hits and line totals, match traced commands against them, leave the
  unattributable unmeasured (awk is not covered by a shell figure), map tested
  script copies (`check_secrets.sh`, `flutter.sh`, `install_tools.sh`) by
  content, and pass known-outcome fixtures (not yet written) on the bash
  versions of the developer machine and CI.
- **Next review** Validate coverage and mutation collectors using fixtures
  with independently known outcomes. Include shell and all app/tool
  targets, then enforce the aggregate 99% line, 99% branch and 80% mutation
  gates with machine-readable main-branch evidence for the README.
