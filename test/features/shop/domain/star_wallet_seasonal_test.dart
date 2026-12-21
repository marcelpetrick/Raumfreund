// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/season.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';

import '../../../support/winter_fixtures.dart';

const hat = SeasonalItem.reindeerHat;
const scarf = SeasonalItem.reindeerScarf;
const sweater = SeasonalItem.reindeerSweater;
const yarn = SeasonalItem.miaYarn;
const santa = SeasonalItem.miaSantaHat;
const bone = SeasonalItem.flockeBone;
const tree = SeasonalItem.tree;
const lights = SeasonalItem.treeLights;
const topper = SeasonalItem.treeTopper;
const snow = SeasonalItem.snow;
const season = Winter.season2026;

StarWallet owning(
  Set<SeasonalItem> items, {
  int balance = 0,
  bool withBow = false,
}) => StarWallet(
  balance: balance,
  ownedSeasonal: items,
  owned: {if (withBow) KittyAccessory.bow},
  equipped: {if (withBow) KittyAccessory.bow},
);

void main() {
  _defaultsTests();
  _purchaseTests();
  _toggleTests();
  _petTests();
  _reconcileTests();
  _invariantTests();
  _sanitizeTests();
  _identityTests();
}

void _defaultsTests() {
  test('a wallet starts without seasonal content', () {
    final wallet = StarWallet(balance: 3);
    expect(wallet.ownedSeasonal, isEmpty);
    expect(wallet.equippedSeasonal, isEmpty);
    expect(wallet.unknownSeasonalIds, isEmpty);
    expect(wallet.visibleSeasonal, isEmpty);
    expect(wallet.seasonYear, isNull);
    expect(wallet.priorPet, isNull);
    expect(wallet.hasSeasonalSelection, isFalse);
  });

  test('seasonal sets cannot be modified from outside', () {
    final wallet = owning({tree}).toggleSeasonal(tree, season);
    expect(() => wallet.ownedSeasonal.add(snow), throwsUnsupportedError);
    expect(wallet.equippedSeasonal.clear, throwsUnsupportedError);
    expect(wallet.visibleSeasonal.clear, throwsUnsupportedError);
    expect(
      () => StarWallet(unknownSeasonalIds: {'x'}).unknownSeasonalIds.clear(),
      throwsUnsupportedError,
    );
  });
}

void _purchaseTests() {
  group('buySeasonal', () {
    test('off season is rejected and changes nothing', () {
      final wallet = StarWallet(balance: 50);
      for (final off in [Winter.november, Winter.january]) {
        final result = wallet.buySeasonal(snow, off);
        expect(result.failure, PurchaseFailure.outOfSeason);
        expect(result.wallet, same(wallet));
      }
    });

    test('an upgrade without the tree is rejected (T02)', () {
      final wallet = StarWallet(balance: 50);
      final result = wallet.buySeasonal(lights, season);
      expect(result.failure, PurchaseFailure.missingPrerequisite);
      expect(result.wallet, same(wallet));
      expect(result.isSuccess, isFalse);
    });

    test('too few stars are rejected without deduction (T06)', () {
      final wallet = StarWallet(balance: 39);
      final result = wallet.buySeasonal(tree, season);
      expect(result.failure, PurchaseFailure.notEnoughStars);
      expect(result.wallet, same(wallet));
    });

    test('buying the tree deducts its price and unlocks upgrades (T03)', () {
      final result = StarWallet(balance: 46).buySeasonal(tree, season);
      expect(result.isSuccess, isTrue);
      final wallet = result.wallet;
      expect(wallet.balance, 6);
      expect(wallet.totalEarned, 46);
      expect(wallet.ownedSeasonal, {tree});
      expect(wallet.equippedSeasonal, isEmpty);
      expect(wallet.seasonYear, isNull);
      expect(
        wallet.buySeasonal(lights, season).failure,
        PurchaseFailure.notEnoughStars,
      );
      expect(
        wallet.buySeasonal(SeasonalItem.treeCandles, season).isSuccess,
        isTrue,
      );
    });

    test('a second purchase is rejected before anything else', () {
      final wallet = owning({tree, lights}, balance: 50);
      for (final item in [tree, lights]) {
        final result = wallet.buySeasonal(item, season);
        expect(result.failure, PurchaseFailure.alreadyOwned);
        expect(result.wallet, same(wallet));
      }
      expect(
        owning({lights}).buySeasonal(lights, season).failure,
        PurchaseFailure.alreadyOwned,
      );
    });

    test('spending keeps level, Flocke unlock and regular items', () {
      final wallet = StarWallet(
        balance: 50,
        owned: {KittyAccessory.bow},
        equipped: {KittyAccessory.bow},
      ).selectPet(PetKind.flocke);
      final spent = wallet.buySeasonal(tree, season).wallet;
      expect(spent.level, wallet.level);
      expect(spent.isFlockeUnlocked, isTrue);
      expect(spent.selectedPet, PetKind.flocke);
      expect(spent.owned, {KittyAccessory.bow});
      expect(spent.equipped, {KittyAccessory.bow});
    });
  });
}

void _toggleTests() {
  group('toggleSeasonal', () {
    test('equips an owned item and stamps the season year', () {
      final wallet = owning({snow}).toggleSeasonal(snow, season);
      expect(wallet.equippedSeasonal, {snow});
      expect(wallet.visibleSeasonal, {snow});
      expect(wallet.seasonYear, 2026);
      final off = wallet.toggleSeasonal(snow, season);
      expect(off.equippedSeasonal, isEmpty);
      expect(off.ownedSeasonal, {snow});
      expect(off.seasonYear, isNull);
    });

    test('off season, unowned and incompatible items are rejected (A03)', () {
      final owned = owning({snow, bone, yarn});
      expect(owned.toggleSeasonal(snow, Winter.january), same(owned));
      expect(owned.toggleSeasonal(tree, season), same(owned));
      expect(owned.toggleSeasonal(bone, season), same(owned));
      final equipped = owned.toggleSeasonal(snow, season);
      expect(equipped.toggleSeasonal(snow, Winter.january), same(equipped));
    });

    test('an upgrade needs the placed tree (T04)', () {
      final wallet = owning({tree, lights, topper});
      expect(wallet.toggleSeasonal(lights, season), same(wallet));
      final decorated = wallet
          .toggleSeasonal(tree, season)
          .toggleSeasonal(lights, season)
          .toggleSeasonal(topper, season);
      expect(decorated.visibleSeasonal, {tree, lights, topper});
    });

    test('removing the tree removes its upgrades, ownership stays (T05)', () {
      final decorated = owning({tree, lights, topper, snow})
          .toggleSeasonal(snow, season)
          .toggleSeasonal(tree, season)
          .toggleSeasonal(lights, season)
          .toggleSeasonal(topper, season);
      final removed = decorated.toggleSeasonal(tree, season);
      expect(removed.equippedSeasonal, {snow});
      expect(removed.visibleSeasonal, {snow});
      expect(removed.ownedSeasonal, {tree, lights, topper, snow});
      final again = removed.toggleSeasonal(tree, season);
      expect(again.equippedSeasonal, {snow, tree});
      expect(decorated.toggleSeasonal(lights, season).equippedSeasonal, {
        snow,
        tree,
        topper,
      });
    });

    test('the reindeer wears hat, scarf and sweater together (A04)', () {
      final dressed = owning({hat, scarf, sweater})
          .selectPet(PetKind.reindeer, season: season)
          .toggleSeasonal(hat, season)
          .toggleSeasonal(scarf, season)
          .toggleSeasonal(sweater, season);
      expect(dressed.visibleSeasonal, {hat, scarf, sweater});
    });
  });
}

void _petTests() {
  group('pets', () {
    test(
      'the reindeer is free in season and remembers the prior pet (A01)',
      () {
        final wallet = StarWallet();
        expect(wallet.canSelectPet(PetKind.reindeer, season), isTrue);
        final reindeer = wallet.selectPet(PetKind.reindeer, season: season);
        expect(reindeer.selectedPet, PetKind.reindeer);
        expect(reindeer.balance, 0);
        expect(reindeer.priorPet, PetKind.mia);
        expect(reindeer.seasonYear, 2026);
        expect(
          reindeer.selectPet(PetKind.reindeer, season: season),
          same(reindeer),
        );
        final back = reindeer.selectPet(PetKind.mia);
        expect(back.selectedPet, PetKind.mia);
        expect(back.priorPet, isNull);
        expect(back.seasonYear, isNull);
      },
    );

    test('the reindeer is not selectable off season or without a season', () {
      final wallet = StarWallet(balance: 10);
      expect(wallet.canSelectPet(PetKind.reindeer, Winter.january), isFalse);
      expect(wallet.selectPet(PetKind.reindeer), same(wallet));
      expect(
        wallet.selectPet(PetKind.reindeer, season: Winter.november),
        same(wallet),
      );
    });

    test('Mia is always selectable, Flocke only when unlocked', () {
      expect(StarWallet().canSelectPet(PetKind.mia, Winter.january), isTrue);
      expect(StarWallet().canSelectPet(PetKind.flocke, season), isFalse);
      expect(
        StarWallet(balance: 10).canSelectPet(PetKind.flocke, season),
        isTrue,
      );
    });

    test('switching pets shows only compatible items, keeps all (A05)', () {
      final dressed = owning({santa, yarn, bone, hat, snow}, balance: 10)
          .toggleSeasonal(santa, season)
          .toggleSeasonal(yarn, season)
          .toggleSeasonal(snow, season)
          .selectPet(PetKind.flocke)
          .toggleSeasonal(bone, season)
          .selectPet(PetKind.reindeer, season: season)
          .toggleSeasonal(hat, season);
      expect(dressed.priorPet, PetKind.flocke);
      expect(dressed.visibleSeasonal, {hat, snow});
      expect(dressed.equippedSeasonal, {santa, yarn, snow, bone, hat});
      final flocke = dressed.selectPet(PetKind.flocke);
      expect(flocke.visibleSeasonal, {bone, snow});
      final mia = flocke.selectPet(PetKind.mia);
      expect(mia.visibleSeasonal, {santa, yarn, snow});
      expect(mia.ownedSeasonal, {santa, yarn, bone, hat, snow});
      expect(mia.seasonYear, 2026);
    });
  });
}

void _reconcileTests() {
  group('reconciled', () {
    StarWallet active() =>
        owning({hat, snow, tree, lights}, balance: 15, withBow: true)
            .selectPet(PetKind.flocke)
            .selectPet(PetKind.reindeer, season: season)
            .toggleSeasonal(hat, season)
            .toggleSeasonal(snow, season)
            .toggleSeasonal(tree, season)
            .toggleSeasonal(lights, season);

    test('keeps a valid configuration of the same season (P01)', () {
      final wallet = active();
      expect(wallet.reconciled(season), same(wallet));
    });

    test('a wallet without seasonal selection is unchanged', () {
      final wallet = owning({hat}, balance: 3);
      for (final s in [season, Winter.january, Winter.season2027]) {
        expect(wallet.reconciled(s), same(wallet));
      }
    });

    test('off season restores the prior pet and clears equipment (S04)', () {
      final wallet = active();
      final cleared = wallet.reconciled(Winter.january);
      expect(cleared.selectedPet, PetKind.flocke);
      expect(cleared.priorPet, isNull);
      expect(cleared.equippedSeasonal, isEmpty);
      expect(cleared.seasonYear, isNull);
      expect(cleared.ownedSeasonal, wallet.ownedSeasonal);
      expect(cleared.balance, wallet.balance);
      expect(cleared.totalEarned, wallet.totalEarned);
      expect(cleared.equipped, {KittyAccessory.bow});
      expect(cleared.reconciled(Winter.january), same(cleared));
      expect(cleared.reconciled(Winter.season2027), same(cleared));
    });

    test('a cat wearing winter items keeps cat and regular items (S05)', () {
      final wallet = owning(
        {santa},
        balance: 3,
        withBow: true,
      ).toggleSeasonal(santa, season);
      final cleared = wallet.reconciled(Winter.january);
      expect(cleared.selectedPet, PetKind.mia);
      expect(cleared.equipped, {KittyAccessory.bow});
      expect(cleared.equippedSeasonal, isEmpty);
      expect(cleared.ownedSeasonal, {santa});
    });

    test('a stale December is cleared like off season (S09)', () {
      final cleared = active().reconciled(Winter.season2027);
      expect(cleared.selectedPet, PetKind.flocke);
      expect(cleared.equippedSeasonal, isEmpty);
      expect(cleared.ownedSeasonal, {hat, snow, tree, lights});
      expect(
        active()
            .reconciled(const SeasonSnapshot(isWinter: true, year: 2025))
            .equippedSeasonal,
        isEmpty,
      );
    });

    test('a reindeer without recorded prior pet falls back to Mia', () {
      final wallet = StarWallet(
        balance: 10,
        selectedPet: PetKind.reindeer,
        seasonYear: 2026,
      );
      expect(wallet.reconciled(Winter.january).selectedPet, PetKind.mia);
    });

    test('a selection without season year is treated as stale', () {
      final wallet = StarWallet(selectedPet: PetKind.reindeer);
      expect(wallet.hasSeasonalSelection, isTrue);
      expect(wallet.reconciled(season).selectedPet, PetKind.mia);
    });
  });
}

void _invariantTests() {
  group('invariants', () {
    test('equipped seasonal items must be owned', () {
      expect(
        () => StarWallet(equippedSeasonal: {snow}, seasonYear: 2026),
        throwsArgumentError,
      );
    });

    test('an equipped upgrade needs its equipped tree', () {
      expect(
        () => StarWallet(
          ownedSeasonal: {tree, lights},
          equippedSeasonal: {lights},
          seasonYear: 2026,
        ),
        throwsArgumentError,
      );
    });

    test('the prior pet is a regular, unlocked pet', () {
      expect(
        () => StarWallet(
          selectedPet: PetKind.reindeer,
          priorPet: PetKind.reindeer,
        ),
        throwsArgumentError,
      );
      expect(
        () =>
            StarWallet(selectedPet: PetKind.reindeer, priorPet: PetKind.flocke),
        throwsArgumentError,
      );
    });

    test('year and prior pet are kept only while they matter', () {
      final plain = StarWallet(seasonYear: 2026, priorPet: PetKind.mia);
      expect(plain.seasonYear, isNull);
      expect(plain.priorPet, isNull);
      expect(plain, StarWallet());
    });

    test('a reset clears seasonal ownership and selects Mia', () {
      final wallet = owning(
        {hat},
        balance: 3,
      ).selectPet(PetKind.reindeer, season: season).toggleSeasonal(hat, season);
      final withUnknown = StarWallet.sanitized(
        balance: 1,
        owned: const {},
        equipped: const {},
        unknownSeasonalIds: {'future_item'},
      );
      expect(wallet.reset(), StarWallet.empty());
      expect(withUnknown.reset().unknownSeasonalIds, isEmpty);
    });

    test('regular operations keep the seasonal state', () {
      final wallet = StarWallet.sanitized(
        balance: 20,
        owned: const {},
        equipped: const {},
        ownedSeasonal: {hat},
        unknownSeasonalIds: {'future_item'},
      ).selectPet(PetKind.reindeer, season: season).toggleSeasonal(hat, season);
      final changed = wallet
          .earn(1)
          .buy(KittyAccessory.bow)
          .wallet
          .equip(KittyAccessory.bow)
          .unequip(KittyAccessory.bow);
      expect(changed.selectedPet, PetKind.reindeer);
      expect(changed.priorPet, PetKind.mia);
      expect(changed.seasonYear, 2026);
      expect(changed.equippedSeasonal, {hat});
      expect(changed.unknownSeasonalIds, {'future_item'});
      final later = changed
          .buySeasonal(snow, season)
          .wallet
          .toggleSeasonal(snow, season)
          .toggleSeasonal(hat, season)
          .selectPet(PetKind.mia)
          .reconciled(Winter.january);
      expect(later.unknownSeasonalIds, {'future_item'});
      expect(later.ownedSeasonal, {hat, snow});
    });
  });
}

void _sanitizeTests() {
  group('sanitized', () {
    test('repairs seasonal equipment instead of throwing', () {
      final wallet = StarWallet.sanitized(
        balance: 10,
        owned: const {},
        equipped: const {},
        ownedSeasonal: {tree, lights, topper},
        equippedSeasonal: {snow, lights, topper},
        seasonYear: 2026,
      );
      expect(wallet.equippedSeasonal, isEmpty);
      expect(wallet.ownedSeasonal, {tree, lights, topper});
      final kept = StarWallet.sanitized(
        balance: 10,
        owned: const {},
        equipped: const {},
        ownedSeasonal: {tree, lights},
        equippedSeasonal: {tree, lights},
        seasonYear: 2026,
      );
      expect(kept.equippedSeasonal, {tree, lights});
    });

    test('drops an invalid prior pet', () {
      for (final prior in [PetKind.reindeer, PetKind.flocke]) {
        final wallet = StarWallet.sanitized(
          balance: 9,
          owned: const {},
          equipped: const {},
          selectedPet: PetKind.reindeer,
          priorPet: prior,
          seasonYear: 2026,
        );
        expect(wallet.selectedPet, PetKind.reindeer);
        expect(wallet.priorPet, isNull);
      }
      final flocke = StarWallet.sanitized(
        balance: 10,
        owned: const {},
        equipped: const {},
        selectedPet: PetKind.reindeer,
        priorPet: PetKind.flocke,
      );
      expect(flocke.priorPet, PetKind.flocke);
    });

    test('keeps only ids the catalog does not know as unknown', () {
      final wallet = StarWallet.sanitized(
        balance: 0,
        owned: const {},
        equipped: const {},
        unknownSeasonalIds: {'future_item', 'tree'},
      );
      expect(wallet.unknownSeasonalIds, {'future_item'});
    });

    test('a lost total is rebuilt from all known prices', () {
      final wallet = StarWallet.sanitized(
        balance: 2,
        owned: {KittyAccessory.bow},
        equipped: const {},
        ownedSeasonal: {tree, lights},
      );
      expect(wallet.totalEarned, 2 + 3 + 40 + 10);
      expect(owning({tree}, balance: 1).totalEarned, 41);
    });
  });
}

void _identityTests() {
  test('seasonal state takes part in equality and hash', () {
    final base = owning({hat, snow}, balance: 10);
    final variants = [
      base,
      owning({hat}, balance: 10),
      base.toggleSeasonal(snow, season),
      base.selectPet(PetKind.reindeer, season: season),
      base.selectPet(PetKind.reindeer, season: Winter.season2027),
      base
          .selectPet(PetKind.flocke)
          .selectPet(PetKind.reindeer, season: season),
      StarWallet.sanitized(
        balance: 10,
        owned: const {},
        equipped: const {},
        ownedSeasonal: {hat, snow},
        unknownSeasonalIds: {'x'},
      ),
    ];
    expect(variants.toSet(), hasLength(variants.length));
    expect(owning({hat, snow}, balance: 10), base);
    expect(owning({hat, snow}, balance: 10).hashCode, base.hashCode);
    expect(
      base.toggleSeasonal(snow, season).toString(),
      allOf(contains('reindeer_hat'), contains('worn: (snow)')),
    );
  });
}
