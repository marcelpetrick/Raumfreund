// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

// AlarmSnapshot.usable and zoneStarted: the evidence rule of the alarm,
// exposed so the quiet stars can follow it.

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/monitor/domain/alarm_state_machine.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';

const double green = 50;

Duration ms(int value) => Duration(milliseconds: value);

List<AlarmSnapshot> feed(
  AlarmStateMachine machine, {
  required int fromMs,
  required int toMs,
  int stepMs = 100,
}) => [
  for (var t = fromMs; t <= toMs; t += stepMs)
    machine.onSample(timestamp: ms(t), levelDb: green),
];

AlarmStateMachine machine() =>
    AlarmStateMachine(thresholds: Thresholds.defaults);

void main() {
  test('idle has neither evidence nor a started zone', () {
    expect(AlarmSnapshot.idle.usable, isFalse);
    expect(AlarmSnapshot.idle.zoneStarted, isFalse);
  });

  test('10 Hz readings become usable after half the release window', () {
    final snapshots = feed(machine(), fromMs: 0, toMs: 5000);
    expect(snapshots.first.zoneStarted, isTrue);
    expect(snapshots.skip(1).where((s) => s.zoneStarted), isEmpty);
    // 1.5 s of 3 s covered: from the sample at 1.5 s on.
    expect(snapshots.take(15).where((s) => s.usable), isEmpty);
    expect(snapshots.skip(15).map((s) => s.usable), everyElement(isTrue));
  });

  for (final stepMs in [500, 800, 1000]) {
    test('readings every $stepMs ms are never usable and restart', () {
      final snapshots = feed(machine(), fromMs: 0, toMs: 30000, stepMs: stepMs);
      expect(snapshots.where((s) => s.usable), isEmpty);
      // Treated like a gap at least every 4 s, as the alarm does.
      var lastStart = 0;
      for (var i = 0; i < snapshots.length; i++) {
        if (snapshots[i].zoneStarted) lastStart = i * stepMs;
        expect(i * stepMs - lastStart, lessThanOrEqualTo(4000));
      }
    });
  }

  test('the alarm tone pause and reset clear both flags', () {
    final m = machine();
    feed(m, fromMs: 0, toMs: 3000);
    expect(m.snapshot.usable, isTrue);
    m.onAlarmOutputStarted();
    expect(m.snapshot.usable, isFalse);
    expect(m.snapshot.zoneStarted, isFalse);
    m.onAlarmOutputFinished();
    expect(m.snapshot.usable, isFalse);
    final first = m.onSample(timestamp: ms(5000), levelDb: green);
    expect(first.zoneStarted, isTrue);
    expect(first.usable, isFalse);
  });

  test('an ignored invalid sample starts nothing', () {
    final m = machine();
    feed(m, fromMs: 0, toMs: 3000);
    final invalid = m.onSample(timestamp: ms(3100), levelDb: double.nan);
    expect(invalid.zoneStarted, isFalse);
    expect(invalid.usable, isTrue);
  });
}
