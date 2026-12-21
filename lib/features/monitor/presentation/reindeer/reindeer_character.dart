// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:material_ui/material_ui.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../../shop/domain/pet_kind.dart';
import '../../../shop/domain/seasonal_item.dart';
import '../kitty/kitty_mood.dart';
import '../pet_character.dart';
import '../pet_texts.dart';
import '../winter/seasonal_item_names.dart';
import 'reindeer_painter.dart';

/// Rudi, the reindeer fawn that visits in December.
class ReindeerCharacter extends StatelessWidget {
  /// Creates Rudi.
  const ReindeerCharacter({
    required this.mood,
    this.walkedAway = false,
    this.reduceMotion = false,
    this.wakeUp = false,
    this.danceProgress,
    this.seasonal = const <SeasonalItem>{},
    super.key,
  });

  /// Current room mood.
  final KittyMood mood;

  /// Whether Rudi has run away because the room was too loud.
  final bool walkedAway;

  /// Whether animation is disabled for accessibility.
  final bool reduceMotion;

  /// Whether leaving sleep animates waking up.
  final bool wakeUp;

  /// Optional shop dance progress from zero to one.
  final double? danceProgress;

  /// Active winter items; those for other animals are ignored.
  final Set<SeasonalItem> seasonal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final texts = PetTexts(PetKind.reindeer, l10n);
    return PetCharacter(
      mood: mood,
      semanticLabel: _label(l10n, texts),
      awayLabel: texts.awaySign,
      walkedAway: walkedAway,
      reduceMotion: reduceMotion,
      wakeUp: wakeUp,
      danceProgress: danceProgress,
      painter: (frame) => ReindeerPainter(frame: frame, seasonal: seasonal),
    );
  }

  String _label(AppLocalizations l10n, PetTexts texts) {
    if (walkedAway) return texts.awaySign;
    final worn = [
      for (final item in SeasonalItem.values)
        if (seasonal.contains(item) && item.pet == PetKind.reindeer)
          item.describe(l10n),
    ];
    final base = texts.mood(mood);
    return worn.isEmpty ? base : '$base. ${texts.wearing(worn.join(', '))}';
  }
}
