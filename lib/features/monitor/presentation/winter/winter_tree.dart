// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/glow.dart';

const Color _needles = Color(0xFF178A5C);
const Color _needlesLight = Color(0xFF24B074);
const Color _outline = Color(0xFF7BFFC4);
const Color _trunk = Color(0xFF8A5A3C);
const Color _snow = Color(0xFFF4FBFF);
const Color _gold = Color(0xFFFFD75E);
const List<Color> _bulbs = [
  Color(0xFFFF6B7D),
  Color(0xFFFFD75E),
  Color(0xFF6FD3FF),
  Color(0xFFC79BFF),
];

/// Half widths and vertical spans of the three branch tiers, top first.
const List<({double top, double bottom, double half})> _tiers = [
  (top: -172, bottom: -112, half: 27),
  (top: -138, bottom: -66, half: 38),
  (top: -98, bottom: -16, half: 49),
];

Path _tier(({double top, double bottom, double half}) tier) {
  final path = Path()
    ..moveTo(0, tier.top)
    ..quadraticBezierTo(
      tier.half * 0.45,
      tier.bottom - 22,
      tier.half,
      tier.bottom,
    );
  final step = tier.half / 2;
  for (var i = 0; i < 4; i++) {
    final x = tier.half - i * step;
    path.quadraticBezierTo(
      x - step / 2,
      tier.bottom + 11,
      x - step,
      tier.bottom,
    );
  }
  return path
    ..quadraticBezierTo(-tier.half * 0.45, tier.bottom - 22, 0, tier.top)
    ..close();
}

/// Christmas tree standing on the origin, 172 units tall.
///
/// [phase] runs from zero to one. The optional parts are drawn only on the
/// tree, so none of them can appear without it.
void paintChristmasTree(
  Canvas canvas,
  double phase, {
  required bool candles,
  required bool lights,
  required bool topper,
}) {
  canvas.drawRect(const Rect.fromLTRB(-7, -18, 7, 0), Paint()..color = _trunk);
  for (final tier in _tiers.reversed) {
    final path = _tier(tier);
    canvas
      ..drawPath(path, Glow.haloStroke(_outline, 7, sigma: 6))
      ..drawPath(path, Glow.stroke(_outline, 4))
      ..drawPath(path, Paint()..color = _needles)
      ..save()
      ..clipPath(path)
      ..drawPath(
        path.shift(Offset(-tier.half * 0.45, -4)),
        Paint()..color = _needlesLight.withValues(alpha: 0.45),
      )
      ..drawPath(
        path.shift(Offset(0, tier.top - tier.bottom + 21)),
        Paint()..color = _snow.withValues(alpha: 0.85),
      )
      ..restore();
  }
  if (lights) _paintLights(canvas, phase);
  if (candles) _paintTreeCandles(canvas, phase);
  if (topper) _paintTopper(canvas, phase);
}

void _paintLights(Canvas canvas, double phase) {
  for (final (row, tier) in _tiers.indexed) {
    final y = tier.bottom - 14;
    final half = tier.half * 0.72;
    canvas.drawPath(
      Path()
        ..moveTo(-half, y - 6)
        ..quadraticBezierTo(0, y + 12, half, y - 6),
      Glow.stroke(const Color(0xFF0E5C3D), 1.6),
    );
    final count = 3 + row;
    for (var i = 0; i < count; i++) {
      final t = i / (count - 1);
      final at = Offset(-half + 2 * half * t, y - 6 + 18 * 2 * t * (1 - t) + 2);
      final color = _bulbs[(i + row) % _bulbs.length];
      // Slow overlapping fades, never an abrupt flash.
      final glow =
          0.72 + 0.28 * math.sin(2 * math.pi * (phase * 3 + (i + row) / 4));
      canvas
        ..drawCircle(at, 6.5, Glow.halo(color, sigma: 5, alpha: 0.75 * glow))
        ..drawCircle(at, 3.4, Paint()..color = color.withValues(alpha: glow));
    }
  }
}

void _paintTreeCandles(Canvas canvas, double phase) {
  for (final (i, at) in const [
    Offset(-25, -113),
    Offset(25, -113),
    Offset(-36, -67),
    Offset(36, -67),
    Offset(-46, -18),
    Offset(46, -18),
  ].indexed) {
    canvas
      ..save()
      ..translate(at.dx, at.dy);
    paintCandle(canvas, phase + i / 6, height: 11, width: 5);
    canvas.restore();
  }
}

/// Candle standing on the origin with a softly breathing flame.
void paintCandle(
  Canvas canvas,
  double phase, {
  required double height,
  required double width,
}) {
  final sway = math.sin(2 * math.pi * phase * 4);
  final flameHeight = width * (1.75 + 0.15 * sway);
  final base = Offset(0.5 * sway, -height - 1);
  final flame = Path()
    ..moveTo(base.dx, base.dy)
    ..quadraticBezierTo(
      width * 0.75,
      base.dy - flameHeight * 0.35,
      base.dx,
      base.dy - flameHeight,
    )
    ..quadraticBezierTo(
      -width * 0.75,
      base.dy - flameHeight * 0.35,
      base.dx,
      base.dy,
    )
    ..close();
  canvas
    ..drawCircle(
      Offset(0, base.dy - flameHeight * 0.4),
      width * 1.7,
      Glow.halo(_gold, sigma: width, alpha: 0.6),
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(-width / 2, -height, width / 2, 0),
        Radius.circular(width / 4),
      ),
      Paint()..color = const Color(0xFFFFF1DC),
    )
    ..drawPath(flame, Paint()..color = const Color(0xFFFFB03A))
    ..drawPath(
      flame.shift(Offset(0, flameHeight * 0.12)),
      Paint()..color = const Color(0x66FFF3B0),
    );
}

void _paintTopper(Canvas canvas, double phase) {
  final star = starPath(const Offset(0, -174), 15, 6.5, 5);
  final alpha = 0.7 + 0.15 * math.sin(2 * math.pi * phase * 2);
  canvas
    ..drawPath(star, Glow.halo(_gold, sigma: 9, alpha: alpha))
    ..drawPath(star, Glow.stroke(const Color(0xFFFFF3B0), 3))
    ..drawPath(star, Paint()..color = _gold);
}

/// Star with [points] rays around [center], one ray pointing up.
Path starPath(Offset center, double outer, double inner, int points) {
  final path = Path();
  for (var i = 0; i < points * 2; i++) {
    final radius = i.isEven ? outer : inner;
    final angle = -math.pi / 2 + i * math.pi / points;
    final at = center + Offset(math.cos(angle), math.sin(angle)) * radius;
    i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
  }
  return path..close();
}
