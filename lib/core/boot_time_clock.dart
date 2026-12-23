// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'clock.dart';

/// [MonotonicClock] that also counts the time the device is suspended.
///
/// A [Stopwatch] stands still while a locked phone sleeps, so hours later the
/// last lesson would still look like the last ten minutes. The system clock
/// `CLOCK_BOOTTIME` goes on; like a stopwatch it ignores changes of the date
/// and time settings.
///
/// Timers do *not* count that time. Whoever shows the age of something must
/// read this clock when the app comes back instead of waiting for a timer.
final class BootTimeClock implements MonotonicClock {
  /// Starts the clock at zero. [read] replaces the system clock in tests; it
  /// returns null when the time cannot be read.
  BootTimeClock({Duration? Function()? read})
    : _read = read ?? systemClockReader() {
    _lastRead = _read();
  }

  final Duration? Function() _read;
  final Stopwatch _sinceRead = Stopwatch()..start();
  Duration? _lastRead;
  Duration _now = Duration.zero;

  /// Never fails and never goes back: a stopwatch bridges a failed reading,
  /// and an earlier time than before counts as no progress.
  @override
  Duration get now {
    final bridged = _sinceRead.elapsed;
    _sinceRead.reset();
    final last = _lastRead;
    final read = _lastRead = _read();
    final step = read == null || last == null ? bridged : read - last;
    if (step > Duration.zero) _now += step;
    return _now;
  }
}

/// `CLOCK_BOOTTIME` of Linux and Android.
const int _bootTimeId = 7;

/// `struct timespec` of the C library; both fields are a C `long`, which has
/// 32 bits on 32-bit ARM.
final class _Timespec extends Struct {
  @Long()
  external int seconds;

  @Long()
  external int nanoseconds;
}

typedef _NativeGetTime = Int Function(Int, Pointer<_Timespec>);
typedef _GetTime = int Function(int, Pointer<_Timespec>);

/// Returns a function that reads the system clock [id] through the C function
/// called [symbol]. It returns null if the system lacks the function or the
/// clock. The parameters exist for tests.
Duration? Function() systemClockReader({
  int id = _bootTimeId,
  String symbol = 'clock_gettime',
}) {
  final process = DynamicLibrary.process();
  if (!process.providesSymbol(symbol)) return () => null;
  final getTime = process.lookupFunction<_NativeGetTime, _GetTime>(
    symbol,
    isLeaf: true,
  );
  return () => using((arena) {
    final time = arena<_Timespec>();
    if (getTime(id, time) != 0) return null;
    return Duration(
      seconds: time.ref.seconds,
      microseconds: time.ref.nanoseconds ~/ 1000,
    );
  });
}
