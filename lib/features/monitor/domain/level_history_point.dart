// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

/// One point of the level timeline ("heartbeat monitor").
///
/// Holds only a number and a monotonic timestamp – never audio.
final class LevelHistoryPoint {
  /// Creates a point.
  const LevelHistoryPoint({
    required this.timestamp,
    required this.levelDb,
    this.afterGap = false,
  });

  /// Monotonic time of the measurement (see MonotonicClock).
  final Duration timestamp;

  /// Estimated level in dB (0–130).
  final double levelDb;

  /// Whether measuring paused for longer than one bucket before this point
  /// (stop, background, a lost recorder). The chart never connects it to
  /// the previous point, even when their buckets are neighbours.
  final bool afterGap;

  @override
  bool operator ==(Object other) =>
      other is LevelHistoryPoint &&
      other.timestamp == timestamp &&
      other.levelDb == levelDb &&
      other.afterGap == afterGap;

  @override
  int get hashCode => Object.hash(timestamp, levelDb, afterGap);
}
