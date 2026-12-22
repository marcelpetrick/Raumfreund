// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/app/raumfreund_app.dart';
import 'package:raumfreund/core/clock.dart';
import 'package:raumfreund/core/scheduler.dart';
import 'package:raumfreund/features/monitor/application/monitor_controller.dart';
import 'package:raumfreund/features/monitor/infrastructure/platform_monitor_ports.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';
import 'package:raumfreund/main.dart' as app;
import 'package:raumfreund/shared/widgets/glow_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device_store.dart';
import 'native_host.dart';

export 'device_store.dart';
export 'native_host.dart';

/// Estimated levels in the middle of each default zone (limits 60 and 80 dB).
const double quietDb = 50;

/// See [quietDb].
const double yellowDb = 70;

/// See [quietDb].
const double redDb = 90;

/// A day outside the winter edition.
final DateTime schoolDay = DateTime(2026, 11, 3);

/// Registers an end-to-end test that drives the app started by `main()`.
void e2eTest(String description, Future<void> Function(E2eApp app) body) {
  final binding = _E2eBinding.ensureInitialized();
  testWidgets(description, (tester) async {
    final app = E2eApp._(tester, binding);
    await body(app);
    await app._dispose();
  });
}

/// Test binding that sees the widget `main()` passes to `runApp`.
///
/// The app measures time with a [Stopwatch] and reads the date from
/// [DateTime.now]; both ignore the fake time of widget tests. This is the one
/// place where the two can be replaced without touching the entry point.
final class _E2eBinding extends AutomatedTestWidgetsFlutterBinding {
  static _E2eBinding? _instance;

  static _E2eBinding ensureInitialized() => _instance ??= _E2eBinding();

  /// Replaces the time sources of the app, or null to run it as it is.
  RaumfreundApp Function(RaumfreundApp app)? withTestTime;

  @override
  Widget wrapWithDefaultView(Widget rootWidget) => super.wrapWithDefaultView(
    rootWidget is RaumfreundApp
        ? withTestTime?.call(rootWidget) ?? rootWidget
        : rootWidget,
  );
}

/// [MonotonicClock] that follows the time passed with `tester.pump`.
final class _PumpedClock implements MonotonicClock {
  _PumpedClock(this._binding) : _origin = _binding.clock.now();

  final TestWidgetsFlutterBinding _binding;
  final DateTime _origin;

  @override
  Duration get now => _binding.clock.now().difference(_origin);
}

/// One device with the app installed: starts and restarts it, plays the user
/// and the room, and shows what Android was asked to do and to store.
final class E2eApp {
  E2eApp._(this.tester, this._binding)
    : host = NativeHost(_binding.defaultBinaryMessenger),
      store = DeviceStore(_binding.defaultBinaryMessenger) {
    WidgetController.hitTestWarningShouldBeFatal = true;
    setScreen(const Size(400, 900));
  }

  /// The tester, for checks this driver does not offer.
  final WidgetTester tester;

  final _E2eBinding _binding;

  /// The Android side of the app's channels.
  final NativeHost host;

  /// The stored preferences.
  final DeviceStore store;

  /// Texts of the language the test reads and taps; German at first.
  AppLocalizations texts = lookupAppLocalizations(const Locale('de'));

  /// The texts of the very first frame of the latest [start].
  List<String?> firstFrame = const [];

  /// Expects the interface in the language with [code] from now on.
  void readIn(String code) => texts = lookupAppLocalizations(Locale(code));

  /// Uses a screen of [size] logical pixels and a system [textScale].
  void setScreen(Size size, {double textScale = 1}) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
  }

  /// Starts the app through `main()` on the given [date].
  Future<void> start({DateTime? date}) {
    _binding.withTestTime = (app) {
      _binding.addPostFrameCallback((_) {
        final shown = tester.widgetList<Text>(find.byType(Text));
        firstFrame = [for (final text in shown) text.data];
      });
      return _withTestTime(app, date ?? schoolDay);
    };
    return _launch();
  }

  /// Starts the app through `main()` with its own clock and date.
  Future<void> startUnchanged() {
    _binding.withTestTime = null;
    return _launch();
  }

  /// Ends the process and starts the app again on [date]; stored data and the
  /// permission stay.
  Future<void> restart({DateTime? date}) async {
    await _endProcess();
    await start(date: date);
  }

  Future<void> _launch() async {
    SharedPreferences.resetStatic();
    // runApp draws its first frame with the time of the frame before it,
    // which would otherwise stem from an earlier test.
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(app.main());
    await settle();
  }

  /// The production composition of `RaumfreundApp`, only on pumped time.
  RaumfreundApp _withTestTime(RaumfreundApp app, DateTime date) =>
      RaumfreundApp(
        languageController: app.languageController,
        clock: () => date,
        monitorFactory: (onStarEarned) {
          final platform = PlatformMonitorPorts();
          return MonitorController(
            permission: platform,
            levelSource: platform,
            alarmOutput: platform,
            screenAwake: platform,
            clock: _PumpedClock(_binding),
            scheduler: const DartTimerScheduler(),
            settings: AppSettings.defaults,
            onStarEarned: onStarEarned,
          );
        },
      );

  Future<void> _endProcess() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settle();
    host.onProcessEnded();
  }

  Future<void> _dispose() async {
    await _endProcess();
    // Let an alarm or a dialog animation that is still running end.
    await tester.pump(const Duration(seconds: 5));
    _binding
      ..withTestTime = null
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  }

  /// Finishes asynchronous work without letting time pass.
  ///
  /// Cancelling the reading stream completes outside the fake time, so one
  /// empty turn of the real event loop is needed; nothing waits for a clock.
  Future<void> finishWork() async {
    for (var turn = 0; turn < 4; turn++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
  }

  /// Finishes asynchronous work and page transitions (0.5 s pass).
  Future<void> settle() async {
    await finishWork();
    await tester.pump(const Duration(milliseconds: 500));
    await finishWork();
  }

  /// The room has the estimated level [db] for [time]: one reading per 100 ms.
  ///
  /// The app handles every reading at its own time. To keep long stretches
  /// fast, only the last two seconds draw a frame for each of them, as a
  /// device does; before that, two frames a second are enough.
  Future<void> room(double db, Duration time) async {
    const step = Duration(milliseconds: 100);
    final readings = time.inMilliseconds ~/ step.inMilliseconds;
    for (var left = readings; left > 0; left--) {
      if (left <= 20 || left % 5 == 0) {
        await tester.pump(step);
      } else {
        await _binding.delayed(step);
      }
      host.reading(db - 90);
    }
    await finishWork();
  }

  /// [room] in whole seconds.
  Future<void> roomSeconds(double db, num seconds) =>
      room(db, Duration(milliseconds: (seconds * 1000).round()));

  /// [time] passes without any reading.
  Future<void> silence(Duration time) async {
    await tester.pump(time);
    await finishWork();
  }

  /// Taps the start button and waits until the app listens.
  Future<void> startMeasuring() => tap(texts.measureStart);

  /// Taps the stop button.
  Future<void> stopMeasuring() => tap(texts.measureStop);

  /// Scrolls to the visible [text] (below [within], if given) and taps it.
  Future<void> tap(String text, {Finder? within}) => tapOn(
    within == null
        ? find.text(text)
        : find.descendant(of: within, matching: find.text(text)),
  );

  /// Scrolls to the button described by [tooltip] and taps it.
  Future<void> tapButton(String tooltip) => tapOn(find.byTooltip(tooltip));

  /// Scrolls to [target] and taps it.
  Future<void> tapOn(Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await finishWork();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Opens the settings page.
  Future<void> openSettings() => _open(texts.actionSettings);

  /// Opens the star shop.
  Future<void> openShop() => _open(texts.actionShop);

  /// Opens the About page.
  Future<void> openAbout() => _open(texts.actionAbout);

  Future<void> _open(String tooltip) async {
    await tapButton(tooltip);
    await settle();
  }

  /// The button on the shop card of the item called [name].
  Finder itemButton(String name) => find.descendant(
    of: find.ancestor(of: find.text(name), matching: find.byType(GlowPanel)),
    matching: find.bySubtype<ButtonStyleButton>(),
  );

  /// Taps the button on the shop card of the item called [name].
  Future<void> tapItem(String name) => tapOn(itemButton(name));

  /// Buys the shop item called [name] and confirms the question.
  Future<void> buy(String name) async {
    await tapItem(name);
    await tap(texts.shopConfirmBuy, within: find.byType(AlertDialog));
    await settle();
  }

  /// Expects the shop card of the item called [name] to offer [action].
  void seesItemAction(String name, String action) => expect(
    find.descendant(of: itemButton(name), matching: find.text(action)),
    findsOneWidget,
  );

  /// Presses the back button of Android.
  Future<void> back() async {
    await _binding.handlePopRoute();
    await settle();
  }

  /// The user leaves the app, for example with the home button.
  Future<void> leave() async {
    _binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    host.onActivityStopped();
    await finishWork();
  }

  /// The user comes back to the app.
  Future<void> comeBack() async {
    _binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await finishWork();
  }

  /// Expects [text] exactly once on the screen.
  void sees(String text) => expect(find.text(text), findsOneWidget);

  /// Expects [text] nowhere on the screen.
  void seesNot(String text) => expect(find.text(text), findsNothing);

  /// Expects a companion or gauge that a screen reader announces as [label].
  void hears(String label) =>
      expect(find.bySemanticsLabel(label), findsOneWidget);

  /// What a screen reader reads out as the value of [label].
  String spokenValue(String label) =>
      tester.getSemantics(find.bySemanticsLabel(label)).value;

  /// Expects a running measurement on the screen and in Android.
  void seesMeasuring() {
    sees(texts.measureStop);
    expect(host.recordingSession, isNotNull);
    expect(host.screenOn, isTrue);
  }

  /// Expects no measurement on the screen and in Android.
  void seesStopped() {
    sees(texts.measureStart);
    expect(host.recordingSession, isNull);
    expect(host.screenOn, isFalse);
  }
}
