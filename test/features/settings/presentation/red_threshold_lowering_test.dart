// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

// Issue #21 ("max threshold can't be lowered"): the red (upper) threshold is
// lowered through the real settings page in every situation the report could
// mean, on a phone-sized screen at normal and double text size.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/app/raumfreund_app.dart';
import 'package:raumfreund/features/about/domain/app_info.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/monitor/domain/zone.dart';
import 'package:raumfreund/features/settings/application/settings_controller.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/infrastructure/shared_preferences_settings_repository.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fakes/in_memory_shop_repository.dart';
import '../../../fakes/monitor_harness.dart';
import '../../../shared/widgets/test_app.dart';
import '../../../support/winter_fixtures.dart';

const Size _phone = Size(360, 740);

Finder get _redSlider => find.byType(Slider).at(1);

Finder get _redMinus =>
    find.byTooltip(l10nDe.settingsDecrease(l10nDe.settingsRedLabel));

AppSettings _with(int yellow, int red) => AppSettings.defaults.copyWith(
  thresholds: Thresholds(yellowDb: yellow, redDb: red),
);

/// Opens the page with [yellow]/[red], runs [act] and saves; returns the
/// saved thresholds.
Future<Thresholds?> _lower(
  WidgetTester tester, {
  required int yellow,
  required int red,
  required double textScale,
  required Future<void> Function() act,
}) async {
  setScreenSize(tester, _phone);
  AppSettings? saved;
  // A fresh app per case; the page is pushed so that Save can pop it.
  await tester.pumpWidget(
    KeyedSubtree(
      key: UniqueKey(),
      child: testApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SettingsPage(
                  initialSettings: _with(yellow, red),
                  onSave: (settings) async {
                    saved = settings;
                    return true;
                  },
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
        textScale: textScale,
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await act();
  await tester.pumpAndSettle();
  final save = find.text(l10nDe.settingsSave);
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
  await tester.pumpAndSettle();
  return saved?.thresholds;
}

Future<void> Function() _tapMinus(WidgetTester tester) => () async {
  await tester.ensureVisible(_redMinus);
  await tester.pumpAndSettle();
  await tester.tap(_redMinus);
};

/// Drags the red slider from its thumb by [dx] logical pixels.
Future<void> Function() _drag(WidgetTester tester, double dx) => () async {
  await tester.ensureVisible(_redSlider);
  await tester.pumpAndSettle();
  final slider = tester.widget<Slider>(_redSlider);
  final rect = tester.getRect(_redSlider);
  // Material 3 sliders inset the track by half the overlay (24 px).
  const inset = 24.0;
  final fraction = (slider.value - slider.min) / (slider.max - slider.min);
  final thumb = Offset(
    rect.left + inset + fraction * (rect.width - 2 * inset),
    rect.center.dy,
  );
  await tester.dragFrom(thumb, Offset(dx, 0));
};

void main() {
  for (final scale in [1.0, 2.0]) {
    group('text scale $scale', () => _matrix(scale));
  }
  testWidgets(
    'a lowered red survives save, reopen and restart and reaches '
    'the monitor',
    _savedRedReachesMonitor,
  );
}

Future<void> _savedRedReachesMonitor(WidgetTester tester) async {
  setScreenSize(tester, _phone);
  SharedPreferences.setMockInitialValues({});
  await SharedPreferencesSettingsRepository().save(_with(60, 80));
  final monitor = await _pumpApp(tester);

  await _openSettings(tester);
  for (var i = 0; i < 5; i++) {
    await _tapMinus(tester)();
    await tester.pump();
  }
  await _tapVisible(tester, find.text(l10nDe.settingsSave));
  expect(find.byType(SettingsPage), findsNothing);
  expect(monitor.state.thresholds, Thresholds(yellowDb: 60, redDb: 75));

  await _openSettings(tester);
  expect(tester.widget<Slider>(_redSlider).value, 75);
  await _tapVisible(tester, find.text(l10nDe.settingsCancel));

  // 78 dB lies between the new and the old red threshold.
  await _tapVisible(tester, find.text(l10nDe.measureStart));
  monitor.reading(-12);
  await tester.pump();
  expect(monitor.state.zone, Zone.red);

  final restarted = await _pumpApp(tester);
  expect(restarted.state.thresholds.redDb, 75);
  await _openSettings(tester);
  expect(tester.widget<Slider>(_redSlider).value, 75);

  // Lowering again after the restart, now with the slider, also works.
  await _drag(tester, -40)();
  await _tapMinus(tester)();
  await _tapVisible(tester, find.text(l10nDe.settingsSave));
  expect(find.byType(SettingsPage), findsNothing);
  final lowered = restarted.state.thresholds;
  expect(lowered.redDb, lessThan(74));
  expect(lowered.yellowDb, lessThan(lowered.redDb));
  expect(
    (await SharedPreferencesSettingsRepository().load()).thresholds,
    lowered,
  );
}

/// Starts the real app on the stored settings with fake monitor ports.
Future<MonitorHarness> _pumpApp(WidgetTester tester) async {
  final monitor = MonitorHarness();
  await tester.pumpWidget(
    RaumfreundApp(
      key: UniqueKey(),
      clock: () => Winter.nov30,
      settingsController: SettingsController(
        SharedPreferencesSettingsRepository(),
      ),
      monitorController: monitor.controller,
      shopRepository: InMemoryShopRepository(),
      appInfoPort: const _FakeAppInfoPort(),
    ),
  );
  await _settle(tester);
  return monitor;
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byTooltip(l10nDe.actionSettings));
  await _settle(tester);
  expect(find.byType(SettingsPage), findsOneWidget);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

final class _FakeAppInfoPort implements AppInfoPort {
  const _FakeAppInfoPort();

  @override
  Future<AppInfo> load() async =>
      const AppInfo(versionName: '0.1.0', buildNumber: 12, gitCommit: 'test');
}

void _matrix(double scale) {
  testWidgets('minus lowers red next to yellow and pushes yellow', (
    tester,
  ) async {
    final result = await _lower(
      tester,
      yellow: 60,
      red: 61,
      textScale: scale,
      act: _tapMinus(tester),
    );
    expect(result, Thresholds(yellowDb: 59, redDb: 60));
  });

  testWidgets('minus lowers red far from yellow and at the top', (
    tester,
  ) async {
    for (final (yellow, red) in [(60, 80), (60, 130), (129, 130)]) {
      final result = await _lower(
        tester,
        yellow: yellow,
        red: red,
        textScale: scale,
        act: _tapMinus(tester),
      );
      expect(result?.redDb, red - 1, reason: '$yellow/$red');
      expect(result?.yellowDb, yellow == red - 1 ? yellow - 1 : yellow);
    }
  });

  testWidgets('the slider lowers red in every position', (tester) async {
    for (final (yellow, red) in [(60, 61), (60, 80), (60, 130), (129, 130)]) {
      final result = await _lower(
        tester,
        yellow: yellow,
        red: red,
        textScale: scale,
        act: _drag(tester, -40),
      );
      expect(result!.redDb, lessThan(red), reason: '$yellow/$red');
      expect(result.yellowDb, lessThan(result.redDb));
    }
  });

  testWidgets('the slider lowers red below yellow', (tester) async {
    final result = await _lower(
      tester,
      yellow: 60,
      red: 80,
      textScale: scale,
      act: _drag(tester, -400),
    );
    expect(result!.redDb, Thresholds.minDb + 1);
    expect(result.yellowDb, Thresholds.minDb);
  });
}
