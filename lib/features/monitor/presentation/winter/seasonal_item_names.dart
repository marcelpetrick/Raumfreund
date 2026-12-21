// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import '../../../../l10n/generated/app_localizations.dart';
import '../../../shop/domain/kitty_accessory.dart';
import '../../../shop/domain/seasonal_item.dart';

/// Localized names and drawing rules of the winter items.
extension SeasonalItemNames on SeasonalItem {
  /// Localized name, shared by the shop and the screen-reader labels.
  String describe(AppLocalizations l10n) => switch (this) {
    SeasonalItem.reindeerHat || SeasonalItem.miaSantaHat => l10n.winterSantaHat,
    SeasonalItem.reindeerScarf => l10n.winterScarf,
    SeasonalItem.reindeerSweater => l10n.winterSweater,
    SeasonalItem.miaYarn => l10n.winterYarn,
    SeasonalItem.flockeBandana => l10n.winterBandana,
    SeasonalItem.flockeBone => l10n.winterBone,
    SeasonalItem.winterNight => l10n.winterNight,
    SeasonalItem.snow => l10n.winterSnow,
    SeasonalItem.bethlehemStar => l10n.winterBethlehemStar,
    SeasonalItem.nativity => l10n.winterNativity,
    SeasonalItem.candles => l10n.winterCandles,
    SeasonalItem.tree => l10n.winterTree,
    SeasonalItem.treeCandles => l10n.winterTreeCandles,
    SeasonalItem.treeLights => l10n.winterTreeLights,
    SeasonalItem.treeTopper => l10n.winterTreeTopper,
  };

  /// Whether this item is drawn in place of the all-year [item]. That item
  /// stays equipped and shows again when the winter item comes off.
  bool covers(KittyAccessory item) =>
      (slot == SeasonalSlot.head && item == KittyAccessory.hat) ||
      (slot == SeasonalSlot.neck && item == KittyAccessory.scarf);
}
