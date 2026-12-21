// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import '../../../l10n/generated/app_localizations.dart';
import '../../shop/domain/pet_kind.dart';
import 'kitty/kitty_mood.dart';

/// Localized texts that name the selected companion.
final class PetTexts {
  /// Creates the texts of [pet] in the language of [l10n].
  const PetTexts(this.pet, this.l10n);

  /// The companion.
  final PetKind pet;

  /// Source of the translations.
  final AppLocalizations l10n;

  T _pick<T>(T mia, T flocke, T reindeer) => switch (pet) {
    PetKind.mia => mia,
    PetKind.flocke => flocke,
    PetKind.reindeer => reindeer,
  };

  /// Short name, inserted into other texts.
  String get name =>
      _pick(l10n.petNameMia, l10n.petNameFlocke, l10n.petNameRudi);

  /// Screen-reader description of [mood].
  String mood(KittyMood mood) => switch (mood) {
    KittyMood.idle => _pick(l10n.kittyIdle, l10n.flockeIdle, l10n.rudiIdle),
    KittyMood.happy => _pick(l10n.kittyHappy, l10n.flockeHappy, l10n.rudiHappy),
    KittyMood.uneasy => _pick(
      l10n.kittyUneasy,
      l10n.flockeUneasy,
      l10n.rudiUneasy,
    ),
    KittyMood.scared => _pick(
      l10n.kittyScared,
      l10n.flockeScared,
      l10n.rudiScared,
    ),
    KittyMood.sleeping => _pick(
      l10n.kittySleeping,
      l10n.flockeSleeping,
      l10n.rudiSleeping,
    ),
  };

  /// Sign shown while the companion hides.
  String get awaySign =>
      _pick(l10n.kittyAwaySign, l10n.flockeAwaySign, l10n.rudiAwaySign);

  /// Lists what the companion wears.
  String wearing(String items) =>
      _pick(l10n.kittyWearing, l10n.flockeWearing, l10n.rudiWearing)(items);

  /// Explains the pause in the background.
  String get sleepingHint =>
      _pick(l10n.sleepingHint, l10n.flockeSleepingHint, l10n.rudiSleepingHint);

  /// Status while the measurement is paused.
  String get statusSleeping => _pick(
    l10n.statusSleeping,
    l10n.flockeStatusSleeping,
    l10n.rudiStatusSleeping,
  );

  /// Status while the measurement resumes.
  String get statusWaking =>
      _pick(l10n.statusWaking, l10n.flockeStatusWaking, l10n.rudiStatusWaking);

  /// Celebrates reaching [level].
  String levelUp(int level) => _pick(
    l10n.levelUpMessage,
    l10n.flockeLevelUpMessage,
    l10n.rudiLevelUpMessage,
  )(level);

  /// Current [level] in the shop.
  String shopLevel(int level) =>
      _pick(l10n.shopLevel, l10n.flockeShopLevel, l10n.rudiShopLevel)(level);

  /// Starts the shop dance.
  String get dance => _pick(l10n.shopDance, l10n.flockeDance, l10n.rudiDance);

  /// Explains when the dance unlocks.
  String get danceLocked =>
      _pick(l10n.shopDanceLocked, l10n.flockeDanceLocked, l10n.rudiDanceLocked);

  /// Replaces the dance with reduced motion.
  String get danceReduced => _pick(
    l10n.shopDanceReduced,
    l10n.flockeDanceReduced,
    l10n.rudiDanceReduced,
  );

  /// State of an item in use.
  String get worn => _pick(l10n.shopWorn, l10n.flockeShopWorn, l10n.rudiWorn);

  /// Gives an owned item to the companion.
  String get equip =>
      _pick(l10n.shopEquip, l10n.flockeShopEquip, l10n.rudiEquip);
}
