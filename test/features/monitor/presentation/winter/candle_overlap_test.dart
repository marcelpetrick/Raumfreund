// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/presentation/husky/husky_painter.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_mood.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_painter.dart';
import 'package:raumfreund/features/monitor/presentation/reindeer/reindeer_painter.dart';
import 'package:raumfreund/features/monitor/presentation/winter/winter_scene.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';

import '../../../../shared/painting/pixels.dart';

/// The stage in the shop, on phones and on tablets. The tree and the
/// nativity scene move with the width, the candles and the toys do not.
const List<Size> _stages = [
  Size(240, 230),
  Size(256, 220),
  Size(288, 230),
  Size(328, 230),
  Size(400, 250),
  Size(700, 250),
];

/// Moments of the slow loop, so that the flames are seen in every position.
const List<double> _phases = [0, 0.06, 0.13, 0.19];

/// Change of a colour channel from which a pixel belongs to an item; below
/// it there is only the soft end of a glow.
const int _itemChange = 128;

/// Most opaque a candle or its glow may be on an item: three quarters of the
/// item's contrast remain.
const int _allowedAlpha = 64;

CustomPainter _pet(
  PetKind pet, {
  Set<KittyAccessory> accessories = const {},
  Set<SeasonalItem> seasonal = const {},
  double walk = 0,
}) => switch (pet) {
  PetKind.mia => KittyPainter(
    mood: KittyMood.idle,
    phase: 0,
    walk: walk,
    accessories: accessories,
    seasonal: seasonal,
  ),
  PetKind.flocke => HuskyPainter(
    mood: KittyMood.idle,
    phase: 0,
    walk: walk,
    accessories: accessories,
    seasonal: seasonal,
  ),
  PetKind.reindeer => ReindeerPainter(
    frame: (
      mood: KittyMood.idle,
      phase: 0,
      walk: walk,
      running: false,
      wake: null,
      danceProgress: null,
    ),
    seasonal: seasonal,
  ),
};

/// Highest opacity of the candles in every pixel over the loop.
Future<Uint8List> _candleAlpha(Size size) async {
  final highest = Uint8List(size.width.toInt() * size.height.toInt());
  for (final phase in _phases) {
    final pixels = await paintedPixels(
      WinterStagePainter(
        items: const {SeasonalItem.candles},
        phase: phase,
        layer: WinterLayer.front,
      ),
      size,
    );
    for (var i = 0; i < highest.length; i++) {
      highest[i] = math.max(highest[i], pixels[i * 4 + 3]);
    }
  }
  return highest;
}

/// Number of pixels that differ between [plain] and [decorated] because of an
/// item and are covered by the [candles].
Future<({int covered, int item})> _overlap(
  CustomPainter plain,
  CustomPainter decorated,
  Uint8List candles,
  Size size,
) async {
  final before = await paintedPixels(plain, size);
  final after = await paintedPixels(decorated, size);
  var item = 0;
  var covered = 0;
  for (var i = 0; i < candles.length; i++) {
    var change = 0;
    for (var c = i * 4; c < i * 4 + 4; c++) {
      change = math.max(change, (after[c] - before[c]).abs());
    }
    if (change < _itemChange) continue;
    item++;
    if (candles[i] > _allowedAlpha) covered++;
  }
  return (covered: covered, item: item);
}

Future<void> _expectFree(
  String name,
  CustomPainter plain,
  CustomPainter decorated,
) async {
  for (final size in _stages) {
    final result = await _overlap(
      plain,
      decorated,
      await _candleAlpha(size),
      size,
    );
    expect(result.item, greaterThan(20), reason: '$name is drawn on $size');
    expect(
      result.covered,
      0,
      reason: '$name on $size: covered pixels of ${result.item}',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final pet in [PetKind.mia, PetKind.flocke]) {
    for (final item in KittyAccessory.values) {
      test('the candles leave ${item.name} of ${pet.name} free', () async {
        await _expectFree(item.name, _pet(pet), _pet(pet, accessories: {item}));
      });
    }
  }

  for (final pet in PetKind.values) {
    test('the candles leave ${pet.name} free', () async {
      await _expectFree(pet.name, _pet(pet, walk: 1), _pet(pet));
    });
  }

  for (final item in SeasonalItem.values) {
    final pet = item.pet;
    if (pet == null) continue;
    test('the candles leave ${item.name} free', () async {
      await _expectFree(item.name, _pet(pet), _pet(pet, seasonal: {item}));
    });
  }

  for (final (layer, item) in const [
    (WinterLayer.scenery, SeasonalItem.nativity),
    (WinterLayer.lights, SeasonalItem.bethlehemStar),
    (WinterLayer.lights, SeasonalItem.tree),
    (WinterLayer.lights, SeasonalItem.treeCandles),
    (WinterLayer.lights, SeasonalItem.treeLights),
    (WinterLayer.lights, SeasonalItem.treeTopper),
  ]) {
    test('the candles leave ${item.name} free', () async {
      WinterStagePainter scene(Set<SeasonalItem> items) =>
          WinterStagePainter(items: items, phase: 0, layer: layer);
      final parent = {?item.parent};
      await _expectFree(item.name, scene(parent), scene({...parent, item}));
    });
  }

  test('every item except the ground and the sky is checked above', () {
    // The night, the snow on the ground and the falling flakes lie behind or
    // over everything on purpose.
    expect(SeasonalItem.values.where((item) => item.pet == null).toSet(), {
      SeasonalItem.nativity,
      SeasonalItem.bethlehemStar,
      SeasonalItem.tree,
      SeasonalItem.treeCandles,
      SeasonalItem.treeLights,
      SeasonalItem.treeTopper,
      SeasonalItem.winterNight,
      SeasonalItem.snow,
      SeasonalItem.candles,
    });
  });
}
