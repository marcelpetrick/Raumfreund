// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/glow.dart';
import '../kitty/kitty_body.dart' show KittyColors, KittyLayer, drawFurPath;
import '../kitty/kitty_mood.dart';
import '../kitty/kitty_pose.dart';

const Color _furColor = Color(0xFFE8AD74);
const Color _furShade = Color(0xFFC98550);
const Color _light = Color(0xFFFFF6EA);
const Color _antler = Color(0xFFFFDDA8);
const Color _nose = Color(0xFF5A2E3A);
const Color _iris = Color(0xFF2FA98C);
const Rect _head = Rect.fromLTRB(58, 40, 182, 142);
const Rect _muzzle = Rect.fromLTRB(94, 98, 146, 145);
const Size _eyeSize = Size(31, 40);
const double _antlerWidth = 8;
const Color _hoof = Color(0xFF4A2C3F);

Path _oval(Rect rect) => Path()..addOval(rect);

Path _roundRect(Rect rect, double radius) =>
    Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

void _mirrored(Canvas canvas, void Function(double side) draw) {
  for (final side in const [-1.0, 1.0]) {
    canvas
      ..save()
      ..translate(120, 0)
      ..scale(side, 1);
    draw(side);
    canvas.restore();
  }
}

void _fur(Canvas canvas, Path path, KittyLayer layer) {
  drawFurPath(canvas, path, layer, fill: _furColor);
  if (layer == KittyLayer.neon) return;
  final bounds = path.getBounds();
  canvas.drawPath(
    path,
    Paint()
      ..shader = ui.Gradient.radial(
        bounds.topLeft + Offset(bounds.width * 0.42, bounds.height * 0.3),
        0.8 * math.max(bounds.width, bounds.height),
        [_furColor, _furColor, _furShade],
        const [0, 0.55, 1],
      ),
  );
}

/// Short upright tuft of a tail that flicks with the mood.
void paintReindeerTail(Canvas canvas, KittyPose pose, KittyLayer layer) {
  canvas
    ..save()
    ..translate(166, 180)
    ..rotate(-pose.tailAngle * 0.9);
  final tail = Path()
    ..moveTo(-6, 8)
    ..quadraticBezierTo(18, 12, 25, -8)
    ..quadraticBezierTo(24, -26, 9, -22)
    ..quadraticBezierTo(-4, -14, -6, 8)
    ..close();
  drawFurPath(canvas, tail, layer, fill: _light);
  canvas.restore();
}

/// Body silhouette, reused to fit the sweater.
Path reindeerBodyPath() => _oval(const Rect.fromLTRB(70, 122, 170, 204));

/// Rounded body, light belly and two hoofed front legs.
void paintReindeerBody(Canvas canvas, KittyPose pose, KittyLayer layer) {
  _fur(canvas, reindeerBodyPath(), layer);
  if (layer == KittyLayer.fill) {
    canvas.drawOval(
      const Rect.fromLTRB(94, 142, 146, 198),
      Paint()..color = _light,
    );
    _paintSpots(canvas);
  }
  for (final (x, lift) in [
    (98.0, pose.leftPawLift),
    (142.0, pose.rightPawLift),
  ]) {
    final leg = _roundRect(
      Rect.fromLTRB(x - 11, 162 - lift, x + 11, 204 - lift),
      11,
    );
    _fur(canvas, leg, layer);
    final hoof = Path()
      ..moveTo(x - 13, 208 - lift)
      ..quadraticBezierTo(x - 13, 194 - lift, x, 193 - lift)
      ..quadraticBezierTo(x + 13, 194 - lift, x + 13, 208 - lift)
      ..close();
    drawFurPath(canvas, hoof, layer, fill: _hoof);
    if (layer == KittyLayer.fill) {
      canvas.drawLine(
        Offset(x, 198 - lift),
        Offset(x, 207 - lift),
        Glow.stroke(_light.withValues(alpha: 0.7), 2),
      );
    }
  }
}

void _paintSpots(Canvas canvas) {
  final paint = Paint()..color = _light;
  for (final spot in const [
    Offset(82, 150),
    Offset(78, 164),
    Offset(84, 178),
    Offset(158, 150),
    Offset(162, 164),
    Offset(156, 178),
  ]) {
    canvas.drawCircle(spot, 3.4, paint);
  }
}

/// Leaf-shaped ears below the antlers. They sink when the room gets loud.
void paintReindeerEars(Canvas canvas, KittyPose pose, KittyLayer layer) {
  final droop = pose.earDroop;
  final reach = _head.width / 2;
  _mirrored(canvas, (_) {
    canvas
      ..translate(reach - 14, 70)
      ..rotate(0.75 * droop - 0.12);
    final ear = Path()
      ..moveTo(-4, -10)
      ..quadraticBezierTo(18, -24, 40, -8)
      ..quadraticBezierTo(24, 14, -2, 12)
      ..close();
    _fur(canvas, ear, layer);
    if (layer == KittyLayer.neon) return;
    final inner = Path()
      ..moveTo(4, -4)
      ..quadraticBezierTo(18, -14, 32, -6)
      ..quadraticBezierTo(20, 7, 4, 6)
      ..close();
    canvas.drawPath(inner, Paint()..color = KittyColors.innerEar);
  });
}

Path _antlerPath() => Path()
  ..moveTo(22, 50)
  ..cubicTo(24, 20, 62, 14, 52, -18)
  ..moveTo(31, 24)
  ..quadraticBezierTo(24, 10, 28, -6)
  ..moveTo(49, 4)
  ..quadraticBezierTo(62, 0, 69, -10);

/// Antlers. They tip outwards a little when the reindeer is frightened.
void paintReindeerAntlers(Canvas canvas, KittyPose pose, KittyLayer layer) {
  const width = _antlerWidth;
  final path = _antlerPath();
  _mirrored(canvas, (_) {
    canvas
      ..translate(26, 52)
      ..rotate(0.14 * pose.earDroop)
      ..translate(-26, -52);
    if (layer == KittyLayer.neon) {
      canvas
        ..drawPath(path, Glow.haloStroke(KittyColors.neon, width + 9, sigma: 6))
        ..drawPath(path, Glow.stroke(KittyColors.neon, width + 6));
      return;
    }
    canvas
      ..drawPath(path, Glow.stroke(_antler, width))
      ..drawPath(
        path.shift(const Offset(-1.5, -1)),
        Glow.stroke(Colors.white.withValues(alpha: 0.35), width * 0.25),
      );
  });
}

/// Head with a light muzzle and three white spots on the forehead.
void paintReindeerHead(Canvas canvas, KittyLayer layer) {
  _fur(canvas, _oval(_head), layer);
  if (layer == KittyLayer.neon) return;
  final light = Paint()..color = _light;
  canvas.drawOval(_muzzle, light);
  for (final spot in const [
    Offset(120, 56),
    Offset(109, 62),
    Offset(131, 62),
  ]) {
    canvas.drawCircle(spot, 3, light);
  }
}

/// Eyes, brows, blush, nose and mouth for [mood].
void paintReindeerFace(Canvas canvas, KittyMood mood, KittyPose pose) {
  final shown = pose.wake != null ? KittyMood.idle : mood;
  final spread = _head.width * 0.225;
  for (final side in const [-1.0, 1.0]) {
    final center = Offset(120 + side * spread, 91);
    _paintEye(canvas, center, side, shown, pose);
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(side * 13, 25),
        width: 20,
        height: 11,
      ),
      Paint()..color = KittyColors.blush.withValues(alpha: 0.55),
    );
    if (shown == KittyMood.uneasy || shown == KittyMood.scared) {
      canvas.drawLine(
        center.translate(side * 14, -20),
        center.translate(-side * 8, -27),
        Glow.stroke(KittyColors.ink, 3.5),
      );
    }
  }
  _paintMouth(canvas, shown, pose.yawn);
  _paintNose(canvas);
}

void _paintEye(
  Canvas canvas,
  Offset center,
  double side,
  KittyMood mood,
  KittyPose pose,
) {
  final pen = Glow.stroke(KittyColors.ink, 4);
  if (mood == KittyMood.happy) {
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - 13, center.dy + 5)
        ..quadraticBezierTo(
          center.dx,
          center.dy - 14,
          center.dx + 13,
          center.dy + 5,
        ),
      pen,
    );
    return;
  }
  if (mood == KittyMood.sleeping || pose.eyeOpen < 0.12) {
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - 12, center.dy)
        ..quadraticBezierTo(
          center.dx,
          center.dy + 10,
          center.dx + 12,
          center.dy,
        ),
      pen,
    );
    return;
  }
  final eye = Rect.fromCenter(
    center: center,
    width: _eyeSize.width,
    height: _eyeSize.height * pose.eyeOpen,
  );
  if (mood == KittyMood.scared) {
    canvas
      ..drawOval(eye.inflate(2), Paint()..color = KittyColors.ink)
      ..drawOval(eye.deflate(1.5), Paint()..color = Colors.white)
      ..drawCircle(
        center.translate(pose.lookDx, 1),
        5.5,
        Paint()..color = KittyColors.ink,
      )
      ..drawCircle(
        center.translate(pose.lookDx + 2, -1),
        1.8,
        Paint()..color = Colors.white,
      );
    return;
  }
  _paintIris(canvas, eye, pose);
  for (final (dx, dy) in const [(17.0, -14.0), (20.0, -7.0)]) {
    canvas.drawLine(
      center.translate(side * (dx - 6), dy + 3),
      center.translate(side * (dx + 1), dy - 2),
      Glow.stroke(KittyColors.ink, 3),
    );
  }
}

void _paintIris(Canvas canvas, Rect eye, KittyPose pose) {
  canvas
    ..save()
    ..clipPath(_oval(eye))
    ..drawOval(eye, Paint()..color = KittyColors.ink)
    ..translate(pose.lookDx, 0)
    ..drawOval(
      Rect.fromCenter(
        center: eye.center.translate(0, eye.height * 0.22),
        width: eye.width * 0.8,
        height: eye.height * 0.55,
      ),
      Paint()..color = _iris,
    )
    ..drawCircle(
      eye.center.translate(4, -eye.height * 0.2),
      5,
      Paint()..color = Colors.white,
    )
    ..drawCircle(
      eye.center.translate(-5, eye.height * 0.2),
      2.4,
      Paint()..color = Colors.white,
    )
    ..restore();
}

void _paintNose(Canvas canvas) {
  final nose = Rect.fromCenter(
    center: Offset(120, _muzzle.top + 11),
    width: 21,
    height: 14,
  );
  canvas
    ..drawOval(nose, Paint()..color = _nose)
    ..drawOval(
      Rect.fromCenter(
        center: nose.center.translate(-4, -4),
        width: 8,
        height: 5,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.75),
    );
}

void _paintMouth(Canvas canvas, KittyMood mood, double yawn) {
  final y = _muzzle.top + 26;
  final pen = Glow.stroke(KittyColors.ink, 3);
  if (mood == KittyMood.happy || yawn > 0.05) {
    final open = Path()
      ..moveTo(108, y)
      ..quadraticBezierTo(120, y + 5, 132, y)
      ..quadraticBezierTo(130, y + 15, 120, y + 15)
      ..quadraticBezierTo(110, y + 15, 108, y)
      ..close();
    canvas
      ..drawPath(open, Paint()..color = KittyColors.mouth)
      ..drawOval(
        Rect.fromCenter(center: Offset(120, y + 11), width: 13, height: 7),
        Paint()..color = KittyColors.tongue,
      );
    return;
  }
  if (mood == KittyMood.scared) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(120, y + 6), width: 12, height: 14),
      Paint()..color = KittyColors.mouth,
    );
    return;
  }
  final mouth = Path()..moveTo(109, y + 1);
  if (mood == KittyMood.uneasy) {
    mouth
      ..quadraticBezierTo(113, y - 3, 117, y + 2)
      ..quadraticBezierTo(121, y + 6, 125, y + 1)
      ..quadraticBezierTo(128, y - 2, 132, y + 2);
  } else {
    mouth
      ..quadraticBezierTo(114, y + 8, 120, y + 1)
      ..quadraticBezierTo(126, y + 8, 131, y + 1);
  }
  canvas.drawPath(mouth, pen);
}
