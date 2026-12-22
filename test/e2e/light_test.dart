// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';

import 'harness/e2e_app.dart';

const _green = 'Alles im grünen Bereich!';
const _yellow = 'Bitte etwas leiser';
const _red = 'Oh weh, das ist zu laut!';

/// The traffic light follows the room, but not every single sound.
void main() {
  e2eTest('the light climbs from green over yellow to red', (app) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 3);
    app.sees(_green);

    await app.roomSeconds(yellowDb, 0.3);
    app.sees(_green);
    await app.roomSeconds(yellowDb, 0.7);
    app
      ..sees(_yellow)
      ..hears('Mia ist unruhig, es wird ihr zu laut');

    await app.roomSeconds(redDb, 0.3);
    app.sees(_yellow);
    await app.roomSeconds(redDb, 0.7);
    app
      ..sees(_red)
      ..hears('Mia hat Angst – es ist viel zu laut');
    expect(app.host.alarms, isEmpty);
  });

  e2eTest('the light cools down slowly from red over yellow to green', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(redDb, 3);
    app.sees(_red);

    await app.roomSeconds(yellowDb, 2);
    app.sees(_red);
    await app.roomSeconds(yellowDb, 1);
    app.sees(_yellow);

    await app.roomSeconds(quietDb, 2);
    app.sees(_yellow);
    await app.roomSeconds(quietDb, 1);
    app
      ..sees(_green)
      ..hears('Mia ist fröhlich und schnurrt');
    expect(app.host.alarms, isEmpty);
  });

  e2eTest('single claps neither change the light nor start a countdown', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 3);

    for (var clap = 0; clap < 8; clap++) {
      await app.roomSeconds(redDb, 0.2);
      app.sees(_green);
      await app.roomSeconds(quietDb, 1.8);
      app.sees(_green);
    }
    expect(find.textContaining('Alarm'), findsNothing);
    expect(app.host.alarms, isEmpty);
  });

  e2eTest('a level hovering around a limit does not make the light flicker', (
    app,
  ) async {
    await app.start();
    await app.startMeasuring();
    await app.roomSeconds(quietDb, 3);

    var changes = 0;
    var wasGreen = true;
    for (var i = 0; i < 40; i++) {
      await app.roomSeconds(i.isEven ? 61 : 59, 0.1);
      final isGreen = find.text(_green).evaluate().isNotEmpty;
      if (isGreen != wasGreen) changes++;
      wasGreen = isGreen;
    }
    app.sees(_yellow);
    expect(changes, 1);
  });
}
