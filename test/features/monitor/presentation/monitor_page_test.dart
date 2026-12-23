// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/core/clock.dart';
import 'package:raumfreund/features/monitor/domain/level_history_point.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/monitor/domain/zone.dart';
import 'package:raumfreund/features/monitor/presentation/husky/husky_character.dart';
import 'package:raumfreund/features/monitor/presentation/kitty/kitty_character.dart';
import 'package:raumfreund/features/monitor/presentation/level_gauge.dart';
import 'package:raumfreund/features/monitor/presentation/level_timeline.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_page.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_status_panel.dart';
import 'package:raumfreund/features/monitor/presentation/monitor_view_data.dart';
import 'package:raumfreund/features/monitor/presentation/reindeer/reindeer_character.dart';
import 'package:raumfreund/features/monitor/presentation/winter/winter_scene.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/pet_kind.dart';
import 'package:raumfreund/features/shop/domain/seasonal_item.dart';
import 'package:raumfreund/l10n/generated/app_localizations.dart';

import '../../../fakes/pumped_clock.dart';
import '../../../shared/widgets/test_app.dart';

Future<void> _pumpPage(
  WidgetTester tester,
  MonitorViewData data, {
  MonotonicClock? clock,
  bool disableAnimations = true,
}) async {
  await pumpTestApp(
    tester,
    MonitorPage(
      data: data,
      clock: clock,
      onToggleMeasurement: () {},
      onRetry: () {},
      onOpenAndroidSettings: () {},
      onOpenSettings: () async {},
      onOpenAbout: () async {},
      onOpenShop: () async {},
    ),
    scaffold: false,
    disableAnimations: disableAnimations,
  );
}

MonitorViewData _data({
  MonitorPhase phase = MonitorPhase.measuring,
  Zone? zone = Zone.green,
  MonitorErrorKind? error,
  bool alarmFired = false,
  bool alarmPlaying = false,
  bool alarmOutputFailed = false,
  int? countdown,
  Set<KittyAccessory> accessories = const {},
  bool waking = false,
  PetKind pet = PetKind.mia,
  Set<SeasonalItem> seasonal = const {},
  int stars = 2,
  int levelUps = 0,
}) => MonitorViewData(
  phase: phase,
  pet: pet,
  thresholds: Thresholds.defaults,
  levelDb: zone == null ? null : 64.4,
  zone: zone,
  history: const [
    LevelHistoryPoint(timestamp: Duration.zero, levelDb: 20),
    LevelHistoryPoint(timestamp: Duration(minutes: 15), levelDb: 70),
    LevelHistoryPoint(timestamp: Duration(minutes: 31), levelDb: 90),
  ],
  alarmSecondsRemaining: countdown,
  alarmFired: alarmFired,
  alarmPlaying: alarmPlaying,
  alarmOutputFailed: alarmOutputFailed,
  kittyWalkedAway: zone == Zone.red && alarmFired,
  kittyAccessories: accessories,
  seasonal: seasonal,
  stars: stars,
  kittyLevel: 1 + levelUps,
  levelUpSequence: levelUps,
  starProgress: .5,
  waking: waking,
  error: error,
);

void _winterTests() {
  testWidgets('Rudi and the winter scene follow the measurement', (
    tester,
  ) async {
    final items = SeasonalItem.values.toSet();
    await _pumpPage(tester, _data(pet: PetKind.reindeer, seasonal: items));
    ReindeerCharacter rudi() =>
        tester.widget<ReindeerCharacter>(find.byType(ReindeerCharacter));
    expect(rudi().mood, KittyMood.happy);
    expect(rudi().seasonal, items);
    expect(tester.widget<WinterSky>(find.byType(WinterSky)).items, items);
    expect(tester.widget<WinterStage>(find.byType(WinterStage)).items, items);

    await _pumpPage(
      tester,
      _data(pet: PetKind.reindeer, zone: Zone.red, alarmFired: true),
    );
    expect(rudi().walkedAway, isTrue);
    expect(find.text(l10nDe.rudiAwaySign), findsOneWidget);

    await _pumpPage(
      tester,
      _data(pet: PetKind.reindeer, phase: MonitorPhase.sleeping, zone: null),
    );
    expect(rudi().mood, KittyMood.sleeping);
    expect(find.text(l10nDe.rudiStatusSleeping), findsOneWidget);
    expect(find.text(l10nDe.rudiSleepingHint), findsOneWidget);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('$locale: the full scene fits small and large screens', (
      tester,
    ) async {
      for (final size in const [Size(320, 640), Size(1280, 800)]) {
        setScreenSize(tester, size);
        for (final pet in PetKind.values) {
          await tester.pumpWidget(
            testApp(
              MonitorPage(
                data: _data(pet: pet, seasonal: SeasonalItem.values.toSet()),
                onToggleMeasurement: () {},
                onOpenSettings: () async {},
                onOpenAbout: () async {},
                onOpenShop: () async {},
              ),
              scaffold: false,
              disableAnimations: true,
              textScale: 1.6,
              locale: locale,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$size $pet');
        }
      }
    });
  }
}

void _rotationTest() {
  testWidgets('rotating keeps the age of an ended measurement', (tester) async {
    final data = _data(phase: MonitorPhase.idle, zone: null);
    Duration? now() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<LevelTimelinePainter>()
        .single
        .now;
    setScreenSize(tester, const Size(400, 900));
    final clock = PumpedClock(tester, start: data.history.last.timestamp);
    await _pumpPage(tester, data, clock: clock);
    final start = now()!;
    await tester.pump(const Duration(minutes: 5));
    expect(now(), start + const Duration(minutes: 5));
    tester.view.physicalSize = const Size(900, 400);
    await tester.pump();
    expect(find.byType(LevelTimeline), findsOneWidget);
    expect(now(), start + const Duration(minutes: 5));
    await tester.pump(const Duration(minutes: 1));
    expect(now(), start + const Duration(minutes: 6));
  });
}

/// The panel moves to another column; its message and timer move along.
void _rotationMessageTests() {
  final messages = {
    l10nDe.starsJustEarned: _data(stars: 3),
    l10nDe.levelUpMessage(2): _data(stars: 3, levelUps: 1),
  };
  for (final MapEntry(key: message, value: earned) in messages.entries) {
    testWidgets('rotating keeps "$message" for its four seconds', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      void expectSpoken() => expect(
        tester.getSemantics(find.text(message)),
        isSemantics(label: message, isLiveRegion: true),
      );
      Future<void> rotate(Size size) async {
        tester.view.physicalSize = size;
        await tester.pump();
        expect(tester.takeException(), isNull);
      }

      setScreenSize(tester, const Size(400, 900));
      await _pumpPage(tester, _data(), disableAnimations: false);
      await _pumpPage(tester, earned, disableAnimations: false);
      expectSpoken();
      final spoken = tester.getSemantics(find.text(message)).id;
      await tester.pump(const Duration(seconds: 1));
      await rotate(const Size(900, 400));
      expect(find.text(message), findsOneWidget);
      expectSpoken();
      expect(tester.getSemantics(find.text(message)).id, spoken);
      await tester.pump(const Duration(seconds: 1));
      await rotate(const Size(400, 900));
      expectSpoken();
      await tester.pump(const Duration(milliseconds: 1900));
      expect(find.text(message), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(message), findsNothing);
      semantics.dispose();
    });
  }
}

void _noReadingsTest() {
  testWidgets('a recorder without readings explains itself and can retry', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      _data(
        phase: MonitorPhase.error,
        zone: null,
        error: MonitorErrorKind.noReadings,
      ),
    );
    expect(find.text(l10nDe.errorNoReadingsTitle), findsOneWidget);
    expect(find.text(l10nDe.errorNoReadingsBody), findsOneWidget);
    expect(find.text(l10nDe.errorRetry), findsOneWidget);
    expect(find.text(l10nDe.statusGreen), findsNothing);
  });
}

void _sleepTest() {
  testWidgets('Mia sleeps in the background and while waking up', (
    tester,
  ) async {
    KittyMood mood() =>
        tester.widget<KittyCharacter>(find.byType(KittyCharacter)).mood;
    var toggles = 0;
    await pumpTestApp(
      tester,
      MonitorPage(
        data: _data(phase: MonitorPhase.sleeping, zone: null),
        onToggleMeasurement: () => toggles++,
        onOpenSettings: () async {},
        onOpenAbout: () async {},
        onOpenShop: () async {},
      ),
      scaffold: false,
      disableAnimations: true,
    );
    expect(mood(), KittyMood.sleeping);
    expect(find.text(l10nDe.statusSleeping), findsOneWidget);
    expect(find.text(l10nDe.sleepingHint), findsOneWidget);
    expect(find.byIcon(Icons.bedtime_rounded), findsOneWidget);
    await tester.tap(find.text(l10nDe.measureStart));
    expect(toggles, 1);

    await _pumpPage(
      tester,
      _data(phase: MonitorPhase.starting, zone: null, waking: true),
    );
    expect(mood(), KittyMood.sleeping);
    expect(find.text(l10nDe.statusWaking), findsOneWidget);
    expect(find.text(l10nDe.sleepingHint), findsNothing);

    await _pumpPage(tester, _data(phase: MonitorPhase.starting, zone: null));
    expect(mood(), KittyMood.idle);
    expect(find.text(l10nDe.statusStarting), findsOneWidget);

    await _pumpPage(tester, _data(zone: null, waking: true));
    expect(mood(), KittyMood.idle);
    final kitty = tester.widget<KittyCharacter>(find.byType(KittyCharacter));
    expect(kitty.wakeUp, isTrue);
    await _pumpPage(tester, _data(phase: MonitorPhase.error, zone: null));
    expect(
      tester.widget<KittyCharacter>(find.byType(KittyCharacter)).wakeUp,
      isFalse,
    );
  });
}

void _flockeTest() {
  testWidgets('Flocke reflects a sleeping and already-away monitor', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      _data(pet: PetKind.flocke, phase: MonitorPhase.sleeping, zone: null),
    );
    expect(
      tester.widget<HuskyCharacter>(find.byType(HuskyCharacter)).mood,
      KittyMood.sleeping,
    );
    expect(find.text(l10nDe.flockeStatusSleeping), findsOneWidget);
    expect(find.text(l10nDe.flockeSleepingHint), findsOneWidget);
    await _pumpPage(
      tester,
      _data(pet: PetKind.flocke, zone: Zone.red, alarmFired: true),
    );
    expect(
      tester.widget<HuskyCharacter>(find.byType(HuskyCharacter)).walkedAway,
      isTrue,
    );
    expect(find.text(l10nDe.flockeAwaySign), findsOneWidget);
  });
}

void main() {
  _winterTests();
  _rotationTest();
  _rotationMessageTests();
  _flockeTest();
  _accessoryTest();
  _noReadingsTest();
  _sleepTest();
  _zoneMoodTest();
  _layoutTests();
  testWidgets('idle page exposes Settings, About and shop actions', (
    tester,
  ) async {
    var toggles = 0;
    var settings = 0;
    var about = 0;
    var shop = 0;
    await pumpTestApp(
      tester,
      MonitorPage(
        data: MonitorViewData.idle(),
        onToggleMeasurement: () => toggles++,
        onOpenSettings: () async => settings++,
        onOpenAbout: () async => about++,
        onOpenShop: () async => shop++,
      ),
      scaffold: false,
      disableAnimations: true,
    );
    expect(find.text(l10nDe.statusIdle), findsOneWidget);
    expect(find.text(l10nDe.gaugeNoValue), findsOneWidget);
    await tester.tap(find.text(l10nDe.measureStart));
    await tester.tap(find.byTooltip(l10nDe.actionSettings));
    await tester.tap(find.byTooltip(l10nDe.actionAbout));
    await tester.tap(find.byTooltip(l10nDe.actionShop));
    await tester.pump();
    expect((toggles, settings, about, shop), (1, 1, 1, 1));
  });

  testWidgets('renders measuring zones, timeline and alarm states', (
    tester,
  ) async {
    for (final zone in Zone.values) {
      await _pumpPage(tester, _data(zone: zone, countdown: 7));
      expect(find.text(l10nDe.alarmCountdown(7)), findsOneWidget);
      expect(find.text(l10nDe.measureStop), findsOneWidget);
    }
    await _pumpPage(tester, _data(zone: Zone.red, alarmFired: true));
    expect(find.text(l10nDe.alarmFired), findsOneWidget);
    await _pumpPage(tester, _data(alarmPlaying: true, stars: 3));
    expect(find.text(l10nDe.alarmPlaying), findsOneWidget);
    expect(find.text(l10nDe.starsJustEarned), findsOneWidget);
    await _pumpPage(tester, _data(alarmOutputFailed: true));
    expect(find.text(l10nDe.alarmOutputFailed), findsOneWidget);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
  });

  testWidgets('renders transitions and each recoverable error', (tester) async {
    for (final phase in [MonitorPhase.starting, MonitorPhase.stopping]) {
      await _pumpPage(tester, _data(phase: phase, zone: null));
      expect(find.text(l10nDe.measureBusy), findsOneWidget);
    }
    for (final error in MonitorErrorKind.values) {
      await _pumpPage(
        tester,
        _data(phase: MonitorPhase.error, zone: null, error: error),
      );
      final action = error == MonitorErrorKind.permanentlyDenied
          ? l10nDe.errorOpenSettings
          : l10nDe.errorRetry;
      expect(find.text(action), findsOneWidget);
      await tester.ensureVisible(find.text(action));
      await tester.tap(find.text(action));
    }
    await _pumpPage(tester, _data(phase: MonitorPhase.error, zone: null));
    // Without a known cause the generic headline remains.
    expect(find.text(l10nDe.statusError), findsOneWidget);
    expect(find.text(l10nDe.errorUnavailableBody), findsOneWidget);
  });

  testWidgets('uses the two-column tablet layout', (tester) async {
    setScreenSize(tester, const Size(1000, 900));
    await _pumpPage(tester, _data(zone: Zone.yellow));
    expect(find.byType(Row), findsWidgets);
    expect(find.text(l10nDe.statusYellow), findsOneWidget);
  });
}

void _accessoryTest() {
  testWidgets('hands the worn accessories to Mia in both layouts', (
    tester,
  ) async {
    const worn = {KittyAccessory.bow, KittyAccessory.mouse};
    await _pumpPage(tester, _data(accessories: worn));
    expect(
      tester.widget<KittyCharacter>(find.byType(KittyCharacter)).accessories,
      worn,
    );
    setScreenSize(tester, const Size(1000, 900));
    await _pumpPage(tester, _data(accessories: worn));
    expect(
      tester.widget<KittyCharacter>(find.byType(KittyCharacter)).accessories,
      worn,
    );
  });
}

void _zoneMoodTest() {
  testWidgets('maps zones to Mia and sends her away only when told to', (
    tester,
  ) async {
    const moods = {
      Zone.green: KittyMood.happy,
      Zone.yellow: KittyMood.uneasy,
      Zone.red: KittyMood.scared,
    };
    for (final MapEntry(key: zone, value: mood) in moods.entries) {
      await _pumpPage(tester, _data(zone: zone));
      final kitty = tester.widget<KittyCharacter>(find.byType(KittyCharacter));
      expect(kitty.mood, mood);
      expect(kitty.walkedAway, isFalse);
    }
    await _pumpPage(tester, _data(zone: Zone.red, alarmFired: true));
    final away = tester.widget<KittyCharacter>(find.byType(KittyCharacter));
    expect(away.mood, KittyMood.scared);
    expect(away.walkedAway, isTrue);
  });
}

void _layoutTests() {
  Rect rectOf(WidgetTester tester, Type type) =>
      tester.getRect(find.byType(type));

  testWidgets('phones stack gauge, Mia, panel and timeline in one column', (
    tester,
  ) async {
    setScreenSize(tester, const Size(390, 1600));
    await _pumpPage(tester, _data(phase: MonitorPhase.sleeping, zone: null));
    final gauge = rectOf(tester, LevelGauge);
    final kitty = rectOf(tester, KittyCharacter);
    final panel = rectOf(tester, MonitorStatusPanel);
    final timeline = rectOf(tester, LevelTimeline);
    expect(kitty.height, 230);
    expect(gauge.bottom, lessThanOrEqualTo(kitty.top));
    expect(kitty.bottom, lessThanOrEqualTo(panel.top));
    expect(panel.bottom, lessThanOrEqualTo(timeline.top));
    expect(timeline.left, panel.left);
    final mia = tester.widget<KittyCharacter>(find.byType(KittyCharacter));
    expect(mia.mood, KittyMood.sleeping);
    expect(mia.wakeUp, isFalse);
    expect(mia.reduceMotion, isTrue);
  });

  testWidgets('tablets put panel and timeline beside Mia', (tester) async {
    setScreenSize(tester, const Size(1000, 900));
    await _pumpPage(tester, _data());
    final kitty = rectOf(tester, KittyCharacter);
    final panel = rectOf(tester, MonitorStatusPanel);
    final timeline = rectOf(tester, LevelTimeline);
    expect(kitty.height, 250);
    expect(panel.left, greaterThan(kitty.right));
    expect(panel.bottom, lessThanOrEqualTo(timeline.top));
    expect(
      tester.widget<KittyCharacter>(find.byType(KittyCharacter)).wakeUp,
      isTrue,
    );
  });
}
