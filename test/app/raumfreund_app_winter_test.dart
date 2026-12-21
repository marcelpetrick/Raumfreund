// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/app/raumfreund_app.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_page.dart';
import 'package:raumfreund/features/monitor/presentation/reindeer/reindeer_character.dart';
import 'package:raumfreund/features/settings/application/settings_controller.dart';
import 'package:raumfreund/features/shop/application/shop_controller.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/season.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';
import 'package:raumfreund/features/shop/infrastructure/shared_preferences_shop_repository.dart';
import 'package:raumfreund/features/shop/presentation/shop_page.dart';

import '../fakes/fake_preferences_store.dart';
import '../fakes/in_memory_settings_repository.dart';
import '../fakes/monitor_harness.dart';
import '../shared/widgets/test_app.dart';
import '../support/winter_fixtures.dart';

typedef Repo = SharedPreferencesShopRepository;

const _owned = {SeasonalItem.reindeerHat, SeasonalItem.snow, SeasonalItem.tree};

/// Reindeer (prior pet Flocke) with hat and snow, switched on in [year].
StarWallet _active(int year) {
  final season = SeasonSnapshot(isWinter: true, year: year);
  return StarWallet(balance: 20, ownedSeasonal: _owned)
      .selectPet(PetKind.flocke)
      .selectPet(PetKind.reindeer, season: season)
      .toggleSeasonal(SeasonalItem.reindeerHat, season)
      .toggleSeasonal(SeasonalItem.snow, season);
}

/// One device: its persistent store survives app restarts.
final class _Device {
  _Device([StarWallet? wallet])
    : store = FakePreferencesStore({
        if (wallet != null) Repo.snapshotKey: jsonEncode(Repo.encode(wallet)),
      });

  _Device.raw(Map<String, Object?> snapshot)
    : store = FakePreferencesStore({Repo.snapshotKey: jsonEncode(snapshot)});

  final FakePreferencesStore store;
  int clockCalls = 0;

  Object? get raw => store.values[Repo.snapshotKey];

  StarWallet get stored => Repo.decode(raw);

  /// Starts a fresh app instance; [dates] are returned by successive clock
  /// reads (the last one repeats).
  Future<void> start(WidgetTester tester, List<DateTime> dates) async {
    clockCalls = 0;
    await tester.pumpWidget(
      RaumfreundApp(
        key: UniqueKey(),
        settingsController: SettingsController(InMemorySettingsRepository()),
        monitorController: MonitorHarness().controller,
        shopRepository: Repo(openStore: () async => store),
        clock: () =>
            dates[clockCalls++ < dates.length
                ? clockCalls - 1
                : dates.length - 1],
      ),
    );
    await _settle(tester);
  }
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

PetKind _shownPet(WidgetTester tester) =>
    tester.widget<MonitorPage>(find.byType(MonitorPage)).data.pet;

int? _shownStars(WidgetTester tester) =>
    tester.widget<MonitorPage>(find.byType(MonitorPage)).data.walletStars;

Future<ShopController> _openShop(WidgetTester tester) async {
  await tester.tap(find.byTooltip(l10nDe.actionShop));
  await _settle(tester);
  return tester.widget<ShopPage>(find.byType(ShopPage)).controller;
}

void main() {
  _boundaryTests();
  _restartTests();
  _robustnessTests();
  _sceneTests();
}

void _boundaryTests() {
  testWidgets('30 November hides last season and refuses winter (S01)', (
    tester,
  ) async {
    final device = _Device(_active(2025));
    await device.start(tester, [Winter.nov30]);
    expect(_shownPet(tester), PetKind.flocke);
    expect(device.stored.hasSeasonalSelection, isFalse);
    expect(device.stored.ownedSeasonal, _owned);
    final shop = await _openShop(tester);
    expect(shop.season.isWinter, isFalse);
    expect(shop.selectPet(PetKind.reindeer), isFalse);
    expect(
      shop.buySeasonal(SeasonalItem.candles).failure,
      PurchaseFailure.outOfSeason,
    );
    expect(shop.toggleSeasonal(SeasonalItem.snow), isFalse);
  });

  testWidgets('1 December offers the free reindeer, kept to 31 December', (
    tester,
  ) async {
    final device = _Device();
    await device.start(tester, [Winter.dec1]);
    final shop = await _openShop(tester);
    expect(shop.season, Winter.season2026);
    expect(shop.selectPet(PetKind.reindeer), isTrue);
    await shop.flush();
    expect(device.stored.selectedPet, PetKind.reindeer);
    expect(device.stored.balance, 0);
    expect(device.stored.seasonYear, 2026);
    final raw = device.raw;
    await device.start(tester, [Winter.dec31]);
    expect(_shownPet(tester), PetKind.reindeer);
    expect(device.raw, raw);
  });

  testWidgets('a session crossing a boundary keeps its season (S06)', (
    tester,
  ) async {
    final device = _Device(_active(2026));
    await device.start(tester, [Winter.dec31, Winter.jan1]);
    final shop = await _openShop(tester);
    expect(device.clockCalls, 1);
    expect(shop.season, Winter.season2026);
    expect(shop.buySeasonal(SeasonalItem.candles).isSuccess, isTrue);
    expect(shop.toggleSeasonal(SeasonalItem.candles), isTrue);
    await shop.flush();
    expect(device.clockCalls, 1);
    expect(device.stored.selectedPet, PetKind.reindeer);
    await device.start(tester, [Winter.jan1]);
    expect(_shownPet(tester), PetKind.flocke);
    expect(device.stored.ownedSeasonal, {..._owned, SeasonalItem.candles});

    final november = _Device(StarWallet(balance: 3));
    await november.start(tester, [Winter.nov30, Winter.dec1]);
    final offSeason = await _openShop(tester);
    expect(offSeason.selectPet(PetKind.reindeer), isFalse);
    expect(november.clockCalls, 1);
  });
}

void _restartTests() {
  testWidgets('1 January restores the prior pet, later restarts stay clean', (
    tester,
  ) async {
    final device = _Device(_active(2026));
    await device.start(tester, [Winter.jan1]);
    expect(_shownPet(tester), PetKind.flocke);
    expect(_shownStars(tester), 20);
    final cleared = device.stored;
    expect(cleared.equippedSeasonal, isEmpty);
    expect(cleared.ownedSeasonal, _owned);
    expect(cleared.balance, 20);
    final raw = device.raw;
    await device.start(tester, [DateTime(2027, 3, 5)]);
    expect(device.raw, raw);
    await device.start(tester, [Winter.nextDec]);
    expect(_shownPet(tester), PetKind.flocke);
    expect(device.raw, raw);
    final shop = await _openShop(tester);
    expect(shop.wallet.ownedSeasonal, _owned);
    expect(shop.wallet.equippedSeasonal, isEmpty);
    expect(
      shop.buySeasonal(SeasonalItem.tree).failure,
      PurchaseFailure.alreadyOwned,
    );
    expect(shop.toggleSeasonal(SeasonalItem.tree), isTrue);
  });

  testWidgets('a later December without off-season start is cleared (S09)', (
    tester,
  ) async {
    final device = _Device(_active(2026));
    await device.start(tester, [Winter.nextDec]);
    expect(_shownPet(tester), PetKind.flocke);
    expect(device.stored.hasSeasonalSelection, isFalse);
    expect(device.stored.ownedSeasonal, _owned);
  });
}

void _robustnessTests() {
  testWidgets('a failed cleanup save shows clean state, retried next start', (
    tester,
  ) async {
    final device = _Device(_active(2026));
    final raw = device.raw;
    device.store.rejectedKeys.add(Repo.snapshotKey);
    await device.start(tester, [Winter.jan1]);
    expect(_shownPet(tester), PetKind.flocke);
    expect(device.raw, raw);
    final shop = await _openShop(tester);
    expect(shop.saveFailed, isTrue);
    expect(shop.wallet.hasSeasonalSelection, isFalse);
    device.store.rejectedKeys.clear();
    await device.start(tester, [Winter.jan1]);
    expect(device.stored.hasSeasonalSelection, isFalse);
    expect(device.stored.ownedSeasonal, _owned);
  });

  testWidgets('the startup cleanup keeps unknown owned ids on disk', (
    tester,
  ) async {
    final device = _Device.raw({
      'schemaVersion': Repo.schemaVersion,
      'balance': 5,
      'totalEarned': 30,
      'selectedPet': 'reindeer',
      'priorPet': 'mia',
      'seasonYear': 2026,
      'ownedSeasonal': ['snow', 'snowman'],
      'equippedSeasonal': ['snow', 'snowman'],
    });
    await device.start(tester, [Winter.jan1]);
    final json = jsonDecode(device.raw! as String) as Map<String, Object?>;
    expect(json['ownedSeasonal'], unorderedEquals(['snow', 'snowman']));
    expect(json['equippedSeasonal'], isEmpty);
    expect(json['selectedPet'], 'mia');
    expect(json['balance'], 5);
  });

  testWidgets('wallets of earlier versions start afresh, with Mia', (
    tester,
  ) async {
    for (final version in [1, 2, 3, 4]) {
      for (final date in [Winter.dec1, Winter.jan1]) {
        final snapshot = {
          'schemaVersion': version,
          'balance': 12,
          'totalEarned': 30,
          'owned': ['bow'],
          'equipped': ['bow'],
          'selectedPet': 'flocke',
        };
        final device = _Device.raw(snapshot);
        await device.start(tester, [date]);
        expect(_shownStars(tester), 0);
        expect(_shownPet(tester), PetKind.mia);
        // Merely starting the app writes nothing.
        expect(device.raw, jsonEncode(snapshot));
      }
    }
  });
}

/// Taps the action button on the shop card of [item].
Future<void> _tapCard(WidgetTester tester, SeasonalItem item) async {
  final button = find.descendant(
    of: find.byKey(ValueKey(item)),
    matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
  );
  await tester.ensureVisible(button);
  await _settle(tester);
  await tester.tap(button);
  await _settle(tester);
}

void _sceneTests() {
  testWidgets('bought in the shop, placed, shown on the monitor, gone in '
      'January', (tester) async {
    final device = _Device(StarWallet(balance: 50));
    await device.start(tester, [Winter.dec1]);
    await _openShop(tester);
    await tester.ensureVisible(find.text(l10nDe.shopPetRudi));
    await _settle(tester);
    await tester.tap(find.text(l10nDe.shopPetRudi));
    await _settle(tester);
    await _tapCard(tester, SeasonalItem.tree);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10nDe.shopConfirmBuy),
      ),
    );
    await _settle(tester);
    await _tapCard(tester, SeasonalItem.tree);
    await tester.tap(find.byType(BackButton));
    await _settle(tester);
    final data = tester.widget<MonitorPage>(find.byType(MonitorPage)).data;
    expect(data.pet, PetKind.reindeer);
    expect(data.seasonal, {SeasonalItem.tree});
    expect(data.walletStars, 10);
    expect(find.byType(ReindeerCharacter), findsOneWidget);
    expect(
      find.bySemanticsLabel(l10nDe.winterSceneLabel(l10nDe.winterTree)),
      findsOneWidget,
    );

    await device.start(tester, [Winter.jan1]);
    expect(find.byType(ReindeerCharacter), findsNothing);
    expect(
      tester.widget<MonitorPage>(find.byType(MonitorPage)).data.seasonal,
      isEmpty,
    );
    expect(device.stored.ownedSeasonal, {SeasonalItem.tree});
  });
}
