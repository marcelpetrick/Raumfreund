// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:ui' show SemanticsRole;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/monitor/domain/zone.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_status_panel.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_view_data.dart';
import 'package:raumfreund/features/monitor/presentation/stable_text.dart';

import '../../../shared/widgets/test_app.dart';

MonitorViewData _data({
  MonitorPhase phase = MonitorPhase.measuring,
  Zone? zone = Zone.green,
  int? countdown,
  bool fired = false,
  bool playing = false,
  int stars = 3,
  int? wallet,
  int? kittyLevel,
  int levelUpSequence = 0,
  bool quickStars = false,
  bool waking = false,
}) => MonitorViewData(
  phase: phase,
  thresholds: Thresholds.defaults,
  zone: zone,
  alarmSecondsRemaining: countdown,
  alarmFired: fired,
  alarmPlaying: playing,
  stars: stars,
  walletStars: wallet,
  kittyLevel: kittyLevel,
  levelUpSequence: levelUpSequence,
  starProgress: .4,
  quickStarMode: quickStars,
  waking: waking,
);

Future<double> _panelHeight(
  WidgetTester tester,
  MonitorViewData data,
  double scale,
) async {
  setScreenSize(tester, const Size(320, 900));
  await tester.pumpWidget(
    testApp(
      MonitorStatusPanel(
        data: data,
        onToggleMeasurement: () {},
        onRetry: () {},
        onOpenAndroidSettings: () {},
      ),
      disableAnimations: true,
      textScale: scale,
    ),
  );
  await tester.pump();
  return tester.getSize(find.byType(MonitorStatusPanel)).height;
}

/// Shows [data] and then the same measurement with one more star.
Future<double> _earnStar(
  WidgetTester tester,
  MonitorViewData Function(int stars) data, {
  double scale = 1,
}) async {
  await _panelHeight(tester, data(2), scale);
  return _panelHeight(tester, data(3), scale);
}

/// Removes the panel, so the next one starts without a running message.
Future<void> _removePanel(WidgetTester tester) =>
    tester.pumpWidget(const SizedBox.shrink());

/// Tests for the Sternenladen total in the star line.
void _totalTests() {
  testWidgets('shows the Sternenladen total next to the session stars', (
    tester,
  ) async {
    await _panelHeight(tester, _data(stars: 2, wallet: 7), 1);
    expect(
      find.text('2 Sterne in dieser Messung · 7 im Sternenladen'),
      findsOneWidget,
    );

    await _panelHeight(tester, _data(stars: 0, wallet: 7), 1);
    expect(
      find.text('Noch kein Stern in dieser Messung · 7 im Sternenladen'),
      findsOneWidget,
    );

    await _removePanel(tester);
    await _panelHeight(tester, _data(stars: 1, wallet: 7), 1);
    expect(
      find.text('1 Stern in dieser Messung · 7 im Sternenladen'),
      findsOneWidget,
    );
  });

  testWidgets('says when the five-second star test mode is on', (tester) async {
    await _panelHeight(tester, _data(), 1);
    expect(find.text(l10nDe.starsHint), findsOneWidget);

    await _panelHeight(tester, _data(quickStars: true), 1);
    expect(find.text(l10nDe.starsHintQuickTest), findsOneWidget);
    expect(find.text(l10nDe.starsHint), findsNothing);
  });

  testWidgets('hides the total while the wallet is unknown', (tester) async {
    await _panelHeight(tester, _data(stars: 2), 1);

    expect(find.text('2 Sterne in dieser Messung'), findsOneWidget);
    expect(find.textContaining('Sternenladen'), findsNothing);
  });

  testWidgets('without a running measurement only the total is shown', (
    tester,
  ) async {
    for (final phase in [
      MonitorPhase.idle,
      MonitorPhase.stopping,
      MonitorPhase.error,
    ]) {
      await _panelHeight(tester, _data(phase: phase, stars: 2, wallet: 7), 1);
      expect(find.text('7 Sterne im Sternenladen'), findsOneWidget);
      expect(find.textContaining('in dieser Messung'), findsNothing);
    }
    await _panelHeight(tester, _data(phase: MonitorPhase.idle, wallet: 1), 1);
    expect(find.text('1 Stern im Sternenladen'), findsOneWidget);
    await _panelHeight(tester, _data(phase: MonitorPhase.idle, wallet: 0), 1);
    expect(find.text('Noch keine Sterne im Sternenladen'), findsOneWidget);
  });

  testWidgets('a paused or starting measurement keeps its stars', (
    tester,
  ) async {
    for (final phase in [MonitorPhase.sleeping, MonitorPhase.starting]) {
      await _panelHeight(tester, _data(phase: phase, stars: 2, wallet: 7), 1);
      expect(
        find.text('2 Sterne in dieser Messung · 7 im Sternenladen'),
        findsOneWidget,
      );
    }
  });
}

/// Tests for what a screen reader says about the stars.
void _starSemanticsTests() {
  testWidgets('idle with an unknown wallet shows no count', (tester) async {
    final handle = tester.ensureSemantics();
    await _panelHeight(tester, _data(phase: MonitorPhase.idle, stars: 2), 1);

    expect(find.textContaining('2 Sterne'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('^${l10nDe.starsProgress(40)}')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('screen readers hear stars, progress and hint once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final progress = l10nDe.starsProgress(40);
    String spoken() {
      final node = tester.getSemantics(find.text(l10nDe.starsHint));
      // A value would be spoken after the label, as a bare number.
      expect(node.value, isEmpty);
      return node.label.trim();
    }

    await _panelHeight(tester, _data(stars: 2, wallet: 7), 1);
    expect(
      spoken(),
      '2 Sterne in dieser Messung · 7 im Sternenladen. $progress\n'
      '${l10nDe.starsHint}',
    );

    await _panelHeight(tester, _data(phase: MonitorPhase.idle, wallet: 7), 1);
    expect(
      spoken(),
      '7 Sterne im Sternenladen. $progress\n${l10nDe.starsHint}',
    );

    await _panelHeight(tester, _data(phase: MonitorPhase.idle), 1);
    expect(spoken(), '$progress\n${l10nDe.starsHint}');
    handle.dispose();
  });

  testWidgets('the progress bar adds no second percentage', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (phase, zone) in [
      (MonitorPhase.measuring, Zone.green),
      (MonitorPhase.measuring, Zone.red),
      (MonitorPhase.idle, null),
      (MonitorPhase.error, null),
    ]) {
      await _panelHeight(tester, _data(phase: phase, zone: zone), 1);
      final node = tester.getSemantics(find.text(l10nDe.starsHint));
      expect(node.label, contains(l10nDe.starsProgress(40)));
      expect(
        (node.value, node.role),
        ('', SemanticsRole.none),
        reason: '$phase $zone',
      );
    }
    handle.dispose();
  });

  testWidgets('a celebration leaves the star count spoken once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _earnStar(tester, (stars) => _data(stars: stars, wallet: 8));

    expect(
      tester.getSemantics(find.text(l10nDe.starsHint)).label.trim(),
      '3 Sterne in dieser Messung · 8 im Sternenladen. '
      '${l10nDe.starsProgress(40)}\n${l10nDe.starsHint}',
    );
    expect(
      tester.getSemantics(find.text(l10nDe.starsJustEarned)),
      isSemantics(label: l10nDe.starsJustEarned, isLiveRegion: true),
    );
    handle.dispose();
  });
}

/// Tests for the cause-specific error headline.
void _errorHeadlineTests() {
  testWidgets('a permanent denial offers settings and a retry', (tester) async {
    var settings = 0;
    var retries = 0;
    setScreenSize(tester, const Size(400, 1200));
    await tester.pumpWidget(
      testApp(
        MonitorStatusPanel(
          data: MonitorViewData(
            phase: MonitorPhase.error,
            thresholds: Thresholds.defaults,
            error: MonitorErrorKind.permanentlyDenied,
          ),
          onToggleMeasurement: () {},
          onRetry: () => retries++,
          onOpenAndroidSettings: () => settings++,
        ),
        disableAnimations: true,
      ),
    );
    await tester.tap(find.text(l10nDe.errorOpenSettings));
    await tester.tap(find.text(l10nDe.errorRetry));
    expect((settings, retries), (1, 1));
  });

  testWidgets('the error headline names the cause', (tester) async {
    final titles = {
      MonitorErrorKind.permissionDenied: l10nDe.errorPermissionDeniedTitle,
      MonitorErrorKind.permanentlyDenied: l10nDe.errorPermanentlyDeniedTitle,
      MonitorErrorKind.microphoneBusy: l10nDe.errorMicrophoneBusyTitle,
      MonitorErrorKind.recordingAborted: l10nDe.errorRecordingAbortedTitle,
      MonitorErrorKind.noReadings: l10nDe.errorNoReadingsTitle,
      MonitorErrorKind.unavailable: l10nDe.errorUnavailableTitle,
    };
    expect(titles.keys, containsAll(MonitorErrorKind.values));
    for (final MapEntry(key: error, value: title) in titles.entries) {
      final data = MonitorViewData(
        phase: MonitorPhase.error,
        thresholds: Thresholds.defaults,
        error: error,
      );
      await _panelHeight(tester, data, 1);
      expect(find.text(title), findsOneWidget, reason: '$error');
      expect(find.text(l10nDe.statusError), findsNothing);
    }
  });

  testWidgets('an error headline is announced, a zone change is not', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final (zone, title) in [
      (Zone.green, l10nDe.statusGreen),
      (Zone.red, l10nDe.statusRed),
    ]) {
      await _panelHeight(tester, _data(zone: zone), 1);
      expect(
        tester.getSemantics(find.text(title)),
        isSemantics(isLiveRegion: false),
        reason: title,
      );
    }
    await _panelHeight(
      tester,
      MonitorViewData(
        phase: MonitorPhase.error,
        thresholds: Thresholds.defaults,
        error: MonitorErrorKind.noReadings,
      ),
      1,
    );
    // The label alone: a node of its own, without the text below it.
    expect(
      tester.getSemantics(find.text(l10nDe.errorNoReadingsTitle)),
      isSemantics(label: l10nDe.errorNoReadingsTitle, isLiveRegion: true),
    );
    semantics.dispose();
  });
}

void _levelUpTests() {
  testWidgets('a new star stays readable for four seconds', (tester) async {
    await _earnStar(tester, (stars) => _data(stars: stars, wallet: 8));
    // The next reading, 0.1 s later, keeps the count.
    await _panelHeight(tester, _data(wallet: 8), 1);
    await tester.pump(const Duration(milliseconds: 3900));
    expect(find.text(l10nDe.starsJustEarned), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(l10nDe.starsJustEarned), findsNothing);
  });

  testWidgets('a new star is announced once, without counts or progress', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _earnStar(tester, (stars) => _data(stars: stars, wallet: 8));
    await _panelHeight(tester, _data(wallet: 8), 1);
    expect(
      tester.getSemantics(find.text(l10nDe.starsJustEarned)),
      isSemantics(label: l10nDe.starsJustEarned, isLiveRegion: true),
    );
    await tester.pump(const Duration(seconds: 4));
    semantics.dispose();
  });

  testWidgets('stopping ends the star message', (tester) async {
    await _earnStar(tester, (stars) => _data(stars: stars, wallet: 8));
    expect(find.text(l10nDe.starsJustEarned), findsOneWidget);
    await _panelHeight(tester, _data(phase: MonitorPhase.idle, wallet: 8), 1);
    expect(find.text(l10nDe.starsJustEarned), findsNothing);
  });

  testWidgets('a level-up is not replaced by its star', (tester) async {
    await _panelHeight(tester, _data(stars: 2, kittyLevel: 1), 1);
    await _earnStar(
      tester,
      (stars) => _data(stars: stars, kittyLevel: 2, levelUpSequence: 1),
    );
    expect(find.text(l10nDe.levelUpMessage(2)), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('announces a live level up briefly, but not on initial load', (
    tester,
  ) async {
    await _panelHeight(tester, _data(kittyLevel: 2), 1);
    expect(find.text(l10nDe.levelUpMessage(2)), findsNothing);
    await _panelHeight(tester, _data(kittyLevel: 3, levelUpSequence: 1), 1);
    expect(find.text(l10nDe.levelUpMessage(3)), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text(l10nDe.levelUpMessage(3)), findsNothing);
  });
}

/// Only a star earned in the running measurement is news.
void _noStarMessageTests() {
  Future<void> expectSilent(
    WidgetTester tester,
    List<MonitorViewData> steps,
  ) async {
    for (final data in steps) {
      await _panelHeight(tester, data, 1);
      expect(find.text(l10nDe.starsJustEarned), findsNothing);
    }
  }

  testWidgets('a panel built with stars shows no star message', (tester) async {
    await expectSilent(tester, [_data(), _data()]);
  });

  testWidgets('a new measurement starts without a star message', (
    tester,
  ) async {
    await expectSilent(tester, [
      _data(),
      _data(phase: MonitorPhase.idle),
      _data(phase: MonitorPhase.starting, stars: 0),
      _data(stars: 0),
    ]);
  });

  testWidgets('waking with the same stars shows no star message', (
    tester,
  ) async {
    await expectSilent(tester, [
      _data(),
      _data(phase: MonitorPhase.sleeping),
      _data(phase: MonitorPhase.starting, waking: true),
      _data(),
    ]);
  });

  testWidgets('a star seen only after stopping shows no star message', (
    tester,
  ) async {
    await expectSilent(tester, [
      _data(stars: 2),
      _data(phase: MonitorPhase.stopping),
      _data(phase: MonitorPhase.idle),
    ]);
  });
}

void _heightTests() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('panel height is stable across zones at scale $scale', (
      tester,
    ) async {
      final variants = [
        _data(),
        _data(phase: MonitorPhase.idle, zone: null),
        _data(zone: Zone.yellow, countdown: 7),
        _data(zone: Zone.yellow, countdown: 10),
        // Longest configurable alarm delay (AppSettings, 3..60 s).
        _data(zone: Zone.yellow, countdown: 60),
        _data(zone: Zone.red, countdown: 3),
        _data(zone: Zone.red, countdown: 0),
        _data(zone: Zone.red, fired: true),
        _data(zone: Zone.red, fired: true, playing: true),
        _data(wallet: 7),
        _data(stars: 0, wallet: 0),
        _data(stars: 1, wallet: 1),
        _data(stars: 0, wallet: 999),
        _data(stars: 120, wallet: 999),
        _data(wallet: 999),
      ];
      final heights = <double>[];
      for (final data in variants) {
        await _removePanel(tester);
        heights.add(await _panelHeight(tester, data, scale));
        expect(find.text(l10nDe.starsJustEarned), findsNothing);
      }
      for (final data in <MonitorViewData Function(int)>[
        (stars) =>
            _data(stars: stars, zone: Zone.red, fired: true, playing: true),
        (stars) => _data(stars: stars, wallet: 999),
      ]) {
        await _removePanel(tester);
        heights.add(await _earnStar(tester, data, scale: scale));
        expect(find.text(l10nDe.starsJustEarned), findsOneWidget);
      }
      expect(heights.toSet(), hasLength(1), reason: '$heights');
    });
  }
}

void main() {
  _levelUpTests();
  _noStarMessageTests();
  _heightTests();
  _totalTests();
  _starSemanticsTests();
  _errorHeadlineTests();

  testWidgets('only the visible variant is exposed to semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _panelHeight(tester, _data(zone: Zone.red, fired: true), 1);

    expect(find.bySemanticsLabel(l10nDe.alarmFired), findsOneWidget);
    expect(find.bySemanticsLabel(l10nDe.alarmPlaying), findsNothing);
    expect(find.bySemanticsLabel(l10nDe.statusRed), findsOneWidget);
    expect(find.bySemanticsLabel(l10nDe.statusGreen), findsNothing);
    handle.dispose();
  });

  testWidgets('empty alarm slot reserves a line without text', (tester) async {
    await _panelHeight(tester, _data(), 1);

    final slot = find.byType(StableText).at(1);
    expect(tester.getSize(slot).height, greaterThan(0));
  });

  testWidgets('measuring copies follow the bold text setting', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(boldText: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _panelHeight(tester, _data(zone: Zone.red, fired: true), 1);

    final hidden = find.descendant(
      of: find.byType(StableText).at(1),
      matching: find.byType(RichText),
    );
    final styles = [
      for (final element in hidden.evaluate())
        (element.widget as RichText).text.style,
    ];
    expect(styles, isNotEmpty);
    expect(
      styles.every((style) => style?.fontWeight == FontWeight.bold),
      isTrue,
    );
  });

  testWidgets('countdown at zero says the alarm is imminent', (tester) async {
    await _panelHeight(tester, _data(zone: Zone.red, countdown: 0), 1);

    expect(find.text(l10nDe.alarmImminent), findsOneWidget);
    expect(find.text(l10nDe.alarmCountdown(0)), findsNothing);
  });

  testWidgets('screen readers hear the countdown in full words', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _panelHeight(tester, _data(zone: Zone.yellow, countdown: 7), 1);

    expect(
      find.bySemanticsLabel(l10nDe.alarmCountdownSemantics(7)),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(l10nDe.alarmCountdown(7)), findsNothing);
    handle.dispose();
  });
}
