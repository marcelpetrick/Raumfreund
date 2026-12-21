// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/shop/domain/season.dart';

void main() {
  group('winter window', () {
    test('covers 1 to 31 December inclusive (S01-S03)', () {
      bool winter(int month, int day) =>
          SeasonSnapshot.fromDate(DateTime(2026, month, day)).isWinter;
      expect(winter(11, 30), isFalse);
      expect(winter(12, 1), isTrue);
      expect(winter(12, 24), isTrue);
      expect(winter(12, 31), isTrue);
      expect(winter(1, 1), isFalse);
      expect(winter(6, 15), isFalse);
    });

    test('uses the calendar fields of the given date, not the time', () {
      final lateNight = DateTime(2026, 12, 31, 23, 59, 59, 999);
      final snapshot = SeasonSnapshot.fromDate(lateNight);
      expect(snapshot, const SeasonSnapshot(isWinter: true, year: 2026));
      expect(
        SeasonSnapshot.fromDate(DateTime(2027)),
        const SeasonSnapshot(isWinter: false, year: 2027),
      );
      expect(SeasonSnapshot.fromDate(DateTime.utc(2026, 12)).isWinter, isTrue);
    });

    test('the season year is the calendar year of a December date', () {
      expect(SeasonSnapshot.fromDate(DateTime(2026, 12)).year, 2026);
      expect(SeasonSnapshot.fromDate(DateTime(2027, 12, 31)).year, 2027);
    });

    test('is the constant winter window', () {
      const w = SeasonWindow.winter;
      expect([w.startMonth, w.startDay, w.endMonth, w.endDay], [12, 1, 12, 31]);
    });
  });

  group('reusable window', () {
    const spring = SeasonWindow(3, 20, 4, 10);
    const turn = SeasonWindow(12, 20, 1, 6);

    test('a window within one year is inclusive on both ends', () {
      expect(spring.contains(DateTime(2027, 3, 19)), isFalse);
      expect(spring.contains(DateTime(2027, 3, 20)), isTrue);
      expect(spring.contains(DateTime(2027, 4, 10)), isTrue);
      expect(spring.contains(DateTime(2027, 4, 11)), isFalse);
      expect(spring.seasonYearOf(DateTime(2027, 4)), 2027);
    });

    test('a window across new year belongs to the year it starts', () {
      expect(turn.contains(DateTime(2026, 12, 19)), isFalse);
      expect(turn.contains(DateTime(2026, 12, 20)), isTrue);
      expect(turn.contains(DateTime(2027, 1, 6)), isTrue);
      expect(turn.contains(DateTime(2027, 1, 7)), isFalse);
      expect(turn.seasonYearOf(DateTime(2026, 12, 25)), 2026);
      expect(turn.seasonYearOf(DateTime(2027, 1, 2)), 2026);
      expect(turn.seasonYearOf(DateTime(2027, 6)), 2027);
    });

    test('windows and snapshots compare by value', () {
      expect(spring, isNot(turn));
      expect(spring, isNot(const SeasonWindow(3, 21, 4, 10)));
      expect(spring, isNot(const SeasonWindow(3, 20, 5, 10)));
      expect(spring, isNot(const SeasonWindow(3, 20, 4, 11)));
      expect(spring == const SeasonWindow(3, 20, 4, 10), isTrue);
      expect(spring.hashCode, const SeasonWindow(3, 20, 4, 10).hashCode);
      expect(spring, isNot(Object()));
      const a = SeasonSnapshot(isWinter: true, year: 2026);
      expect(a, isNot(const SeasonSnapshot(isWinter: true, year: 2027)));
      expect(a, isNot(const SeasonSnapshot(isWinter: false, year: 2026)));
      expect(a, isNot(Object()));
      expect(
        a.hashCode,
        const SeasonSnapshot(isWinter: true, year: 2026).hashCode,
      );
      expect(a.toString(), 'SeasonSnapshot(winter: true, year: 2026)');
      expect(spring.toString(), 'SeasonWindow(3-20 to 4-10)');
    });
  });
}
