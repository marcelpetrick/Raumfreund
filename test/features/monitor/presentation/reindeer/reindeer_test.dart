// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_character.dart';
import 'package:raumfreund/features/monitor/presentation/pet_character.dart';
import 'package:raumfreund/features/monitor/presentation/reindeer/reindeer_character.dart';
import 'package:raumfreund/features/monitor/presentation/reindeer/reindeer_painter.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';

import '../../../../shared/painting/counting_canvas.dart';
import '../../../../shared/painting/pixels.dart';
import '../../../../shared/widgets/test_app.dart';

const Size _stage = Size(320, 230);

ReindeerPainter _painter({
  KittyMood mood = KittyMood.idle,
  double phase = 0.3,
  double walk = 0,
  bool running = false,
  double? wake,
  double? danceProgress,
  Set<SeasonalItem> seasonal = const {},
}) => ReindeerPainter(
  frame: rt<PetFrame>((
    mood: mood,
    phase: phase,
    walk: walk,
    running: running,
    wake: wake,
    danceProgress: danceProgress,
  )),
  seasonal: seasonal,
);

Widget _rudi({
  KittyMood mood = KittyMood.idle,
  bool away = false,
  bool reduced = false,
  bool wake = false,
  double? danceProgress,
  Set<SeasonalItem> seasonal = const {},
}) => testApp(
  Center(
    child: SizedBox.fromSize(
      size: _stage,
      child: ReindeerCharacter(
        mood: mood,
        walkedAway: away,
        reduceMotion: reduced,
        wakeUp: wake,
        danceProgress: danceProgress,
        seasonal: seasonal,
      ),
    ),
  ),
  scaffold: false,
);

ReindeerPainter _shown(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<ReindeerPainter>()
    .last;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _boundsTests();
  _paintingTests();
  _labelTests();
  _motionTests();
}

void _boundsTests() {
  final outfit = SeasonalItem.values
      .where((item) => item.pet == PetKind.reindeer)
      .toSet();

  test('antlers, clothes and effects stay inside the stage', () async {
    for (final size in const [Size(240, 230), Size(500, 250)]) {
      for (final mood in KittyMood.values) {
        for (final phase in [0.0, 0.5, 0.95]) {
          final pixels = await paintedPixels(
            _painter(mood: mood, phase: phase, seasonal: outfit),
            size,
          );
          expect(
            maxEdgeAlpha(pixels, size),
            lessThan(12),
            reason: '$size $mood at $phase',
          );
        }
      }
    }
  });

  test('the dance never leaves the stage', () async {
    for (var i = 0; i <= 16; i++) {
      final pixels = await paintedPixels(
        _painter(danceProgress: i / 16, seasonal: outfit),
        const Size(240, 220),
      );
      expect(
        maxEdgeAlpha(pixels, const Size(240, 220)),
        lessThan(12),
        reason: 'dance step $i',
      );
    }
  });

  test('paints nothing without space', () {
    final canvas = CountingCanvas();
    _painter().paint(canvas, Size.zero);
    expect(canvas.calls, 0);
    _painter().paint(canvas, _stage);
    expect(canvas.calls, greaterThan(0));
  });
}

void _paintingTests() {
  test('every mood and every own item changes the picture', () async {
    final moods = <String>{};
    for (final mood in KittyMood.values) {
      final data = await paintedPixels(_painter(mood: mood), _stage);
      moods.add(Object.hashAll(data).toString());
    }
    expect(moods, hasLength(KittyMood.values.length));

    final plain = await paintedPixels(_painter(), _stage);
    for (final item in SeasonalItem.values) {
      final dressed = await paintedPixels(_painter(seasonal: {item}), _stage);
      expect(
        dressed,
        item.pet == PetKind.reindeer ? isNot(plain) : plain,
        reason: item.name,
      );
    }
  });

  test('waking up starts asleep and then opens the eyes', () async {
    final asleep = await paintedPixels(
      _painter(mood: KittyMood.sleeping),
      _stage,
    );
    final lead = await paintedPixels(_painter(wake: 0), _stage);
    expect(lead, asleep);
    expect(await paintedPixels(_painter(wake: 0.7), _stage), isNot(asleep));
  });

  test('running away looks scared, coming back leaves prints', () async {
    final away = await paintedPixels(
      _painter(mood: KittyMood.happy, walk: 0.4, running: true),
      _stage,
    );
    final back = await paintedPixels(
      _painter(mood: KittyMood.happy, walk: 0.4),
      _stage,
    );
    expect(away, isNot(back));
  });

  test('the dance is still at both ends and while walking', () async {
    final still = await paintedPixels(_painter(), _stage);
    expect(await paintedPixels(_painter(danceProgress: 0), _stage), still);
    expect(
      await paintedPixels(_painter(danceProgress: 0.45), _stage),
      isNot(still),
    );
    expect(
      await paintedPixels(_painter(danceProgress: 0.45, walk: 0.3), _stage),
      await paintedPixels(_painter(walk: 0.3), _stage),
    );
  });

  test('repaints only when something visible changed', () {
    final painter = _painter();
    expect(painter.shouldRepaint(_painter()), isFalse);
    expect(painter.shouldRepaint(_painter(phase: 0.4)), isTrue);
    expect(
      painter.shouldRepaint(_painter(seasonal: {SeasonalItem.reindeerHat})),
      isTrue,
    );
  });
}

void _labelTests() {
  testWidgets('announces mood and only his own clothes', (tester) async {
    await tester.pumpWidget(
      _rudi(
        reduced: true,
        mood: KittyMood.happy,
        seasonal: {
          SeasonalItem.reindeerScarf,
          SeasonalItem.reindeerHat,
          SeasonalItem.miaYarn,
          SeasonalItem.tree,
        },
      ),
    );
    final clothes = '${l10nDe.winterSantaHat}, ${l10nDe.winterScarf}';
    expect(
      find.bySemanticsLabel(
        '${l10nDe.rudiHappy}. ${l10nDe.rudiWearing(clothes)}',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(_rudi(reduced: true));
    expect(find.bySemanticsLabel(l10nDe.rudiIdle), findsOneWidget);
  });

  testWidgets('shows the away sign instead of the clothes', (tester) async {
    await tester.pumpWidget(
      _rudi(
        reduced: true,
        away: true,
        mood: KittyMood.scared,
        seasonal: {SeasonalItem.reindeerHat},
      ),
    );
    await tester.pump();
    expect(find.text(l10nDe.rudiAwaySign), findsOneWidget);
    expect(find.bySemanticsLabel(l10nDe.rudiAwaySign), findsWidgets);
  });
}

void _motionTests() {
  testWidgets('runs away, returns and wakes up like the others', (
    tester,
  ) async {
    await tester.pumpWidget(_rudi());
    await tester.pumpWidget(_rudi(away: true, mood: KittyMood.scared));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_shown(tester).frame.running, isTrue);
    await tester.pump(const Duration(seconds: 5));
    expect(_shown(tester).frame.walk, 1);
    await tester.pumpWidget(_rudi());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_shown(tester).frame.running, isFalse);
    await tester.pump(const Duration(seconds: 8));
    expect(_shown(tester).frame.walk, 0);

    await tester.pumpWidget(_rudi(mood: KittyMood.sleeping));
    await tester.pumpWidget(_rudi(wake: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_shown(tester).frame.wake, isNotNull);
    await tester.pump(const Duration(seconds: 5));
    expect(_shown(tester).frame.wake, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion shows one still picture', (tester) async {
    await tester.pumpWidget(_rudi(reduced: true, danceProgress: 0.4));
    await tester.pumpAndSettle();
    expect(_shown(tester).frame.phase, 0);
    expect(_shown(tester).frame.danceProgress, isNull);
  });
}
