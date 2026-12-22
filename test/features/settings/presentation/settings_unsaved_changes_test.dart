// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';

import '../../../shared/widgets/test_app.dart';

final Finder _redMinus = find.byTooltip(
  l10nDe.settingsDecrease(l10nDe.settingsRedLabel),
);

/// Leaving Settings with the back arrow while edits are unsaved.
void main() {
  testWidgets('back without changes leaves at once', (tester) async {
    final saves = await _open(tester);
    await _back(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SettingsPage), findsNothing);
    expect(saves, isEmpty);
  });

  testWidgets('back after lowering red offers to save it', (tester) async {
    final saves = await _open(tester);
    await _lowerRed(tester);
    await _back(tester);
    expect(find.text(l10nDe.settingsUnsavedTitle), findsOneWidget);
    await _answer(tester, l10nDe.settingsSave);
    expect(find.byType(SettingsPage), findsNothing);
    expect(
      saves.single.thresholds.redDb,
      AppSettings.defaults.thresholds.redDb - 1,
    );
  });

  testWidgets('discarding leaves without saving', (tester) async {
    final saves = await _open(tester);
    await _lowerRed(tester);
    await _back(tester);
    await _answer(tester, l10nDe.settingsUnsavedDiscard);
    expect(find.byType(SettingsPage), findsNothing);
    expect(saves, isEmpty);
  });

  testWidgets('dismissing the question keeps the edits', (tester) async {
    final saves = await _open(tester);
    await _lowerRed(tester);
    await _back(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);
    await _back(tester);
    await _answer(tester, l10nDe.settingsSave);
    expect(saves, hasLength(1));
  });

  testWidgets('a failed save keeps the page and shows the error', (
    tester,
  ) async {
    await _open(tester, succeeds: false);
    await _lowerRed(tester);
    await _back(tester);
    await _answer(tester, l10nDe.settingsSave);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text(l10nDe.settingsSaveError).hitTestable(), findsOneWidget);
  });
}

Future<List<AppSettings>> _open(
  WidgetTester tester, {
  bool succeeds = true,
}) async {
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
                  return succeeds;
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

Future<void> _lowerRed(WidgetTester tester) async {
  await tester.ensureVisible(_redMinus);
  await tester.pumpAndSettle();
  await tester.tap(_redMinus);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

Future<void> _answer(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}
