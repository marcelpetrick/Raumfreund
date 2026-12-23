// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness/e2e_app.dart';

const _retry = 'Erneut versuchen';

/// What can go wrong on a device, how the app explains it and that it works
/// again afterwards.
void main() {
  _startErrorTests();
  _recordingErrorTests();
  _readingTests();
  _writeTests();
  _corruptStoreTests();
  _unreadableStoreTests();
  _aboutTests();
}

void _startErrorTests() {
  const titles = {
    'permissionMissing': 'Mikrofon nicht erlaubt',
    'microphoneBusy': 'Mikrofon belegt',
    'unavailable': 'Kein Mikrofon verfügbar',
    'invalidArguments': 'Kein Mikrofon verfügbar',
  };
  for (final MapEntry(key: code, value: title) in titles.entries) {
    e2eTest('starting fails with $code, retrying works', (app) async {
      app.host.startError = code;
      await app.start();
      await app.startMeasuring();
      app.sees(title);
      expect(app.host.calls.sublist(app.host.calls.length - 3), [
        'cancel',
        'stopLevels',
        'screenOn false',
      ]);

      app.host.startError = null;
      await app.tap(_retry);
      app
        ..seesNot(title)
        ..seesMeasuring();
    });
  }
}

void _recordingErrorTests() {
  const titles = {
    'microphoneBusy': 'Mikrofon belegt',
    'recordingAborted': 'Messung abgebrochen',
    'unavailable': 'Kein Mikrofon verfügbar',
  };
  for (final MapEntry(key: code, value: title) in titles.entries) {
    e2eTest('a measurement ends with $code, retrying works', (app) async {
      await app.start();
      await app.startMeasuring();
      await app.roomSeconds(quietDb, 1);
      app.host.failRecording(code);
      await app.finishWork();
      app
        ..sees(title)
        ..seesNot('Alles im grünen Bereich!');
      expect(app.host.screenOn, isFalse);

      await app.tap(_retry);
      await app.roomSeconds(quietDb, 1);
      app
        ..seesMeasuring()
        ..sees('Alles im grünen Bereich!');
    });
  }

  e2eTest('an error of the event stream ends the measurement', (app) async {
    await app.start();
    await app.startMeasuring();
    app.host.breakStream();
    await app.finishWork();
    expect(app.tester.takeException(), isA<PlatformException>());
    app.sees('Kein Mikrofon verfügbar');
    expect(app.host.recordingSession, isNull);

    await app.tap(_retry);
    await app.roomSeconds(quietDb, 1);
    app.sees('Alles im grünen Bereich!');
  });

  e2eTest('a closed event stream ends the measurement', (app) async {
    await app.start();
    await app.startMeasuring();
    app.host.endStream();
    await app.finishWork();
    app.sees('Messung abgebrochen');
    expect(app.host.recordingSession, isNull);
    expect(app.host.screenOn, isFalse);
  });
}

void _readingTests() {
  e2eTest('a recorder without readings is reported after five seconds', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring(); // 0.4 s pass
    await app.silence(const Duration(milliseconds: 4500));
    app.sees('Messung startet …');
    await app.silence(const Duration(milliseconds: 200));
    app.sees('Keine Messwerte');
    expect(app.host.recordingSession, isNull);

    await app.tap(_retry);
    await app.roomSeconds(quietDb, 1);
    app.sees('Alles im grünen Bereich!');
    await app.silence(const Duration(milliseconds: 2900));
    app.seesMeasuring();
    await app.silence(const Duration(milliseconds: 200));
    app.sees('Keine Messwerte');
  });

  e2eTest('the digital silence of a muted microphone is not a quiet room', (
    app,
  ) async {
    app.store.putSettings({'quickStarModeEnabled': true});
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(-10, 4.5);
    app.sees('Messung startet …');
    await app.roomSeconds(-10, 1);
    app.sees('Keine Messwerte');
    expect(app.store.writtenKeys, isEmpty);
  });

  e2eTest('too few readings are pointed out and never trigger the alarm', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    for (var i = 0; i < 20; i++) {
      app.host.reading(0);
      await app.silence(const Duration(milliseconds: 900));
    }
    app
      ..sees(app.texts.signalThin)
      ..seesMeasuring();
    expect(app.host.alarms, isEmpty);
  });

  e2eTest('a failed alarm output is explained, the measurement goes on', (
    app,
  ) async {
    app.store.putSettings({'alarmDelaySeconds': 3});
    app.host.alarmFails = true;
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(redDb, 3.1);
    app
      ..sees(app.texts.alarmOutputFailed)
      ..seesMeasuring();
    await app.roomSeconds(redDb, 3.2);
    expect(app.host.alarms, hasLength(2));
  });
}

void _writeTests() {
  e2eTest('settings that cannot be stored stay on the page for a retry', (
    app,
  ) async {
    app.store.rejectedKeys.add('settings.snapshot');
    await app.start();
    await app.openSettings();
    await app.tapButton('Gelb ab: 1 dB mehr');
    await app.tap('Speichern');
    await app.settle();
    app
      ..sees(app.texts.settingsSaveError)
      ..sees('61 dB');
    expect(app.store.values, isEmpty);

    app.store.rejectedKeys.clear();
    await app.tap('Erneut speichern');
    await app.settle();
    app.seesStopped();
    expect(app.store.settings['settings.yellowDb'], 61);
  });

  e2eTest('a star that cannot be stored is stored after coming back', (
    app,
  ) async {
    app.store
      ..putSettings({'quickStarModeEnabled': true})
      ..rejectedKeys.add('shop.snapshot');
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 5.1);
    await app.openShop();
    app
      ..sees('Du hast 1 Stern')
      ..sees(app.texts.shopSaveFailed);
    expect(app.store.values.keys, ['settings.snapshot']);

    app.store.rejectedKeys.clear();
    await app.leave();
    await app.comeBack();
    app.seesNot(app.texts.shopSaveFailed);
    expect(app.store.wallet['balance'], 1);
  });

  e2eTest('a language that cannot be stored lasts until the restart', (
    app,
  ) async {
    app.store.rejectedKeys.add('settings.language');
    await app.start();
    await app.openSettings();
    await app.tap('English');
    app
      ..readIn('en')
      ..sees(app.texts.settingsLanguageSaveFailed);
    await app.restart();
    app
      ..readIn('de')
      ..seesStopped();
  });
}

void _corruptStoreTests() {
  e2eTest('a corrupt store starts with defaults and heals with a save', (
    app,
  ) async {
    app.store.values.addAll({
      'settings.snapshot': '{"settings.yellowDb": 4',
      'shop.snapshot': '[1, 2]',
      'settings.language': 'xx',
    });
    await app.start();
    app
      ..seesStopped()
      ..sees('Noch keine Sterne im Sternenladen')
      ..seesNot(app.texts.settingsLoadWarning);

    await app.openSettings();
    app
      ..sees('60 dB')
      ..sees('80 dB');
    await app.tapButton('Gelb ab: 1 dB mehr');
    await app.tap('Speichern');
    await app.settle();
    expect(app.store.settings['settings.yellowDb'], 61);
  });

  e2eTest('data of a newer app version is never overwritten', (app) async {
    app.store
      ..values['settings.snapshot'] = '{"settings.schemaVersion":99}'
      ..putWallet(balance: 40, schemaVersion: 99);
    final before = {...app.store.values};
    await app.start();
    app.sees(app.texts.settingsLoadWarning);

    await app.startMeasuring();
    await app.roomSeconds(quietDb, 60.1);
    await app.openShop();
    app.sees(app.texts.shopLoadFailed);
    await app.back();
    await app.openSettings();
    app
      ..sees(app.texts.settingsLoadError)
      ..seesNot('Speichern');
    expect(app.store.values, before);
  });
}

void _unreadableStoreTests() {
  e2eTest('stars of a newer app version survive a reset, which says so', (
    app,
  ) async {
    app.store.putWallet(balance: 40, schemaVersion: 99);
    final before = {...app.store.values};
    await app.start();
    await app.openSettings();
    await app.tap('Sterne zurücksetzen');
    await app.tap('Löschen');
    await app.settle();
    app
      ..sees(app.texts.settingsResetLoadFailed)
      ..seesNot(app.texts.settingsResetDone);
    expect(app.store.values, before);
  });

  e2eTest('stored data returns once the storage can be read again', (
    app,
  ) async {
    app.store
      ..putSettings({'yellowDb': 40})
      ..putWallet(balance: 6)
      ..unreadable = true;
    final before = {...app.store.values};
    await app.start();
    app.sees(app.texts.settingsLoadWarning);
    await app.openSettings();
    app.sees(app.texts.settingsLoadError);

    app.store.unreadable = false;
    await app.tap('Erneut laden');
    app.sees('40 dB');
    await app.back();
    await app.openShop();
    app.sees('Du hast 6 Sterne');
    expect(app.store.values, before);
  });
}

void _aboutTests() {
  e2eTest('About shows the build information of the package', (app) async {
    await app.start();
    await app.openAbout();
    app
      ..sees('9.8.7')
      ..sees('654 (Commit unknown)');
  });

  e2eTest('About and measuring work without build information', (app) async {
    app.host.appInfoFails = true;
    await app.start();
    await app.openAbout();
    app
      ..sees('–')
      ..sees('0 (Commit unknown)');
    await app.back();
    await app.startMeasuring();
    app.seesMeasuring();
  });
}
