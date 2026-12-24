// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

// Issue #21 ("max threshold can't be lowered"): Save is below the fold on a
// phone, so after lowering red the user scrolls down, often with the finger
// on one of the wide sliders. That scroll must not change any setting.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';

import '../../../shared/widgets/test_app.dart';

void main() {
  const straight = Offset(0, -15);
  const slanted = Offset(4, -15);
  for (final (index, name, step) in const [
    (0, 'yellow', straight),
    (1, 'red', straight),
    (1, 'red', slanted),
    (2, 'correction', straight),
    (3, 'alarm delay', straight),
  ]) {
    final kind = step == slanted ? 'slanted' : 'straight';
    testWidgets('a $kind scroll from the $name slider changes nothing', (
      tester,
    ) async {
      final saves = await _open(tester);
      await tester.tap(
        find.byTooltip(l10nDe.settingsDecrease(l10nDe.settingsRedLabel)),
      );
      await tester.pumpAndSettle();

      await _scrollFrom(tester, find.byType(Slider).at(index), step);

      final save = find.text(l10nDe.settingsSave);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        saves.single,
        AppSettings.defaults.copyWith(
          thresholds: Thresholds(yellowDb: 60, redDb: 79),
        ),
      );
    });
  }

  testWidgets('a drag beside the thumb lowers red from its value', (
    tester,
  ) async {
    await _open(tester);
    final red = find.byType(Slider).at(1);
    final rect = tester.getRect(red);
    final gesture = await tester.startGesture(
      Offset(rect.left + 100, rect.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.widget<Slider>(red).value, 80);
    for (var step = 0; step < 6; step++) {
      await gesture.moveBy(const Offset(-5, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      tester.widget<Slider>(red).value,
      allOf(lessThan(80), greaterThan(60)),
    );
  });
}

/// Rests a finger on [slider], right of its thumb, and then swipes up in ten
/// moves of [step].
Future<void> _scrollFrom(
  WidgetTester tester,
  Finder slider,
  Offset step,
) async {
  await tester.ensureVisible(slider);
  await tester.pumpAndSettle();
  final page = tester.state<ScrollableState>(
    find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    ),
  );
  final before = page.position.pixels;
  final rect = tester.getRect(slider);
  final gesture = await tester.startGesture(
    Offset(rect.right - 60, rect.center.dy),
  );
  // A slider hears of a touch after 100 ms, even if the page then scrolls.
  await tester.pump(const Duration(milliseconds: 150));
  for (var move = 0; move < 10; move++) {
    await gesture.moveBy(step);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
  expect(page.position.pixels, greaterThan(before), reason: 'page scrolled');
}

/// Opens Settings with the default limits (60 / 80 dB) on a phone; returns
/// the list that collects what is saved.
Future<List<AppSettings>> _open(WidgetTester tester) async {
  setScreenSize(tester, const Size(360, 740));
  final saves = <AppSettings>[];
  await tester.pumpWidget(
    testApp(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => SettingsPage(
                initialSettings: AppSettings.defaults,
                onSave: (settings) async {
                  saves.add(settings);
                  return true;
                },
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return saves;
}
