// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/presentation/husky/husky_character.dart';
import 'package:raumfreund/features/monitor/presentation/husky/husky_painter.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_character.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_painter.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';

import '../../../../shared/painting/pixels.dart';
import '../../../../shared/widgets/test_app.dart';

const Size _stage = Size(320, 230);
final Set<SeasonalItem> _all = SeasonalItem.values.toSet();

CustomPainter _painter(
  PetKind pet, {
  Set<SeasonalItem> seasonal = const {},
  Set<KittyAccessory> accessories = const {},
  double phase = 0.3,
  double walk = 0,
}) => pet == PetKind.mia
    ? KittyPainter(
        mood: KittyMood.idle,
        phase: phase,
        walk: walk,
        accessories: accessories,
        seasonal: seasonal,
      )
    : HuskyPainter(
        mood: KittyMood.idle,
        phase: phase,
        walk: walk,
        accessories: accessories,
        seasonal: seasonal,
      );

Widget _pet(
  PetKind pet, {
  bool away = false,
  Set<KittyAccessory> accessories = const {},
}) => testApp(
  SizedBox.fromSize(
    size: _stage,
    child: pet == PetKind.mia
        ? KittyCharacter(
            mood: KittyMood.idle,
            walkedAway: away,
            reduceMotion: true,
            accessories: accessories,
            seasonal: _all,
          )
        : HuskyCharacter(
            mood: KittyMood.idle,
            semanticLabel: l10nDe.flockeIdle,
            awayLabel: l10nDe.flockeAwaySign,
            walkedAway: away,
            reduceMotion: true,
            accessories: accessories,
            seasonal: _all,
          ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final pet in [PetKind.mia, PetKind.flocke]) {
    test('${pet.name} shows only the own winter items', () async {
      final plain = await paintedPixels(_painter(pet), _stage);
      for (final item in SeasonalItem.values) {
        final dressed = await paintedPixels(
          _painter(pet, seasonal: {item}),
          _stage,
        );
        expect(
          dressed,
          item.pet == pet ? isNot(plain) : plain,
          reason: item.name,
        );
      }
    });

    test('${pet.name} with everything stays inside the stage', () async {
      for (final size in const [Size(240, 230), Size(500, 250)]) {
        for (final phase in [0.0, 0.5, 0.95]) {
          final pixels = await paintedPixels(
            _painter(
              pet,
              phase: phase,
              seasonal: _all,
              accessories: KittyAccessory.values.toSet(),
            ),
            size,
          );
          expect(maxEdgeAlpha(pixels, size), lessThan(12), reason: '$size');
        }
      }
    });
  }
  _coverTests();
  _labelTests();
}

void _coverTests() {
  test('a winter hat or bandana covers the all-year item', () async {
    for (final (pet, item, covered) in const [
      (PetKind.mia, SeasonalItem.miaSantaHat, KittyAccessory.hat),
      (PetKind.flocke, SeasonalItem.flockeBandana, KittyAccessory.scarf),
    ]) {
      expect(
        await paintedPixels(
          _painter(pet, seasonal: {item}, accessories: {covered}),
          _stage,
        ),
        await paintedPixels(_painter(pet, seasonal: {item}), _stage),
      );
      expect(
        await paintedPixels(_painter(pet, accessories: {covered}), _stage),
        isNot(await paintedPixels(_painter(pet), _stage)),
      );
    }
  });

  test('a changed winter item repaints', () {
    for (final pet in [PetKind.mia, PetKind.flocke]) {
      final painter = _painter(pet);
      expect(painter.shouldRepaint(_painter(pet)), isFalse);
      expect(painter.shouldRepaint(_painter(pet, seasonal: _all)), isTrue);
    }
  });
}

void _labelTests() {
  testWidgets('labels name what is visible, not what is covered', (
    tester,
  ) async {
    await tester.pumpWidget(
      _pet(PetKind.mia, accessories: {KittyAccessory.hat, KittyAccessory.bow}),
    );
    expect(
      find.bySemanticsLabel(
        '${l10nDe.kittyIdle}. ${l10nDe.kittyWearing([l10nDe.accessoryBow, l10nDe.winterSantaHat, l10nDe.winterYarn].join(', '))}',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(
      _pet(PetKind.flocke, accessories: {KittyAccessory.scarf}),
    );
    expect(
      find.bySemanticsLabel(
        '${l10nDe.flockeIdle}. ${l10nDe.flockeWearing([l10nDe.winterBandana, l10nDe.winterBone].join(', '))}',
      ),
      findsOneWidget,
    );
  });

  testWidgets('only the toys stay when the companion has left', (tester) async {
    for (final (pet, toy) in [
      (PetKind.mia, l10nDe.winterYarn),
      (PetKind.flocke, l10nDe.winterBone),
    ]) {
      await tester.pumpWidget(_pet(pet, away: true));
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp(toy)), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp('${l10nDe.winterSantaHat}|${l10nDe.winterBandana}'),
        ),
        findsNothing,
      );
    }
  });
}
