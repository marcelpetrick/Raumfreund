// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/glow.dart';
import '../kitty/kitty_body.dart' show KittyLayer, drawFurPath;
import '../kitty/kitty_pose.dart';
import 'reindeer_shapes.dart';

const Color _red = Color(0xFFE2304A);
const Color _redDark = Color(0xFFB01E3A);
const Color _snow = Color(0xFFFFFAF5);
const Color _pine = Color(0xFF1FA36B);
const Color _gold = Color(0xFFFFD75E);

/// Loud knitted sweater, clipped to the body so that it moves with it.
void paintUglySweater(Canvas canvas, KittyPose pose, KittyLayer layer) {
  if (layer == KittyLayer.neon) return; // covered by the body outline
  final body = reindeerBodyPath();
  canvas
    ..save()
    ..clipPath(body)
    ..drawPath(body, Paint()..color = _red);
  final zigzag = Path()..moveTo(66, 168);
  for (var x = 66.0; x < 176; x += 14) {
    zigzag
      ..lineTo(x + 7, 160)
      ..lineTo(x + 14, 168);
  }
  canvas
    ..drawPath(zigzag, Glow.stroke(_snow, 4))
    ..drawPath(zigzag.shift(const Offset(0, 9)), Glow.stroke(_pine, 4))
    ..drawRect(
      const Rect.fromLTRB(60, 189, 180, 206),
      Paint()..color = _redDark,
    );
  for (var x = 72.0; x < 172; x += 7) {
    canvas.drawLine(Offset(x, 190), Offset(x, 206), Glow.stroke(_red, 2));
  }
  canvas.restore();
  for (final (x, lift) in [
    (98.0, pose.leftPawLift),
    (142.0, pose.rightPawLift),
  ]) {
    final sleeve = RRect.fromRectAndRadius(
      Rect.fromLTRB(x - 12.5, 160 - lift, x + 12.5, 187 - lift),
      const Radius.circular(10),
    );
    canvas
      ..drawRRect(sleeve, Paint()..color = _red)
      ..drawLine(
        Offset(x - 9, 183 - lift),
        Offset(x + 9, 183 - lift),
        Glow.stroke(_snow, 5),
      );
  }
  _paintFir(canvas);
}

void _paintFir(Canvas canvas) {
  final fir = Path()
    ..moveTo(120, 151)
    ..lineTo(129, 165)
    ..lineTo(125, 165)
    ..lineTo(133, 178)
    ..lineTo(107, 178)
    ..lineTo(115, 165)
    ..lineTo(111, 165)
    ..close();
  canvas
    ..drawPath(fir, Glow.stroke(_snow, 4))
    ..drawPath(fir, Paint()..color = _pine);
  for (final (dot, color) in const [
    (Offset(120, 163), _gold),
    (Offset(114, 174), _red),
    (Offset(126, 173), _gold),
  ]) {
    canvas.drawCircle(dot, 2.4, Paint()..color = color);
  }
  canvas.drawCircle(const Offset(120, 151), 3.4, Paint()..color = _gold);
}

/// Striped winter scarf with a fringed end.
void paintWinterScarf(Canvas canvas, KittyPose pose, KittyLayer layer) {
  canvas
    ..save()
    ..translate(146, 148)
    ..rotate(-0.25 - 0.5 * pose.tailAngle);
  final end = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-10, 0, 11, 38),
        const Radius.circular(5),
      ),
    );
  drawFurPath(canvas, end, layer, fill: _pine);
  if (layer == KittyLayer.fill) {
    canvas
      ..drawLine(
        const Offset(-7, 21),
        const Offset(8, 21),
        Glow.stroke(_snow, 4),
      )
      ..drawLine(
        const Offset(-7, 30),
        const Offset(8, 30),
        Glow.stroke(_red, 4),
      );
    for (var x = -7.0; x <= 8; x += 5) {
      canvas.drawLine(Offset(x, 38), Offset(x, 44), Glow.stroke(_snow, 2.5));
    }
  }
  canvas.restore();
  final band = RRect.fromRectAndRadius(
    const Rect.fromLTRB(72, 137, 168, 161),
    const Radius.circular(12),
  );
  drawFurPath(canvas, Path()..addRRect(band), layer, fill: _pine);
  if (layer == KittyLayer.neon) return;
  canvas
    ..save()
    ..clipRRect(band);
  for (var i = 0; i < 7; i++) {
    final x = 78 + i * 15.0;
    canvas.drawLine(
      Offset(x - 3, 164),
      Offset(x + 4, 134),
      Glow.stroke(i.isEven ? _snow : _red, 5),
    );
  }
  canvas.restore();
}
