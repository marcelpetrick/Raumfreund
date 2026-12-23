// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/app/theme/app_theme.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';

import '../../../shared/widgets/test_app.dart';

Widget _host(
  ValueChanged<AppSettings?> onResult, {
  Future<bool> Function(AppSettings)? onSave,
  AppSettings? initial,
  double textScale = 1,
}) => MaterialApp(
  theme: buildAppTheme(),
  builder: (context, app) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: app!,
  ),
  locale: const Locale('de'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Builder(
    builder: (context) => Scaffold(
      body: FilledButton(
        onPressed: () async {
          final result = await Navigator.push<AppSettings>(
            context,
            MaterialPageRoute(
              builder: (_) => SettingsPage(
                initialSettings: initial ?? AppSettings.defaults,
                onSave: onSave ?? (_) async => true,
              ),
            ),
          );
          onResult(result);
        },
        child: const Text('open'),
      ),
    ),
  ),
);

Future<void> _open(
  WidgetTester tester,
  ValueChanged<AppSettings?> onResult, {
  Future<bool> Function(AppSettings)? onSave,
  AppSettings? initial,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    _host(onResult, onSave: onSave, initial: initial, textScale: textScale),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _pumpWithReset(
  WidgetTester tester,
  Future<StarResetResult> Function() onReset,
) async {
  await tester.pumpWidget(
    testApp(
      SettingsPage(
        initialSettings: AppSettings.defaults,
        onSave: (_) async => true,
        onResetStars: onReset,
      ),
      scaffold: false,
    ),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(l10nDe.settingsResetButton));
  await tester.pumpAndSettle();
}

void _resetTests() {
  testWidgets('star reset is hidden unless the app offers it', (tester) async {
    await _open(tester, (_) {});
    expect(find.text(l10nDe.settingsResetHeading), findsNothing);
  });

  testWidgets('star reset needs confirmation and can be cancelled', (
    tester,
  ) async {
    var resets = 0;
    await _pumpWithReset(tester, () async {
      resets++;
      return StarResetResult.done;
    });
    expect(find.text(l10nDe.settingsResetBody), findsOneWidget);
    await tester.tap(find.text(l10nDe.settingsResetButton));
    await tester.pumpAndSettle();
    expect(find.text(l10nDe.settingsResetConfirmTitle), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10nDe.shopConfirmCancel),
      ),
    );
    await tester.pumpAndSettle();
    expect(resets, 0);
    expect(find.text(l10nDe.settingsResetDone), findsNothing);
  });

  testWidgets('confirmed star reset runs once and says so', (tester) async {
    var resets = 0;
    await _pumpWithReset(tester, () async {
      resets++;
      return StarResetResult.done;
    });
    await tester.tap(find.text(l10nDe.settingsResetButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.settingsResetConfirm));
    await tester.pumpAndSettle();
    expect(resets, 1);
    expect(find.text(l10nDe.settingsResetDone), findsOneWidget);
  });

  testWidgets('star reset says when the stars could not be loaded', (
    tester,
  ) async {
    await _pumpWithReset(tester, () async => StarResetResult.loadFailed);
    await tester.tap(find.text(l10nDe.settingsResetButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.settingsResetConfirm));
    await tester.pumpAndSettle();
    expect(find.text(l10nDe.settingsResetLoadFailed), findsOneWidget);
    expect(find.text(l10nDe.settingsResetDone), findsNothing);
  });

  testWidgets('star reset says when storing failed', (tester) async {
    await _pumpWithReset(tester, () async => StarResetResult.saveFailed);
    await tester.tap(find.text(l10nDe.settingsResetButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.settingsResetConfirm));
    await tester.pumpAndSettle();
    expect(find.text(l10nDe.settingsResetSaveFailed), findsOneWidget);
    expect(find.text(l10nDe.settingsResetDone), findsNothing);
  });
}

void main() {
  _registerThresholdEdgeTests();
  _resetTests();
  testWidgets('renders all controls and cancel discards the draft', (
    tester,
  ) async {
    AppSettings? result = AppSettings.defaults;
    await _open(tester, (value) => result = value);
    expect(find.text(l10nDe.settingsThresholdsHeading), findsOneWidget);
    expect(find.text(l10nDe.settingsCalibrationHeading), findsOneWidget);
    expect(find.text(l10nDe.settingsAlarmHeading), findsOneWidget);
    expect(find.text(l10nDe.settingsStarTestHeading), findsOneWidget);
    expect(find.text(l10nDe.settingsStarTestModeHint), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(4));
    expect(find.byType(SwitchListTile), findsNWidgets(3));
    await tester.ensureVisible(find.text(l10nDe.settingsCancel));
    await tester.tap(find.text(l10nDe.settingsCancel));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('edits coupled limits, calibration and alarm options', (
    tester,
  ) async {
    AppSettings? result;
    await _open(tester, (value) => result = value);

    var sliders = tester.widgetList<Slider>(find.byType(Slider)).toList();
    sliders[0].onChanged!(80);
    await tester.pump();
    sliders = tester.widgetList<Slider>(find.byType(Slider)).toList();
    sliders[1].onChanged!(40);
    await tester.pump();
    sliders = tester.widgetList<Slider>(find.byType(Slider)).toList();
    sliders[2].onChanged!(7);
    await tester.pump();

    var switches = tester
        .widgetList<SwitchListTile>(find.byType(SwitchListTile))
        .toList();
    switches[0].onChanged!(false);
    await tester.pump();
    switches = tester
        .widgetList<SwitchListTile>(find.byType(SwitchListTile))
        .toList();
    switches[1].onChanged!(false);
    await tester.pump();
    switches = tester
        .widgetList<SwitchListTile>(find.byType(SwitchListTile))
        .toList();
    switches[2].onChanged!(true);
    await tester.pump();

    await tester.ensureVisible(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    expect(result?.thresholds.yellowDb, 39);
    expect(result?.thresholds.redDb, 40);
    expect(result?.calibrationCorrectionDb, 7);
    expect(result?.alarmSoundEnabled, isFalse);
    expect(result?.vibrationEnabled, isFalse);
    expect(result?.quickStarModeEnabled, isTrue);
  });

  testWidgets('step buttons clamp limits and defaults reset the draft', (
    tester,
  ) async {
    AppSettings? result;
    await _open(tester, (value) => result = value);
    await tester.tap(find.byTooltip(l10nDe.settingsIncrease('Gelb ab')));
    await tester.pump();
    await tester.ensureVisible(find.text(l10nDe.settingsDefaults));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.settingsDefaults));
    await tester.pump();
    expect(find.text(l10nDe.settingsDefaultsApplied), findsOneWidget);
    await tester.ensureVisible(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    expect(result, AppSettings.defaults);
  });

  _registerSaveRetryTest();
  _registerAlarmDelayTests();
  _loadFailureTests();
  _closedPageTests();
  group('threshold ranges', _thresholdRangeTests);
  group('threshold semantics', _thresholdSemanticsTests);
}

Finder _thresholdSlider(int index) => find.byType(Slider).at(index);

IconButton _stepper(WidgetTester tester, String tooltip) => tester.widget(
  find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)),
);

SemanticsData _sliderSemantics(WidgetTester tester, int index) {
  final merged = find.ancestor(
    of: _thresholdSlider(index),
    matching: find.byType(MergeSemantics),
  );
  return tester.getSemantics(merged.first).getSemanticsData();
}

SemanticsData _calibrationSemantics(WidgetTester tester) =>
    tester.getSemantics(find.byType(Slider).at(2)).getSemanticsData();

AppSettings _limits(int yellow, int red) => AppSettings.defaults.copyWith(
  thresholds: Thresholds(yellowDb: yellow, redDb: red),
);

void _thresholdRangeTests() {
  final yellow = l10nDe.settingsYellowLabel;
  final red = l10nDe.settingsRedLabel;

  testWidgets('plus is disabled where no higher value can be reached', (
    tester,
  ) async {
    await _open(tester, (_) {}, initial: _limits(129, 130));
    expect(_stepper(tester, l10nDe.settingsIncrease(yellow)).onPressed, isNull);
    expect(_stepper(tester, l10nDe.settingsIncrease(red)).onPressed, isNull);
    expect(
      _stepper(tester, l10nDe.settingsDecrease(yellow)).onPressed,
      isNotNull,
    );
    expect(_stepper(tester, l10nDe.settingsDecrease(red)).onPressed, isNotNull);
  });

  testWidgets('minus is disabled where no lower value can be reached', (
    tester,
  ) async {
    await _open(tester, (_) {}, initial: _limits(0, 1));
    expect(_stepper(tester, l10nDe.settingsDecrease(yellow)).onPressed, isNull);
    expect(_stepper(tester, l10nDe.settingsDecrease(red)).onPressed, isNull);
    expect(
      _stepper(tester, l10nDe.settingsIncrease(yellow)).onPressed,
      isNotNull,
    );
    expect(_stepper(tester, l10nDe.settingsIncrease(red)).onPressed, isNotNull);
  });

  testWidgets('sliders span only the values each limit can take', (
    tester,
  ) async {
    await _open(tester, (_) {}, initial: _limits(129, 130));
    final yellowSlider = tester.widget<Slider>(_thresholdSlider(0));
    final redSlider = tester.widget<Slider>(_thresholdSlider(1));
    expect([yellowSlider.min, yellowSlider.max], [0, 129]);
    expect([redSlider.min, redSlider.max], [1, 130]);
    expect(yellowSlider.divisions, 129);
    expect(redSlider.divisions, 129);
  });
}

void _thresholdSemanticsTests() {
  final yellow = l10nDe.settingsYellowLabel;
  final red = l10nDe.settingsRedLabel;

  testWidgets('slider semantics name the limit and speak dB', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, (_) {}, initial: _limits(60, 80));
    final yellowData = _sliderSemantics(tester, 0);
    expect(yellowData.label, contains(yellow));
    expect(yellowData.value, l10nDe.settingsDbValue(60));
    expect(yellowData.increasedValue, l10nDe.settingsDbValue(61));
    expect(yellowData.decreasedValue, l10nDe.settingsDbValue(59));
    final redData = _sliderSemantics(tester, 1);
    expect(redData.label, contains(red));
    expect(redData.value, l10nDe.settingsDbValue(80));
    final calibration = _calibrationSemantics(tester);
    expect(calibration.label, contains(l10nDe.settingsCalibrationLabel));
    // The sign belongs to each announced value, not only to the current one.
    expect(calibration.value, l10nDe.settingsCalibrationValue('0'));
    expect(calibration.increasedValue, l10nDe.settingsCalibrationValue('+1'));
    expect(calibration.decreasedValue, l10nDe.settingsCalibrationValue('-1'));
    for (final data in [yellowData, redData, calibration]) {
      expect(data.flagsCollection.isSlider, isTrue);
      expect('${data.value}${data.increasedValue}', isNot(contains('%')));
    }
    handle.dispose();
  });

  // Flutter's slider always offers both actions; at an end the announced
  // next value must equal the current one, never an unreachable value.
  testWidgets('slider semantics announce no value beyond the top', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester, (_) {}, initial: _limits(129, 130));
    final top = _sliderSemantics(tester, 0);
    expect(top.value, l10nDe.settingsDbValue(129));
    expect(top.increasedValue, l10nDe.settingsDbValue(129));
    expect(top.decreasedValue, l10nDe.settingsDbValue(128));
    handle.dispose();
  });

  testWidgets('slider semantics announce no value below the bottom', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester, (_) {}, initial: _limits(0, 1));
    final bottom = _sliderSemantics(tester, 1);
    expect(bottom.value, l10nDe.settingsDbValue(1));
    expect(bottom.decreasedValue, l10nDe.settingsDbValue(1));
    expect(bottom.increasedValue, l10nDe.settingsDbValue(2));
    handle.dispose();
  });

  testWidgets('the red slider pushes yellow down and saves the pair', (
    tester,
  ) async {
    AppSettings? result;
    await _open(tester, (value) => result = value, initial: _limits(60, 61));
    final handle = tester.ensureSemantics();
    tester.semantics.decrease(
      find.semantics.byPredicate(
        (node) =>
            node.label == red &&
            node.getSemanticsData().flagsCollection.isSlider,
      ),
    );
    await tester.pump();
    handle.dispose();
    await _tapVisible(tester, find.text(l10nDe.settingsSave));
    expect(result?.thresholds, Thresholds(yellowDb: 59, redDb: 60));
  });
}

Finder _delaySlider() => find.byType(Slider).at(3);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _registerAlarmDelayTests() {
  group('alarm delay', _alarmDelayTests);
}

void _alarmDelayTests() {
  testWidgets('slider and steppers change the delay and save it', (
    tester,
  ) async {
    AppSettings? result;
    await _open(tester, (value) => result = value);
    expect(find.text(l10nDe.settingsSecondsValue(10)), findsOneWidget);
    expect(find.text(l10nDe.settingsAlarmDelayRule(10, 3, 60, 10)), findsOne);
    tester.widget<Slider>(_delaySlider()).onChanged!(5);
    await tester.pump();
    expect(find.text(l10nDe.settingsSecondsValue(5)), findsOneWidget);
    expect(find.text(l10nDe.settingsAlarmDelayRule(5, 3, 60, 10)), findsOne);
    await _tapVisible(
      tester,
      find.byTooltip(l10nDe.settingsAlarmDelayIncrease),
    );
    await _tapVisible(
      tester,
      find.byTooltip(l10nDe.settingsAlarmDelayIncrease),
    );
    await _tapVisible(
      tester,
      find.byTooltip(l10nDe.settingsAlarmDelayDecrease),
    );
    await _tapVisible(tester, find.text(l10nDe.settingsSave));
    expect(result?.alarmDelaySeconds, 6);
  });

  testWidgets('cancel discards a changed delay', (tester) async {
    AppSettings? result = AppSettings.defaults;
    await _open(tester, (value) => result = value);
    tester.widget<Slider>(_delaySlider()).onChanged!(42);
    await tester.pump();
    await _tapVisible(tester, find.text(l10nDe.settingsCancel));
    expect(result, isNull);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(l10nDe.settingsSecondsValue(10)), findsOneWidget);
  });

  testWidgets('steppers stop at the limits; defaults restore 10 s', (
    tester,
  ) async {
    AppSettings? result;
    final atMax = AppSettings.defaults.copyWith(alarmDelaySeconds: 60);
    await _open(tester, (value) => result = value, initial: atMax);
    final plus = find.byTooltip(l10nDe.settingsAlarmDelayIncrease);
    await tester.ensureVisible(plus);
    expect(_iconButton(tester, plus).onPressed, isNull);
    tester.widget<Slider>(_delaySlider()).onChanged!(3);
    await tester.pump();
    final minus = find.byTooltip(l10nDe.settingsAlarmDelayDecrease);
    expect(_iconButton(tester, minus).onPressed, isNull);
    await _tapVisible(tester, find.text(l10nDe.settingsDefaults));
    await _tapVisible(tester, find.text(l10nDe.settingsSave));
    expect(result?.alarmDelaySeconds, 10);
  });

  _registerAlarmDelayAccessibilityTest();
}

IconButton _iconButton(WidgetTester tester, Finder tooltip) => tester.widget(
  find.ancestor(of: tooltip, matching: find.byType(IconButton)),
);

void _registerAlarmDelayAccessibilityTest() {
  testWidgets('delay control is labelled, large enough and never clipped', (
    tester,
  ) async {
    setScreenSize(tester, const Size(320, 900));
    final handle = tester.ensureSemantics();
    final slowest = AppSettings.defaults.copyWith(alarmDelaySeconds: 60);
    await _open(tester, (_) {}, initial: slowest, textScale: 2);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(_delaySlider());
    await tester.pumpAndSettle();
    // The slider merges into one node with its name (MergeSemantics).
    final merged = find.ancestor(
      of: _delaySlider(),
      matching: find.byType(MergeSemantics),
    );
    final data = tester.getSemantics(merged.first).getSemanticsData();
    expect(data.label, contains(l10nDe.settingsAlarmDelayLabel));
    expect(data.value, l10nDe.settingsSecondsValue(60));
    expect(data.decreasedValue, l10nDe.settingsSecondsValue(59));
    expect(data.flagsCollection.isSlider, isTrue);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });
}

void _registerSaveRetryTest() {
  testWidgets('failed save keeps draft open and can be retried', (
    tester,
  ) async {
    AppSettings? result;
    var attempts = 0;
    await _open(
      tester,
      (value) => result = value,
      onSave: (settings) async {
        attempts++;
        return attempts > 1;
      },
    );
    await tester.tap(find.byTooltip(l10nDe.settingsIncrease('Gelb ab')));
    await tester.ensureVisible(find.text(l10nDe.settingsSave));
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text(l10nDe.settingsSaveError), findsOneWidget);
    expect(find.text(l10nDe.settingsRetrySave), findsOneWidget);
    expect(result, isNull);

    await tester.ensureVisible(find.text(l10nDe.settingsRetrySave));
    await tester.pump();
    await tester.tap(find.text(l10nDe.settingsRetrySave));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(result?.thresholds.yellowDb, 61);
  });
}

void _registerThresholdEdgeTests() {
  testWidgets('a throwing save counts as failed and keeps the draft', (
    tester,
  ) async {
    AppSettings? result;
    await _open(
      tester,
      (value) => result = value,
      onSave: (_) async => throw Exception('storage unavailable'),
    );
    await tester.ensureVisible(find.text(l10nDe.settingsSave));
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text(l10nDe.settingsSaveError), findsOneWidget);
    expect(result, isNull);
  });

  testWidgets('lowering red onto yellow pushes yellow down', (tester) async {
    AppSettings? result;
    await _open(
      tester,
      (value) => result = value,
      initial: AppSettings.defaults.copyWith(
        thresholds: Thresholds(yellowDb: 60, redDb: 61),
      ),
    );
    await tester.tap(find.byTooltip(l10nDe.settingsDecrease('Rot ab')));
    await tester.ensureVisible(find.text(l10nDe.settingsSave));
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    expect(result?.thresholds, Thresholds(yellowDb: 59, redDb: 60));
  });

  testWidgets('raising red above yellow keeps yellow', (tester) async {
    AppSettings? result;
    await _open(
      tester,
      (value) => result = value,
      initial: AppSettings.defaults.copyWith(
        thresholds: Thresholds(yellowDb: 60, redDb: 61),
      ),
    );
    await tester.tap(find.byTooltip(l10nDe.settingsIncrease('Rot ab')));
    await tester.ensureVisible(find.text(l10nDe.settingsSave));
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    expect(result?.thresholds, Thresholds(yellowDb: 60, redDb: 62));
  });

  testWidgets('yellow cannot go below the lowest level', (tester) async {
    await _open(
      tester,
      (_) {},
      initial: AppSettings.defaults.copyWith(
        thresholds: Thresholds(yellowDb: Thresholds.minDb, redDb: 70),
      ),
    );
    final decrease = tester.widget<IconButton>(
      find
          .ancestor(
            of: find.byIcon(Icons.remove_rounded),
            matching: find.byType(IconButton),
          )
          .first,
    );
    expect(decrease.onPressed, isNull);
  });
}

/// Pushes [page] from a host route; [onResult] receives what the page
/// returned once its route is finished.
Future<void> _openPage(
  WidgetTester tester,
  SettingsPage page, {
  required ValueChanged<AppSettings?> onResult,
}) async {
  await tester.pumpWidget(
    testApp(
      Builder(
        builder: (context) => FilledButton(
          onPressed: () async => onResult(
            await Navigator.push<AppSettings>(
              context,
              MaterialPageRoute(builder: (_) => page),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

ButtonStyleButton _buttonWith(WidgetTester tester, String label) =>
    tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );

void _loadFailureTests() {
  testWidgets('cancel leaves a page whose settings could not be loaded', (
    tester,
  ) async {
    var results = 0;
    AppSettings? result = AppSettings.defaults;
    await _openPage(
      tester,
      SettingsPage(
        initialSettings: AppSettings.defaults,
        onSave: (_) async => true,
        initialLoadFailed: true,
        onRetryLoad: () async => null,
      ),
      onResult: (value) {
        results++;
        result = value;
      },
    );
    expect(find.text(l10nDe.settingsLoadError), findsOneWidget);
    expect(find.text(l10nDe.settingsSave), findsNothing);

    await tester.tap(find.text(l10nDe.settingsCancel));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsNothing);
    expect(results, 1);
    expect(result, isNull);
  });

  testWidgets('a retry that finishes after the page closed changes nothing', (
    tester,
  ) async {
    final retry = Completer<AppSettings?>();
    var retries = 0;
    await _openPage(
      tester,
      SettingsPage(
        initialSettings: AppSettings.defaults,
        onSave: (_) async => true,
        initialLoadFailed: true,
        onRetryLoad: () {
          retries++;
          return retry.future;
        },
      ),
      onResult: (_) {},
    );
    await tester.tap(find.text(l10nDe.settingsRetryLoad));
    await tester.pump();
    expect(retries, 1);
    // While the retry runs, neither retry nor cancel can be pressed again.
    expect(_buttonWith(tester, l10nDe.settingsRetryLoad).onPressed, isNull);
    expect(_buttonWith(tester, l10nDe.settingsCancel).onPressed, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    retry.complete(AppSettings.defaults);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(SettingsPage), findsNothing);
  });
}

void _closedPageTests() {
  testWidgets('a double tap on save stores the draft only once', (
    tester,
  ) async {
    final save = Completer<bool>();
    var saves = 0;
    AppSettings? result;
    await _open(
      tester,
      (value) => result = value,
      onSave: (_) {
        saves++;
        return save.future;
      },
    );
    await tester.ensureVisible(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    // Both taps reach the button before the page rebuilds as "saving".
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.pump();
    expect(saves, 1);

    save.complete(true);
    await tester.pumpAndSettle();
    expect(saves, 1);
    expect(result, AppSettings.defaults);
  });

  testWidgets('a save that finishes after the page closed changes nothing', (
    tester,
  ) async {
    final save = Completer<bool>();
    var results = 0;
    await _open(tester, (_) => results++, onSave: (_) => save.future);
    await tester.ensureVisible(find.text(l10nDe.settingsSave));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10nDe.settingsSave));
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    save.complete(true);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(results, 0);
  });
}
