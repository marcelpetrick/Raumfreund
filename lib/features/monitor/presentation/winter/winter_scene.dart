// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/glow.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../shared/widgets/night_sky_background.dart';
import '../../../shop/domain/seasonal_item.dart';
import 'pet_stage.dart';
import 'seasonal_item_names.dart';
import 'winter_nativity.dart';
import 'winter_tree.dart';

const Color _snow = Color(0xFFF4FBFF);

/// Repeats a slow 0..1 phase while [animate] is set, otherwise shows phase 0.
class _WinterLoop extends StatefulWidget {
  const _WinterLoop({required this.animate, required this.builder});

  final bool animate;
  final Widget Function(double phase) builder;

  @override
  State<_WinterLoop> createState() => _WinterLoopState();
}

class _WinterLoopState extends State<_WinterLoop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_WinterLoop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _sync();
  }

  void _sync() {
    if (widget.animate) {
      _loop.repeat().ignore();
    } else {
      _loop
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _loop,
    builder: (context, _) => widget.builder(_loop.value),
  );
}

/// Page background: the usual night sky, or the winter night and falling
/// snow when those items are active.
class WinterSky extends StatelessWidget {
  /// Creates the background behind [child].
  const WinterSky({required this.items, required this.child, super.key});

  /// Active winter items.
  final Set<SeasonalItem> items;

  /// Page content.
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (items.contains(SeasonalItem.winterNight))
        const RepaintBoundary(child: CustomPaint(painter: WinterNightPainter()))
      else
        const NightSkyBackground(child: SizedBox.expand()),
      if (items.contains(SeasonalItem.snow))
        RepaintBoundary(
          child: _WinterLoop(
            animate: !MediaQuery.disableAnimationsOf(context),
            builder: (phase) =>
                CustomPaint(painter: SnowfallPainter(phase: phase)),
          ),
        ),
      // The key keeps the page (scroll position, dance) when a layer behind
      // it comes or goes.
      KeyedSubtree(key: const ValueKey('page'), child: child),
    ],
  );
}

/// Clear, starry winter night with a moon and snowy hills.
class WinterNightPainter extends CustomPainter {
  /// Creates the painter.
  const WinterNightPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF07122F), Color(0xFF102A57), Color(0xFF1B4069)],
          stops: [0, 0.6, 1],
        ).createShader(area),
    );
    const SkyStarsPainter(count: 110, seed: 24).paint(canvas, size);
    final moon = Offset(size.width * 0.13, size.height * 0.13);
    canvas
      ..drawCircle(moon, 24, Glow.halo(_snow, sigma: 16, alpha: 0.5))
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: moon, radius: 18)),
          Path()..addOval(
            Rect.fromCircle(center: moon.translate(9, -5), radius: 16),
          ),
        ),
        Paint()..color = const Color(0xFFFFF6D8),
      );
    _paintHill(canvas, size, 0.52, 0.05, const Color(0xFF1F4270));
    _paintHill(canvas, size, 0.6, -0.04, const Color(0xFF274F80));
  }

  void _paintHill(
    Canvas canvas,
    Size size,
    double level,
    double swing,
    Color color,
  ) {
    final y = size.height * level;
    final wave = size.height * swing;
    canvas.drawPath(
      Path()
        ..moveTo(0, y + wave)
        ..cubicTo(
          size.width * 0.3,
          y - wave * 1.5,
          size.width * 0.6,
          y + wave * 1.8,
          size.width,
          y - wave,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color, color.withValues(alpha: 0)],
            ).createShader(
              Rect.fromLTRB(0, y - wave.abs() * 2, size.width, size.height),
            ),
    );
  }

  @override
  bool shouldRepaint(WinterNightPainter oldDelegate) => false;
}

/// Softly falling flakes. Every flake covers whole screen heights per loop,
/// so the animation repeats without a visible jump.
class SnowfallPainter extends CustomPainter {
  /// Creates one frame at [phase] (0..1).
  const SnowfallPainter({required this.phase});

  /// Position in the loop.
  final double phase;

  static const int _flakes = 70;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(12);
    final paint = Paint();
    for (var i = 0; i < _flakes; i++) {
      final startX = random.nextDouble();
      final startY = random.nextDouble();
      final radius = 1 + random.nextDouble() * 2.4;
      final speed = radius > 2.3 ? 2 : 1;
      final sway = math.sin(2 * math.pi * (phase * speed + startX)) * 9;
      final y = (startY + phase * speed) % 1;
      paint.color = _snow.withValues(alpha: 0.4 + 0.18 * radius);
      canvas.drawCircle(
        Offset(startX * size.width + sway, y * (size.height + 12) - 6),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(SnowfallPainter oldDelegate) => oldDelegate.phase != phase;
}

/// Depth and motion of a group of decorations. Still scenery has its own
/// layer, so the lights never force it to be painted again.
enum WinterLayer {
  /// Snowy ground and nativity scene; nothing in it moves.
  scenery({}),

  /// Star and tree, still behind the companion.
  lights({
    SeasonalItem.bethlehemStar,
    SeasonalItem.treeCandles,
    SeasonalItem.treeLights,
    SeasonalItem.treeTopper,
  }),

  /// Candles in front of the companion.
  front({SeasonalItem.candles});

  const WinterLayer(this.moving);

  /// Items that move in this layer.
  final Set<SeasonalItem> moving;
}

/// Puts the active decorations behind and in front of the companion.
class WinterStage extends StatelessWidget {
  /// Creates the stage around [child].
  const WinterStage({required this.items, required this.child, super.key});

  /// Active winter items.
  final Set<SeasonalItem> items;

  /// The companion.
  final Widget child;

  /// Lights change slowly, so 15 pictures a second look the same as 60.
  static const int _lightSteps = 12 * 15;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final item in SeasonalItem.values)
        if (item.pet == null && items.contains(item)) item,
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        if (shown.isNotEmpty) _background(context, shown),
        // The key keeps the companion's animation when decorations change.
        KeyedSubtree(key: const ValueKey('companion'), child: child),
        if (items.contains(SeasonalItem.candles))
          IgnorePointer(child: _layer(context, WinterLayer.front)),
      ],
    );
  }

  Widget _background(BuildContext context, List<SeasonalItem> shown) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      image: true,
      label: l10n.winterSceneLabel(
        shown.map((item) => item.describe(l10n)).join(', '),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _layer(context, WinterLayer.scenery),
          _layer(context, WinterLayer.lights),
        ],
      ),
    );
  }

  Widget _layer(BuildContext context, WinterLayer layer) => RepaintBoundary(
    child: _WinterLoop(
      animate:
          !MediaQuery.disableAnimationsOf(context) &&
          layer.moving.any(items.contains),
      builder: (phase) => CustomPaint(
        painter: WinterStagePainter(
          items: items,
          phase: (phase * _lightSteps).floor() / _lightSteps,
          layer: layer,
        ),
      ),
    ),
  );
}

/// Draws the decorations of one layer in the companions' design units.
class WinterStagePainter extends CustomPainter {
  /// Creates the painter.
  const WinterStagePainter({
    required this.items,
    required this.phase,
    required this.layer,
  });

  /// Active winter items.
  final Set<SeasonalItem> items;

  /// Position in the slow loop.
  final double phase;

  /// Which decorations are drawn.
  final WinterLayer layer;

  bool _has(SeasonalItem item) => items.contains(item);

  /// Horizontal centre of the left decoration. It keeps clear of the screen
  /// edge on narrow phones and close to the companion on tablets.
  static double leftCenter(double visibleWidth) =>
      (120 - visibleWidth / 2 + 66).clamp(-62.0, 10.0);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = petStageScale(size);
    if (scale <= 0) return;
    final left = leftCenter(size.width / scale);
    final right = 240 - left;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    enterPetStage(canvas, size, scale);
    switch (layer) {
      case WinterLayer.scenery:
        _paintScenery(canvas, right, size.width / scale);
      case WinterLayer.lights:
        _paintLights(canvas, left, right);
      case WinterLayer.front:
        _paintFront(canvas);
    }
    canvas.restore();
  }

  void _paintScenery(Canvas canvas, double right, double width) {
    if (_has(SeasonalItem.winterNight) || _has(SeasonalItem.snow)) {
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(120, 216),
          width: math.min(width, 460),
          height: 44,
        ),
        Paint()..color = _snow.withValues(alpha: 0.28),
      );
    }
    if (_has(SeasonalItem.nativity)) {
      _at(canvas, Offset(right, 207), () => paintNativity(canvas));
    }
  }

  void _paintLights(Canvas canvas, double left, double right) {
    if (_has(SeasonalItem.bethlehemStar)) {
      _at(canvas, Offset(right - 4, 12), () {
        paintBethlehemStar(canvas, phase);
      });
    }
    if (_has(SeasonalItem.tree)) {
      _at(canvas, Offset(left, 207), () {
        paintChristmasTree(
          canvas,
          phase,
          candles: _has(SeasonalItem.treeCandles),
          lights: _has(SeasonalItem.treeLights),
          topper: _has(SeasonalItem.treeTopper),
        );
      });
    }
  }

  void _paintFront(Canvas canvas) {
    if (!_has(SeasonalItem.candles)) return;
    // Only the floor in front of the toys and the cushion is free at every
    // stage width, because the tree and the nativity scene move with it.
    for (final (i, spec) in const [
      (at: Offset(43, 257), height: 13.0),
      (at: Offset(57, 259), height: 19.0),
      (at: Offset(71, 258), height: 11.0),
    ].indexed) {
      _at(canvas, spec.at, () {
        paintCandle(canvas, phase + i / 4, height: spec.height, width: 7.5);
      });
    }
  }

  void _at(Canvas canvas, Offset at, VoidCallback paint) {
    canvas
      ..save()
      ..translate(at.dx, at.dy);
    paint();
    canvas.restore();
  }

  @override
  bool shouldRepaint(WinterStagePainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.layer != layer ||
      !setEquals(oldDelegate.items, items);
}
