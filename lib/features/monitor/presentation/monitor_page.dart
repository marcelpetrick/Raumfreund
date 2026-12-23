// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/clock.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../shop/domain/pet_kind.dart';
import '../domain/zone.dart';
import 'husky/husky_character.dart';
import 'kitty/kitty_character.dart';
import 'level_gauge.dart';
import 'level_timeline.dart';
import 'monitor_status_panel.dart';
import 'monitor_view_data.dart';
import 'pet_texts.dart';
import 'reindeer/reindeer_character.dart';
import 'winter/winter_scene.dart';

/// Callback that stops active measurement before opening a secondary page.
typedef MonitorNavigationCallback = Future<void> Function();

/// Responsive main page of the volume monitor.
class MonitorPage extends StatefulWidget {
  /// Creates the monitor page.
  const MonitorPage({
    required this.data,
    required this.onToggleMeasurement,
    required this.onOpenSettings,
    required this.onOpenAbout,
    required this.onOpenShop,
    this.onRetry,
    this.onOpenAndroidSettings,
    this.clock,
    super.key,
  });

  /// Current presentation snapshot.
  final MonitorViewData data;

  /// See [LevelTimeline.clock].
  final MonotonicClock? clock;

  /// Starts or stops measurement.
  final VoidCallback? onToggleMeasurement;

  /// Stops measurement if needed, then opens Settings.
  final MonitorNavigationCallback onOpenSettings;

  /// Stops measurement if needed, then opens About.
  final MonitorNavigationCallback onOpenAbout;

  /// Stops measurement if needed, then opens the star shop.
  final MonitorNavigationCallback onOpenShop;

  /// Retries a failed start.
  final VoidCallback? onRetry;

  /// Opens Android app settings.
  final VoidCallback? onOpenAndroidSettings;

  @override
  State<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends State<MonitorPage> {
  /// Keeps the timeline and its timer when rotation switches the layout.
  final GlobalKey _timelineKey = GlobalKey();

  /// Keeps a star or level message for its full time in the same case.
  final GlobalKey _statusPanelKey = GlobalKey();

  MonitorViewData get data => widget.data;

  Widget get _timeline => LevelTimeline(
    key: _timelineKey,
    points: data.history,
    thresholds: data.thresholds,
    clock: widget.clock,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return WinterSky(
      items: data.seasonal,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.appTitle),
          actions: [
            IconButton(
              onPressed: () => unawaited(widget.onOpenShop()),
              tooltip: l10n.actionShop,
              icon: const Icon(Icons.storefront_rounded),
            ),
            IconButton(
              onPressed: () => unawaited(widget.onOpenSettings()),
              tooltip: l10n.actionSettings,
              icon: const Icon(Icons.settings_rounded),
            ),
            IconButton(
              onPressed: () => unawaited(widget.onOpenAbout()),
              tooltip: l10n.actionAbout,
              icon: const Icon(Icons.info_outline_rounded),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(builder: _buildResponsive),
        ),
      ),
    );
  }

  Widget _buildResponsive(BuildContext context, BoxConstraints constraints) {
    final wide = constraints.maxWidth >= 760;
    final content = wide ? _wideContent(context) : _narrowContent(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: content,
        ),
      ),
    );
  }

  Widget _narrowContent(BuildContext context) => Column(
    children: [
      LevelGauge(
        levelDb: data.levelDb,
        zone: data.zone,
        thresholds: data.thresholds,
      ),
      SizedBox(height: 230, child: _companion(context)),
      const SizedBox(height: 12),
      _statusPanel,
      const SizedBox(height: 16),
      _timeline,
    ],
  );

  Widget _wideContent(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          children: [
            LevelGauge(
              levelDb: data.levelDb,
              zone: data.zone,
              thresholds: data.thresholds,
            ),
            SizedBox(height: 250, child: _companion(context)),
          ],
        ),
      ),
      const SizedBox(width: 24),
      Expanded(
        child: Column(
          children: [_statusPanel, const SizedBox(height: 16), _timeline],
        ),
      ),
    ],
  );

  Widget _companion(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return WinterStage(
      items: data.seasonal,
      child: switch (data.pet) {
        PetKind.mia => KittyCharacter(
          mood: _kittyMood,
          walkedAway: data.kittyWalkedAway,
          accessories: data.kittyAccessories,
          seasonal: data.seasonal,
          reduceMotion: reduced,
          wakeUp: data.isActive,
        ),
        PetKind.flocke => _husky(context, reduced),
        PetKind.reindeer => ReindeerCharacter(
          mood: _kittyMood,
          walkedAway: data.kittyWalkedAway,
          seasonal: data.seasonal,
          reduceMotion: reduced,
          wakeUp: data.isActive,
        ),
      },
    );
  }

  Widget _husky(BuildContext context, bool reduced) {
    final texts = PetTexts(PetKind.flocke, AppLocalizations.of(context));
    return HuskyCharacter(
      mood: _kittyMood,
      walkedAway: data.kittyWalkedAway,
      accessories: data.kittyAccessories,
      seasonal: data.seasonal,
      reduceMotion: reduced,
      wakeUp: data.isActive,
      awayLabel: texts.awaySign,
      semanticLabel: texts.mood(_kittyMood),
    );
  }

  Widget get _statusPanel => MonitorStatusPanel(
    key: _statusPanelKey,
    data: data,
    onToggleMeasurement: widget.onToggleMeasurement,
    onRetry: widget.onRetry,
    onOpenAndroidSettings: widget.onOpenAndroidSettings,
  );

  KittyMood get _kittyMood => data.kittySleeps
      ? KittyMood.sleeping
      : switch (data.zone) {
          Zone.green => KittyMood.happy,
          Zone.yellow => KittyMood.uneasy,
          Zone.red => KittyMood.scared,
          null => KittyMood.idle,
        };
}
