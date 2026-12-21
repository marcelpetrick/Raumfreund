// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/shop/application/shop_controller.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/season.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';

import '../../../fakes/in_memory_shop_repository.dart';
import '../../../support/winter_fixtures.dart';

/// A wallet with the reindeer (prior pet Flocke) and winter items switched
/// on in winter 2026.
StarWallet activeWinter() =>
    StarWallet(
          balance: 20,
          ownedSeasonal: {SeasonalItem.reindeerHat, SeasonalItem.snow},
        )
        .selectPet(PetKind.flocke)
        .selectPet(PetKind.reindeer, season: Winter.season2026)
        .toggleSeasonal(SeasonalItem.reindeerHat, Winter.season2026)
        .toggleSeasonal(SeasonalItem.snow, Winter.season2026);

ShopController controllerFor(
  InMemoryShopRepository repository,
  SeasonSnapshot season,
) {
  final controller = ShopController(repository, season: season);
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  _seasonTests();
  _reconcileTests();
  _operationTests();
}

void _seasonTests() {
  test('the season defaults to the current local date', () {
    final controller = ShopController(InMemoryShopRepository());
    addTearDown(controller.dispose);
    expect(controller.season, SeasonSnapshot.fromDate(DateTime.now()));
  });
}

void _reconcileTests() {
  group('load reconciles', () {
    test(
      'off season before anyone sees the wallet, and saves it (S04)',
      () async {
        final repository = InMemoryShopRepository(activeWinter());
        final controller = controllerFor(repository, Winter.january);
        final seen = <StarWallet>[];
        controller.addListener(() => seen.add(controller.wallet));
        await controller.load();
        await controller.flush();
        expect(seen.where((w) => w.hasSeasonalSelection), isEmpty);
        expect(controller.wallet.selectedPet, PetKind.flocke);
        expect(controller.wallet.equippedSeasonal, isEmpty);
        expect(controller.wallet.ownedSeasonal, activeWinter().ownedSeasonal);
        expect(controller.wallet.balance, 20);
        expect(repository.saves, [controller.wallet]);
        expect(repository.stored, controller.wallet);
      },
    );

    test('a valid configuration of the same season is kept (P01)', () async {
      final repository = InMemoryShopRepository(activeWinter());
      final controller = controllerFor(repository, Winter.season2026);
      await controller.load();
      await controller.flush();
      expect(controller.wallet, activeWinter());
      expect(repository.saves, isEmpty);
    });

    test('a stale December is cleared (S09)', () async {
      final repository = InMemoryShopRepository(activeWinter());
      final controller = controllerFor(repository, Winter.season2027);
      await controller.load();
      await controller.flush();
      expect(controller.wallet.hasSeasonalSelection, isFalse);
      expect(controller.selectPet(PetKind.reindeer), isTrue);
      expect(controller.wallet.seasonYear, 2027);
    });

    test(
      'stars earned while loading merge with the reconciled wallet',
      () async {
        final repository = InMemoryShopRepository(activeWinter())
          ..loadGate = Completer<void>();
        final controller = controllerFor(repository, Winter.january);
        final loading = controller.load();
        controller.earn(2);
        repository.loadGate!.complete();
        await loading;
        await controller.flush();
        expect(controller.wallet.balance, 22);
        expect(controller.wallet.selectedPet, PetKind.flocke);
        expect(repository.saves, hasLength(1));
        expect(repository.stored, controller.wallet);
      },
    );

    test('a failed load neither reconciles nor saves; a retry does', () async {
      final repository = InMemoryShopRepository(activeWinter())
        ..loadException = const FormatException('storage');
      final controller = controllerFor(repository, Winter.january);
      await controller.load();
      await controller.flush();
      expect(repository.saves, isEmpty);
      expect(controller.wallet, StarWallet.empty());
      repository.loadException = null;
      await controller.retryPending();
      await controller.flush();
      expect(repository.stored.selectedPet, PetKind.flocke);
      expect(repository.stored.hasSeasonalSelection, isFalse);
    });

    test('a failed save of the cleanup is retried, never lost', () async {
      final repository = InMemoryShopRepository(activeWinter())
        ..saveException = const FormatException('disk');
      final controller = controllerFor(repository, Winter.january);
      await controller.load();
      await controller.flush();
      expect(controller.saveFailed, isTrue);
      expect(controller.wallet.hasSeasonalSelection, isFalse);
      expect(repository.stored, activeWinter());
      repository.saveException = null;
      await controller.retryPending();
      expect(controller.saveFailed, isFalse);
      expect(repository.stored, controller.wallet);
      expect(repository.stored.ownedSeasonal, activeWinter().ownedSeasonal);
    });
  });
}

void _operationTests() {
  group('seasonal operations', () {
    test('are refused until the wallet has loaded', () async {
      final repository = InMemoryShopRepository(StarWallet(balance: 50))
        ..loadGate = Completer<void>();
      final controller = controllerFor(repository, Winter.season2026);
      final loading = controller.load();
      expect(
        controller.buySeasonal(SeasonalItem.snow).failure,
        PurchaseFailure.notReady,
      );
      expect(controller.toggleSeasonal(SeasonalItem.snow), isFalse);
      expect(controller.selectPet(PetKind.reindeer), isFalse);
      repository.loadGate!.complete();
      await loading;
      expect(repository.saves, isEmpty);
    });

    test('buying, wearing and the free reindeer persist in season', () async {
      final repository = InMemoryShopRepository(StarWallet(balance: 45));
      final controller = controllerFor(repository, Winter.season2026);
      await controller.load();
      expect(
        controller.buySeasonal(SeasonalItem.treeLights).failure,
        PurchaseFailure.missingPrerequisite,
      );
      expect(controller.buySeasonal(SeasonalItem.tree).isSuccess, isTrue);
      expect(controller.toggleSeasonal(SeasonalItem.treeLights), isFalse);
      expect(controller.toggleSeasonal(SeasonalItem.tree), isTrue);
      expect(controller.selectPet(PetKind.reindeer), isTrue);
      expect(controller.selectPet(PetKind.reindeer), isTrue);
      await controller.flush();
      expect(repository.stored.balance, 5);
      expect(repository.stored.selectedPet, PetKind.reindeer);
      expect(repository.stored.visibleSeasonal, {SeasonalItem.tree});
      expect(controller.toggleSeasonal(SeasonalItem.tree), isTrue);
      await controller.flush();
      expect(repository.stored.equippedSeasonal, isEmpty);
      expect(repository.stored.ownedSeasonal, {SeasonalItem.tree});
    });

    test('off season everything seasonal is refused (S01)', () async {
      final repository = InMemoryShopRepository(
        StarWallet(balance: 50, ownedSeasonal: {SeasonalItem.snow}),
      );
      final controller = controllerFor(repository, Winter.november);
      await controller.load();
      final result = controller.buySeasonal(SeasonalItem.tree);
      expect(result.failure, PurchaseFailure.outOfSeason);
      expect(controller.toggleSeasonal(SeasonalItem.snow), isFalse);
      expect(controller.selectPet(PetKind.reindeer), isFalse);
      expect(controller.wallet.balance, 50);
      await controller.flush();
      expect(repository.saves, isEmpty);
    });

    test('the teacher reset returns from the reindeer to Mia', () async {
      final repository = InMemoryShopRepository(activeWinter());
      final controller = controllerFor(repository, Winter.season2026);
      await controller.load();
      expect(controller.resetAll(), isTrue);
      await controller.flush();
      expect(repository.stored, StarWallet.empty());
    });
  });
}
