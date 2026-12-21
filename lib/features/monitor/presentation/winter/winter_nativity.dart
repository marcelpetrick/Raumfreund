// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/glow.dart';
import 'winter_tree.dart' show starPath;

const Color _wood = Color(0xFF9A6A45);
const Color _woodDark = Color(0xFF6B4630);
const Color _woodGlow = Color(0xFFFFC48A);
const Color _straw = Color(0xFFFFD98A);
const Color _skin = Color(0xFFF2C6A0);
const Color _ink = Color(0xFF3A2440);
const Color _starLight = Color(0xFFFFF3B0);

/// Small open stable on the origin with Mary, Joseph and the child in the
/// manger. It is about 100 units wide and 100 units tall.
void paintNativity(Canvas canvas) {
  _paintStable(canvas);
  _paintFigure(
    canvas,
    const Offset(-25, -4),
    robe: const Color(0xFF4C8DFF),
    veil: const Color(0xFFBFDCFF),
    lean: 0.1,
  );
  _paintFigure(
    canvas,
    const Offset(25, -4),
    robe: const Color(0xFFB57A4B),
    veil: const Color(0xFF7A4B34),
    lean: -0.1,
  );
  _paintManger(canvas);
}

void _paintStable(Canvas canvas) {
  const inside = Rect.fromLTRB(-44, -66, 44, 0);
  final roof = Path()
    ..moveTo(-56, -58)
    ..lineTo(0, -100)
    ..lineTo(56, -58)
    ..lineTo(50, -52)
    ..lineTo(0, -88)
    ..lineTo(-50, -52)
    ..close();
  final gable = Path()
    ..moveTo(-46, -58)
    ..lineTo(0, -90)
    ..lineTo(46, -58)
    ..close();
  final post = Paint()..color = _wood;
  canvas
    ..drawRect(inside, Glow.halo(_woodGlow, sigma: 9, alpha: 0.45))
    ..drawRect(inside, Paint()..color = const Color(0xFF4A2C35))
    ..drawPath(gable, Paint()..color = const Color(0xFF4A2C35))
    ..drawCircle(
      const Offset(0, -26),
      26,
      Glow.halo(_starLight, sigma: 14, alpha: 0.5),
    )
    ..drawRect(const Rect.fromLTRB(-48, -60, -41, 0), post)
    ..drawRect(const Rect.fromLTRB(41, -60, 48, 0), post)
    ..drawPath(roof, Glow.stroke(_woodGlow, 3.5))
    ..drawPath(roof, Paint()..color = _woodDark)
    ..drawLine(
      const Offset(-54, -59),
      const Offset(0, -99),
      Glow.stroke(const Color(0xFFF4FBFF), 5),
    )
    ..drawLine(
      const Offset(54, -59),
      const Offset(0, -99),
      Glow.stroke(const Color(0xFFF4FBFF), 5),
    );
}

void _paintFigure(
  Canvas canvas,
  Offset foot, {
  required Color robe,
  required Color veil,
  required double lean,
}) {
  final body = Path()
    ..moveTo(-13, 0)
    ..quadraticBezierTo(-11, -30, 0, -34)
    ..quadraticBezierTo(11, -30, 13, 0)
    ..close();
  canvas
    ..save()
    ..translate(foot.dx, foot.dy)
    ..rotate(lean)
    ..drawPath(body, Paint()..color = robe)
    ..drawCircle(const Offset(0, -38), 11, Paint()..color = veil)
    ..drawCircle(Offset(lean.sign * 1.5, -36.5), 7.5, Paint()..color = _skin);
  for (final dx in const [-2.6, 2.6]) {
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(dx + lean.sign * 2.5, -36),
        width: 3.6,
        height: 3,
      ),
      0,
      math.pi,
      false,
      Glow.stroke(_ink, 1.2),
    );
  }
  canvas.restore();
}

void _paintManger(Canvas canvas) {
  final straw = Path()
    ..moveTo(-17, -14)
    ..quadraticBezierTo(0, -25, 17, -14)
    ..close();
  final crib = Path()
    ..moveTo(-18, -15)
    ..lineTo(18, -15)
    ..lineTo(12, -4)
    ..lineTo(-12, -4)
    ..close();
  final leg = Glow.stroke(_woodDark, 3);
  canvas
    ..drawLine(const Offset(-10, -5), const Offset(-14, 1), leg)
    ..drawLine(const Offset(10, -5), const Offset(14, 1), leg)
    ..drawPath(straw, Glow.stroke(_straw, 3))
    ..drawPath(straw, Paint()..color = _straw)
    ..drawOval(
      const Rect.fromLTRB(-6, -25, 14, -14),
      Paint()..color = const Color(0xFFFFFAF5),
    )
    ..drawCircle(
      const Offset(-7, -22),
      8.5,
      Glow.halo(_starLight, sigma: 3, alpha: 0.9),
    )
    ..drawCircle(const Offset(-7, -21), 6, Paint()..color = _skin)
    ..drawPath(crib, Paint()..color = _wood);
  for (final dx in const [-9.2, -4.8]) {
    canvas.drawArc(
      Rect.fromCenter(center: Offset(dx, -21.5), width: 3, height: 2.6),
      0,
      math.pi,
      false,
      Glow.stroke(_ink, 1.1),
    );
  }
}

/// Star of Bethlehem at the origin with long rays and a downward tail.
void paintBethlehemStar(Canvas canvas, double phase) {
  final pulse = 0.75 + 0.15 * math.sin(2 * math.pi * phase * 2);
  final tail = Path()
    ..moveTo(-5, 0)
    ..lineTo(0, 74)
    ..lineTo(5, 0)
    ..close();
  final rays = starPath(Offset.zero, 27, 5.5, 4);
  final diagonal = starPath(Offset.zero, 17, 5.5, 4);
  canvas
    ..drawCircle(
      Offset.zero,
      26,
      Glow.halo(_starLight, sigma: 18, alpha: 0.55 * pulse),
    )
    ..drawPath(
      tail,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _starLight.withValues(alpha: pulse),
            _starLight.withValues(alpha: 0),
          ],
        ).createShader(const Rect.fromLTRB(-5, 0, 5, 74)),
    )
    ..save()
    ..rotate(math.pi / 4)
    ..drawPath(diagonal, Paint()..color = const Color(0xFFFFD75E))
    ..restore()
    ..drawPath(rays, Glow.halo(_starLight, sigma: 5, alpha: pulse))
    ..drawPath(rays, Paint()..color = const Color(0xFFFFFBE0));
}
