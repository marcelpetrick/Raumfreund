// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/presentation/winter/winter_scene.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';
import 'package:raumfreund/shared/widgets/night_sky_background.dart';

import '../../../../shared/painting/counting_canvas.dart';
import '../../../../shared/painting/pixels.dart';
import '../../../../shared/widgets/test_app.dart';

const Size _stage = Size(400, 230);
const Set<SeasonalItem> _treeParts = {
  SeasonalItem.treeCandles,
  SeasonalItem.treeLights,
  SeasonalItem.treeTopper,
};

WinterStagePainter _painter(
  Set<SeasonalItem> items, {
  double phase = 0,
  WinterLayer layer = WinterLayer.lights,
}) => WinterStagePainter(items: items, phase: phase, layer: layer);

T _paint<T extends CustomPainter>(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<T>()
    .first;

WinterStagePainter _layer(WidgetTester tester, WinterLayer layer) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<WinterStagePainter>()
    .singleWhere((painter) => painter.layer == layer);

Finder _painting<T extends CustomPainter>() => find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is T,
);

Widget _scene(Set<SeasonalItem> items, {bool reduced = false}) => testApp(
  Center(
    child: SizedBox.fromSize(
      size: _stage,
      child: WinterStage(items: items, child: const Text('pet')),
    ),
  ),
  scaffold: false,
  disableAnimations: reduced,
);

Widget _sky(Set<SeasonalItem> items, {bool reduced = false}) => testApp(
  WinterSky(items: items, child: const Text('page')),
  scaffold: false,
  disableAnimations: reduced,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _stagePainterTests();
  _skyPainterTests();
  _stageWidgetTests();
  _skyWidgetTests();
  _stateTests();
}

void _stagePainterTests() {
  test('each decoration is drawn in its layer', () async {
    final empty = await paintedPixels(_painter(const {}), _stage);
    for (final (item, layer) in const [
      (SeasonalItem.winterNight, WinterLayer.scenery),
      (SeasonalItem.snow, WinterLayer.scenery),
      (SeasonalItem.nativity, WinterLayer.scenery),
      (SeasonalItem.bethlehemStar, WinterLayer.lights),
      (SeasonalItem.tree, WinterLayer.lights),
      (SeasonalItem.candles, WinterLayer.front),
    ]) {
      for (final other in WinterLayer.values) {
        expect(
          await paintedPixels(_painter({item}, layer: other), _stage),
          other == layer ? isNot(empty) : empty,
          reason: '${item.name} in ${other.name}',
        );
      }
    }
  });

  test('tree decorations need the tree and each one is visible', () async {
    final empty = await paintedPixels(_painter(const {}), _stage);
    expect(await paintedPixels(_painter(_treeParts), _stage), empty);
    final tree = await paintedPixels(_painter({SeasonalItem.tree}), _stage);
    for (final part in _treeParts) {
      expect(
        await paintedPixels(_painter({SeasonalItem.tree, part}), _stage),
        isNot(tree),
        reason: part.name,
      );
    }
  });

  test('all decorations fit on narrow phones and on tablets', () async {
    final items = SeasonalItem.values.toSet()
      // The ground is meant to run out at the edge.
      ..removeAll({SeasonalItem.winterNight, SeasonalItem.snow});
    for (final size in const [Size(288, 230), Size(400, 250), Size(700, 250)]) {
      for (final layer in WinterLayer.values) {
        for (final phase in [0.0, 0.3, 0.8]) {
          final pixels = await paintedPixels(
            _painter(items, phase: phase, layer: layer),
            size,
          );
          expect(maxEdgeAlpha(pixels, size), lessThan(40), reason: '$size');
        }
      }
    }
  });

  test('moves closer to the companion when there is room', () {
    expect(WinterStagePainter.leftCenter(300), 10);
    expect(WinterStagePainter.leftCenter(420), -24);
    expect(WinterStagePainter.leftCenter(900), -62);
  });

  test('paints nothing without space', () async {
    // A canvas without height leaves no room for the stage.
    final canvas = CountingCanvas();
    _painter(const {SeasonalItem.tree}).paint(canvas, Size.zero);
    expect(canvas.calls, 0);
    _painter(const {SeasonalItem.tree}).paint(canvas, _stage);
    expect(canvas.calls, greaterThan(0));
  });

  test('repaints only on changes', () {
    final painter = _painter(const {SeasonalItem.tree});
    expect(painter.shouldRepaint(_painter({SeasonalItem.tree})), isFalse);
    expect(
      painter.shouldRepaint(_painter({SeasonalItem.tree}, phase: 0.5)),
      isTrue,
    );
    expect(
      painter.shouldRepaint(
        _painter({SeasonalItem.tree}, layer: WinterLayer.front),
      ),
      isTrue,
    );
    expect(painter.shouldRepaint(_painter(const {})), isTrue);
  });
}

void _skyPainterTests() {
  test('snow loops without a jump', () async {
    const size = Size(200, 300);
    final start = await paintedPixels(
      rt(const SnowfallPainter(phase: 0)),
      size,
    );
    expect(await paintedPixels(const SnowfallPainter(phase: 1), size), start);
    expect(
      await paintedPixels(const SnowfallPainter(phase: 0.4), size),
      isNot(start),
    );
    expect(
      const SnowfallPainter(phase: 0)
          .shouldRepaint(const SnowfallPainter(phase: 0)),
      isFalse,
    );
    expect(
      const SnowfallPainter(phase: 0)
          .shouldRepaint(const SnowfallPainter(phase: 0.1)),
      isTrue,
    );
  });

  test('the winter night fills the page once', () async {
    const size = Size(200, 300);
    final painter = rt(const WinterNightPainter());
    final pixels = await paintedPixels(painter, size);
    expect(pixels[3], 255);
    expect(pixels.last, 255);
    expect(painter.shouldRepaint(const WinterNightPainter()), isFalse);
  });
}

void _stageWidgetTests() {
  testWidgets('without decorations the companion stands alone', (tester) async {
    await tester.pumpWidget(_scene({SeasonalItem.miaYarn}));
    expect(find.text('pet'), findsOneWidget);
    expect(_painting<WinterStagePainter>(), findsNothing);
  });

  testWidgets('describes the scene and animates lights slowly', (tester) async {
    await tester.pumpWidget(
      _scene({SeasonalItem.tree, SeasonalItem.treeLights}),
    );
    expect(
      find.bySemanticsLabel(
        l10nDe.winterSceneLabel(
          '${l10nDe.winterTree}, ${l10nDe.winterTreeLights}',
        ),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 3));
    expect(_layer(tester, WinterLayer.lights).phase, closeTo(0.25, 0.01));
    expect(_layer(tester, WinterLayer.scenery).phase, 0);
    // Between two of the 15 steps per second nothing is painted again.
    final before = _layer(tester, WinterLayer.lights);
    await tester.pump(const Duration(milliseconds: 10));
    expect(_layer(tester, WinterLayer.lights).shouldRepaint(before), isFalse);
    await tester.pump(const Duration(milliseconds: 70));
    expect(_layer(tester, WinterLayer.lights).shouldRepaint(before), isTrue);
    // Switching the lights off stops the loop.
    await tester.pumpWidget(_scene({SeasonalItem.tree}));
    await tester.pumpAndSettle();
    expect(_layer(tester, WinterLayer.lights).phase, 0);
  });

  testWidgets('stands still with reduced motion', (tester) async {
    await tester.pumpWidget(_scene(SeasonalItem.values.toSet(), reduced: true));
    await tester.pumpAndSettle();
    for (final layer in WinterLayer.values) {
      expect(_layer(tester, layer).phase, 0);
    }
  });
}

void _stateTests() {
  testWidgets('switching decorations keeps the state of page and companion', (
    tester,
  ) async {
    for (final build in [_scene, _sky]) {
      await tester.pumpWidget(build(const {}, reduced: true));
      final text = find.byType(Text);
      final before = tester.element(text);
      for (final items in [
        {SeasonalItem.snow},
        {SeasonalItem.winterNight, SeasonalItem.candles, SeasonalItem.tree},
        <SeasonalItem>{},
      ]) {
        await tester.pumpWidget(build(items, reduced: true));
        expect(tester.element(text), same(before), reason: '$items');
      }
    }
  });
}

void _skyWidgetTests() {
  testWidgets('keeps the usual sky unless an item changes it', (tester) async {
    await tester.pumpWidget(_sky(const {SeasonalItem.tree}));
    expect(find.byType(NightSkyBackground), findsOneWidget);
    expect(_painting<SnowfallPainter>(), findsNothing);
    expect(find.text('page'), findsOneWidget);
  });

  testWidgets('snow falls over the usual sky or the winter night', (
    tester,
  ) async {
    await tester.pumpWidget(_sky(const {SeasonalItem.snow}));
    expect(find.byType(NightSkyBackground), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    expect(_paint<SnowfallPainter>(tester).phase, closeTo(0.5, 0.01));

    await tester.pumpWidget(
      _sky(const {SeasonalItem.snow, SeasonalItem.winterNight}),
    );
    expect(find.byType(NightSkyBackground), findsNothing);
    expect(_painting<WinterNightPainter>(), findsOneWidget);
    expect(_painting<SnowfallPainter>(), findsOneWidget);
  });

  testWidgets('snow rests with reduced motion', (tester) async {
    await tester.pumpWidget(_sky(const {SeasonalItem.snow}, reduced: true));
    await tester.pumpAndSettle();
    expect(_paint<SnowfallPainter>(tester).phase, 0);
    await tester.pumpWidget(
      _sky(const {SeasonalItem.winterNight}, reduced: true),
    );
    expect(_painting<SnowfallPainter>(), findsNothing);
  });
}
