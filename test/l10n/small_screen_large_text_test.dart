// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/about/domain/app_info.dart';
import 'package:raumfreund/features/about/presentation/about_page.dart';
import 'package:raumfreund/features/settings/domain/app_language.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';
import 'package:raumfreund/features/shop/presentation/shop_item_parts.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';

import '../shared/widgets/test_app.dart';

const Size _smallPhone = Size(320, 568);

/// Dialogs and the far end of long pages at doubled text size on a small
/// phone, in every language.
void main() {
  for (final language in AppLanguage.values) {
    final locale = Locale(language.code);
    final l10n = lookupAppLocalizations(locale);

    testWidgets('dialogs are usable in ${language.code}', (tester) async {
      await _pump(tester, locale, _settings);
      await tester.ensureVisible(find.text(l10n.settingsResetButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.settingsResetButton));
      await _expectUsable(tester, l10n.settingsResetConfirmBody);

      final minus = find.byTooltip(
        l10n.settingsDecrease(l10n.settingsRedLabel),
      );
      await tester.ensureVisible(minus);
      await tester.pumpAndSettle();
      await tester.tap(minus);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await _expectUsable(tester, l10n.settingsUnsavedBody);

      await _pump(tester, locale, _purchase);
      await tester.tap(find.text('buy'));
      await _expectUsable(
        tester,
        l10n.shopConfirmTitle(l10n.winterNativity, l10n.shopPrice(12)),
      );
    });

    testWidgets('the whole About page fits in ${language.code}', (
      tester,
    ) async {
      await _pump(tester, locale, const AboutPage(info: _info));
      await tester.scrollUntilVisible(
        find.text(l10n.aboutLicensesButton),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}

final SettingsPage _settings = SettingsPage(
  initialSettings: AppSettings.defaults,
  onSave: (_) async => true,
  onResetStars: () async => StarResetResult.done,
);

final Widget _purchase = Scaffold(
  body: Builder(
    builder: (context) => TextButton(
      onPressed: () => confirmPurchase(
        context,
        name: AppLocalizations.of(context).winterNativity,
        price: 12,
      ),
      child: const Text('buy'),
    ),
  ),
);

const AppInfo _info = AppInfo(
  versionName: '0.8.0',
  buildNumber: 87,
  gitCommit: 'abc1234',
);

Future<void> _pump(WidgetTester tester, Locale locale, Widget page) async {
  setScreenSize(tester, _smallPhone);
  await tester.pumpWidget(
    testApp(page, scaffold: false, textScale: 2, locale: locale),
  );
  await tester.pumpAndSettle();
}

/// The open dialog can show [text] to its end and has all buttons on screen;
/// then dismisses it.
Future<void> _expectUsable(WidgetTester tester, String text) async {
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  final dialog = find.byType(AlertDialog);
  final screen = Offset.zero & _smallPhone;
  final buttons = find.descendant(
    of: dialog,
    matching: find.bySubtype<ButtonStyleButton>(),
  );
  expect(buttons, findsNWidgets(2));
  for (final button in buttons.evaluate()) {
    final rect = tester.getRect(find.byWidget(button.widget));
    expect(screen.intersect(rect), rect, reason: '${button.widget}');
  }
  final body = find.descendant(of: dialog, matching: find.text(text));
  final view = find.descendant(of: dialog, matching: find.byType(Scrollable));
  await tester.drag(view.first, const Offset(0, -2000));
  await tester.pumpAndSettle();
  expect(
    tester.getRect(body).bottom,
    lessThanOrEqualTo(tester.getRect(view.first).bottom),
  );
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  expect(dialog, findsNothing);
}
