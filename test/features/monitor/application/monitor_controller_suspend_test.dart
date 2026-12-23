// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/monitor/application/monitor_state.dart';
import 'package:raumfreund/features/monitor/domain/level_history.dart';
import 'package:raumfreund/features/monitor/domain/zone.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';

import '../../../fakes/monitor_harness.dart';

/// The device sleeps for hours in the middle of a session and the first
/// readings arrive before Flutter reports that the app was away. The clock
/// jumps, but no timer has run meanwhile.
void main() {
  Future<MonitorHarness> measuring({AppSettings? settings}) async {
    final h = MonitorHarness(settings: settings);
    await h.controller.start();
    return h;
  }

  /// Like the device: the watchdog keeps the time it had left.
  void sleepHours(MonitorHarness h) => h
    ..clock.advance(const Duration(hours: 3))
    ..source.emitReading(h.controller.lastSessionId, redDbfs);

  test('a loud reading after the sleep starts a new countdown', () async {
    final h = await measuring();
    h.readings(redDbfs, 95);
    expect(h.state.remainingUntilAlarm, lessThan(const Duration(seconds: 1)));

    sleepHours(h);
    expect(h.alarm.calls, isEmpty);
    expect(h.state.zone, Zone.red);
    expect(h.state.remainingUntilAlarm, const Duration(seconds: 10));
    h.readings(redDbfs, 99);
    expect(h.alarm.calls, isEmpty);
    h.reading(redDbfs);
    expect(h.alarm.calls, hasLength(1));
  });

  test('a quiet reading after the sleep earns no star', () async {
    final h = await measuring();
    h.readings(greenDbfs, 300);
    h.clock.advance(const Duration(hours: 3));
    h.source.emitReading(1, greenDbfs);
    expect(h.state.stars, 0);
    expect(h.state.starProgress, 0);
    h.readings(greenDbfs, 599);
    expect(h.state.stars, 0);
    h.reading(greenDbfs);
    expect(h.state.stars, 1);
  });

  test('the sleep is no missing reading and no thin signal', () async {
    final h = await measuring();
    h.readings(greenDbfs, 50);
    sleepHours(h);
    h.readings(greenDbfs, 50);
    expect(h.state.status, MonitorStatus.measuring);
    expect(h.state.failure, isNull);
    expect(h.state.signalThin, isFalse);
  });

  test('the history keeps nothing from before a long sleep', () async {
    final h = await measuring();
    h.readings(greenDbfs, 250);
    expect(h.state.history, hasLength(greaterThan(1)));
    sleepHours(h);
    expect(h.state.history, hasLength(1));
    expect(h.state.history.single.levelDb, 90);
  });

  test('a short sleep leaves a gap in the history', () async {
    final h = await measuring();
    h.readings(greenDbfs, 50);
    h.clock.advance(const Duration(seconds: 11));
    h.source.emitReading(1, greenDbfs);
    h.readings(greenDbfs, 50);
    expect(h.state.status, MonitorStatus.measuring);
    expect(splitHistorySegments(h.state.history), hasLength(2));
  });
}
