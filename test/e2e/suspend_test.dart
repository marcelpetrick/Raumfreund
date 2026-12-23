// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';

import 'harness/e2e_app.dart';

/// The phone is locked and sleeps: time goes on, but no timer runs.
void main() {
  _timelineTests();
  _measurementTests();
}

void _timelineTests() {
  e2eTest('hours after a stopped lesson its curve is gone at once', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(yellowDb, 25);
    await app.stopMeasuring();
    expect(app.spokenValue(app.texts.timelineTitle), contains('70 dB'));

    await app.leave();
    app.suspendDevice(const Duration(hours: 3));
    await app.comeBack();
    expect(app.spokenValue(app.texts.timelineTitle), app.texts.timelineEmpty);
    expect(app.timelineLines, 0);
  });

  e2eTest('hours after a paused lesson only new readings are shown', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(yellowDb, 25);
    await app.leave();
    app.suspendDevice(const Duration(hours: 3));
    await app.comeBack();
    app.seesMeasuring();
    expect(app.spokenValue(app.texts.timelineTitle), app.texts.timelineEmpty);

    await app.roomSeconds(quietDb, 3);
    expect(app.spokenValue(app.texts.timelineTitle), contains('50 dB'));
    expect(app.timelineLines, 1);
  });

  e2eTest('readings that were never drawn are not shown as current later', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(yellowDb, 25);
    // The last readings arrive after the last frame before the lock screen.
    await app.undrawnSeconds(yellowDb, 2);
    app
      ..switchOff()
      ..suspendDevice(const Duration(hours: 3));
    await app.comeBack();
    expect(app.spokenValue(app.texts.timelineTitle), app.texts.timelineEmpty);
  });

  e2eTest('a break of a few minutes moves the curve and leaves a gap', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(yellowDb, 25);
    await app.leave();
    app.suspendDevice(const Duration(minutes: 5));
    await app.comeBack();
    expect(app.spokenValue(app.texts.timelineTitle), contains('70 dB'));

    await app.roomSeconds(quietDb, 25);
    expect(app.timelineLines, 2);
    // The old part leaves the chart ten minutes after it was measured.
    await app.stopMeasuring();
    await app.leave();
    app.suspendDevice(const Duration(minutes: 5));
    await app.comeBack();
    expect(app.timelineLines, 1);
    expect(app.spokenValue(app.texts.timelineTitle), contains('50 dB'));
  });
}

void _measurementTests() {
  e2eTest('time asleep brings neither an alarm nor an error', (app) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(redDb, 9);
    await app.leave();
    app.suspendDevice(const Duration(hours: 3));
    await app.comeBack();
    app.seesMeasuring();

    await app.roomSeconds(redDb, 10);
    expect(app.host.alarms, isEmpty);
    await app.roomSeconds(redDb, 0.1);
    expect(app.host.alarms, hasLength(1));
  });

  e2eTest('time asleep earns no star', (app) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 50);
    await app.leave();
    app.suspendDevice(const Duration(hours: 3));
    await app.comeBack();

    await app.roomSeconds(quietDb, 59);
    app
      ..seesMeasuring()
      ..sees(app.texts.starsWithTotal(0, 0));
    // The celebration hides the count for four seconds.
    await app.roomSeconds(quietDb, 7);
    app.sees(app.texts.starsWithTotal(1, 1));
  });
}
