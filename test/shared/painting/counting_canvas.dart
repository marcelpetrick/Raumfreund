// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:ui';

/// Counts every call instead of drawing.
final class CountingCanvas implements Canvas {
  /// Number of canvas calls so far.
  int calls = 0;

  @override
  Object? noSuchMethod(Invocation invocation) {
    calls++;
    return null;
  }
}
