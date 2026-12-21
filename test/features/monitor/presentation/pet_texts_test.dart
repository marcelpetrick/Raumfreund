// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_mood.dart';
import 'package:raumfreund/features/monitor/presentation/pet_texts.dart';
import 'package:raumfreund/features/monitor/presentation/winter/seasonal_item_names.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';

List<String> _texts(PetTexts texts) => [
  for (final mood in KittyMood.values) texts.mood(mood),
  texts.awaySign,
  texts.wearing('x'),
  texts.sleepingHint,
  texts.statusSleeping,
  texts.statusWaking,
  texts.levelUp(7),
  texts.shopLevel(7),
  texts.dance,
  texts.danceLocked,
  texts.danceReduced,
  texts.worn,
  texts.equip,
];

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    final l10n = lookupAppLocalizations(locale);
    test('$locale: every companion has its own complete texts', () {
      final all = {
        for (final pet in PetKind.values) pet: _texts(PetTexts(pet, l10n)),
      };
      for (final (index, rudi) in all[PetKind.reindeer]!.indexed) {
        expect(rudi, contains('Rudi'));
        expect(all[PetKind.flocke]![index], isNot(rudi));
        expect(all[PetKind.mia]![index], isNot(rudi));
      }
    });

    test('$locale: winter items have distinct names per companion', () {
      for (final pet in PetKind.values) {
        final names = [
          for (final item in SeasonalItem.values)
            if (item.pet == null || item.pet == pet) item.describe(l10n),
        ];
        expect(names.toSet(), hasLength(names.length));
        expect(names, everyElement(isNotEmpty));
      }
    });
  }
}
