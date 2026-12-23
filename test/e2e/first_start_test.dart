// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';

import 'harness/e2e_app.dart';

/// From the first start to the first measurement, including the permission.
void main() {
  _firstStartTests();
  _permissionTests();
}

void _firstStartTests() {
  e2eTest('the first start is German, idle and asks for nothing', (app) async {
    await app.start();

    app
      ..sees('Bereit – starte die Messung')
      ..sees('Noch keine Sterne im Sternenladen')
      ..sees('– dB')
      ..hears('Mia sitzt gemütlich da und wartet')
      ..seesStopped();
    expect(app.host.calls, ['appInfo']);
    expect(app.store.values, isEmpty);
  });

  e2eTest('the first settings page shows the documented defaults', (app) async {
    await app.start();
    await app.openSettings();

    app
      ..sees('60 dB')
      ..sees('80 dB')
      ..sees('0 dB')
      ..sees('10 Sekunden');
    expect(app.store.values, isEmpty);
  });

  e2eTest('main() without any test seam measures and stops', (app) async {
    await app.startUnchanged();
    await app.startMeasuring();
    app.host.reading(quietDb - 90);
    await app.tester.pump();

    app
      ..seesMeasuring()
      ..sees('Alles im grünen Bereich!')
      ..sees('50 dB');

    await app.stopMeasuring();
    app.seesStopped();
  });

  e2eTest('start and stop use the channels in the documented order', (
    app,
  ) async {
    await app.start();
    app.host.calls.clear();
    await app.startMeasuring();
    app
      ..seesMeasuring()
      ..sees('Messung startet …');
    expect(app.host.calls, [
      'permissionStatus',
      'listen',
      'startLevels 1',
      'screenOn true',
    ]);

    await app.roomSeconds(quietDb, 1);
    app
      ..sees('Alles im grünen Bereich!')
      ..sees('50 dB')
      ..hears('Mia ist fröhlich und schnurrt');

    app.host.calls.clear();
    await app.stopMeasuring();
    app
      ..seesStopped()
      ..sees('– dB');
    expect(app.host.calls, ['cancel', 'stopLevels', 'screenOn false']);
  });
}

void _permissionTests() {
  e2eTest('allowing the microphone starts the measurement', (app) async {
    app.host
      ..granted = false
      ..dialogAnswer = null;
    await app.start();
    await app.startMeasuring();

    app.sees('Bitte warten …');
    expect(app.host.calls, contains('requestPermission'));
    expect(app.host.starts, isEmpty);

    app.host.answerDialog(DialogAnswer.allow);
    await app.finishWork();
    app.seesMeasuring();
  });

  e2eTest('a denied microphone is explained and can be asked for again', (
    app,
  ) async {
    app.host
      ..granted = false
      ..dialogAnswer = DialogAnswer.deny;
    await app.start();
    await app.startMeasuring();

    app
      ..sees('Mikrofon nicht erlaubt')
      ..seesNot('Einstellungen öffnen');
    expect(app.host.starts, isEmpty);

    app.host.dialogAnswer = DialogAnswer.allow;
    await app.tap('Erneut versuchen');
    app.seesMeasuring();
  });

  e2eTest('a permanent denial leads to the Android settings and back', (
    app,
  ) async {
    app.host
      ..granted = false
      ..dialogAnswer = DialogAnswer.denyForever;
    await app.start();
    await app.startMeasuring();
    app.sees('Mikrofon dauerhaft gesperrt');

    await app.tap('Einstellungen öffnen');
    expect(app.host.calls.last, 'openAppSettings');
    await app.leave();
    app.host.granted = true;
    await app.comeBack();
    // Granting it there must not start anything by itself.
    app.sees('Mikrofon dauerhaft gesperrt');
    expect(app.host.starts, isEmpty);

    await app.tap('Erneut versuchen');
    app.seesMeasuring();
  });

  for (final code in ['de', 'en', 'hr', 'zh']) {
    e2eTest('settings that do not open are explained in $code', (app) async {
      app.store.values['settings.language'] = code;
      app
        ..readIn(code)
        ..host.granted = false
        ..host.dialogAnswer = DialogAnswer.denyForever
        ..host.settingsFail = true;
      await app.start();
      await app.startMeasuring();
      app.seesNot(app.texts.errorOpenSettingsFailed);

      await app.tap(app.texts.errorOpenSettings);
      expect(app.host.calls.last, 'openAppSettings');
      app.sees(app.texts.errorOpenSettingsFailed);

      // Another tap replaces the notice; queued ones would take 8 seconds.
      await app.tap(app.texts.errorOpenSettings);
      app.sees(app.texts.errorOpenSettingsFailed);
      for (var i = 0; i < 25; i++) {
        await app.silence(const Duration(milliseconds: 200));
      }
      app.seesNot(app.texts.errorOpenSettingsFailed);
    });
  }
}
