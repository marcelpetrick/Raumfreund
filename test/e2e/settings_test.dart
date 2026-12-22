// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness/e2e_app.dart';

const _green = 'Alles im grünen Bereich!';
const _yellow = 'Bitte etwas leiser';
const _red = 'Oh weh, das ist zu laut!';

/// Changing the settings changes the measurement, now and after a restart.
void main() {
  _behaviourTests();
  _draftTests();
  _limitTests();
}

/// Taps the button described by [tooltip] [times] times.
Future<void> _tapTimes(E2eApp app, String tooltip, int times) async {
  for (var i = 0; i < times; i++) {
    await app.tapButton(tooltip);
  }
}

Future<void> _save(E2eApp app) async {
  await app.tap('Speichern');
  await app.settle();
}

/// Moves the calibration slider all the way to the right (+30 dB).
Future<void> _calibrateToMaximum(E2eApp app) async {
  final slider = find.byWidgetPredicate((w) => w is Slider && w.min == -30);
  await app.tester.ensureVisible(slider);
  await app.tester.pump();
  await app.tester.drag(slider, const Offset(400, 0));
  await app.tester.pump();
}

void _behaviourTests() {
  e2eTest('a changed limit moves the light, also after a restart', (app) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(62, 2);
    app.sees(_yellow);

    await app.openSettings();
    await _tapTimes(app, 'Gelb ab: 1 dB mehr', 5);
    app.sees('65 dB');
    await _save(app);
    expect(app.store.settings['settings.yellowDb'], 65);
    await app.startMeasuring();
    await app.roomSeconds(62, 2);
    app.sees(_green);

    await app.restart();
    await app.startMeasuring();
    await app.roomSeconds(62, 2);
    app.sees(_green);
    await app.roomSeconds(65, 2);
    app.sees(_yellow);
  });

  e2eTest('a shorter delay makes the alarm fire earlier', (app) async {
    await app.start();
    await app.openSettings();
    await _tapTimes(app, 'Alarm-Wartezeit um 1 Sekunde verkürzen', 5);
    app.sees('5 Sekunden');
    await _save(app);
    expect(app.store.settings['settings.alarmDelaySeconds'], 5);

    await app.restart();
    await app.startMeasuring();
    await app.roomSeconds(redDb, 5);
    expect(app.host.alarms, isEmpty);
    await app.roomSeconds(redDb, 0.1);
    expect(app.host.alarms, hasLength(1));
  });

  e2eTest('the calibration shifts the shown level and the light', (app) async {
    await app.start();
    await app.openSettings();
    await _calibrateToMaximum(app);
    app.sees('+30 dB');
    await _save(app);
    expect(app.store.settings['settings.calibrationCorrectionDb'], 30);

    await app.startMeasuring();
    await app.roomSeconds(quietDb, 2);
    app
      ..sees('80 dB')
      ..sees(_red);
  });

  e2eTest('switching the sound off silences the next alarm', (app) async {
    app.store.putSettings({'alarmDelaySeconds': 3});
    await app.start();
    await app.openSettings();
    await app.tap('Alarmton');
    await _save(app);
    expect(app.store.settings['settings.alarmSoundEnabled'], isFalse);

    await app.startMeasuring();
    await app.roomSeconds(redDb, 3.1);
    expect(app.host.alarms, ['alarm vibration']);
  });

  e2eTest('the test mode gives a star after five seconds, until it is off', (
    app,
  ) async {
    await app.start();
    await app.openSettings();
    await app.tap('Schneller Stern-Testmodus');
    await _save(app);
    app.sees(
      'Stern-Testmodus: alle 5 Sekunden am Stück im grünen Bereich ein Stern',
    );
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 5.1);
    expect(app.store.wallet['balance'], 1);

    await app.openSettings();
    await app.tap('Schneller Stern-Testmodus');
    await _save(app);
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 11);
    expect(app.store.wallet['balance'], 1);
  });
}

void _draftTests() {
  e2eTest('Cancel discards the changes', (app) async {
    await app.start();
    await app.openSettings();
    await app.tapButton('Rot ab: 1 dB weniger');
    app.sees('79 dB');
    await app.tap('Abbrechen');
    await app.settle();

    app.seesStopped();
    expect(app.store.values, isEmpty);
    await app.openSettings();
    app.sees('80 dB');
  });

  e2eTest('going back with changes offers to save them', (app) async {
    await app.start();
    await app.openSettings();
    await app.tapButton('Rot ab: 1 dB weniger');
    await app.back();
    app.sees('Änderungen speichern?');

    await app.tap('Speichern', within: find.byType(AlertDialog));
    await app.settle();
    app.seesStopped();
    expect(app.store.settings['settings.redDb'], 79);
  });

  e2eTest('going back with changes can also drop them', (app) async {
    await app.start();
    await app.openSettings();
    await app.tapButton('Rot ab: 1 dB weniger');
    await app.back();
    await app.tap('Verwerfen');
    await app.settle();

    app.seesStopped();
    expect(app.store.values, isEmpty);
  });

  e2eTest('the defaults apply only after saving', (app) async {
    app.store.putSettings({
      'yellowDb': 40,
      'redDb': 50,
      'alarmDelaySeconds': 20,
      'alarmSoundEnabled': false,
    });
    await app.start();
    await app.openSettings();
    app
      ..sees('40 dB')
      ..sees('50 dB')
      ..sees('20 Sekunden');

    await app.tap('Standardwerte');
    app
      ..sees('60 dB')
      ..sees('80 dB')
      ..sees('10 Sekunden')
      ..sees('Standardwerte eingetragen – zum Übernehmen bitte speichern.');
    expect(app.store.settings['settings.yellowDb'], 40);

    await _save(app);
    expect(app.store.settings, {
      'settings.schemaVersion': 3,
      'settings.yellowDb': 60,
      'settings.redDb': 80,
      'settings.calibrationCorrectionDb': 0,
      'settings.alarmSoundEnabled': true,
      'settings.vibrationEnabled': true,
      'settings.alarmDelaySeconds': 10,
      'settings.quickStarModeEnabled': false,
    });
  });
}

void _limitTests() {
  e2eTest('a limit pushed over the other one moves it along', (app) async {
    app.store.putSettings({'yellowDb': 78, 'redDb': 80});
    await app.start();
    await app.openSettings();
    await _tapTimes(app, 'Gelb ab: 1 dB mehr', 3);
    app
      ..sees('81 dB')
      ..sees('82 dB');
    await _tapTimes(app, 'Rot ab: 1 dB weniger', 2);
    app
      ..sees('79 dB')
      ..sees('80 dB');

    await _save(app);
    expect(app.store.settings['settings.yellowDb'], 79);
    expect(app.store.settings['settings.redDb'], 80);
  });

  e2eTest('impossible stored values fall back to the defaults', (app) async {
    app.store.putSettings({
      'yellowDb': 90,
      'redDb': 70,
      'alarmDelaySeconds': 1,
      'calibrationCorrectionDb': 99,
      'vibrationEnabled': false,
    });
    await app.start();
    await app.openSettings();
    app
      ..sees('60 dB')
      ..sees('80 dB')
      ..sees('10 Sekunden')
      ..sees('0 dB');

    // The one valid value is kept.
    await app.tap('Abbrechen');
    await app.settle();
    await app.startMeasuring();
    await app.roomSeconds(redDb, 10.1);
    expect(app.host.alarms, ['alarm sound']);
  });
}
