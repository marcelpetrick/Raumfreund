// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/glow.dart';
import '../kitty/kitty_body.dart';
import '../kitty/kitty_pose.dart';

const Color _red = Color(0xFFE2304A);
const Color _snow = Color(0xFFFFFAF5);
const Color _pine = Color(0xFF1FA36B);
const Color _gold = Color(0xFFFFD75E);

/// Santa hat on top of the head; the tip swings with the ears.
void paintSantaHat(Canvas canvas, KittyPose pose, KittyLayer layer) {
  final swing = 5 * math.sin(pose.earDroop * math.pi / 2);
  canvas
    ..save()
    ..translate(120, 50)
    ..rotate(-0.06);
  final cap = Path()
    ..moveTo(-25, 0)
    ..cubicTo(-20, -28, -4, -46, 16, -42)
    ..cubicTo(28, -40, 34, -28, 33, -14 + swing)
    ..lineTo(25, 0)
    ..close();
  drawFurPath(canvas, cap, layer, fill: _red);
  drawFurOval(
    canvas,
    Rect.fromCircle(center: Offset(30, -13 + swing), radius: 7),
    layer,
    fill: _snow,
  );
  final brim = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-30, -7, 30, 7),
        const Radius.circular(7),
      ),
    );
  drawFurPath(canvas, brim, layer, fill: _snow);
  canvas.restore();
}

/// Yarn ball in Christmas colours beside Mia. Like the toy mouse it stays on
/// the stage when she runs away.
void paintChristmasYarn(Canvas canvas) {
  const center = Offset(212, 208);
  final ball = Path()..addOval(Rect.fromCircle(center: center, radius: 14));
  canvas
    ..drawPath(ball, Glow.halo(KittyColors.neon, sigma: 5, alpha: 0.5))
    ..drawPath(
      Path()
        ..moveTo(center.dx + 9, center.dy + 10)
        ..quadraticBezierTo(240, 226, 247, 213)
        ..quadraticBezierTo(251, 204, 258, 211),
      Glow.stroke(_red, 3),
    )
    ..drawPath(ball, Paint()..color = _red)
    ..save()
    ..clipPath(ball);
  for (final (dx, color) in const [(-9.0, _snow), (0.0, _pine), (9.0, _snow)]) {
    canvas
      ..drawArc(
        Rect.fromCenter(center: center.translate(dx, 0), width: 20, height: 34),
        -1.3,
        2.6,
        false,
        Glow.stroke(color, 3),
      )
      ..drawLine(
        center.translate(dx - 12, 12),
        center.translate(dx + 6, -14),
        Glow.stroke(color.withValues(alpha: 0.8), 2),
      );
  }
  canvas
    ..restore()
    ..drawPath(ball, Glow.stroke(KittyColors.neon, 2.5));
}

/// Triangular bandana with white dots below Flocke's chin.
void paintBandana(Canvas canvas, KittyLayer layer) {
  final cloth = Path()
    ..moveTo(78, 138)
    ..quadraticBezierTo(120, 152, 162, 138)
    ..quadraticBezierTo(158, 156, 146, 164)
    ..lineTo(120, 188)
    ..lineTo(94, 164)
    ..quadraticBezierTo(82, 156, 78, 138)
    ..close();
  drawFurPath(canvas, cloth, layer, fill: _red);
  if (layer == KittyLayer.neon) return;
  canvas
    ..save()
    ..clipPath(cloth);
  for (final dot in const [
    Offset(94, 155),
    Offset(107, 163),
    Offset(120, 158),
    Offset(133, 163),
    Offset(146, 155),
    Offset(113, 174),
    Offset(127, 174),
  ]) {
    canvas.drawCircle(dot, 2.6, Paint()..color = _snow);
  }
  canvas
    ..drawPath(
      Path()
        ..moveTo(94, 164)
        ..lineTo(120, 188)
        ..lineTo(146, 164),
      Glow.stroke(_pine, 4),
    )
    ..restore();
}

/// Bone with a festive ribbon beside Flocke; it stays when Flocke leaves.
void paintFestiveBone(Canvas canvas) {
  canvas
    ..save()
    ..translate(212, 212)
    ..rotate(-0.25);
  var bone = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-16, -4.5, 16, 4.5),
        const Radius.circular(4),
      ),
    );
  for (final end in const [
    Offset(-17, -5),
    Offset(-17, 5),
    Offset(17, -5),
    Offset(17, 5),
  ]) {
    bone = Path.combine(
      PathOperation.union,
      bone,
      Path()..addOval(Rect.fromCircle(center: end, radius: 6.5)),
    );
  }
  canvas
    ..drawPath(bone, Glow.haloStroke(KittyColors.neon, 6, sigma: 4))
    ..drawPath(bone, Glow.stroke(KittyColors.neon, 4))
    ..drawPath(bone, Paint()..color = _snow)
    ..drawRect(const Rect.fromLTRB(-4, -5, 4, 5), Paint()..color = _red);
  for (final side in const [-1.0, 1.0]) {
    canvas.drawPath(
      Path()
        ..moveTo(0, -5)
        ..quadraticBezierTo(side * 8, -17, side * 13, -9)
        ..quadraticBezierTo(side * 11, -3, 0, -5)
        ..close(),
      Paint()..color = _red,
    );
  }
  canvas
    ..drawCircle(const Offset(0, -5), 3, Paint()..color = _gold)
    ..restore();
}
