// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';

void main() {
  test('the catalog keeps its agreed ids, prices, slots and owners', () {
    String row(SeasonalItem item) =>
        '${item.id} ${item.price} ${item.slot.name} '
        '${item.pet?.name} ${item.parent?.name}';
    expect(SeasonalItem.values.map(row), [
      'reindeer_hat 6 head reindeer null',
      'reindeer_scarf 5 neck reindeer null',
      'reindeer_sweater 8 body reindeer null',
      'mia_santa_hat 6 head mia null',
      'mia_yarn 4 toy mia null',
      'flocke_bandana 5 neck flocke null',
      'flocke_bone 4 toy flocke null',
      'winter_night 8 background null null',
      'snow 6 weather null null',
      'bethlehem_star 7 sky null null',
      'nativity 12 nativity null null',
      'candles 5 candles null null',
      'tree 40 tree null null',
      'tree_candles 6 treeCandles null tree',
      'tree_lights 10 treeLights null tree',
      'tree_topper 8 treeTopper null tree',
    ]);
  });

  test('ids are unique and resolve back to their item', () {
    final ids = SeasonalItem.values.map((item) => item.id).toSet();
    expect(ids, hasLength(SeasonalItem.values.length));
    for (final item in SeasonalItem.values) {
      expect(SeasonalItem.byId(item.id), item);
    }
    expect(SeasonalItem.byId('dragon'), isNull);
    expect(SeasonalItem.byId('reindeerHat'), isNull);
  });

  test('ordinary prices stay in the existing range, the tree above it', () {
    final regular = KittyAccessory.values.map((item) => item.price);
    final low = regular.reduce((a, b) => a < b ? a : b);
    final high = regular.reduce((a, b) => a > b ? a : b);
    for (final item in SeasonalItem.values) {
      if (item == SeasonalItem.tree) {
        expect(item.price, greaterThan(3 * high));
      } else {
        expect(item.price, inInclusiveRange(low, high), reason: item.id);
      }
    }
    for (final upgrade in SeasonalItem.values.where((i) => i.parent != null)) {
      expect(upgrade.price, lessThan(upgrade.parent!.price ~/ 2));
    }
  });

  test('parents precede their dependent items and have no parent', () {
    for (final item in SeasonalItem.values) {
      final parent = item.parent;
      if (parent == null) continue;
      expect(parent.index, lessThan(item.index));
      expect(parent.parent, isNull);
      expect(parent.pet, item.pet);
    }
  });

  test('each pet sees at most one item per slot', () {
    for (final pet in PetKind.values) {
      final visible = SeasonalItem.values.where((i) => i.isCompatibleWith(pet));
      final slots = visible.map((i) => i.slot).toList();
      expect(slots.toSet(), hasLength(slots.length), reason: pet.name);
    }
  });

  test('compatibility: pet items fit one pet, shared items fit all', () {
    expect(SeasonalItem.miaYarn.isCompatibleWith(PetKind.mia), isTrue);
    expect(SeasonalItem.miaYarn.isCompatibleWith(PetKind.flocke), isFalse);
    expect(SeasonalItem.miaYarn.isCompatibleWith(PetKind.reindeer), isFalse);
    expect(SeasonalItem.flockeBone.isCompatibleWith(PetKind.mia), isFalse);
    for (final pet in PetKind.values) {
      expect(SeasonalItem.nativity.isCompatibleWith(pet), isTrue);
    }
  });

  test('conflicts need the same slot and the same pet scope', () {
    expect(SeasonalItem.tree.conflictsWith(SeasonalItem.tree), isTrue);
    expect(
      SeasonalItem.reindeerHat.conflictsWith(SeasonalItem.reindeerHat),
      isTrue,
    );
    expect(
      SeasonalItem.reindeerHat.conflictsWith(SeasonalItem.miaSantaHat),
      isFalse,
    );
    expect(
      SeasonalItem.reindeerHat.conflictsWith(SeasonalItem.reindeerScarf),
      isFalse,
    );
    expect(SeasonalItem.snow.conflictsWith(SeasonalItem.candles), isFalse);
  });
}
