// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness/e2e_app.dart';

const _languages = {
  'de': 'Deutsch',
  'en': 'English',
  'hr': 'Hrvatski',
  'zh': '中文（简体）',
};

const _screens = {'a small phone': Size(320, 568), 'a tablet': Size(1280, 800)};

/// The app in all four languages, from the choice to a complete run.
void main() {
  e2eTest('every language switches the whole app at once and is stored', (
    app,
  ) async {
    await app.start();
    for (final code in ['en', 'hr', 'zh', 'de']) {
      await app.openSettings();
      await app.tap(_languages[code]!);
      app
        ..readIn(code)
        ..sees(app.texts.settingsLanguageHeading)
        ..sees(app.texts.settingsSave);
      expect(app.store.values, {'settings.language': code});

      await app.back();
      app
        ..sees(app.texts.statusIdle)
        ..seesStopped();
    }
  });

  e2eTest('the chosen language is used from the first frame after a restart', (
    app,
  ) async {
    await app.start();
    await app.openSettings();
    await app.tap('Hrvatski');
    await app.restart();
    expect(app.firstFrame, isNot(contains('Messung starten')));
    app.readIn('hr');
    expect(app.firstFrame, contains(app.texts.measureStart));
    app
      ..seesStopped()
      ..hears(app.texts.kittyIdle);
  });

  e2eTest('switching the language keeps unsaved changes', (app) async {
    await app.start();
    await app.openSettings();
    await app.tapButton('Gelb ab: 1 dB mehr');
    await app.tap('English');
    app
      ..readIn('en')
      ..sees('61 dB');
    expect(app.store.values.keys, ['settings.language']);

    await app.tap(app.texts.settingsSave);
    await app.settle();
    expect(app.store.settings['settings.yellowDb'], 61);
  });

  // Any overflow or other layout error fails these tests by itself.
  for (final code in _languages.keys) {
    for (final MapEntry(key: device, value: size) in _screens.entries) {
      e2eTest('a complete run in $code fits $device with large text', (
        app,
      ) async {
        app
          ..setScreen(size, textScale: 2)
          ..readIn(code);
        app.store
          ..values['settings.language'] = code
          ..putSettings({'alarmDelaySeconds': 3});
        await app.start(date: DateTime(2026, 12, 5));
        await _completeRun(app);
        await _visitPages(app);
      });
    }
  }
}

/// Start, all three zones, alarm, calm again and stop.
Future<void> _completeRun(E2eApp app) async {
  final texts = app.texts;
  await app.startMeasuring();
  await app.roomSeconds(quietDb, 2);
  app
    ..sees(texts.statusGreen)
    ..hears(texts.kittyHappy);
  await app.roomSeconds(yellowDb, 1.5);
  app
    ..sees(texts.statusYellow)
    ..sees(texts.alarmCountdown(2));
  await app.roomSeconds(redDb, 1.6);
  app
    ..sees(texts.statusRed)
    ..sees(texts.alarmPlaying);
  expect(app.host.alarms, ['alarm sound+vibration']);

  await app.roomSeconds(redDb, 1.5);
  app.sees(texts.kittyAwaySign);
  await app.roomSeconds(quietDb, 7);
  app
    ..sees(texts.statusGreen)
    ..seesNot(texts.kittyAwaySign);
  await app.stopMeasuring();
  app.seesStopped();
}

Future<void> _visitPages(E2eApp app) async {
  final texts = app.texts;
  await app.openSettings();
  app.sees(texts.settingsThresholdsHeading);
  await app.back();
  await app.openShop();
  app.sees(texts.winterShopTitle);
  await app.back();
  await app.openAbout();
  app.sees(texts.aboutTagline);
  await app.back();
  app.seesStopped();
}
