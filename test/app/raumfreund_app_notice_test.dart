// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/app/raumfreund_app.dart';
import 'package:raumfreund/features/about/domain/app_info.dart';
import 'package:raumfreund/features/settings/application/language_controller.dart';
import 'package:raumfreund/features/settings/application/settings_controller.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';

import '../fakes/in_memory_language_repository.dart';
import '../fakes/in_memory_settings_repository.dart';
import '../fakes/in_memory_shop_repository.dart';
import '../fakes/monitor_harness.dart';
import '../shared/widgets/test_app.dart';
import '../support/winter_fixtures.dart';

final AppLocalizations _hr = lookupAppLocalizations(const Locale('hr'));

/// Longer than one notice with its animations, shorter than two.
const _oneNotice = Duration(seconds: 6);

/// Notices of the whole app: a new one replaces the visible one, so repeated
/// taps never leave a queue that follows the user to other pages.
void main() {
  testWidgets('repeated dance taps leave one notice, not a queue', (
    tester,
  ) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip(l10nDe.actionShop));
    await _settle(tester);
    for (var tap = 0; tap < 8; tap++) {
      await tester.tap(find.text(l10nDe.shopDance));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _settle(tester);
    expect(find.text(l10nDe.shopDanceReduced), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await _settle(tester);
    await _passNotice(tester);
    expect(find.text(l10nDe.measureStart), findsOneWidget);
    expect(find.text(l10nDe.shopDanceReduced), findsNothing);
  });

  testWidgets('only the last failed language write is reported', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      languages: InMemoryLanguageRepository()
        ..saveException = Exception('disk full'),
    );
    await tester.tap(find.byTooltip(l10nDe.actionSettings));
    await _settle(tester);
    for (final name in [
      l10nDe.languageEnglish,
      l10nDe.languageChinese,
      l10nDe.languageCroatian,
    ]) {
      await tester.ensureVisible(find.text(name));
      await tester.tap(find.text(name));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _settle(tester);
    expect(find.text(_hr.settingsLanguageSaveFailed), findsOneWidget);
    await _passNotice(tester);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('repeated star resets leave one notice', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip(l10nDe.actionSettings));
    await _settle(tester);
    for (var reset = 0; reset < 3; reset++) {
      await tester.ensureVisible(find.text(l10nDe.settingsResetButton));
      await tester.pump();
      await tester.tap(find.text(l10nDe.settingsResetButton));
      await _settle(tester);
      await tester.tap(find.text(l10nDe.settingsResetConfirm));
      await _settle(tester);
    }
    expect(find.text(l10nDe.settingsResetDone), findsOneWidget);
    await _passNotice(tester);
    expect(find.byType(SnackBar), findsNothing);
  });
}

/// Starts the app with Android's "Remove animations" and a level 2 wallet.
Future<void> _pumpApp(
  WidgetTester tester, {
  InMemoryLanguageRepository? languages,
}) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    RaumfreundApp(
      clock: () => Winter.nov30,
      settingsController: SettingsController(InMemorySettingsRepository()),
      languageController: LanguageController(
        languages ?? InMemoryLanguageRepository(),
      ),
      monitorController: MonitorHarness().controller,
      shopRepository: InMemoryShopRepository(StarWallet.empty().earn(5)),
      appInfoPort: const _AppInfo(),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// Lets the time of exactly one notice pass, in steps, because its timer only
/// starts with the frame after its entrance.
Future<void> _passNotice(WidgetTester tester) async {
  const step = Duration(milliseconds: 100);
  for (var passed = Duration.zero; passed < _oneNotice; passed += step) {
    await tester.pump(step);
  }
}

final class _AppInfo implements AppInfoPort {
  const _AppInfo();

  @override
  Future<AppInfo> load() async =>
      const AppInfo(versionName: '0.8.0', buildNumber: 87, gitCommit: 'abc');
}
