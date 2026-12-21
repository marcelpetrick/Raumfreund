// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:material_ui/material_ui.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../../shop/domain/kitty_accessory.dart';
import '../../../shop/domain/pet_kind.dart';
import '../../../shop/domain/seasonal_item.dart';
import '../kitty/kitty_accessories.dart';
import '../kitty/kitty_mood.dart';
import '../pet_character.dart';
import '../winter/seasonal_item_names.dart';
import 'husky_painter.dart';

/// Flocke reacts and animates with the same timing as Mia.
class HuskyCharacter extends StatelessWidget {
  /// Creates Flocke; callers supply translated mood and absence labels.
  const HuskyCharacter({
    required this.mood,
    required this.semanticLabel,
    required this.awayLabel,
    this.walkedAway = false,
    this.reduceMotion = false,
    this.wakeUp = false,
    this.danceProgress,
    this.accessories = const <KittyAccessory>{},
    this.seasonal = const <SeasonalItem>{},
    super.key,
  });

  /// Room mood, shared with Mia's visual state model.
  final KittyMood mood;

  /// Translated screen-reader description of the current mood.
  final String semanticLabel;

  /// Translated label displayed and spoken while Flocke is away.
  final String awayLabel;

  /// Whether Flocke has left because the room was too loud.
  final bool walkedAway;

  /// Whether animation is disabled for accessibility.
  final bool reduceMotion;

  /// Whether leaving sleep should animate a successful wake-up.
  final bool wakeUp;

  /// Optional shop dance progress from zero to one.
  final double? danceProgress;

  /// Winter items Flocke wears or plays with.
  final Set<SeasonalItem> seasonal;

  /// Equipped cosmetic items shared with Mia.
  final Set<KittyAccessory> accessories;

  @override
  Widget build(BuildContext context) => PetCharacter(
    mood: mood,
    semanticLabel: _label(AppLocalizations.of(context)),
    awayLabel: awayLabel,
    walkedAway: walkedAway,
    reduceMotion: reduceMotion,
    wakeUp: wakeUp,
    danceProgress: danceProgress,
    painter: (frame) => HuskyPainter(
      mood: frame.mood,
      phase: frame.phase,
      walk: frame.walk,
      running: frame.running,
      accessories: accessories,
      seasonal: seasonal,
      wake: frame.wake,
      danceProgress: frame.danceProgress,
    ),
  );

  String _label(AppLocalizations l10n) {
    final base = walkedAway ? awayLabel : semanticLabel;
    final items = [
      for (final item in KittyAccessory.values)
        if (accessories.contains(item) &&
            !seasonal.any((other) => other.covers(item)) &&
            (!walkedAway || item == KittyAccessory.mouse))
          item.describe(l10n),
      for (final item in SeasonalItem.values)
        if (seasonal.contains(item) &&
            item.pet == PetKind.flocke &&
            (!walkedAway || item.slot == SeasonalSlot.toy))
          item.describe(l10n),
    ];
    if (items.isEmpty) return base;
    final description = walkedAway
        ? items.join(', ')
        : l10n.flockeWearing(items.join(', '));
    return '$base. $description';
  }
}
