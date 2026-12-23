// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/boot_time_clock.dart';
import '../core/clock.dart';
import '../core/scheduler.dart';
import '../features/about/domain/app_info.dart';
import '../features/about/infrastructure/platform_app_info.dart';
import '../features/about/presentation/about_page.dart';
import '../features/monitor/application/monitor_controller.dart';
import '../features/monitor/application/monitor_state.dart';
import '../features/monitor/application/ports.dart';
import '../features/monitor/infrastructure/platform_monitor_ports.dart';
import '../features/monitor/presentation/monitor_page.dart';
import '../features/monitor/presentation/monitor_view_data.dart';
import '../features/settings/application/language_controller.dart';
import '../features/settings/application/settings_controller.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/infrastructure/shared_preferences_language_repository.dart';
import '../features/settings/infrastructure/shared_preferences_settings_repository.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/shop/application/shop_controller.dart';
import '../features/shop/domain/season.dart';
import '../features/shop/domain/shop_repository.dart';
import '../features/shop/infrastructure/shared_preferences_shop_repository.dart';
import '../features/shop/presentation/shop_page.dart';
import '../l10n/generated/app_localizations.dart';
import '../shared/notice.dart';
import 'theme/app_theme.dart';

/// Production composition root of Raumfreund.
class RaumfreundApp extends StatefulWidget {
  /// Creates the application.
  ///
  /// Optional controllers are test seams. The app takes ownership and disposes
  /// every injected dependency just like its production dependencies.
  const RaumfreundApp({
    this.settingsController,
    this.languageController,
    this.monitorController,
    this.appInfoPort,
    this.shopRepository,
    this.monitorFactory,
    this.clock,
    this.monotonicClock,
    super.key,
  });

  /// Settings controller override used by integration and widget tests.
  final SettingsController? settingsController;

  /// UI language; `main` passes one that is already loaded, so the first
  /// frame appears in the stored language. Also a test seam.
  final LanguageController? languageController;

  /// Monitor controller override used by integration and widget tests.
  final MonitorController? monitorController;

  /// App-information source override used by integration and widget tests.
  final AppInfoPort? appInfoPort;

  /// Builds the monitor controller from the app's star sink; lets tests use
  /// fake ports while the star-to-wallet wiring stays the production one.
  /// Ignored when [monitorController] is set.
  final MonitorController Function(StarEarnedSink onStarEarned)? monitorFactory;

  /// Star wallet storage override used by integration and widget tests.
  final ShopRepository? shopRepository;

  /// Local calendar date source (default [DateTime.now]). Read exactly once
  /// when the app state is created to fix the session's [SeasonSnapshot];
  /// a session crossing midnight keeps it (requirement S06). Test seam.
  final DateTime Function()? clock;

  /// Time source of the measurement (default: the device's boot-time clock).
  /// Ignored when [monitorController] or [monitorFactory] is set. Test seam.
  final MonotonicClock? monotonicClock;

  /// This app with other time sources and everything else unchanged, so tests
  /// that start `main()` run the production composition on their own time.
  @visibleForTesting
  RaumfreundApp withTime({
    required MonotonicClock monotonicClock,
    required DateTime Function() clock,
  }) => RaumfreundApp(
    settingsController: settingsController,
    languageController: languageController,
    monitorController: monitorController,
    appInfoPort: appInfoPort,
    shopRepository: shopRepository,
    monitorFactory: monitorFactory,
    clock: clock,
    monotonicClock: monotonicClock,
    key: key,
  );

  @override
  State<RaumfreundApp> createState() => _RaumfreundAppState();
}

class _RaumfreundAppState extends State<RaumfreundApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late final SettingsController _settings;
  late final LanguageController _language;
  late final MonitorController _monitor;
  late final ShopController _shop;
  late final AppInfoPort _appInfoPort;
  AppInfo _appInfo = const AppInfo(
    versionName: '–',
    buildNumber: 0,
    gitCommit: 'unknown',
  );
  bool _initialSettingsReady = false;
  bool _navigationInProgress = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final platform = PlatformMonitorPorts();
    _settings =
        widget.settingsController ??
        SettingsController(SharedPreferencesSettingsRepository());
    _language =
        widget.languageController ??
        LanguageController(SharedPreferencesLanguageRepository());
    _shop = ShopController(
      widget.shopRepository ?? SharedPreferencesShopRepository(),
      season: SeasonSnapshot.fromDate((widget.clock ?? DateTime.now)()),
    );
    _monitor =
        widget.monitorController ??
        (widget.monitorFactory ?? _createMonitor(platform))(_onStarEarned);
    _appInfoPort = widget.appInfoPort ?? PlatformAppInfoPort();
    unawaited(_loadInitialState());
  }

  void _onStarEarned() => _shop.earn(1);

  MonitorController Function(StarEarnedSink) _createMonitor(
    PlatformMonitorPorts platform,
  ) =>
      (onStarEarned) => MonitorController(
        permission: platform,
        levelSource: platform,
        alarmOutput: platform,
        screenAwake: platform,
        clock: widget.monotonicClock ?? BootTimeClock(),
        scheduler: const DartTimerScheduler(),
        settings: AppSettings.defaults,
        onStarEarned: onStarEarned,
      );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _monitor.onLifecycleChanged(state);
    // A failed load or save of the wallet may have been transient.
    if (state == AppLifecycleState.resumed) unawaited(_shop.retryPending());
  }

  /// Teacher reset: clears the wallet and reports whether it was stored.
  ///
  /// Waits for a load that is still running and repeats a failed one. A
  /// wallet that cannot be loaded stays untouched.
  Future<StarResetResult> _resetStars() async {
    if (!_shop.isReady) await _shop.retryPending();
    if (!_shop.resetAll()) return StarResetResult.loadFailed;
    await _shop.flush();
    return _shop.saveFailed ? StarResetResult.saveFailed : StarResetResult.done;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _language,
    builder: (context, _) => MaterialApp(
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      title: 'Raumfreund',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // Rebuilding with a new locale keeps the navigator and its routes, so
      // an open Settings page with its unsaved draft stays where it was.
      locale: Locale(_language.language.code),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: _home(),
    ),
  );

  Widget _home() => AnimatedBuilder(
    animation: Listenable.merge([_monitor, _settings, _shop]),
    builder: (context, _) => MonitorPage(
      data: _viewData(
        _monitor.state,
        _shop,
        quickStarMode: _monitor.settings.quickStarModeEnabled,
      ),
      clock: _monitor.clock,
      onToggleMeasurement: _initialSettingsReady
          ? () => unawaited(_monitor.toggle())
          : null,
      onRetry: _initialSettingsReady ? () => unawaited(_monitor.start()) : null,
      onOpenAndroidSettings: () => unawaited(_openAndroidSettings()),
      onOpenSettings: _openSettings,
      onOpenAbout: _openAbout,
      onOpenShop: _openShop,
    ),
  );

  Future<void> _loadInitialState() async {
    unawaited(_language.load());
    unawaited(_shop.load());
    await _settings.load();
    await _monitor.applySettings(_settings.settings);
    if (!mounted) return;
    setState(() => _initialSettingsReady = true);
    if (_settings.loadFailed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_settings.loadFailed) return;
        _showNotice((l10n) => l10n.settingsLoadWarning);
      });
    }
    try {
      final info = await _appInfoPort.load();
      if (mounted) setState(() => _appInfo = info);
    } on Exception {
      // About remains available with explicit unknown build information.
    }
  }

  /// Opens the app's page in the Android settings. If that is impossible, the
  /// teacher learns how to get there; otherwise the button would do nothing.
  Future<void> _openAndroidSettings() async {
    final opened = await _monitor.openAppSettings();
    if (opened || !mounted) return;
    _showNotice((l10n) => l10n.errorOpenSettingsFailed);
  }

  /// Shows a short notice in the current language.
  void _showNotice(String Function(AppLocalizations l10n) text) {
    final l10n = lookupAppLocalizations(Locale(_language.language.code));
    final messenger = _messengerKey.currentState;
    if (messenger != null) showNotice(messenger, text(l10n));
  }

  Future<void> _openSettings() => _navigate((navigator) async {
    await _retrySettings();
    if (!mounted) return;
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          initialSettings: _settings.settings,
          onSave: _saveSettings,
          onResetStars: _resetStars,
          languageController: _language,
          initialLoadFailed: _settings.loadFailed,
          onRetryLoad: _retrySettings,
        ),
      ),
    );
  });

  Future<AppSettings?> _retrySettings() async {
    await _settings.load();
    if (_settings.loadFailed || !mounted) return null;
    await _monitor.applySettings(_settings.settings);
    return _settings.settings;
  }

  Future<void> _openAbout() => _navigate((navigator) async {
    await navigator.push<void>(
      MaterialPageRoute(builder: (_) => AboutPage(info: _appInfo)),
    );
  });

  Future<void> _openShop() => _navigate((navigator) async {
    // A failed first load may be transient; retry (shared with a running one).
    unawaited(_shop.retryPending());
    await navigator.push<void>(
      MaterialPageRoute(builder: (_) => ShopPage(controller: _shop)),
    );
  });

  Future<bool> _saveSettings(AppSettings edited) async {
    final saved = await _settings.save(edited);
    if (!saved || !mounted) return false;
    await _monitor.applySettings(edited);
    return mounted;
  }

  Future<void> _navigate(
    Future<void> Function(NavigatorState navigator) open,
  ) async {
    if (_navigationInProgress || !mounted) return;
    _navigationInProgress = true;
    try {
      await _monitor.stop();
      if (!mounted) return;
      final navigator = _navigatorKey.currentState;
      if (navigator != null) await open(navigator);
    } finally {
      _navigationInProgress = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _monitor.dispose();
    _settings.dispose();
    _language.dispose();
    _shop.dispose();
    super.dispose();
  }
}

MonitorViewData _viewData(
  MonitorState state,
  ShopController shop, {
  required bool quickStarMode,
}) => MonitorViewData(
  phase: _phase(state.status),
  thresholds: state.thresholds,
  levelDb: state.displayLevelDb,
  zone: state.zone,
  history: state.history,
  alarmSecondsRemaining: _seconds(state.remainingUntilAlarm),
  alarmFired: state.alarmFiredInPhase,
  alarmPlaying: state.alarmPlaying,
  alarmOutputFailed: state.alarmOutputFailed,
  signalThin: state.signalThin,
  pet: shop.wallet.selectedPet,
  kittyWalkedAway: state.kittyAway,
  kittyAccessories: shop.wallet.equipped,
  seasonal: shop.wallet.visibleSeasonal,
  stars: state.stars,
  // Before a successful load the wallet only holds this session's stars, so
  // showing it as the total would be misleading.
  walletStars: shop.isLoading || shop.loadFailed ? null : shop.wallet.balance,
  kittyLevel: shop.isReady ? shop.wallet.level : null,
  levelUpSequence: shop.levelUpSequence,
  starProgress: state.starProgress,
  quickStarMode: quickStarMode,
  waking: state.waking,
  error: _error(state.failure),
);

MonitorPhase _phase(MonitorStatus status) => switch (status) {
  MonitorStatus.stopped => MonitorPhase.idle,
  MonitorStatus.permissionPending ||
  MonitorStatus.starting => MonitorPhase.starting,
  MonitorStatus.measuring => MonitorPhase.measuring,
  MonitorStatus.stopping => MonitorPhase.stopping,
  MonitorStatus.error => MonitorPhase.error,
  MonitorStatus.sleeping => MonitorPhase.sleeping,
};

MonitorErrorKind? _error(MonitorFailure? failure) => switch (failure) {
  null => null,
  MonitorFailure.permissionDenied => MonitorErrorKind.permissionDenied,
  MonitorFailure.permissionPermanentlyDenied =>
    MonitorErrorKind.permanentlyDenied,
  MonitorFailure.microphoneBusy => MonitorErrorKind.microphoneBusy,
  MonitorFailure.recordingAborted => MonitorErrorKind.recordingAborted,
  MonitorFailure.unavailable => MonitorErrorKind.unavailable,
  MonitorFailure.noReadings => MonitorErrorKind.noReadings,
};

int? _seconds(Duration? duration) => duration == null
    ? null
    : (duration.inMilliseconds / Duration.millisecondsPerSecond).ceil();
