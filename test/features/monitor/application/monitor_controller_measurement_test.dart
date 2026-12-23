// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/monitor/application/monitor_controller.dart';
import 'package:raumfreund/features/monitor/application/monitor_state.dart';
import 'package:raumfreund/features/monitor/domain/level_history_point.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/monitor/domain/zone.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';

import '../../../fakes/monitor_harness.dart';
import '../../../fakes/settle.dart';

void main() {
  readingTests();
  alarmTests();
  alarmFailureTests();
  alarmOutputTests();
  noOutputTests();
  settingsTests();
  starsTests();
}

void readingTests() {
  group('readings', () {
    late MonitorHarness h;
    setUp(() async {
      h = MonitorHarness();
      await h.controller.start();
    });

    test('a reading updates levels, zone, history and countdown', () {
      h.reading(yellowDbfs);
      expect(h.state.displayLevelDb, 70);
      expect(h.state.zone, Zone.yellow);
      expect(h.state.remainingUntilAlarm, const Duration(seconds: 10));
      // The clock starts at 100 s; the point carries its bucket start.
      expect(h.state.history, [
        const LevelHistoryPoint(timestamp: Duration(seconds: 100), levelDb: 70),
      ]);
    });

    test('display is smoothed, the level of the alarm is not', () {
      h
        ..readings(greenDbfs, 11)
        ..reading(redDbfs);
      // One red sample is only a candidate (1 s hysteresis, ADR 0004).
      expect(h.state.zone, Zone.green);
      expect(h.state.displayLevelDb, greaterThan(50));
      expect(h.state.displayLevelDb, lessThan(h.state.thresholds.redDb));
      // Five red samples confirm red. Smoothed, the first would be yellow.
      h.readings(redDbfs, 4);
      expect(h.state.zone, Zone.red);
    });

    test('invalid readings are ignored', () {
      h
        ..reading(greenDbfs)
        ..reading(double.nan)
        ..reading(double.infinity);
      expect(h.state.displayLevelDb, 50);
      expect(h.state.history, hasLength(1));
    });

    test('stop clears live values but keeps the history', () async {
      // 10.5 s of readings span two 10 s history buckets.
      h.readings(greenDbfs, 105);
      await h.controller.stop();
      expect(h.state.displayLevelDb, isNull);
      expect(h.state.zone, isNull);
      expect(h.state.history, hasLength(2));
    });

    test('a new session starts smoothing afresh', () async {
      h.reading(greenDbfs);
      await h.controller.stop();
      await h.controller.start();
      h.reading(redDbfs);
      expect(h.state.displayLevelDb, 90);
    });
  });
}

void alarmTests() {
  group('alarm timing', () {
    late MonitorHarness h;
    setUp(() async {
      h = MonitorHarness();
      await h.controller.start();
    });

    test('fires once after 10 s of red, with the configured options', () {
      h.readings(redDbfs, 100); // first sample at t0, last at t0 + 9.9 s
      expect(h.alarm.calls, isEmpty);
      expect(h.state.remainingUntilAlarm, const Duration(milliseconds: 100));
      h.reading(redDbfs); // t0 + 10 s
      expect(h.alarm.calls, hasLength(1));
      expect(h.alarm.calls.single.sound, isTrue);
      expect(h.alarm.calls.single.vibrate, isTrue);
      expect(h.state.alarmFiredInPhase, isTrue);
      expect(h.state.alarmPlaying, isTrue);
      expect(h.state.remainingUntilAlarm, isNull);
    });

    test('no alarm while the tone plays; new phase after it', () async {
      h.readings(redDbfs, 101);
      h.readings(redDbfs, 200);
      expect(h.alarm.calls, hasLength(1));
      h.alarm.finish();
      await settle();
      expect(h.state.alarmPlaying, isFalse);
      expect(h.state.alarmFiredInPhase, isFalse);
      h.readings(redDbfs, 100);
      expect(h.alarm.calls, hasLength(1));
      h.reading(redDbfs);
      expect(h.alarm.calls, hasLength(2));
    });

    test('gap over 1 s restarts the phase', () {
      h.readings(redDbfs, 95);
      h.reading(redDbfs, stepMs: 1001);
      h.readings(redDbfs, 99);
      expect(h.alarm.calls, isEmpty);
      h.reading(redDbfs);
      expect(h.alarm.calls, hasLength(1));
    });

    test('stop and restart begin a new phase', () async {
      h.readings(redDbfs, 90);
      await h.controller.stop();
      await h.controller.start();
      h.readings(redDbfs, 100);
      expect(h.alarm.calls, isEmpty);
      h.reading(redDbfs);
      expect(h.alarm.calls, hasLength(1));
    });
  });
}

void alarmFailureTests() {
  group('failed alarm output', () {
    test('a failing output is non-fatal and flagged while measuring', () async {
      final h = MonitorHarness();
      await h.controller.start();
      h.readings(redDbfs, 101);
      h.alarm.fail();
      await settle();
      expect(h.state.status, MonitorStatus.measuring);
      expect(h.state.alarmPlaying, isFalse);
      expect(h.state.alarmOutputFailed, isTrue);
      h.readings(redDbfs, 101);
      expect(h.alarm.calls, hasLength(2));
      await h.controller.stop();
      expect(h.state.alarmOutputFailed, isFalse);
      await h.controller.start();
      expect(h.state.alarmOutputFailed, isFalse);
    });

    test(
      'a late failure of an ended session is no news for the next',
      () async {
        final h = MonitorHarness();
        await h.controller.start();
        h.readings(redDbfs, 101);
        await h.controller.stop();
        await h.controller.start();
        h.alarm.fail();
        await settle();
        expect(h.state.status, MonitorStatus.measuring);
        expect(h.state.alarmPlaying, isFalse);
        expect(h.state.alarmOutputFailed, isFalse);
      },
    );

    test('a later alarm that plays clears the failure', () async {
      final h = MonitorHarness();
      await h.controller.start();
      h.readings(redDbfs, 101);
      h.alarm.fail();
      await settle();
      h.readings(redDbfs, 101);
      expect(h.state.alarmOutputFailed, isTrue);
      h.alarm.finish();
      await settle();
      expect(h.state.alarmPlaying, isFalse);
      expect(h.state.alarmOutputFailed, isFalse);
    });
  });
}

void alarmOutputTests() {
  group('alarm output', () {
    test('without sound and vibration no output is played', () async {
      final h = MonitorHarness(
        settings: AppSettings.defaults.copyWith(
          alarmSoundEnabled: false,
          vibrationEnabled: false,
        ),
      );
      await h.controller.start();
      h.readings(redDbfs, 101);
      expect(h.alarm.calls, isEmpty);
      expect(h.state.alarmFiredInPhase, isTrue);
      expect(h.state.alarmPlaying, isFalse);
    });

    test('options are passed through', () async {
      final h = MonitorHarness(
        settings: AppSettings.defaults.copyWith(alarmSoundEnabled: false),
      );
      await h.controller.start();
      h.readings(redDbfs, 101);
      expect(h.alarm.calls.single.sound, isFalse);
      expect(h.alarm.calls.single.vibrate, isTrue);
    });

    test('old output suppresses a replacement session until it ends', () async {
      final h = MonitorHarness();
      await h.controller.start();
      h.readings(redDbfs, 101);
      await h.controller.stop();
      expect(h.state.alarmPlaying, isFalse);
      await h.controller.start();
      expect(h.state.alarmPlaying, isTrue);
      final history = h.state.history;
      h.readings(redDbfs, 101);
      expect(h.state.displayLevelDb, isNull);
      expect(h.state.history, history);
      expect(h.alarm.calls, hasLength(1));
      h.alarm.finish();
      await settle();
      expect(h.state.alarmPlaying, isFalse);
      h.readings(redDbfs, 100); // 9.9 s after the first post-tone sample
      expect(h.alarm.calls, hasLength(1));
      h.reading(redDbfs); // 10 s: a fresh phase can now alarm
      expect(h.alarm.calls, hasLength(2));
    });

    test('old output completion preserves the newest stopped intent', () async {
      final h = MonitorHarness();
      await h.controller.start();
      h.readings(redDbfs, 101);
      await h.controller.stop();
      await h.controller.start();
      await h.controller.stop();
      await h.controller.stop();
      final emittedStates = h.statuses.length;
      h.alarm.finish();
      await settle();
      expect(h.state.status, MonitorStatus.stopped);
      expect(h.state.alarmPlaying, isFalse);
      expect(h.statuses, hasLength(emittedStates));
      expect(h.source.stopCalls, 2);
    });

    test('output completion after dispose changes nothing', () async {
      final h = MonitorHarness();
      await h.controller.start();
      h.readings(redDbfs, 101);
      final emittedStates = h.statuses.length;
      h.controller.dispose();
      h.alarm.finish();
      await settle();
      expect(h.statuses, hasLength(emittedStates));
    });
  });
}

/// Vibration alone is on, but the device has no vibrator.
void noOutputTests() {
  group('nothing to play the alarm with', () {
    late MonitorHarness h;
    setUp(() async {
      h = MonitorHarness(
        settings: AppSettings.defaults.copyWith(alarmSoundEnabled: false),
      );
      await h.controller.start();
    });

    Future<void> alarm(double dbfs) async {
      h.readings(dbfs, 101);
      expect(h.alarm.calls, hasLength(1));
      h.alarm.nothingToPlay();
      await settle();
    }

    for (final (name, dbfs) in [('yellow', yellowDbfs), ('red', redDbfs)]) {
      test('the alarm stays shown while the room stays $name', () async {
        await alarm(dbfs);
        for (var i = 0; i < 600; i++) {
          expect(h.state.alarmFiredInPhase, isTrue);
          expect(h.state.alarmPlaying, isFalse);
          expect(h.state.alarmOutputFailed, isFalse);
          expect(h.state.remainingUntilAlarm, isNull);
          h.reading(dbfs);
        }
        expect(h.alarm.calls, hasLength(1));
        expect(h.state.kittyAway, dbfs == redDbfs);
      });
    }

    test('quiet ends the phase, new noise alarms again', () async {
      await alarm(yellowDbfs);
      h.readings(greenDbfs, 40);
      expect(h.state.alarmFiredInPhase, isFalse);
      h.readings(yellowDbfs, 110);
      expect(h.alarm.calls, hasLength(2));
    });

    test('a recorder that stalls afterwards is still noticed', () async {
      await alarm(redDbfs);
      h.scheduler.elapse(MonitorController.readingStallTimeout);
      await settle();
      expect(h.state.failure, MonitorFailure.noReadings);
    });

    test('while the recorder still starts no stall is awaited', () async {
      await h.controller.stop();
      h.source.holdStart = true;
      final starting = h.controller.start();
      await settle();
      await alarm(redDbfs);
      expect(h.state.status, MonitorStatus.starting);
      expect(h.state.alarmFiredInPhase, isTrue);
      expect(h.scheduler.pendingCount, 0);
      h.source.completeStart();
      await starting;
      expect(h.scheduler.pendingCount, 1);
    });

    test('the answer after a stop or dispose changes nothing', () async {
      h.readings(redDbfs, 101);
      await h.controller.stop();
      final emitted = h.statuses.length;
      h.alarm.nothingToPlay();
      await settle();
      expect(h.statuses, hasLength(emitted));
      expect(h.state.alarmFiredInPhase, isFalse);
      expect(h.scheduler.pendingCount, 0);

      await h.controller.start();
      h.readings(redDbfs, 101);
      final emittedBefore = h.statuses.length;
      h.controller.dispose();
      h.alarm.nothingToPlay();
      await settle();
      expect(h.statuses, hasLength(emittedBefore));
    });

    test('the answer for an ended session only frees the next one', () async {
      h.readings(redDbfs, 101);
      await h.controller.stop();
      await h.controller.start();
      expect(h.state.alarmPlaying, isTrue);
      h.alarm.nothingToPlay();
      await settle();
      expect(h.state.alarmPlaying, isFalse);
      expect(h.state.alarmFiredInPhase, isFalse);
      h.readings(redDbfs, 100);
      expect(h.alarm.calls, hasLength(1));
      h.reading(redDbfs);
      expect(h.alarm.calls, hasLength(2));
    });
  });
}

void settingsTests() {
  group('applySettings', () {
    test('stops and uses new thresholds and calibration next time', () async {
      final h = MonitorHarness();
      await h.controller.start();
      final yellow = h.state.thresholds.yellowDb - 20;
      final settings = AppSettings(
        thresholds: Thresholds(yellowDb: yellow, redDb: yellow + 5),
        calibrationCorrectionDb: 10,
        alarmSoundEnabled: true,
        vibrationEnabled: false,
        alarmDelaySeconds: 10,
        quickStarModeEnabled: false,
      );
      await h.controller.applySettings(settings);
      expect(h.state.status, MonitorStatus.stopped);
      expect(h.state.thresholds, settings.thresholds);
      expect(h.controller.settings, settings);
      await h.controller.start();
      h.reading(greenDbfs);
      expect(h.state.displayLevelDb, 60);
      expect(h.state.zone, Zone.red);
    });

    test('a 5 s delay alarms at exactly 5.0 s, not before', () async {
      final h = MonitorHarness(
        settings: AppSettings.defaults.copyWith(alarmDelaySeconds: 5),
      );
      await h.controller.start();
      h.readings(redDbfs, 50); // first sample at t0, last at t0 + 4.9 s
      expect(h.alarm.calls, isEmpty);
      expect(h.state.remainingUntilAlarm, const Duration(milliseconds: 100));
      h.reading(redDbfs); // t0 + 5.0 s
      expect(h.alarm.calls, hasLength(1));
    });

    test('a changed delay takes effect with the next start', () async {
      final h = MonitorHarness();
      await h.controller.start();
      h.reading(yellowDbfs);
      expect(h.state.remainingUntilAlarm, const Duration(seconds: 10));
      await h.controller.applySettings(
        AppSettings.defaults.copyWith(alarmDelaySeconds: 60),
      );
      await h.controller.start();
      h.reading(yellowDbfs);
      expect(h.state.remainingUntilAlarm, const Duration(seconds: 60));
      h.readings(yellowDbfs, 599); // t0 + 59.9 s
      expect(h.alarm.calls, isEmpty);
      h.reading(yellowDbfs); // t0 + 60 s
      expect(h.alarm.calls, hasLength(1));
    });

    test('while stopped only updates the thresholds', () async {
      final h = MonitorHarness();
      final settings = AppSettings.defaults.copyWith(
        thresholds: Thresholds(yellowDb: 50, redDb: 70),
      );
      await h.controller.applySettings(settings);
      expect(h.state.thresholds, settings.thresholds);
      expect(h.source.stopCalls, 0);
    });

    test('overlapping updates consistently use the last settings', () async {
      final h = MonitorHarness();
      await h.controller.start();
      h.source.stopGate = Completer<void>();
      final older = h.controller.applySettings(
        AppSettings.defaults.copyWith(
          thresholds: Thresholds(yellowDb: 50, redDb: 70),
        ),
      );
      await settle();
      // The test's green level is 50 dB, so the newest limits stay above it.
      final newerSettings = AppSettings.defaults.copyWith(
        thresholds: Thresholds(yellowDb: 55, redDb: 75),
        quickStarModeEnabled: true,
      );
      final newer = h.controller.applySettings(newerSettings);
      h.source.stopGate!.complete();
      await Future.wait([older, newer]);
      expect(h.controller.settings, newerSettings);
      expect(h.state.thresholds, newerSettings.thresholds);
      await h.controller.start();
      h.readings(greenDbfs, 51);
      expect(h.state.stars, 1);
    });
  });
}

void starsTests() {
  group('quiet stars', () {
    test('a green minute earns a star, kept after stop', () async {
      final h = MonitorHarness();
      await h.controller.start();
      h.readings(greenDbfs, 600);
      expect(h.state.stars, 0);
      expect(h.state.starProgress, closeTo(59.9 / 60, 1e-9));
      h.reading(greenDbfs);
      expect(h.state.stars, 1);
      h.reading(greenDbfs);
      expect(h.state.stars, 1);
      await h.controller.stop();
      expect(h.state.stars, 1);
      expect(h.state.starProgress, 0);
      // A new measurement counts its own stars.
      await h.controller.start();
      expect(h.state.stars, 0);
      h.readings(greenDbfs, 601);
      expect(h.state.stars, 1);
    });

    test(
      'quick mode earns after five seconds and keeps stars through noise',
      () async {
        final h = MonitorHarness(
          settings: AppSettings.defaults.copyWith(quickStarModeEnabled: true),
        );
        await h.controller.start();
        h.readings(greenDbfs, 50);
        expect(h.state.stars, 0);
        h.reading(greenDbfs);
        expect(h.state.stars, 1);
        // A single peak is filtered by zone hysteresis; sustained noise is not.
        h.readings(redDbfs, 11);
        expect(h.state.stars, 1);
        expect(h.state.starProgress, 0);
      },
    );

    test(
      'enabling quick mode keeps earned stars and resets only progress',
      () async {
        final h = MonitorHarness();
        await h.controller.start();
        h.readings(greenDbfs, 601);
        h.readings(greenDbfs, 100);
        expect(h.state.stars, 1);
        expect(h.state.starProgress, greaterThan(0));
        await h.controller.applySettings(
          AppSettings.defaults.copyWith(quickStarModeEnabled: true),
        );
        expect(h.state.stars, 1);
        expect(h.state.starProgress, 0);
        // The next measurement counts from zero; the wallet keeps the star.
        await h.controller.start();
        h.readings(greenDbfs, 51);
        expect(h.state.stars, 1);
      },
    );

    test(
      'disabling quick mode restores a minute and keeps earned stars',
      () async {
        final h = MonitorHarness(
          settings: AppSettings.defaults.copyWith(quickStarModeEnabled: true),
        );
        await h.controller.start();
        h.readings(greenDbfs, 51);
        expect(h.state.stars, 1);
        await h.controller.applySettings(AppSettings.defaults);
        await h.controller.start();
        h.readings(greenDbfs, 51);
        expect(h.state.stars, 0);
        expect(h.state.starProgress, closeTo(5 / 60, 1e-9));
      },
    );
  });
}
