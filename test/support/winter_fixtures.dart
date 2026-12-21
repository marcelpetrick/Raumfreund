// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:raumfreund/features/shop/domain/season.dart';

/// Season snapshots and dates around the winter edition boundaries.
abstract final class Winter {
  /// 30 November 2026, the last day before the season.
  static final DateTime nov30 = DateTime(2026, 11, 30, 23, 59);

  /// 1 December 2026, the first season day.
  static final DateTime dec1 = DateTime(2026, 12);

  /// 31 December 2026, the last season day.
  static final DateTime dec31 = DateTime(2026, 12, 31, 23, 59);

  /// 1 January 2027, the first day after the season.
  static final DateTime jan1 = DateTime(2027);

  /// 1 December 2027, the next season.
  static final DateTime nextDec = DateTime(2027, 12);

  /// Winter 2026.
  static const SeasonSnapshot season2026 = SeasonSnapshot(
    isWinter: true,
    year: 2026,
  );

  /// Winter 2027.
  static const SeasonSnapshot season2027 = SeasonSnapshot(
    isWinter: true,
    year: 2027,
  );

  /// Off season in November 2026.
  static const SeasonSnapshot november = SeasonSnapshot(
    isWinter: false,
    year: 2026,
  );

  /// Off season in January 2027.
  static const SeasonSnapshot january = SeasonSnapshot(
    isWinter: false,
    year: 2027,
  );
}
