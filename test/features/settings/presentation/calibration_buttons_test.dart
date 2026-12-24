// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/settings/domain/app_language.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';

import '../../../goldens/golden_fonts.dart';
import '../../../shared/widgets/test_app.dart';

/// The minus and plus buttons of the correction, for people who can tap but
/// not drag. The real font is loaded, because the box font of the tests is
/// about twice as wide and would always break the label.
void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('the buttons change the correction by 1 dB and save it', (
    tester,
  ) async {
    final saves = await _pump(tester);
    await _tap(tester, _plus(l10nDe));
    await _tap(tester, _plus(l10nDe));
    expect(find.text('+2 dB'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await _tap(tester, _minus(l10nDe));
    }
    expect(find.text('-1 dB'), findsOneWidget);
    await _tap(tester, find.text(l10nDe.settingsSave));
    expect(
      saves.single,
      AppSettings.defaults.copyWith(calibrationCorrectionDb: -1),
    );
  });

  testWidgets('each button is disabled at its limit', (tester) async {
    for (final (correction, minus, plus) in const [
      (AppSettings.minCalibrationDb, false, true),
      (0, true, true),
      (AppSettings.maxCalibrationDb, true, false),
    ]) {
      await _pump(tester, correction: correction);
      expect(_enabled(tester, _minus(l10nDe)), minus, reason: '$correction');
      expect(_enabled(tester, _plus(l10nDe)), plus, reason: '$correction');
    }
  });

  for (final language in AppLanguage.values) {
    for (final scale in const [1.0, 1.3, 2.0]) {
      testWidgets('usable on a small phone in ${language.code} at ${scale}x', (
        tester,
      ) async {
        await _pump(tester, language: language, scale: scale, correction: 29);
        final l10n = lookupAppLocalizations(Locale(language.code));
        await _tap(tester, _plus(l10n));
        expect(tester.takeException(), isNull);

        final label = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(l10n.settingsCalibrationLabel),
            matching: find.byType(RichText),
          ),
        );
        expect(
          label.getMaxIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(label.constraints.maxWidth),
          reason: 'the label stays on one line',
        );
        for (final button in [_minus(l10n), _plus(l10n)]) {
          final size = tester.getSize(_iconButton(button));
          expect(size.shortestSide, greaterThanOrEqualTo(48));
        }
      });
    }
  }
}

Finder _minus(AppLocalizations l10n) =>
    find.byTooltip(l10n.settingsDecrease(l10n.settingsCalibrationLabel));

Finder _plus(AppLocalizations l10n) =>
    find.byTooltip(l10n.settingsIncrease(l10n.settingsCalibrationLabel));

Finder _iconButton(Finder tooltip) =>
    find.ancestor(of: tooltip, matching: find.byType(IconButton));

bool _enabled(WidgetTester tester, Finder tooltip) =>
    tester.widget<IconButton>(_iconButton(tooltip)).onPressed != null;

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Shows Settings on a small phone; returns the list that collects what is
/// saved.
Future<List<AppSettings>> _pump(
  WidgetTester tester, {
  AppLanguage language = AppLanguage.german,
  double scale = 1,
  int correction = 0,
}) async {
  setScreenSize(tester, const Size(320, 568));
  final saves = <AppSettings>[];
  await tester.pumpWidget(
    testApp(
      SettingsPage(
        // A new draft for every call.
        key: UniqueKey(),
        initialSettings: AppSettings.defaults.copyWith(
          calibrationCorrectionDb: correction,
        ),
        onSave: (settings) async {
          saves.add(settings);
          return true;
        },
      ),
      scaffold: false,
      textScale: scale,
      locale: Locale(language.code),
    ),
  );
  await tester.pumpAndSettle();
  return saves;
}
