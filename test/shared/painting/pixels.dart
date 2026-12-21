// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Paints [painter] on a transparent canvas and returns its RGBA bytes.
Future<Uint8List> paintedPixels(CustomPainter painter, Size size) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final data = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  picture.dispose();
  return data;
}

/// Highest opacity on the outermost pixels: near zero means that nothing is
/// cut off at the canvas edge.
int maxEdgeAlpha(Uint8List rgba, Size size) {
  final width = size.width.toInt();
  final height = size.height.toInt();
  var highest = 0;
  void visit(int x, int y) {
    final alpha = rgba[(y * width + x) * 4 + 3];
    if (alpha > highest) highest = alpha;
  }

  for (var x = 0; x < width; x++) {
    visit(x, 0);
    visit(x, height - 1);
  }
  for (var y = 0; y < height; y++) {
    visit(0, y);
    visit(width - 1, y);
  }
  return highest;
}
