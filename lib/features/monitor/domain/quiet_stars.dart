// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'zone.dart';

/// Playful reward for children: one star for every configured interval of
/// continuous green while measuring (normally one minute).
///
/// Uses the same continuity and evidence rules as the alarm: samples more
/// than [maxGap] apart, a non-green sample, a restarted zone run (see
/// [onSample]) or [reset] restart the current minute, and a star is earned
/// only on a sample that is backed by enough recent samples to judge the
/// room. Readings too sparse for an alarm therefore never earn a star. The
/// star count lives in RAM only: it survives a pause ([reset]), and every
/// manual start clears it ([clear]).
final class QuietStars {
  /// Creates a counter without stars.
  QuietStars({Duration minute = defaultMinute, this.maxGap = defaultMaxGap})
    : _minute = minute {
    if (minute <= Duration.zero) {
      throw ArgumentError.value(minute, 'minute', 'must be positive');
    }
  }

  /// Continuous green time that earns a star.
  static const Duration defaultMinute = Duration(seconds: 60);

  /// Largest distance between samples that still counts as continuous.
  static const Duration defaultMaxGap = Duration(seconds: 1);

  Duration _minute;

  /// Active continuous-green interval needed for the next star.
  Duration get minute => _minute;

  /// See [defaultMaxGap].
  final Duration maxGap;

  int _stars = 0;
  Duration? _minuteStart;
  Duration? _lastSample;
  double _progress = 0;
  bool _earnedNow = false;

  /// Stars earned in the current measurement (kept across a pause).
  int get stars => _stars;

  /// Progress (0..1) of the current green minute.
  double get progress => _progress;

  /// True only directly after the sample that earned a star, so it is added
  /// to the wallet once; false again after the next sample.
  bool get earnedStarNow => _earnedNow;

  /// Feeds the zone of one valid sample at monotonic [timestamp].
  ///
  /// [restart] marks a sample that began a new confirmed zone run
  /// (`AlarmSnapshot.zoneStarted`); the minute starts again there. [usable]
  /// tells whether the sample is backed by enough recent samples
  /// (`AlarmSnapshot.usable`): without it the minute keeps running, but the
  /// star waits for the first usable sample, as the alarm does.
  void onSample({
    required Duration timestamp,
    required Zone zone,
    bool restart = false,
    bool usable = true,
  }) {
    final last = _lastSample;
    _lastSample = timestamp;
    _earnedNow = false;
    final delta = last == null ? null : timestamp - last;
    final continuous =
        delta != null && delta >= Duration.zero && delta <= maxGap;
    if (zone != Zone.green) {
      _restartMinute();
      return;
    }
    final start = _minuteStart;
    if (start == null || !continuous || restart) {
      _minuteStart = timestamp;
      _progress = 0;
      return;
    }
    var elapsed = timestamp - start;
    if (usable && elapsed >= minute) {
      _stars++;
      _earnedNow = true;
      _minuteStart = start + minute;
      elapsed -= minute;
    }
    _progress = (elapsed.inMicroseconds / minute.inMicroseconds).clamp(
      0.0,
      1.0,
    );
  }

  /// Restarts the current minute (stop, gap, error); keeps earned stars.
  void reset() {
    _restartMinute();
    _lastSample = null;
  }

  /// Starts a new measurement: forgets the earned count and the minute.
  /// The stars themselves are already in the Sternenladen wallet.
  void clear() {
    _stars = 0;
    reset();
  }

  /// Changes the earning interval and restarts only the partial interval.
  /// Already earned stars deliberately remain untouched.
  void setMinute(Duration minute) {
    if (minute <= Duration.zero) {
      throw ArgumentError.value(minute, 'minute', 'must be positive');
    }
    if (minute == _minute) return;
    _minute = minute;
    reset();
  }

  void _restartMinute() {
    _minuteStart = null;
    _progress = 0;
    _earnedNow = false;
  }
}
