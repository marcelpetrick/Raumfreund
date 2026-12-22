// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'harness/e2e_app.dart';

/// A complete session leaves nothing behind but what docs/privacy.md names.
void main() {
  e2eTest('a full session stores only the documented keys and fields', (
    app,
  ) async {
    app.store.putWallet(balance: 14);
    await _fullSession(app);

    expect(app.store.writtenKeys, {
      'settings.snapshot',
      'settings.language',
      'shop.snapshot',
    });
    expect(app.store.settings.keys, {
      'settings.schemaVersion',
      'settings.yellowDb',
      'settings.redDb',
      'settings.calibrationCorrectionDb',
      'settings.alarmSoundEnabled',
      'settings.vibrationEnabled',
      'settings.alarmDelaySeconds',
      'settings.quickStarModeEnabled',
    });
    expect(app.store.wallet.keys, {
      'schemaVersion',
      'balance',
      'totalEarned',
      'selectedPet',
      'owned',
      'equipped',
      'ownedSeasonal',
      'equippedSeasonal',
      'seasonYear',
      'priorPet',
    });
  });

  e2eTest('no level reaches the storage', (app) async {
    await _fullSession(app);

    final stored = jsonEncode(app.store.values);
    // 51.37 and 87.41 dB, as estimated and as delivered by the microphone.
    for (final trace in ['51', '38.6', '87', '2.5', 'dbfs', 'history']) {
      expect(stored, isNot(contains(trace)), reason: trace);
    }
  });

  e2eTest('the history of a measurement ends with the process', (app) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 3);
    await app.stopMeasuring();
    final history = app.texts.timelineTitle;
    expect(app.spokenValue(history), contains('höchster 50 dB'));

    await app.restart();
    expect(app.spokenValue(history), 'Noch keine Messwerte');
    expect(app.store.writtenKeys, isEmpty);
  });
}

/// Settings, language, a star, an alarm and a visit to the winter shop.
Future<void> _fullSession(E2eApp app) async {
  await app.start(date: DateTime(2026, 12, 10));
  await app.openSettings();
  await app.tap('Schneller Stern-Testmodus');
  await app.tap('English');
  app.readIn('en');
  await app.tap(app.texts.settingsSave);
  await app.settle();

  await app.startMeasuring();
  await app.roomSeconds(51.37, 5.2);
  await app.roomSeconds(87.41, 10.2);
  expect(app.host.alarms, hasLength(1));
  await app.stopMeasuring();

  await app.openShop();
  await app.tap(app.texts.shopPetRudi);
  await app.back();
  await app.leave();
  await app.comeBack();
  expect(app.store.wallet['selectedPet'], 'reindeer');
}
