// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

/// A recurring calendar window, inclusive on both ends, e.g. 1 to 31
/// December. A window whose end lies before its start crosses the new year
/// (20 December to 6 January) and belongs to the year it starts in.
///
/// Pure domain code: it only reads the month and day of a given date and
/// never asks for the current time. Reusable for later seasonal editions.
final class SeasonWindow {
  /// Creates the window from [startMonth]/[startDay] to [endMonth]/[endDay].
  const SeasonWindow(this.startMonth, this.startDay, this.endMonth, this.endDay)
    : assert(startMonth >= 1 && startMonth <= 12, 'month 1-12'),
      assert(endMonth >= 1 && endMonth <= 12, 'month 1-12'),
      assert(startDay >= 1 && startDay <= 31, 'day 1-31'),
      assert(endDay >= 1 && endDay <= 31, 'day 1-31');

  /// The winter edition: 1 to 31 December.
  static const SeasonWindow winter = SeasonWindow(12, 1, 12, 31);

  /// First month (1-12).
  final int startMonth;

  /// First day of [startMonth].
  final int startDay;

  /// Last month (1-12).
  final int endMonth;

  /// Last day of [endMonth].
  final int endDay;

  int get _start => _key(startMonth, startDay);

  int get _end => _key(endMonth, endDay);

  /// Whether the calendar day of [date] lies in the window.
  bool contains(DateTime date) {
    final day = _key(date.month, date.day);
    return _start <= _end
        ? day >= _start && day <= _end
        : day >= _start || day <= _end;
  }

  /// The year in which the occurrence around [date] starts: the previous
  /// year for the new-year part of a window that crosses the new year.
  int seasonYearOf(DateTime date) =>
      _end < _start && _key(date.month, date.day) <= _end
      ? date.year - 1
      : date.year;

  static int _key(int month, int day) => month * 100 + day;

  @override
  bool operator ==(Object other) =>
      other is SeasonWindow &&
      other.startMonth == startMonth &&
      other.startDay == startDay &&
      other.endMonth == endMonth &&
      other.endDay == endDay;

  @override
  int get hashCode => Object.hash(startMonth, startDay, endMonth, endDay);

  @override
  String toString() =>
      'SeasonWindow($startMonth-$startDay to $endMonth-$endDay)';
}

/// The season state of one app session, evaluated once from the local
/// calendar date when the app starts and never re-evaluated while it runs
/// (requirement S06). Shop eligibility, equipment and the scene all use the
/// same snapshot.
final class SeasonSnapshot {
  /// Creates a snapshot; tests use it directly.
  const SeasonSnapshot({required this.isWinter, required this.year});

  /// Evaluates [localDate]'s calendar fields (year, month, day) as given,
  /// without time-zone conversion; pass the device's local date.
  factory SeasonSnapshot.fromDate(DateTime localDate) => SeasonSnapshot(
    isWinter: SeasonWindow.winter.contains(localDate),
    year: SeasonWindow.winter.seasonYearOf(localDate),
  );

  /// Whether the winter edition is available in this session.
  final bool isWinter;

  /// Year of the winter season this session belongs to; active seasonal
  /// selections from another year are stale.
  final int year;

  @override
  bool operator ==(Object other) =>
      other is SeasonSnapshot &&
      other.isWinter == isWinter &&
      other.year == year;

  @override
  int get hashCode => Object.hash(isWinter, year);

  @override
  String toString() => 'SeasonSnapshot(winter: $isWinter, year: $year)';
}
