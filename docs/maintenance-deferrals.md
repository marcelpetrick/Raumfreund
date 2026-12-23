# Maintenance deferrals

## MR-2026-12-09-01 Android build diagnostics

- **Status** Open, no exception approved.
- **Scope** Flutter 3.47.9 and 3.50.2 to 3.50.4, Android Gradle Plugin 9.1.0 and 9.3.3,
  and Android preference plugin 2.5.4 and 2.5.5.
- **Observed** Fresh native builds report that `android.builtInKotlin=false`
  and `android.newDsl=false` are deprecated. AGP 9.3.3 also reports obsolete
  variant APIs. The 3.50.2 project template still sets both opt-outs and the
  preference plugin still uses the legacy Gradle DSL.
- **Attempt** Updated the isolated candidate to the Flutter 3.50.2 template
  line and ran native tests and Android lint. Those checks passed, and the
  new template still emitted the diagnostics. Flutter's own Gradle plugin
  also emitted Kotlin deprecation warnings. Checked again on 2026-12-22 with
  Flutter 3.50.3 and 3.50.4 and AGP 9.3.3: the build passes with the same
  diagnostics.
- **Impact** AGP 10 is expected to remove the opt-outs. A production
  release remains blocked under the warning policy.
- **Next review** Evaluate the next stable Flutter template and plugin
  release. Try the built-in Kotlin and new DSL migration in an isolated
  candidate, and verify the preference JNI contract in the minified APK.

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
- **Next review** Validate coverage and mutation collectors using fixtures
  with independently known outcomes. Include shell and all app/tool
  targets, then enforce the aggregate 99% line, 99% branch and 80% mutation
  gates with machine-readable main-branch evidence for the README.
