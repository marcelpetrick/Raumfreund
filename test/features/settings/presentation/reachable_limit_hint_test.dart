// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/settings/domain/app_language.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';

import '../../../shared/widgets/test_app.dart';

AppSettings _settings(int yellow, int red, {int correction = 0}) =>
    AppSettings.defaults.copyWith(
      thresholds: Thresholds(yellowDb: yellow, redDb: red),
      calibrationCorrectionDb: correction,
    );

Future<void> _pump(
  WidgetTester tester,
  AppSettings settings, {
  ValueChanged<AppSettings>? onSaved,
  double textScale = 1,
  Locale locale = const Locale('de'),
}) async {
  setScreenSize(tester, const Size(360, 780));
  await tester.pumpWidget(
    testApp(
      SettingsPage(
        // A new draft for every call.
        key: UniqueKey(),
        initialSettings: settings,
        onSave: (saved) async {
          onSaved?.call(saved);
          return true;
        },
      ),
      scaffold: false,
      disableAnimations: true,
      textScale: textScale,
      locale: locale,
    ),
  );
  await tester.pump();
}

/// The hint naming [highest] as the highest reachable value.
Finder _hint(int highest) => find.textContaining('höchstens $highest dB');

final Finder _anyHint = find.textContaining('höchstens');

void main() {
  testWidgets('names the highest value when a limit lies above it', (
    tester,
  ) async {
    for (final (settings, highest) in [
      (_settings(60, 91), 90),
      (_settings(91, 92), 90),
      (_settings(60, 80, correction: -15), 75),
      (_settings(61, 80, correction: -30), 60),
      (_settings(60, 121, correction: 30), 120),
    ]) {
      await _pump(tester, settings);
      expect(_hint(highest), findsOneWidget, reason: '$settings');
    }
  });

  testWidgets('says nothing while both limits can be reached', (tester) async {
    for (final settings in [
      AppSettings.defaults,
      _settings(60, 90),
      _settings(60, 75, correction: -15),
      _settings(60, 120, correction: 30),
    ]) {
      await _pump(tester, settings);
      expect(_anyHint, findsNothing, reason: '$settings');
    }
  });

  testWidgets('follows the draft and never blocks saving', (tester) async {
    AppSettings? saved;
    await _pump(tester, _settings(60, 90), onSaved: (value) => saved = value);

    final plus = find.byTooltip(
      l10nDe.settingsIncrease(l10nDe.settingsRedLabel),
    );
    await tester.ensureVisible(plus);
    await tester.tap(plus);
    await tester.pump();
    expect(_hint(90), findsOneWidget);

    // The correction moves the highest value, so it changes the hint too.
    final correction = find.byType(Slider).at(2);
    tester.widget<Slider>(correction).onChanged!(-5);
    await tester.pump();
    expect(_hint(85), findsOneWidget);
    tester.widget<Slider>(correction).onChanged!(1);
    await tester.pump();
    expect(_anyHint, findsNothing);

    tester.widget<Slider>(correction).onChanged!(-15);
    await tester.pump();
    expect(_hint(75), findsOneWidget);
    final save = find.text(l10nDe.settingsSave);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    expect(saved, _settings(60, 91, correction: -15));
  });

  testWidgets('no slider moves when the hint appears', (tester) async {
    await _pump(tester, _settings(60, 80));
    final sliders = [for (var i = 0; i < 3; i++) find.byType(Slider).at(i)];
    List<Offset> places() => [for (final s in sliders) tester.getTopLeft(s)];
    final before = places();
    tester.widget<Slider>(sliders[2]).onChanged!(-15);
    await tester.pump();
    expect(_hint(75), findsOneWidget);
    expect(places(), before);
  });

  testWidgets('the hint is not spoken again at every step', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _settings(60, 91));
    expect(tester.getSemantics(_hint(90)), isSemantics(isLiveRegion: false));
    semantics.dispose();
  });

  testWidgets('fits in every language at double text size', (tester) async {
    for (final language in AppLanguage.values) {
      await _pump(
        tester,
        _settings(60, 80, correction: -15),
        textScale: 2,
        locale: Locale(language.code),
      );
      expect(tester.takeException(), isNull, reason: language.code);
      expect(find.textContaining('75 dB'), findsOneWidget);
    }
  });
}
