// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

/// Monotonic time source.
///
/// All timing decisions (alarm phases, measurement gaps, history) use this
/// interface instead of wall-clock time so they are immune to clock changes
/// and can be driven by a fake clock in tests.
abstract interface class MonotonicClock {
  /// Time elapsed since an arbitrary but fixed origin. Never decreases.
  /// Includes the time the device is suspended (see `BootTimeClock`).
  Duration get now;
}
