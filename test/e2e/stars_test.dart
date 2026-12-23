// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness/e2e_app.dart';

const _reset = 'Sterne zurücksetzen';

/// Earning stars, levels and what they buy, including after a restart.
void main() {
  _earnTests();
  _shopTests();
  _companionTests();
  _resetTests();
}

/// Earns one star; needs the five-second test mode.
Future<void> _earnQuickStar(E2eApp app) async {
  await app.startMeasuring();
  await app.roomSeconds(quietDb, 5.1);
}

void _useQuickStars(E2eApp app) =>
    app.store.putSettings({'quickStarModeEnabled': true});

void _earnTests() {
  e2eTest('a full quiet minute earns one stored star, not a moment less', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 60);
    app.sees('Noch kein Stern in dieser Messung · 0 im Sternenladen');
    expect(app.store.values, isEmpty);

    await app.roomSeconds(quietDb, 0.1);
    app.sees('Neuer Stern!');
    expect(app.store.wallet['balance'], 1);

    await app.roomSeconds(quietDb, 5);
    app.sees('1 Stern in dieser Messung · 1 im Sternenladen');
    await app.restart();
    app.sees('1 Stern im Sternenladen');
  });

  e2eTest('a star is celebrated even if its reading was never drawn', (
    app,
  ) async {
    _useQuickStars(app);
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 5);
    app.sees('Noch kein Stern in dieser Messung · 0 im Sternenladen');
    await app.undrawnSeconds(quietDb, 1);
    await app.tester.pump();
    app.sees('Neuer Stern!');
    expect(app.store.wallet['balance'], 1);
  });

  e2eTest('an old star is not celebrated again after a pause', (app) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 65);
    app.sees('1 Stern in dieser Messung · 1 im Sternenladen');
    await app.leave();
    await app.comeBack();
    await app.roomSeconds(quietDb, 1);
    app
      ..seesMeasuring()
      ..sees('1 Stern in dieser Messung · 1 im Sternenladen')
      ..seesNot('Neuer Stern!');
  });

  e2eTest('noise restarts the wait for the next star', (app) async {
    _useQuickStars(app);
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 4);
    await app.roomSeconds(yellowDb, 1);
    // Three seconds pass until the light is green again.
    await app.roomSeconds(quietDb, 7);
    app.sees('Noch kein Stern in dieser Messung · 0 im Sternenladen');
    await app.roomSeconds(quietDb, 1.5);
    app.sees('Neuer Stern!');
    expect(app.store.wallet['balance'], 1);
  });

  e2eTest('the fifth star celebrates the next level', (app) async {
    _useQuickStars(app);
    app.store.putWallet(balance: 4);
    await app.start();
    await _earnQuickStar(app);
    app.sees('Mia erreicht Level 2!');

    await app.openShop();
    app
      ..sees('Du hast 5 Sterne')
      ..sees('Mias Level: 2');
  });
}

void _shopTests() {
  e2eTest('a bought bow is worn, survives a restart and comes off', (
    app,
  ) async {
    app.store.putWallet(balance: 4);
    await app.start();
    await app.openShop();
    await app.tapItem('Schleife');
    app.sees('Schleife für 3 Sterne kaufen?');
    await app.tap('Kaufen', within: find.byType(AlertDialog));
    await app.settle();
    app
      ..sees('Du hast 1 Stern')
      ..seesItemAction('Schleife', 'Geben');
    expect(app.store.wallet['owned'], ['bow']);

    await app.tapItem('Schleife');
    await app.restart();
    app
      ..hears('Mia sitzt gemütlich da und wartet. Bei Mia: Schleife')
      ..sees('1 Stern im Sternenladen');

    await app.openShop();
    app.seesItemAction('Schleife', 'Wegnehmen');
    await app.tapItem('Schleife');
    await app.back();
    app.hears('Mia sitzt gemütlich da und wartet');
    expect(app.store.wallet['owned'], ['bow']);
    expect(app.store.wallet['equipped'], isEmpty);
  });

  e2eTest('saying no to the question spends nothing', (app) async {
    app.store.putWallet(balance: 4);
    await app.start();
    await app.openShop();
    await app.tapItem('Schleife');
    await app.tap('Abbrechen');
    await app.settle();
    app
      ..sees('Du hast 4 Sterne')
      ..seesItemAction('Schleife', 'Kaufen');
    expect(app.store.writtenKeys, isEmpty);
  });

  e2eTest('without enough stars the shop names what is missing', (app) async {
    app.store.putWallet(balance: 2);
    await app.start();
    await app.openShop();
    app
      ..seesItemAction('Schleife', 'Noch 1 Stern')
      ..seesItemAction('Schal', 'Noch 3 Sterne');

    await app.tapItem('Schleife');
    expect(find.byType(AlertDialog), findsNothing);
    app.sees('Du hast 2 Sterne');
    expect(app.store.writtenKeys, isEmpty);
  });
}

void _companionTests() {
  e2eTest('the tenth star unlocks Flocke, who stays after a restart', (
    app,
  ) async {
    _useQuickStars(app);
    app.store.putWallet(balance: 1, totalEarned: 9);
    await app.start();
    await app.openShop();
    app.sees('Flocke wird ab Level 3 freigeschaltet.');
    await app.tap('Flocke, der Husky');
    expect(app.store.writtenKeys, isEmpty);
    await app.back();
    app.hears('Mia sitzt gemütlich da und wartet');

    await _earnQuickStar(app);
    app.sees('Mia erreicht Level 3!');
    await app.openShop();
    app.seesNot('Flocke wird ab Level 3 freigeschaltet.');
    await app.tap('Flocke, der Husky');
    expect(app.store.wallet['selectedPet'], 'flocke');
    // Choosing a companion costs nothing.
    app.sees('Du hast 2 Sterne');

    await app.restart();
    app.hears('Flocke sitzt gemütlich da und wartet');
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 1);
    app.hears('Flocke ist fröhlich und wedelt');
  });
}

void _resetTests() {
  e2eTest('the teacher resets stars, items, level and companion', (app) async {
    app.store.putWallet(
      balance: 7,
      totalEarned: 20,
      more: {
        'selectedPet': 'flocke',
        'owned': ['bow'],
        'equipped': ['bow'],
      },
    );
    await app.start();
    app.hears('Flocke sitzt gemütlich da und wartet. Bei Flocke: Schleife');

    await app.openSettings();
    await app.tap(_reset);
    await app.tap('Abbrechen', within: find.byType(AlertDialog));
    await app.settle();
    expect(app.store.wallet['balance'], 7);

    await app.tap(_reset);
    await app.tap('Löschen');
    await app.settle();
    app.sees(app.texts.settingsResetDone);

    await app.restart();
    app
      ..sees('Noch keine Sterne im Sternenladen')
      ..hears('Mia sitzt gemütlich da und wartet');
    await app.openShop();
    app
      ..sees('Mias Level: 1')
      ..seesItemAction('Schleife', 'Noch 3 Sterne');
  });

  e2eTest('stars from before 0.12.8 start afresh once, settings stay', (
    app,
  ) async {
    app.store
      ..putSettings({'quickStarModeEnabled': true, 'yellowDb': 55})
      ..putWallet(
        balance: 12,
        totalEarned: 30,
        schemaVersion: 4,
        more: {
          'selectedPet': 'flocke',
          'owned': ['bow'],
          'equipped': ['bow'],
        },
      );
    await app.start();
    app
      ..sees('Noch keine Sterne im Sternenladen')
      ..hears('Mia sitzt gemütlich da und wartet');
    await app.openSettings();
    app.sees('55 dB');
    await app.back();

    await _earnQuickStar(app);
    expect(app.store.wallet['schemaVersion'], 5);
    await app.restart();
    app.sees('1 Stern im Sternenladen');
  });
}
