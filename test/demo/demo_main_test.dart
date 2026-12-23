// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/app/raumfreund_app.dart';
import 'package:raumfreund/features/shop/domain/season.dart';

import '../../tool/demo/demo_main.dart' as demo;

void main() {
  testWidgets('the demo never shows the winter shop, even in December', (
    tester,
  ) async {
    demo.main();
    await tester.pump();

    final clock = tester
        .widget<RaumfreundApp>(find.byType(RaumfreundApp))
        .clock;
    expect(clock, isNotNull, reason: 'the date must not come from the device');
    expect(SeasonSnapshot.fromDate(clock!()).isWinter, isFalse);
  });
}
