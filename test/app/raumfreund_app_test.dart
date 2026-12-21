// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/app/raumfreund_app.dart';
import 'package:raumfreund/features/about/domain/app_info.dart';
import 'package:raumfreund/features/monitor/application/monitor_controller.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_character.dart';
import 'package:raumfreund/features/settings/application/settings_controller.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';
import 'package:raumfreund/features/shop/presentation/shop_page.dart';

import '../fakes/in_memory_settings_repository.dart';
import '../fakes/in_memory_shop_repository.dart';
import '../fakes/monitor_harness.dart';
import '../shared/widgets/test_app.dart';
import '../support/winter_fixtures.dart';

void main() {
  testWidgets('measurement stays disabled until stored settings are applied', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository();
    repository.gate = Completer<void>();
    final monitor = MonitorHarness();
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(repository),
        monitorController: monitor.controller,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await tester.pump();

    expect(_measurementButton(tester).onPressed, isNull);
    expect(monitor.source.startCalls, isEmpty);

    repository.gate!.complete();
    await _finishAsyncWork(tester);
    expect(_measurementButton(tester).onPressed, isNotNull);
  });

  _moreAppTests();
}

void _moreAppTests() {
  testWidgets('rapid secondary actions open only one route', (tester) async {
    final monitor = MonitorHarness();
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorController: monitor.controller,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);

    final settingsAction = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.settings_rounded),
    );
    final aboutAction = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.info_outline_rounded),
    );
    settingsAction.onPressed!();
    aboutAction.onPressed!();
    await _finishAsyncWork(tester);
    expect(find.byType(SettingsPage), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await _finishAsyncWork(tester);
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.text(l10nDe.appTitle), findsOneWidget);
  });
  testWidgets('a recorder without readings ends in a retryable error', (
    tester,
  ) async {
    final monitor = MonitorHarness();
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorController: monitor.controller,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);
    await tester.tap(find.text(l10nDe.measureStart));
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.measureStop), findsOneWidget);

    monitor.scheduler.elapse(MonitorController.firstReadingTimeout);
    await _finishWithRealAsync(tester);
    expect(find.text(l10nDe.errorNoReadingsBody), findsOneWidget);
    // The explanation is long; on the small test screen the page scrolls.
    await tester.ensureVisible(find.text(l10nDe.errorRetry));
    await tester.tap(find.text(l10nDe.errorRetry));
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.measureStop), findsOneWidget);
    expect(monitor.source.startCalls, [1, 2]);
  });
  testWidgets('the monitor says when the star test mode is on', (tester) async {
    // The app applies the stored settings to the monitor after loading.
    final quick = AppSettings.defaults.copyWith(quickStarModeEnabled: true);
    final monitor = MonitorHarness();
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(
          InMemorySettingsRepository(quick),
        ),
        monitorController: monitor.controller,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.starsHintQuickTest), findsOneWidget);
  });
  _shopTests();
  _levelUpTests();
  _walletFailureTests();
  _sleepTest();
  _sleepNavigationTest();
}

void _sleepNavigationTest() {
  testWidgets('opening Settings while Mia wakes up does not restart', (
    tester,
  ) async {
    final binding = tester.binding;
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    final monitor = MonitorHarness();
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorController: monitor.controller,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);
    await tester.tap(find.text(l10nDe.measureStart));
    await _finishAsyncWork(tester);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await _finishWithRealAsync(tester);
    monitor.source.holdStart = true;
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.statusWaking), findsOneWidget);

    await tester.tap(find.byTooltip(l10nDe.actionSettings));
    await _finishWithRealAsync(tester);
    expect(find.byType(SettingsPage), findsOneWidget);
    monitor.source.completeStart();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await _finishWithRealAsync(tester);
    expect(find.text(l10nDe.measureStart), findsOneWidget);
    expect(monitor.source.recordingSession, isNull);
    expect(monitor.source.startCalls, [1, 2]);
  });
}

void _sleepTest() {
  testWidgets('Mia sleeps in the background and wakes up measuring', (
    tester,
  ) async {
    final binding = tester.binding;
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    final monitor = MonitorHarness();
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorController: monitor.controller,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);
    await tester.tap(find.text(l10nDe.measureStart));
    await _finishAsyncWork(tester);
    KittyMood mood() =>
        tester.widget<KittyCharacter>(find.byType(KittyCharacter)).mood;

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await _finishWithRealAsync(tester);
    expect(find.text(l10nDe.statusSleeping), findsOneWidget);
    expect(mood(), KittyMood.sleeping);
    expect(monitor.screen.isOn, isFalse);

    monitor.source.holdStart = true;
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.statusWaking), findsOneWidget);
    expect(mood(), KittyMood.sleeping);

    monitor.source.completeStart();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.measureStop), findsOneWidget);
    expect(mood(), KittyMood.idle);
    expect(monitor.source.startCalls, [1, 2]);
  });
}

void _shopTests() {
  testWidgets('the shop action stops a measurement and does not restart it', (
    tester,
  ) async {
    final monitor = MonitorHarness();
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorController: monitor.controller,
        shopRepository: InMemoryShopRepository(),
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);
    await tester.tap(find.text(l10nDe.measureStart));
    await _finishAsyncWork(tester);
    expect(monitor.source.startCalls, hasLength(1));
    expect(find.text(l10nDe.measureStop), findsOneWidget);

    await tester.tap(find.byTooltip(l10nDe.actionShop));
    await _finishWithRealAsync(tester);
    expect(find.byType(ShopPage), findsOneWidget);
    expect(monitor.source.stopCalls, 1);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.measureStart), findsOneWidget);
    expect(monitor.source.startCalls, hasLength(1));
  });

  testWidgets('earned stars reach the wallet and equipped items reach Mia', (
    tester,
  ) async {
    final repository = InMemoryShopRepository(
      StarWallet(
        balance: 2,
        owned: {KittyAccessory.bow},
        equipped: {KittyAccessory.bow},
      ),
    );
    late MonitorHarness monitor;
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorFactory: (onStarEarned) {
          monitor = MonitorHarness(onStarEarned: onStarEarned);
          return monitor.controller;
        },
        shopRepository: repository,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);
    expect(
      tester.widget<KittyCharacter>(find.byType(KittyCharacter)).accessories,
      {KittyAccessory.bow},
    );

    expect(find.text(l10nDe.starsInShop(2)), findsOneWidget);

    await tester.tap(find.text(l10nDe.measureStart));
    await _finishAsyncWork(tester);
    monitor.readings(greenDbfs, 601);
    await _finishAsyncWork(tester);
    expect(repository.stored.balance, 3);
    // The visible slot says "Neuer Stern!" right after the earn.
    expect(find.text(l10nDe.starsJustEarned), findsOneWidget);
    monitor.readings(redDbfs, 11);
    await _finishAsyncWork(tester);
    expect(repository.stored.balance, 3);

    await tester.tap(find.byTooltip(l10nDe.actionShop));
    await _finishWithRealAsync(tester);
    expect(find.text(l10nDe.shopBalance(3)), findsOneWidget);
  });
}

void _levelUpTests() {
  testWidgets('earning a star announces a new level during measurement', (
    tester,
  ) async {
    final repository = InMemoryShopRepository(StarWallet(balance: 4));
    late MonitorHarness monitor;
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorFactory: (onStarEarned) {
          monitor = MonitorHarness(onStarEarned: onStarEarned);
          return monitor.controller;
        },
        shopRepository: repository,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);
    await tester.tap(find.text(l10nDe.measureStart));
    await _finishAsyncWork(tester);
    monitor.readings(greenDbfs, 601);
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.levelUpMessage(2)), findsOneWidget);
    expect(repository.stored.totalEarned, 5);
  });
}

void _walletFailureTests() {
  testWidgets('the monitor shows no total while the wallet fails to load', (
    tester,
  ) async {
    final repository = InMemoryShopRepository()
      ..loadException = Exception('storage down');
    await tester.pumpWidget(
      RaumfreundApp(
        clock: () => Winter.nov30,
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorFactory: (onStarEarned) =>
            MonitorHarness(onStarEarned: onStarEarned).controller,
        shopRepository: repository,
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await _finishAsyncWork(tester);

    expect(find.text(l10nDe.starsCount(0)), findsNothing);
    expect(find.textContaining('Sternenladen'), findsNothing);

    // While measuring, the count shows without a total.
    await tester.tap(find.text(l10nDe.measureStart));
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.starsCount(0)), findsOneWidget);
    expect(find.textContaining('Sternenladen'), findsNothing);
  });
}

FilledButton _measurementButton(WidgetTester tester) =>
    tester.widget(find.widgetWithText(FilledButton, l10nDe.measureStart));

/// Stopping a live measurement cancels a real stream subscription whose
/// future completes outside of FakeAsync, so the test must let real time pass.
Future<void> _finishWithRealAsync(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await _finishAsyncWork(tester);
}

Future<void> _finishAsyncWork(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

final class _FakeAppInfoPort implements AppInfoPort {
  const _FakeAppInfoPort();

  @override
  Future<AppInfo> load() async =>
      const AppInfo(versionName: '0.1.0', buildNumber: 12, gitCommit: 'test');
}
