// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/glow.dart';
import '../../../core/clock.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/glow_panel.dart';
import '../domain/level_history.dart';
import '../domain/level_history_point.dart';
import '../domain/thresholds.dart';

/// Ten-minute, RAM-only level history styled like a heartbeat monitor.
///
/// Shows one point per 10-second bucket of the peak envelope (see
/// [LevelHistory]); while measuring, the last point is the live, still-open
/// bucket at the right edge ("now").
///
/// Once no new point arrives (measuring stopped, paused or failed) the right
/// edge keeps moving: "now" is the bucket the [clock] is in, so older points
/// slide out to the left, drop out of the screen-reader summary and are gone
/// after ten minutes. Old data is therefore never shown as current, and no
/// extra label is needed. While measuring, the newest point is in the current
/// bucket, so this never moves the live chart.
///
/// A timer only redraws the chart every [advanceStep]. Timers stand still
/// while the device is suspended, so the chart also redraws when the app comes
/// back.
class LevelTimeline extends StatefulWidget {
  /// Creates the timeline.
  const LevelTimeline({
    required this.points,
    required this.thresholds,
    this.clock,
    super.key,
  });

  /// Clock of the timestamps in [points]; without one (a still picture) "now"
  /// stays at the newest point.
  final MonotonicClock? clock;

  /// Ordered level points from the application ring buffer.
  final List<LevelHistoryPoint> points;

  /// Current zone boundaries.
  final Thresholds thresholds;

  /// Step by which "now" advances without new points: one bucket.
  static const Duration advanceStep = LevelHistory.bucket;

  @override
  State<LevelTimeline> createState() => _LevelTimelineState();
}

class _LevelTimelineState extends State<LevelTimeline>
    with WidgetsBindingObserver {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restart();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Builds nothing while the app is hidden, and at once when it is back.
    setState(() {});
  }

  @override
  void didUpdateWidget(LevelTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    // LevelHistory hands out a new list whenever its content changes (at
    // least every second while measuring) and the same instance otherwise,
    // so rebuilds for other reasons (status, stars) keep the timer.
    if (!identical(oldWidget.points, widget.points)) _restart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  /// Right edge of the chart; null without points. Judged by the time of the
  /// newest point, not by its arrival here: the last points before the screen
  /// went off may be drawn for the first time hours later.
  Duration? get _now {
    final points = widget.points;
    if (points.isEmpty) return null;
    final newest = points.last.timestamp;
    final age = (widget.clock?.now ?? newest) - newest;
    if (age.isNegative) return newest;
    const step = LevelTimeline.advanceStep;
    return newest + step * (age.inMicroseconds ~/ step.inMicroseconds);
  }

  void _restart() {
    _ticker?.cancel();
    _ticker = null;
    if (widget.points.isEmpty || widget.clock == null) return;
    _ticker = Timer.periodic(LevelTimeline.advanceStep, _advance);
  }

  void _advance(Timer timer) {
    setState(() {});
    // Once the newest point has left the window nothing changes any more.
    final oldest = _now! - LevelHistory.defaultWindow;
    if (oldest > widget.points.last.timestamp) timer.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = _now;
    return Semantics(
      container: true,
      label: l10n.timelineTitle,
      value: _summary(l10n, now),
      readOnly: true,
      child: ExcludeSemantics(
        child: GlowPanel(
          color: AppColors.green,
          glowStrength: 0.18,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.timelineTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 126,
                child: CustomPaint(
                  painter: LevelTimelinePainter(
                    points: widget.points,
                    thresholds: widget.thresholds,
                    now: now,
                  ),
                ),
              ),
              _TimelineAxis(l10n: l10n),
            ],
          ),
        ),
      ),
    );
  }

  /// Describes the chart points inside the window ending at [now] (smoothed
  /// 10 s means); deliberately not the alarm zone, which the status panel
  /// announces.
  String _summary(AppLocalizations l10n, Duration? now) {
    final oldest = now == null ? null : now - LevelHistory.defaultWindow;
    final points = [
      for (final point in widget.points)
        if (oldest != null && point.timestamp >= oldest) point,
    ];
    if (points.isEmpty) return l10n.timelineEmpty;
    final levels = points.map((point) => point.levelDb);
    final max = levels.reduce(math.max).round();
    final average = (levels.reduce((a, b) => a + b) / points.length).round();
    final green = points
        .where((point) => point.levelDb < widget.thresholds.yellowDb)
        .length;
    return l10n.timelineSummary(
      max,
      average,
      (green * 100 / points.length).round(),
    );
  }
}

class _TimelineAxis extends StatelessWidget {
  const _TimelineAxis({required this.l10n});

  final AppLocalizations l10n;

  /// At large text sizes, or with a longer translation of "now", the three
  /// labels shrink instead of overflowing the chart width.
  @override
  Widget build(BuildContext context) => Row(
    children: [
      _label(l10n.timelineMinus10, Alignment.centerLeft),
      _label(l10n.timelineMinus5, Alignment.center),
      _label(l10n.timelineNow, Alignment.centerRight),
    ],
  );

  static Widget _label(String text, Alignment alignment) => Expanded(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(text),
    ),
  );
}

/// Painter for [LevelTimeline].
class LevelTimelinePainter extends CustomPainter {
  /// Creates the painter.
  const LevelTimelinePainter({
    required this.points,
    required this.thresholds,
    this.now,
  });

  /// Ordered history points.
  final List<LevelHistoryPoint> points;

  /// Time at the right edge ("now"); the newest point when null.
  final Duration? now;

  /// Zone boundaries.
  final Thresholds thresholds;

  static const Duration _window = LevelHistory.defaultWindow;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(12)),
      Paint()..color = AppColors.monitorScreen,
    );
    _drawBands(canvas, bounds);
    _drawGrid(canvas, bounds);
    if (points.isNotEmpty) _drawTrace(canvas, bounds);
  }

  void _drawBands(Canvas canvas, Rect bounds) {
    final yellowY = _y(bounds, thresholds.yellowDb.toDouble());
    final redY = _y(bounds, thresholds.redDb.toDouble());
    canvas
      ..drawRect(
        Rect.fromLTRB(bounds.left, bounds.top, bounds.right, redY),
        Paint()..color = AppColors.red.withValues(alpha: 0.1),
      )
      ..drawRect(
        Rect.fromLTRB(bounds.left, redY, bounds.right, yellowY),
        Paint()..color = AppColors.yellow.withValues(alpha: 0.08),
      )
      ..drawLine(
        Offset(0, yellowY),
        Offset(bounds.right, yellowY),
        Glow.stroke(AppColors.yellow, 1),
      )
      ..drawLine(
        Offset(0, redY),
        Offset(bounds.right, redY),
        Glow.stroke(AppColors.red, 1),
      );
  }

  void _drawGrid(Canvas canvas, Rect bounds) {
    final paint = Paint()
      ..color = AppColors.textMuted.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (var i = 1; i < 6; i++) {
      final x = bounds.width * i / 6;
      canvas.drawLine(Offset(x, 0), Offset(x, bounds.height), paint);
    }
    for (var i = 1; i < 4; i++) {
      final y = bounds.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(bounds.width, y), paint);
    }
  }

  void _drawTrace(Canvas canvas, Rect bounds) {
    final oldest = (now ?? points.last.timestamp) - _window;
    final segments = splitTimelinePoints(points, oldest: oldest);
    if (segments.isEmpty) return;
    final path = Path();
    final dots = <Offset>[];
    for (final segment in segments) {
      final offsets = [
        for (final point in segment) _offset(bounds, oldest, point),
      ];
      // A lone bucket (just after a start or gap) has no line to draw.
      if (offsets.length == 1) dots.add(offsets.single);
      addSmoothTimelinePath(path, offsets);
    }
    // The live point always gets a dot; skip it if it already has one as
    // a lone bucket, so it is not drawn twice.
    final live = _offset(bounds, oldest, points.last);
    if (dots.isEmpty || dots.last != live) dots.add(live);
    canvas
      ..drawPath(path, Glow.haloStroke(AppColors.green, 7, sigma: 5))
      ..drawPath(path, Glow.stroke(AppColors.green, 2.2));
    for (final dot in dots) {
      canvas
        ..drawCircle(dot, 4, Glow.halo(AppColors.green, sigma: 4))
        ..drawCircle(dot, 2.4, Paint()..color = AppColors.green);
    }
  }

  Offset _offset(Rect bounds, Duration oldest, LevelHistoryPoint point) {
    final elapsed = point.timestamp - oldest;
    final x = bounds.width * elapsed.inMicroseconds / _window.inMicroseconds;
    return Offset(x.clamp(0, bounds.width), _y(bounds, point.levelDb));
  }

  double _y(Rect bounds, double level) =>
      bounds.bottom -
      bounds.height * level.clamp(0, Thresholds.maxDb) / Thresholds.maxDb;

  @override
  bool shouldRepaint(LevelTimelinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.thresholds != thresholds ||
      oldDelegate.now != now;
}

/// Splits the chart points from [oldest] on at the gaps defined by
/// [LevelHistory] (see [splitHistorySegments]).
@visibleForTesting
List<List<LevelHistoryPoint>> splitTimelinePoints(
  List<LevelHistoryPoint> points, {
  required Duration oldest,
}) => splitHistorySegments(points.where((point) => point.timestamp >= oldest));

/// Appends [offsets] (strictly increasing x) to [path] as a smooth curve.
///
/// Uses a monotone cubic Hermite spline (Fritsch–Carlson): the curve passes
/// through every bucket point and never overshoots between two of them, so
/// a red bucket is drawn exactly at its level and the curve cannot suggest
/// a peak or dip that was not measured.
@visibleForTesting
void addSmoothTimelinePath(Path path, List<Offset> offsets) {
  if (offsets.isEmpty) return;
  path.moveTo(offsets.first.dx, offsets.first.dy);
  final tangents = monotoneTimelineTangents(offsets);
  for (var i = 0; i < offsets.length - 1; i++) {
    final a = offsets[i];
    final b = offsets[i + 1];
    final third = (b.dx - a.dx) / 3;
    path.cubicTo(
      a.dx + third,
      a.dy + tangents[i] * third,
      b.dx - third,
      b.dy - tangents[i + 1] * third,
      b.dx,
      b.dy,
    );
  }
}

/// Fritsch–Carlson tangents (dy/dx) for [offsets].
///
/// Interior tangents are zero at local extrema (secant slopes change sign)
/// and otherwise the mean of both secants; afterwards every pair is scaled
/// so that `alpha² + beta² <= 9`, the sufficient condition for a monotone
/// cubic on each interval.
@visibleForTesting
List<double> monotoneTimelineTangents(List<Offset> offsets) {
  final n = offsets.length;
  if (n < 2) return List<double>.filled(n, 0);
  final secants = [
    for (var i = 0; i < n - 1; i++) _secant(offsets[i], offsets[i + 1]),
  ];
  final tangents = [
    secants.first,
    for (var i = 1; i < n - 1; i++)
      secants[i - 1] * secants[i] <= 0
          ? 0.0
          : (secants[i - 1] + secants[i]) / 2,
    secants.last,
  ];
  for (var i = 0; i < n - 1; i++) {
    final secant = secants[i];
    if (secant == 0) {
      tangents[i] = 0;
      tangents[i + 1] = 0;
      continue;
    }
    final alpha = tangents[i] / secant;
    final beta = tangents[i + 1] / secant;
    final norm = alpha * alpha + beta * beta;
    if (norm <= 9) continue;
    final scale = 3 / math.sqrt(norm);
    tangents[i] = scale * alpha * secant;
    tangents[i + 1] = scale * beta * secant;
  }
  return tangents;
}

double _secant(Offset a, Offset b) {
  final dx = b.dx - a.dx;
  // Clamping at the left edge could collapse two points; treat as flat.
  return dx <= 0 ? 0 : (b.dy - a.dy) / dx;
}
