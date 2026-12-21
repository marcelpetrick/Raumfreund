// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';
import 'package:raumfreund/features/shop/infrastructure/shared_preferences_shop_repository.dart';

import '../../../fakes/fake_preferences_store.dart';
import '../../../support/winter_fixtures.dart';

typedef Repo = SharedPreferencesShopRepository;

StarWallet decoded(Map<String, Object?> data) => Repo.decode(jsonEncode(data));

Map<String, Object?> current(Map<String, Object?> fields) => {
  'schemaVersion': Repo.schemaVersion,
  'balance': 10,
  'totalEarned': 60,
  ...fields,
};

final StarWallet winterWallet =
    StarWallet(
          balance: 10,
          totalEarned: 70,
          owned: {KittyAccessory.bow},
          equipped: {KittyAccessory.bow},
          ownedSeasonal: {
            SeasonalItem.tree,
            SeasonalItem.treeLights,
            SeasonalItem.reindeerHat,
          },
        )
        .selectPet(PetKind.flocke)
        .selectPet(PetKind.reindeer, season: Winter.season2026)
        .toggleSeasonal(SeasonalItem.tree, Winter.season2026)
        .toggleSeasonal(SeasonalItem.treeLights, Winter.season2026);

void main() {
  _encodeTests();
  _decodeTests();
  _repairTests();
}

void _encodeTests() {
  test(
    'the snapshot stores seasonal ownership, selection, year and prior pet',
    () {
      final json = Repo.encode(winterWallet);
      expect(json['schemaVersion'], Repo.schemaVersion);
      expect(json['selectedPet'], 'reindeer');
      expect(json['priorPet'], 'flocke');
      expect(json['seasonYear'], 2026);
      expect(
        json['ownedSeasonal'],
        unorderedEquals(['tree', 'tree_lights', 'reindeer_hat']),
      );
      expect(
        json['equippedSeasonal'],
        unorderedEquals(['tree', 'tree_lights']),
      );
      expect(Repo.decode(jsonEncode(json)), winterWallet);
    },
  );

  test('without seasonal selection no year or prior pet is written', () {
    final json = Repo.encode(StarWallet(balance: 3));
    expect(json.containsKey('seasonYear'), isFalse);
    expect(json.containsKey('priorPet'), isFalse);
    expect(json['ownedSeasonal'], isEmpty);
    expect(json['equippedSeasonal'], isEmpty);
  });

  test('a winter wallet round-trips through the store', () async {
    final store = FakePreferencesStore();
    final repo = Repo(openStore: () async => store);
    await repo.save(winterWallet);
    expect(await repo.load(), winterWallet);
  });
}

void _decodeTests() {
  group('seasonal decoding', () {
    test('unknown owned ids are kept and written back', () {
      final wallet = decoded(
        current({
          'ownedSeasonal': ['snow', 'snowman', 'snowman', 7, null],
          'equippedSeasonal': ['snow', 'snowman'],
          'seasonYear': 2026,
        }),
      );
      expect(wallet.ownedSeasonal, {SeasonalItem.snow});
      expect(wallet.equippedSeasonal, {SeasonalItem.snow});
      expect(wallet.unknownSeasonalIds, {'snowman'});
      final again = Repo.encode(wallet);
      expect(again['ownedSeasonal'], unorderedEquals(['snow', 'snowman']));
      expect(again['equippedSeasonal'], ['snow']);
    });

    test('mistyped seasonal fields load as empty instead of failing', () {
      for (final raw in [
        'snow',
        5,
        null,
        {'a': 1},
      ]) {
        final wallet = decoded(
          current({
            'ownedSeasonal': raw,
            'equippedSeasonal': raw,
            'seasonYear': '2026',
            'priorPet': 3,
          }),
        );
        expect(wallet.ownedSeasonal, isEmpty);
        expect(wallet.unknownSeasonalIds, isEmpty);
        expect(wallet.balance, 10);
      }
    });
  });
}

void _repairTests() {
  group('seasonal repair', () {
    test('inconsistent equipment is repaired, ownership kept', () {
      final wallet = decoded(
        current({
          'ownedSeasonal': ['tree', 'tree_lights'],
          'equippedSeasonal': ['tree_lights', 'snow'],
          'seasonYear': 2026,
        }),
      );
      expect(wallet.equippedSeasonal, isEmpty);
      expect(wallet.ownedSeasonal, {
        SeasonalItem.tree,
        SeasonalItem.treeLights,
      });
    });

    test('a reindeer selection without valid year or prior pet loads', () {
      final wallet = decoded(
        current({
          'selectedPet': 'reindeer',
          'priorPet': 'reindeer',
          'seasonYear': 'x',
        }),
      );
      expect(wallet.selectedPet, PetKind.reindeer);
      expect(wallet.priorPet, isNull);
      expect(wallet.seasonYear, isNull);
      expect(wallet.reconciled(Winter.season2026).selectedPet, PetKind.mia);
      final locked = decoded(
        current({
          'balance': 1,
          'totalEarned': 1,
          'selectedPet': 'reindeer',
          'priorPet': 'flocke',
          'seasonYear': 2026,
        }),
      );
      expect(locked.priorPet, isNull);
      expect(locked.seasonYear, 2026);
    });

    test('a missing total is rebuilt including seasonal prices', () {
      final wallet = decoded({
        'schemaVersion': Repo.schemaVersion,
        'balance': 1,
        'owned': ['bow'],
        'ownedSeasonal': ['tree'],
      });
      expect(wallet.totalEarned, 1 + 3 + 40);
    });

    test('a newer schema is refused and stays untouched', () async {
      final raw = jsonEncode({
        'schemaVersion': Repo.schemaVersion + 1,
        'balance': 99,
        'ownedSeasonal': ['tree'],
      });
      final store = FakePreferencesStore({Repo.snapshotKey: raw});
      await expectLater(
        Repo(openStore: () async => store).load(),
        throwsA(isA<ShopNewerSchemaException>()),
      );
      expect(store.values[Repo.snapshotKey], raw);
    });
  });
}
