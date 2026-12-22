// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';

import 'harness/e2e_app.dart';

/// Leaving the app, coming back, changing pages and impatient fingers.
void main() {
  _backgroundTests();
  _alarmTests();
  _navigationTests();
}

void _backgroundTests() {
  e2eTest('a measurement pauses in the background and goes on by itself', (
    app,
  ) async {
    app.store.putSettings({'quickStarModeEnabled': true});
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 5.2);
    app.host.calls.clear();

    await app.leave();
    expect(app.host.calls, ['cancel', 'stopLevels', 'screenOn false']);
    await app.silence(const Duration(minutes: 1));
    expect(app.host.starts, isEmpty);

    await app.comeBack();
    app.seesMeasuring();
    expect(app.host.starts, ['startLevels 2']);
    await app.roomSeconds(quietDb, 1);
    app
      ..sees('Alles im grünen Bereich!')
      ..sees('1 Stern in dieser Messung · 1 im Sternenladen');
  });

  e2eTest('late readings of the paused session are ignored', (app) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 1);
    await app.leave();
    await app.comeBack();

    app.host.staleReading(1, 0);
    await app.tester.pump();
    app
      ..sees('– dB')
      ..seesNot('Oh weh, das ist zu laut!');
    await app.roomSeconds(quietDb, 1);
    app.sees('Alles im grünen Bereich!');
  });

  e2eTest('an idle or stopped app stays idle after coming back', (app) async {
    await app.start();
    await app.leave();
    await app.comeBack();
    app.seesStopped();
    expect(app.host.starts, isEmpty);

    await app.startMeasuring();
    await app.stopMeasuring();
    await app.leave();
    await app.comeBack();
    app.seesStopped();
    expect(app.host.starts, ['startLevels 1']);
  });

  e2eTest('a permission granted while away starts only after coming back', (
    app,
  ) async {
    app.host
      ..granted = false
      ..dialogAnswer = null;
    await app.start();
    await app.startMeasuring();
    await app.leave();
    app.host.answerDialog(DialogAnswer.allow);
    await app.finishWork();
    expect(app.host.starts, isEmpty);

    await app.comeBack();
    app.seesMeasuring();
  });
}

void _alarmTests() {
  e2eTest('a countdown does not run on in the background', (app) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(redDb, 9);
    await app.leave();
    await app.silence(const Duration(seconds: 30));
    expect(app.host.alarms, isEmpty);

    await app.comeBack();
    await app.roomSeconds(redDb, 10);
    expect(app.host.alarms, isEmpty);
    await app.roomSeconds(redDb, 0.1);
    expect(app.host.alarms, hasLength(1));
  });

  e2eTest('an alarm still sounding on return is not heard as noise', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(redDb, 10.1);
    expect(app.host.alarms, hasLength(1));
    await app.leave();
    await app.comeBack();
    app
      ..seesMeasuring()
      ..sees('Alarm läuft – kurze Messpause');

    await app.roomSeconds(redDb, 1.2);
    app.sees('– dB');
    await app.roomSeconds(quietDb, 12);
    app
      ..sees('Alles im grünen Bereich!')
      ..hears('Mia ist fröhlich und schnurrt');
    expect(app.host.alarms, hasLength(1));
  });
}

void _navigationTests() {
  e2eTest('opening any page stops the measurement for good', (app) async {
    await app.start();
    var session = 0;
    for (final open in [app.openSettings, app.openShop, app.openAbout]) {
      await app.startMeasuring();
      await app.roomSeconds(quietDb, 1);
      app.host.calls.clear();

      await open();
      expect(app.host.recordingSession, isNull);
      expect(app.host.calls, ['cancel', 'stopLevels', 'screenOn false']);
      await app.back();
      await app.silence(const Duration(seconds: 10));
      app.seesStopped();
      expect(app.host.starts, isEmpty);
      session++;
    }
    await app.startMeasuring();
    expect(app.host.starts, ['startLevels ${session + 1}']);
  });

  e2eTest('double taps start once, stop once and open one page', (app) async {
    app.host.startupTime = const Duration(milliseconds: 200);
    await app.start();
    final start = find.text('Messung starten');
    await app.tester.tap(start);
    await app.tester.tap(start);
    await app.silence(app.host.startupTime);
    app.seesMeasuring();
    expect(app.host.starts, ['startLevels 1']);

    final stop = find.text('Messung stoppen');
    await app.tester.tap(stop);
    await app.tester.tap(stop);
    await app.finishWork();
    app.seesStopped();
    expect(app.host.starts, ['startLevels 1']);

    await app.startMeasuring();
    final settings = find.byTooltip('Einstellungen');
    await app.tester.tap(settings);
    await app.tester.tap(settings);
    await app.settle();
    expect(find.byType(SettingsPage), findsOneWidget);
    await app.back();
    expect(find.byType(SettingsPage), findsNothing);
    app.seesStopped();
  });
}
