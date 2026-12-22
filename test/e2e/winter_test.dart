// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';

import 'harness/e2e_app.dart';

final _lastNovember = DateTime(2026, 11, 30, 23, 59);
final _firstDecember = DateTime(2026, 12);
final _lastDecember = DateTime(2026, 12, 31, 23, 59);
final _january = DateTime(2027);
final _nextDecember = DateTime(2027, 12, 6);

const _rudi = 'Rudi, das Rentier';
const _miaIdle = 'Mia sitzt gemütlich da und wartet';

/// The winter edition comes with December and leaves with it.
void main() {
  _shopTests();
  _januaryTest();
}

void _shopTests() {
  e2eTest('the winter edition opens on 1 December, not a day earlier', (
    app,
  ) async {
    await app.start(date: _lastNovember);
    await app.openShop();
    app
      ..seesNot('Winterzauber')
      ..seesNot(_rudi)
      ..seesNot('Schneefall');

    await app.restart(date: _firstDecember);
    await app.openShop();
    app
      ..sees('Winterzauber')
      ..sees(_rudi)
      ..sees('Schneefall');
  });

  e2eTest('the shop offers only what the selected companion can use', (
    app,
  ) async {
    app.store.putWallet(balance: 0, totalEarned: 10);
    await app.start(date: _firstDecember);
    await app.openShop();
    app
      ..sees('Weihnachtliches Wollknäuel')
      ..sees('Schleife')
      ..seesNot('Festlicher Knochen')
      ..seesNot('Weihnachtspulli');

    await app.tap(_rudi);
    app
      ..sees('Weihnachtspulli')
      ..seesNot('Weihnachtliches Wollknäuel')
      ..seesNot('Schleife');

    await app.tap('Flocke, der Husky');
    app
      ..sees('Festlicher Knochen')
      ..sees('Schleife')
      ..seesNot('Weihnachtspulli');
    // Decorations belong to everyone.
    app.sees('Schneefall');
  });

  e2eTest('the tree comes before everything that belongs on it', (app) async {
    app.store.putWallet(balance: 50);
    await app.start(date: _firstDecember);
    await app.openShop();
    app.seesItemAction('Baumkerzen', 'Kaufe zuerst den Weihnachtsbaum');
    await app.tapItem('Baumkerzen');
    app.sees('Du hast 50 Sterne');

    await app.buy('Weihnachtsbaum');
    await app.buy('Baumkerzen');
    app
      ..sees('Du hast 4 Sterne')
      ..seesItemAction('Baumkerzen', 'Stelle zuerst den Weihnachtsbaum auf');
    await app.tapItem('Weihnachtsbaum');
    await app.tapItem('Baumkerzen');
    await app.back();
    app.hears('Winterszene mit: Weihnachtsbaum, Baumkerzen');
  });
}

void _januaryTest() {
  e2eTest('Rudi and the winter things leave in January and are kept', (
    app,
  ) async {
    app.store.putWallet(balance: 20);
    await app.start(date: _firstDecember);
    await app.openShop();
    await app.tap(_rudi);
    await app.buy('Weihnachtspulli');
    await app.tapItem('Weihnachtspulli');
    await app.buy('Kerzen');
    await app.tapItem('Kerzen');
    await app.back();
    const dressed =
        'Rudi steht gemütlich da und wartet. Bei Rudi: Weihnachtspulli';
    app
      ..hears(dressed)
      ..hears('Winterszene mit: Kerzen');

    await app.restart(date: _lastDecember);
    app
      ..hears(dressed)
      ..hears('Winterszene mit: Kerzen');

    await app.restart(date: _january);
    app
      ..hears(_miaIdle)
      ..sees('7 Sterne im Sternenladen');
    expect(find.bySemanticsLabel(RegExp('Winterszene')), findsNothing);
    await app.openShop();
    app
      ..seesNot('Winterzauber')
      ..seesNot(_rudi);

    await app.restart(date: _nextDecember);
    app.hears(_miaIdle);
    await app.openShop();
    app.seesItemAction('Kerzen', 'Aufstellen');
    await app.tapItem('Kerzen');
    app.sees('Du hast 7 Sterne');
    await app.tap(_rudi);
    app.seesItemAction('Weihnachtspulli', 'Für Rudi');
    await app.back();
    app.hears('Winterszene mit: Kerzen');
  });
}
