// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';

import '../../../shop/domain/seasonal_item.dart';
import '../kitty/kitty_body.dart' show KittyLayer, paintStage;
import '../kitty/kitty_effects.dart';
import '../kitty/kitty_mood.dart';
import '../kitty/kitty_painter.dart'
    show KittyPainter, kKittyDesignSize, kKittyWakeLead;
import '../kitty/kitty_pose.dart';
import '../pet_character.dart';
import '../winter/pet_stage.dart';
import '../winter/winter_wear.dart';
import 'reindeer_accessories.dart';
import 'reindeer_shapes.dart';

/// Draws Rudi the fawn on Mia's stage, with the shared animation timing.
class ReindeerPainter extends CustomPainter {
  /// Creates one frame of Rudi wearing [seasonal].
  const ReindeerPainter({required this.frame, required this.seasonal});

  /// Animation state.
  final PetFrame frame;

  /// Winter items; only those made for the reindeer are drawn.
  final Set<SeasonalItem> seasonal;

  bool get _sleepyLead {
    final wake = frame.wake;
    return wake != null && wake < kKittyWakeLead;
  }

  KittyMood get _drawn => _sleepyLead ? KittyMood.sleeping : frame.mood;

  KittyMood get _shown => frame.running ? KittyMood.scared : _drawn;

  KittyPose get _pose {
    final wake = frame.wake;
    return KittyPose.of(
      _drawn,
      frame.phase,
      frame.walk,
      running: frame.running,
      wake: wake == null || _sleepyLead
          ? null
          : (wake - kKittyWakeLead) / (1 - kKittyWakeLead),
    );
  }

  /// Strength of the shop dance, zero at its start, its end and at rest.
  double get _danceSway {
    final progress = frame.danceProgress;
    if (progress == null || frame.walk != 0) return 0;
    final p = progress.clamp(0.0, 1.0);
    return math.sin(p * math.pi) * math.sin(p * math.pi * 8);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = petStageScale(size);
    if (scale <= 0) return;
    final pose = _pose;
    final sway = _danceSway;
    final dx = KittyPainter.walkOffset(size, frame.walk);
    canvas.save();
    enterPetStage(canvas, size, scale);
    paintStage(canvas, _shown.glowColor);
    if (frame.walk > 0) _paintHoofPrints(canvas, dx);
    canvas
      ..save()
      ..translate(dx + pose.shakeDx, pose.bobDy - 2 * sway.abs())
      ..translate(kKittyDesignSize.width / 2, 200)
      ..rotate(0.075 * sway)
      ..translate(-kKittyDesignSize.width / 2, -200);
    for (final layer in KittyLayer.values) {
      _paintLayer(canvas, pose, layer);
    }
    canvas.save();
    // The head turns ahead while walking and back while running away.
    if (pose.walking) canvas.translate(pose.lookDx * 0.6, 0);
    paintReindeerFace(canvas, _shown, pose);
    canvas.restore();
    _paintEffects(canvas, pose);
    canvas
      ..restore()
      ..restore();
  }

  void _paintLayer(Canvas canvas, KittyPose pose, KittyLayer layer) {
    paintReindeerTail(canvas, pose, layer);
    paintReindeerBody(canvas, pose, layer);
    if (seasonal.contains(SeasonalItem.reindeerSweater)) {
      paintUglySweater(canvas, pose, layer);
    }
    if (seasonal.contains(SeasonalItem.reindeerScarf)) {
      paintWinterScarf(canvas, pose, layer);
    }
    paintReindeerEars(canvas, pose, layer);
    paintReindeerAntlers(canvas, pose, layer);
    paintReindeerHead(canvas, layer);
    if (seasonal.contains(SeasonalItem.reindeerHat)) {
      paintSantaHat(canvas, pose, layer);
    }
  }

  void _paintEffects(Canvas canvas, KittyPose pose) {
    final waking = pose.wake;
    if (waking != null) {
      paintZzz(canvas, frame.phase, opacity: 1 - waking / 0.3);
      paintWakeSparkles(canvas, waking);
      return;
    }
    switch (_shown) {
      case KittyMood.happy:
        paintPurr(canvas, frame.phase);
      case KittyMood.uneasy:
        paintSweat(canvas, frame.phase);
      case KittyMood.scared:
        paintWhimper(canvas, frame.phase);
      case KittyMood.sleeping:
        paintZzz(canvas, frame.phase);
      case KittyMood.idle:
        break;
    }
  }

  void _paintHoofPrints(Canvas canvas, double dx) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.35);
    for (var x = 150.0; x < 120 + dx - 30; x += 34) {
      final y = 212 + 4 * math.sin(x);
      for (final side in const [-3.5, 3.5]) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x + side, y), width: 5, height: 9),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(ReindeerPainter oldDelegate) =>
      oldDelegate.frame != frame || !setEquals(oldDelegate.seasonal, seasonal);
}
