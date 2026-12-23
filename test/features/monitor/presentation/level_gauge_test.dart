// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/monitor/domain/zone.dart';
import 'package:raumfreund/features/monitor/presentation/level_gauge.dart';

import '../../../goldens/golden_fonts.dart';
import '../../../shared/widgets/test_app.dart';

/// Text on the ring raises no layout error, so positions are compared. This
/// needs the real Roboto: the box font of the tests is about twice as wide.
/// The font stays loaded for the whole file, hence a file of its own.
void main() {
  setUpAll(loadGoldenFonts);

  // Gauge widths of a very small, a small and a usual phone, and a tablet.
  for (final width in const [240.0, 288.0, 328.0, 560.0]) {
    for (final scale in const [1.0, 1.3, 1.5, 2.0]) {
      testWidgets('value stays inside a $width wide ring at ${scale}x', (
        tester,
      ) async {
        for (final level in const [null, 5.0, 64.0, 104.0, 130.0]) {
          await _pumpGauge(tester, level, width: width, scale: scale);
          _expectInsideRing(tester, find.text(_valueText(level)));
          _expectInsideRing(tester, find.text(l10nDe.gaugeEstimated));
        }
      });
    }
  }

  testWidgets('at normal text size the value keeps its size and place', (
    tester,
  ) async {
    for (final level in const [null, 5.0, 64.0, 104.0, 130.0]) {
      await _pumpGauge(tester, level, width: 328, scale: 1);
      final gauge = tester.getRect(find.byType(LevelGauge));
      final value = find.text(_valueText(level));
      final label = find.text(l10nDe.gaugeEstimated);
      for (final text in [value, label]) {
        final shown = tester.getRect(text);
        // getSize is the size before any scaling by a parent.
        expect(shown.width, moreOrLessEquals(tester.getSize(text).width));
        expect(shown.height, moreOrLessEquals(tester.getSize(text).height));
        expect(shown.center.dx, moreOrLessEquals(gauge.center.dx));
      }
      expect(tester.getRect(label).bottom, moreOrLessEquals(gauge.bottom - 26));
      expect(
        tester.getRect(value).bottom,
        moreOrLessEquals(tester.getRect(label).top),
      );
    }
  });
}

String _valueText(double? level) =>
    level == null ? l10nDe.gaugeNoValue : l10nDe.gaugeValue(level.round());

Future<void> _pumpGauge(
  WidgetTester tester,
  double? level, {
  required double width,
  required double scale,
}) async {
  setScreenSize(tester, const Size(800, 600));
  await tester.pumpWidget(
    testApp(
      Center(
        child: SizedBox(
          width: width,
          child: LevelGauge(
            levelDb: level,
            zone: level == null ? null : Zone.yellow,
            thresholds: Thresholds.defaults,
          ),
        ),
      ),
      textScale: scale,
    ),
  );
  expect(tester.takeException(), isNull);
}

/// Expects every corner of [text] within the inner edge of the painted ring.
void _expectInsideRing(WidgetTester tester, Finder text) {
  final gauge = find.descendant(
    of: find.byType(LevelGauge),
    matching: find.byType(CustomPaint),
  );
  late Rect ring;
  late double stroke;
  expect(
    gauge,
    paints..something((method, arguments) {
      if (method != #drawArc) return false;
      ring = arguments.first as Rect;
      stroke = (arguments.last as Paint).strokeWidth;
      return true;
    }),
  );
  final center = tester.getTopLeft(gauge) + ring.center;
  final inner = ring.width / 2 - stroke / 2;
  final shown = tester.getRect(text);
  for (final corner in [
    shown.topLeft,
    shown.topRight,
    shown.bottomLeft,
    shown.bottomRight,
  ]) {
    expect(
      (corner - center).distance,
      lessThanOrEqualTo(inner),
      reason: '$text at $shown, ring $center radius $inner',
    );
  }
}
