// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/core/clock.dart';

/// [MonotonicClock] of a widget test: [start] plus the time passed with
/// `tester.pump` since the test began, plus the time the device was
/// [suspended], in which no timer runs.
final class PumpedClock implements MonotonicClock {
  /// Creates the clock of the test run by [_tester].
  PumpedClock(this._tester, {required this.start});

  /// Fake time at which every widget test begins.
  static final DateTime _testStart = DateTime.utc(2015);

  final WidgetTester _tester;

  /// Time shown when the test begins.
  final Duration start;

  /// Time asleep so far.
  Duration suspended = Duration.zero;

  @override
  Duration get now =>
      start + _tester.binding.clock.now().difference(_testStart) + suspended;
}
