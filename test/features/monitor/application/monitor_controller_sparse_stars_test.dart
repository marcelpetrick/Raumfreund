// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

// Quiet stars need the same evidence as the alarm: readings too sparse to
// judge the room never earn a star (normal and quick-star mode), and a star
// is earned again once readings arrive at the normal rate.

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';

import '../../../fakes/monitor_harness.dart';

void main() {
  for (final quick in [false, true]) {
    final mode = quick ? 'quick-star mode' : 'normal mode';
    // Interval of one star: 60 s, or 5 s in the quick-star mode.
    final starMs = quick ? 5000 : 60000;
    // Dense readings until the star after 120 s / 10 s of 800 ms readings.
    // Like an alarm phase, the minute runs from the start of the current
    // zone run, which may begin up to 4 s before dense readings return:
    // normal mode restarts it with the 7th dense reading (600 more), quick
    // mode keeps the run that began 1.6 s before the first dense reading.
    final recoverySamples = quick ? 34 : 607;

    group('sparse green readings in $mode', () {
      late MonitorHarness h;
      var earned = 0;

      setUp(() async {
        earned = 0;
        h = MonitorHarness(
          settings: AppSettings.defaults.copyWith(quickStarModeEnabled: quick),
          onStarEarned: () => earned++,
        );
        await h.controller.start();
      });

      tearDown(() => h.controller.dispose());

      void sparse(int stepMs, int totalMs) {
        for (var t = 0; t < totalMs; t += stepMs) {
          h.reading(greenDbfs, stepMs: stepMs);
        }
      }

      for (final stepMs in [500, 800, 1000]) {
        test('one reading every $stepMs ms earns no star', () {
          sparse(stepMs, starMs * 3);
          expect(earned, 0);
          expect(h.state.stars, 0);
          expect(h.state.signalThin, isTrue);
        });
      }

      test('normal readings after a sparse stretch earn the next star', () {
        sparse(800, starMs * 2);
        expect(earned, 0);
        h.readings(greenDbfs, recoverySamples - 1);
        expect(earned, 0);
        h.readings(greenDbfs, 1);
        expect(earned, 1);
        expect(h.state.stars, 1);
        expect(h.state.starJustEarned, isTrue);
      });
    });
  }

  test('a minute that ends in a sparse stretch earns no star', () async {
    var earned = 0;
    final h = MonitorHarness(onStarEarned: () => earned++);
    addTearDown(h.controller.dispose);
    await h.controller.start();
    h.readings(greenDbfs, 570);
    // The green run itself continues, but its last seconds lack evidence.
    for (var t = 0; t < 9600; t += 800) {
      h.reading(greenDbfs, stepMs: 800);
    }
    expect(earned, 0);
  });

  test(
    'a normal signal still earns its star after exactly one minute',
    () async {
      var earned = 0;
      final h = MonitorHarness(onStarEarned: () => earned++);
      addTearDown(h.controller.dispose);
      await h.controller.start();
      h.readings(greenDbfs, 600);
      expect(earned, 0);
      h.readings(greenDbfs, 1);
      expect(earned, 1);
    },
  );
}
