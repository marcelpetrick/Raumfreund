// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/monitor/domain/zone.dart';
import 'package:raumfreund/features/monitor/presentation/husky/husky_character.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_character.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_page.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_status_panel.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_view_data.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';

import '../../../shared/widgets/test_app.dart';

/// Flocke-specific texts of the monitor page and its status panel.
void main() {
  testWidgets('Flocke describes her unease in the yellow zone', (tester) async {
    await pumpTestApp(
      tester,
      MonitorPage(
        data: _data(zone: Zone.yellow),
        onToggleMeasurement: () {},
        onRetry: () {},
        onOpenAndroidSettings: () {},
        onOpenSettings: () async {},
        onOpenAbout: () async {},
        onOpenShop: () async {},
      ),
      scaffold: false,
      disableAnimations: true,
    );

    expect(
      tester.widget<HuskyCharacter>(find.byType(HuskyCharacter)).mood,
      KittyMood.uneasy,
    );
    expect(find.bySemanticsLabel(l10nDe.flockeUneasy), findsOneWidget);
  });

  testWidgets('a level up with Flocke names her', (tester) async {
    await _pumpPanel(tester, _data(kittyLevel: 3));
    await _pumpPanel(tester, _data(kittyLevel: 4, levelUpSequence: 1));

    expect(find.text(l10nDe.flockeLevelUpMessage(4)), findsOneWidget);
    expect(find.text(l10nDe.levelUpMessage(4)), findsNothing);
  });
}

MonitorViewData _data({
  Zone zone = Zone.green,
  int? kittyLevel,
  int levelUpSequence = 0,
}) => MonitorViewData(
  phase: MonitorPhase.measuring,
  pet: PetKind.flocke,
  thresholds: Thresholds.defaults,
  levelDb: 64.4,
  zone: zone,
  stars: 2,
  starProgress: .5,
  kittyLevel: kittyLevel,
  levelUpSequence: levelUpSequence,
);

Future<void> _pumpPanel(WidgetTester tester, MonitorViewData data) async {
  await tester.pumpWidget(
    testApp(
      MonitorStatusPanel(
        data: data,
        onToggleMeasurement: () {},
        onRetry: () {},
        onOpenAndroidSettings: () {},
      ),
      disableAnimations: true,
    ),
  );
  await tester.pump();
}
