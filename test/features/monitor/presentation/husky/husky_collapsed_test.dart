// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/presentation/husky/husky_painter.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_character.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';

/// Counts every canvas call; any call at all means something was drawn.
final class _CountingCanvas implements Canvas {
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls++;
    return null;
  }
}

Future<Uint8List> _pixels(HuskyPainter painter, Size size) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final data = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  picture.dispose();
  return data;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a collapsed layout draws nothing', () {
    for (final size in const [Size(320, 0), Size(0, 230), Size.zero]) {
      final canvas = _CountingCanvas();
      const HuskyPainter(
        mood: KittyMood.happy,
        phase: 0.3,
        walk: 0,
        danceProgress: 0.5,
        accessories: {KittyAccessory.bow},
      ).paint(canvas, size);
      expect(canvas.calls, 0, reason: '$size');
    }
  });

  test('the same painter draws once it has room', () async {
    const size = Size(320, 304);
    final pixels = await _pixels(
      const HuskyPainter(mood: KittyMood.happy, phase: 0.3, walk: 0),
      size,
    );
    expect(pixels.any((byte) => byte != 0), isTrue);
  });
}
