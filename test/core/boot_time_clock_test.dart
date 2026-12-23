// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/core/boot_time_clock.dart';

void main() {
  _clockTests();
  _systemClockTests();
}

void _clockTests() {
  test('counts the hours in which a stopwatch stands still', () {
    Duration? system = const Duration(days: 4);
    final stopwatch = Stopwatch()..start();
    final clock = BootTimeClock(read: () => system);
    expect(clock.now, Duration.zero);

    // Suspended: only the system clock goes on.
    system = const Duration(days: 4, hours: 3);
    expect(clock.now, const Duration(hours: 3));
    expect(stopwatch.elapsed, lessThan(const Duration(minutes: 1)));
  });

  test('never goes back', () {
    Duration? system = const Duration(seconds: 100);
    final clock = BootTimeClock(read: () => system);
    system = const Duration(seconds: 105);
    expect(clock.now, const Duration(seconds: 5));
    system = const Duration(seconds: 40);
    expect(clock.now, const Duration(seconds: 5));
    system = const Duration(seconds: 42);
    expect(clock.now, const Duration(seconds: 7));
  });

  test('goes on with a stopwatch while readings fail', () async {
    Duration? system = const Duration(seconds: 100);
    final clock = BootTimeClock(read: () => system);
    system = null;
    final before = clock.now;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final during = clock.now;
    expect(during - before, greaterThan(const Duration(milliseconds: 10)));

    // The first good reading is no jump; the ones after it count again.
    system = const Duration(days: 9);
    final back = clock.now;
    expect(back, greaterThanOrEqualTo(during));
    expect(back, lessThan(const Duration(minutes: 1)));
    system = const Duration(days: 9, seconds: 30);
    expect(clock.now, back + const Duration(seconds: 30));
  });

  test('works without any readable system clock', () async {
    final clock = BootTimeClock(read: () => null);
    final first = clock.now;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(clock.now, greaterThan(first));
  });

  test('the default clock runs with real time', () async {
    final clock = BootTimeClock();
    final first = clock.now;
    expect(first, lessThan(const Duration(seconds: 5)));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final passed = clock.now - first;
    expect(passed, greaterThan(const Duration(milliseconds: 10)));
    expect(passed, lessThan(const Duration(minutes: 1)));
  });
}

void _systemClockTests() {
  test('reads the time since boot including sleep', () {
    // The kernel reports the same clock as text, in hundredths of a second.
    double uptime() =>
        double.parse(File('/proc/uptime').readAsStringSync().split(' ').first);
    final read = systemClockReader();
    final before = uptime();
    final seconds = read()!.inMicroseconds / Duration.microsecondsPerSecond;
    final after = uptime();
    expect(seconds, greaterThanOrEqualTo(before - 0.02));
    expect(seconds, lessThanOrEqualTo(after + 0.02));
  });

  test('a clock or function the system lacks reads as null', () {
    expect(systemClockReader(id: 9999)(), isNull);
    expect(systemClockReader(symbol: 'no_such_function')(), isNull);
  });
}
