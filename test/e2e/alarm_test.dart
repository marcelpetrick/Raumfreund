// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';

import 'harness/e2e_app.dart';

const _playing = 'Alarm läuft – kurze Messpause';
const _hidden = 'Zu laut – Mia hat sich versteckt';
const _happy = 'Mia ist fröhlich und schnurrt';

/// The alarm: when it fires, what it plays and what the room sees.
void main() {
  _timingTests();
  _outputTests();
  _noVibratorTests();
  _companionTests();
}

Future<void> _measure(E2eApp app) async {
  await app.start();
  await app.startMeasuring();
  await app.roomSeconds(quietDb, 3);
}

/// Loud until just after the alarm has fired (10 s after the first reading).
Future<void> _untilAlarm(E2eApp app) => app.roomSeconds(redDb, 10.1);

void _timingTests() {
  e2eTest('the countdown runs on when yellow turns into red', (app) async {
    await _measure(app);
    // The phase begins with its first loud reading, 0.1 s after the quiet.
    // A short dip does not count as quiet.
    await app.roomSeconds(yellowDb, 3);
    await app.roomSeconds(quietDb, 0.2);
    await app.roomSeconds(yellowDb, 0.9);
    app
      ..sees('Alarm in 6 s')
      ..hears('Alarm in 6 Sekunden');

    await app.roomSeconds(redDb, 2);
    app
      ..sees('Oh weh, das ist zu laut!')
      ..sees('Alarm in 4 s');

    await app.roomSeconds(redDb, 3.9);
    expect(app.host.alarms, isEmpty);
    await app.roomSeconds(redDb, 0.1);
    expect(app.host.alarms, ['alarm sound+vibration']);
    app.sees(_playing);
  });

  e2eTest('a quiet break ends the countdown and a new one starts full', (
    app,
  ) async {
    await _measure(app);
    await app.roomSeconds(yellowDb, 6);
    await app.roomSeconds(quietDb, 3);
    app.sees('Alles im grünen Bereich!');
    expect(find.textContaining('Alarm in'), findsNothing);

    await app.roomSeconds(yellowDb, 5.1);
    app.sees('Alarm in 5 s');
    await app.roomSeconds(yellowDb, 4.9);
    expect(app.host.alarms, isEmpty);
    await app.roomSeconds(yellowDb, 0.1);
    expect(app.host.alarms, hasLength(1));
  });

  e2eTest('the alarm repeats after the full delay while it stays loud', (
    app,
  ) async {
    await _measure(app);
    await _untilAlarm(app);
    expect(app.host.alarms, hasLength(1));

    await app.room(redDb, NativeHost.alarmLength);
    app.seesNot(_playing);
    await app.roomSeconds(redDb, 9.8);
    expect(app.host.alarms, hasLength(1));
    await app.roomSeconds(redDb, 0.5);
    expect(app.host.alarms, hasLength(2));
  });
}

void _outputTests() {
  e2eTest('without sound the alarm only vibrates', (app) async {
    app.store.putSettings({'alarmSoundEnabled': false});
    await _measure(app);
    await _untilAlarm(app);
    expect(app.host.alarms, ['alarm vibration']);
    app.sees(_playing);
  });

  e2eTest('without vibration the alarm only sounds', (app) async {
    app.store.putSettings({'vibrationEnabled': false});
    await _measure(app);
    await _untilAlarm(app);
    expect(app.host.alarms, ['alarm sound']);
    app.sees(_playing);
  });

  e2eTest('with both switched off the alarm is only shown', (app) async {
    app.store.putSettings({
      'alarmSoundEnabled': false,
      'vibrationEnabled': false,
    });
    await _measure(app);
    await _untilAlarm(app);
    app
      ..sees('Alarm ausgelöst')
      ..hears(_hidden)
      ..seesMeasuring();
    expect(app.host.alarms, isEmpty);

    // Nothing is played, so the measurement makes no break.
    await app.roomSeconds(85, 5);
    app.sees('85 dB');
  });

  e2eTest('the own alarm sound is neither shown nor counted as noise', (
    app,
  ) async {
    await _measure(app);
    await app.roomSeconds(82, 10.1);
    await app.roomSeconds(90, 1.2);
    app
      ..sees(_playing)
      ..sees('82 dB');

    await app.roomSeconds(quietDb, 0.3);
    await app.roomSeconds(quietDb, 15);
    app
      ..sees('Alles im grünen Bereich!')
      ..seesNot(_playing);
    expect(app.host.alarms, hasLength(1));
  });
}

/// Sound off, vibration on, but the device cannot vibrate. A delay of three
/// seconds leaves time for several more alarms, which must not come.
void _noVibratorTests() {
  Future<void> alarmWithoutVibrator(E2eApp app, double db) async {
    app.store.putSettings({'alarmSoundEnabled': false, 'alarmDelaySeconds': 3});
    app.host.hasVibrator = false;
    await _measure(app);
    await app.roomSeconds(db, 3.1);
    for (var i = 0; i < 4; i++) {
      app
        ..sees('Alarm ausgelöst')
        ..seesNot(_playing)
        ..seesNot(app.texts.alarmOutputFailed)
        ..sees('${db.round()} dB')
        ..seesMeasuring();
      expect(find.textContaining('Alarm in'), findsNothing);
      await app.roomSeconds(db, 2.5);
    }
    app.sees('Alarm ausgelöst');
    expect(app.host.alarms, ['alarm vibration']);
  }

  e2eTest('without a vibrator the alarm stays shown in a yellow room', (
    app,
  ) async {
    await alarmWithoutVibrator(app, yellowDb);
    app.hears('Mia ist unruhig, es wird ihr zu laut');
  });

  e2eTest('without a vibrator the alarm stays shown in a red room', (
    app,
  ) async {
    await alarmWithoutVibrator(app, redDb);
    app.hears(_hidden);

    // Quiet ends the phase; new noise raises a new alarm.
    await app.roomSeconds(quietDb, 6);
    app
      ..seesNot('Alarm ausgelöst')
      ..hears(_happy);
    await app.roomSeconds(redDb, 3.1);
    app.sees('Alarm ausgelöst');
    expect(app.host.alarms, hasLength(2));
  });

  e2eTest('without a vibrator the alarm sound still plays', (app) async {
    app.host.hasVibrator = false;
    await _measure(app);
    await _untilAlarm(app);
    app.sees(_playing);
    await app.room(redDb, NativeHost.alarmLength);
    app
      ..seesNot(_playing)
      ..seesNot(app.texts.alarmOutputFailed);
  });
}

void _companionTests() {
  e2eTest('Mia hides at the alarm and returns when it is really quiet', (
    app,
  ) async {
    await _measure(app);
    await app.roomSeconds(redDb, 9);
    app.hears('Mia hat Angst – es ist viel zu laut');
    await app.roomSeconds(redDb, 1.1);
    app.hears(_hidden);
    await app.roomSeconds(redDb, 1.5);
    app.sees(_hidden);

    // Quiet for a moment, or only a little quieter, is not enough.
    await app.roomSeconds(quietDb, 0.5);
    app.hears(_hidden);
    await app.roomSeconds(yellowDb, 4);
    app.hears(_hidden);

    await app.roomSeconds(quietDb, 6);
    app
      ..hears(_happy)
      ..seesNot(_hidden);
  });

  e2eTest('yellow alone triggers the alarm too, but Mia stays', (app) async {
    await _measure(app);
    await app.roomSeconds(yellowDb, 10);
    expect(app.host.alarms, isEmpty);
    await app.roomSeconds(yellowDb, 0.1);
    expect(app.host.alarms, hasLength(1));
    app.hears('Mia ist unruhig, es wird ihr zu laut');
  });

  e2eTest('stopping after the alarm brings Mia back at once', (app) async {
    await _measure(app);
    await _untilAlarm(app);
    app.hears(_hidden);
    await app.stopMeasuring();
    app
      ..seesStopped()
      ..seesNot(_playing)
      ..hears('Mia sitzt gemütlich da und wartet');
  });
}
