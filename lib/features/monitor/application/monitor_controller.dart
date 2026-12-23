// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;

import '../../../core/clock.dart';
import '../../../core/scheduler.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/alarm_state_machine.dart';
import '../domain/calibration.dart';
import '../domain/display_smoother.dart';
import '../domain/level_history.dart';
import '../domain/quiet_stars.dart';
import '../domain/zone.dart';
import 'monitor_state.dart';
import 'ports.dart';

/// How an alarm output ended.
enum _AlarmOutcome { played, failed, noOutput }

/// Owns the measurement session: permission flow, recording lifecycle,
/// level processing and the alarm.
///
/// Concurrency rules:
///
/// * Only one session at a time. Every [start] gets a new session id; events
///   and async completions of other sessions are dropped.
/// * [start] works only from [MonitorStatus.stopped], [MonitorStatus.error]
///   and [MonitorStatus.sleeping]; calls while busy are ignored (no double
///   start by rapid taps).
/// * Lifecycle changes while the permission dialog is open do not cancel
///   the request; after a grant recording starts only in the foreground.
/// * Going to the background ends a starting or running measurement in
///   [MonitorStatus.sleeping] (nothing records in the background); when the
///   app is visible again, a new session starts by itself (ADR 0005).
///   Explicit stops, navigation and errors never restart automatically.
/// * Cleanup ([stop], [dispose]) is idempotent.
/// * A recorder that delivers no valid reading for [firstReadingTimeout]
///   after measuring begins, or for [readingStallTimeout] afterwards, ends
///   the session with [MonitorFailure.noReadings] (ADR 0003). Readings
///   ignored during the own alarm output pause this watchdog.
final class MonitorController extends ChangeNotifier {
  /// Creates a stopped controller using [settings] for the next start.
  MonitorController({
    required this._permission,
    required this._levelSource,
    required this._alarmOutput,
    required this._screenAwake,
    required this._clock,
    required this._scheduler,
    required AppSettings settings,
    LevelHistory? history,
    QuietStars? stars,
    this._onStarEarned = ignoreStarEarned,
  }) : _settings = settings,
       _sessionSettings = settings,
       _history = history ?? LevelHistory(),
       _stars = stars ?? QuietStars(minute: _starIntervalFor(settings)),
       _alarm = _alarmFor(settings),
       _calibration = Calibration(
         correctionDb: settings.calibrationCorrectionDb,
       ),
       _state = MonitorState.initial(settings.thresholds);

  final MicrophonePermissionPort _permission;
  final LevelSourcePort _levelSource;
  final AlarmOutputPort _alarmOutput;
  final ScreenAwakePort _screenAwake;
  final MonotonicClock _clock;
  final TimerScheduler _scheduler;
  final LevelHistory _history;
  final QuietStars _stars;
  final StarEarnedSink _onStarEarned;
  final DisplaySmoother _smoother = DisplaySmoother();

  AppSettings _settings;
  AppSettings _sessionSettings;
  AlarmStateMachine _alarm;
  Calibration _calibration;
  MonitorState _state;
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;
  StreamSubscription<LevelEvent>? _subscription;
  int _lastSessionId = 0;
  int? _activeSession;
  bool _alarmOutputActive = false;
  bool _disposed = false;
  Future<MicrophonePermissionStatus>? _pendingPermissionRequest;

  /// Completion of the current session shutdown, including final state.
  /// Subsequent stops must wait for the same cleanup before navigating away.
  Future<void>? _pendingSessionEnd;

  /// Whether a measurement ended by backgrounding should resume on return.
  /// Set when it falls asleep; every explicit stop clears it, also while the
  /// recorder of the sleeping session is still being released.
  bool _resumeOnReturn = false;
  ScheduledCallback? _watchdog;
  bool _sessionHadReading = false;

  /// Longest wait for the first valid reading once measuring has begun.
  ///
  /// Readings arrive every ~100 ms; `AudioRecord` usually delivers its first
  /// window within a few hundred milliseconds, but routing to a headset or
  /// a slow device can take longer. Until the first reading the UI shows
  /// "starting" (no zone), never a calm state, so this may be generous.
  static const Duration firstReadingTimeout = Duration(seconds: 5);

  /// Longest gap between valid readings before the session is ended.
  ///
  /// Thirty missed ~100 ms windows: far beyond scheduling or GC hiccups,
  /// and as long as the zone release window (ADR 0004), so a stale zone is
  /// shown at most as long as a real one would take to cool down. Sparser
  /// but living recorders are covered by the "signal thin" hint instead.
  static const Duration readingStallTimeout = Duration(seconds: 3);

  /// Longest wait for the native alarm output to report its end.
  ///
  /// The native side answers after about 1.3 s and cuts a sound without a
  /// reported end off 1.7 s after the call (`AlarmDurationPolicy`). The rest
  /// is reserve for preparing the sound and for a busy main thread. Readings
  /// are ignored and the no-reading watchdog is paused while output is
  /// active, and that suppression is shared across sessions, so a lost answer
  /// must not freeze every later measurement. After this timeout the output
  /// counts as failed.
  static const Duration alarmOutputTimeout = Duration(milliseconds: 2500);

  /// Current immutable state.
  MonitorState get state => _state;

  /// Clock behind the timestamps of [MonitorState.history], which tells how
  /// old they are.
  MonotonicClock get clock => _clock;

  /// Settings used for the next start.
  AppSettings get settings => _settings;

  /// Id of the most recently started session (0 before the first start).
  int get lastSessionId => _lastSessionId;

  /// Starts a measurement (permission → recording). Ignored while busy.
  Future<void> start() => _start(waking: false);

  Future<void> _start({required bool waking}) async {
    if (_disposed || _state.isBusy) return;
    _resumeOnReturn = false;
    final session = ++_lastSessionId;
    _activeSession = session;
    _prepareSession(waking: waking);
    final permission = await _obtainPermission(session);
    if (!_isCurrent(session)) return;
    switch (permission) {
      case null:
        return _endSession(failure: MonitorFailure.unavailable);
      case MicrophonePermissionStatus.denied:
        return _endSession(failure: MonitorFailure.permissionDenied);
      case MicrophonePermissionStatus.permanentlyDenied:
        return _endSession(failure: MonitorFailure.permissionPermanentlyDenied);
      case MicrophonePermissionStatus.granted:
        break;
    }
    // The app may have gone to the background while the dialog was open.
    // The teacher asked for a measurement, so it waits for the return.
    if (!_isForeground) return _fallAsleep();
    await _startRecording(session);
  }

  /// Stops the measurement, also a paused one, so it does not resume.
  /// Idempotent; keeps the level history.
  Future<void> stop() async {
    _resumeOnReturn = false;
    if (_activeSession == null) {
      if (_state.status == MonitorStatus.sleeping) {
        _emit(_state.copyWith(status: MonitorStatus.stopped));
      }
      final pending = _pendingSessionEnd;
      if (pending != null) await pending;
      return;
    }
    await _endSession();
  }

  /// Start/stop button: starts when stopped, failed or paused, stops while
  /// measuring, and ignores taps during transitions.
  Future<void> toggle() async {
    switch (_state.status) {
      case MonitorStatus.stopped:
      case MonitorStatus.error:
      case MonitorStatus.sleeping:
        await start();
      case MonitorStatus.measuring:
        await stop();
      case MonitorStatus.permissionPending:
      case MonitorStatus.starting:
      case MonitorStatus.stopping:
        return;
    }
  }

  /// Forwards app lifecycle changes (ADR 0005).
  ///
  /// Hidden/paused put a starting or running measurement to sleep, except
  /// while the permission dialog is pending (the dialog itself pauses the
  /// activity). Detached stops for good. Inactive and resumed wake a
  /// sleeping measurement: the app is visible again (inactive is also the
  /// first step back from the background).
  void onLifecycleChanged(AppLifecycleState lifecycle) {
    _lifecycle = lifecycle;
    switch (lifecycle) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _sleep();
      case AppLifecycleState.detached:
        unawaited(stop());
      case AppLifecycleState.resumed:
      case AppLifecycleState.inactive:
        _wakeIfSleeping();
    }
  }

  void _sleep() {
    switch (_state.status) {
      case MonitorStatus.starting:
      case MonitorStatus.measuring:
        if (_activeSession != null) unawaited(_fallAsleep());
      case MonitorStatus.permissionPending:
      case MonitorStatus.stopped:
      case MonitorStatus.stopping:
      case MonitorStatus.error:
      case MonitorStatus.sleeping:
        return;
    }
  }

  Future<void> _fallAsleep() {
    _resumeOnReturn = true;
    return _endSession(sleep: true);
  }

  void _wakeIfSleeping() {
    if (_state.status != MonitorStatus.sleeping || !_isForeground) return;
    unawaited(_start(waking: true));
  }

  /// Stops the measurement and uses [settings] (thresholds, calibration,
  /// alarm delay, star interval and options) from the next start on.
  Future<void> applySettings(AppSettings settings) async {
    if (_disposed) return;
    _settings = settings;
    await stop();
    if (_disposed) return;
    // A newer apply may have completed while this call awaited teardown.
    // Always publish the last requested settings so fields cannot diverge.
    final current = _settings;
    _stars.setMinute(_starIntervalFor(current));
    _emit(_state.copyWith(thresholds: current.thresholds));
  }

  /// Opens the Android app settings (after a permanent denial). Returns
  /// false if that is not possible.
  Future<bool> openAppSettings() async {
    try {
      await _permission.openAppSettings();
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _resumeOnReturn = false;
    _activeSession = null;
    _cancelWatchdog();
    _alarm.reset();
    if (_pendingSessionEnd == null) unawaited(_teardown());
    super.dispose();
  }

  bool _isCurrent(int session) => !_disposed && _activeSession == session;

  bool get _isForeground =>
      _lifecycle == AppLifecycleState.resumed ||
      _lifecycle == AppLifecycleState.inactive;

  void _prepareSession({required bool waking}) {
    _sessionSettings = _settings;
    _alarm = _alarmFor(_settings);
    _calibration = Calibration(correctionDb: _settings.calibrationCorrectionDb);
    _smoother.reset();
    // A pause continues the measurement, so waking keeps its star count;
    // a manual start begins a new one ("in dieser Messung").
    waking ? _stars.reset() : _stars.clear();
    _sessionHadReading = false;
    _emit(
      _state.copyWith(
        status: MonitorStatus.permissionPending,
        stars: _stars.stars,
        clearFailure: true,
        clearLevels: true,
        clearRemaining: true,
        alarmFiredInPhase: false,
        kittyAway: false,
        alarmPlaying: _alarmOutputActive,
        alarmOutputFailed: false,
        signalThin: false,
        thresholds: _settings.thresholds,
        starProgress: 0,
        waking: waking,
      ),
    );
  }

  Future<MicrophonePermissionStatus?> _obtainPermission(int session) async {
    try {
      final status = await _permission.status();
      if (!_isCurrent(session)) return null;
      if (status == MicrophonePermissionStatus.granted) return status;
      return await _requestPermission();
    } on Exception catch (error, stack) {
      if (_isCurrent(session)) {
        _report(error, stack, 'while obtaining the microphone permission');
      }
      return null;
    }
  }

  Future<MicrophonePermissionStatus> _requestPermission() async {
    // Android only accepts one permission request at a time. A session may
    // have stopped while its dialog remains open; a new start shares it.
    final request = _pendingPermissionRequest ??= _permission.request();
    try {
      return await request;
    } finally {
      if (identical(_pendingPermissionRequest, request)) {
        _pendingPermissionRequest = null;
      }
    }
  }

  Future<void> _startRecording(int session) async {
    _emit(_state.copyWith(status: MonitorStatus.starting));
    // A listener may have ended the session just now. Subscribing after its
    // teardown would leak the subscription and count later readings twice.
    if (!_isCurrent(session)) return;
    _subscription = _levelSource.events.listen(
      _onEvent,
      onError: (Object error, StackTrace stack) {
        _onStreamError(session, error, stack);
      },
      onDone: () => _onStreamDone(session),
    );
    try {
      await _levelSource.start(session);
    } on LevelSourceException catch (error) {
      if (_isCurrent(session)) {
        await _endSession(failure: _mapFailure(error.failure));
      }
      return;
    } on Exception catch (error, stack) {
      _report(error, stack, 'while starting the level source');
      if (_isCurrent(session)) {
        await _endSession(failure: MonitorFailure.unavailable);
      }
      return;
    }
    if (!_isCurrent(session)) {
      // Stopped while starting: the native side may have begun recording
      // after our stop request. Stop it, unless a newer session owns the
      // recorder by now (its own start/teardown handles the recorder).
      if (_activeSession == null) await _guard(_levelSource.stop);
      return;
    }
    _emit(_state.copyWith(status: MonitorStatus.measuring, waking: false));
    _armWatchdog(session);
    await _guard(() => _screenAwake.setKeepScreenOn(enabled: true));
  }

  void _onEvent(LevelEvent event) {
    final session = event.sessionId;
    if (!_isCurrent(session)) return;
    switch (event) {
      case LevelReading(:final dbfs):
        _onReading(session, dbfs);
      case LevelError(:final failure):
        unawaited(_endSession(failure: _mapFailure(failure)));
    }
  }

  void _onStreamError(int session, Object error, StackTrace stack) {
    if (!_isCurrent(session)) return;
    _report(error, stack, 'while receiving microphone levels');
    unawaited(_endSession(failure: MonitorFailure.unavailable));
  }

  void _onStreamDone(int session) {
    if (!_isCurrent(session)) return;
    unawaited(_endSession(failure: MonitorFailure.recordingAborted));
  }

  void _onReading(int session, double dbfs) {
    // Output can outlive the session that started it. A replacement session
    // must still ignore the physical tone until its future completes.
    if (_alarmOutputActive) return;
    final level = _calibration.estimate(dbfs);
    // An invalid value (NaN, infinity, digital silence of a muted input) is
    // no measurement and does not feed the watchdog.
    if (level == null) return;
    _sessionHadReading = true;
    _armWatchdog(session);
    final now = _clock.now;
    final snapshot = _alarm.onSample(timestamp: now, levelDb: level);
    // While the own alarm tone plays the microphone hears it: the machine
    // ignores these samples, and gauge, chart and stars must not show it.
    if (snapshot.suppressed) return;
    final display = _smoother.add(timestamp: now, levelDb: level);
    // The confirmed (debounced) zone drives UI and stars, so they never
    // flicker differently from the alarm phase (ADR 0004).
    final zone = snapshot.zone;
    _history.add(timestamp: now, levelDb: level);
    if (zone != null) {
      // Same evidence as the alarm: sparse readings never earn a star.
      _stars.onSample(
        timestamp: now,
        zone: zone,
        restart: snapshot.zoneStarted,
        usable: snapshot.usable,
      );
    }
    // Exactly once per star: earnedStarNow is true only after that sample.
    if (zone != null && _stars.earnedStarNow) _onStarEarned();
    _emit(
      _state.copyWith(
        displayLevelDb: display,
        zone: zone,
        remainingUntilAlarm: snapshot.remainingUntilAlarm,
        clearRemaining: snapshot.remainingUntilAlarm == null,
        alarmFiredInPhase: snapshot.alarmFiredInPhase,
        kittyAway: _kittyAway(snapshot),
        signalThin: snapshot.signalThin,
        history: _history.points,
        stars: _stars.stars,
        starProgress: _stars.progress,
      ),
    );
    if (snapshot.shouldFireAlarm) unawaited(_playAlarm(session));
  }

  /// "Mia is away" latch: she leaves once the alarm has fired and the room is
  /// red (at the alarm, or when a room that alarmed silently in yellow turns
  /// red later) and stays away (also in yellow, and across the reset after
  /// the own alarm tone) until green is confirmed *and settled*: after the
  /// post-tone reset the first sample is adopted immediately, and a single
  /// green sample must not bring her back. Stop, reset and errors clear the
  /// latch via [_prepareSession]/[_endSession].
  bool _kittyAway(AlarmSnapshot snapshot) => switch (snapshot.zone) {
    Zone.green when snapshot.zoneSettled => false,
    Zone.red when snapshot.alarmFiredInPhase => true,
    _ => _state.kittyAway,
  };

  Future<void> _playAlarm(int session) async {
    final sound = _sessionSettings.alarmSoundEnabled;
    final vibrate = _sessionSettings.vibrationEnabled;
    // Nothing audible or tangible: no need to pause the measurement.
    if (!sound && !vibrate) return;
    if (_alarmOutputActive) return;
    _alarmOutputActive = true;
    // Readings are ignored on purpose now; their absence is no failure.
    _cancelWatchdog();
    _alarm.onAlarmOutputStarted();
    _emit(_state.copyWith(alarmPlaying: true));
    final outcome = await _playOutput(sound: sound, vibrate: vibrate);
    _alarmOutputActive = false;
    if (outcome == _AlarmOutcome.noOutput && _isCurrent(session)) {
      _keepAlarmShown(session);
    } else {
      _finishAlarmOutput(
        ownerSession: session,
        failed: outcome == _AlarmOutcome.failed,
      );
    }
  }

  /// Plays the output and reports how it ended. Without an answer within
  /// [alarmOutputTimeout] it has failed; a later answer is ignored.
  Future<_AlarmOutcome> _playOutput({
    required bool sound,
    required bool vibrate,
  }) {
    final result = Completer<_AlarmOutcome>();
    void complete(_AlarmOutcome outcome) {
      if (!result.isCompleted) result.complete(outcome);
    }

    final timeout = _scheduler.schedule(
      alarmOutputTimeout,
      () => complete(_AlarmOutcome.failed),
    );
    unawaited(
      _awaitOutput(sound: sound, vibrate: vibrate).then((outcome) {
        timeout.cancel();
        complete(outcome);
      }),
    );
    return result.future;
  }

  Future<_AlarmOutcome> _awaitOutput({
    required bool sound,
    required bool vibrate,
  }) async {
    try {
      await _alarmOutput.play(sound: sound, vibrate: vibrate);
      return _AlarmOutcome.played;
    } on NoAlarmOutputException {
      return _AlarmOutcome.noOutput;
    } on Exception {
      return _AlarmOutcome.failed;
    }
  }

  /// The device had nothing to alarm with (vibration only, no vibrator). As
  /// with both switches off, the alarm stays shown for the rest of the phase;
  /// a reset would hide it at once and start the countdown again.
  void _keepAlarmShown(int session) {
    _alarm.onAlarmOutputSkipped();
    _emit(_state.copyWith(alarmPlaying: false, alarmOutputFailed: false));
    if (_state.status == MonitorStatus.measuring) _armWatchdog(session);
  }

  void _finishAlarmOutput({required int ownerSession, required bool failed}) {
    final activeSession = _activeSession;
    if (_disposed || activeSession == null) return;
    // A replacement session ignored every sample while the old output was
    // active. Reset its continuity too, then accept only later samples.
    _alarm.onAlarmOutputFinished();
    _emit(
      _state.copyWith(
        alarmPlaying: false,
        // The outcome of an ended session's alarm says nothing about this one.
        alarmOutputFailed: ownerSession == activeSession
            ? failed
            : _state.alarmOutputFailed,
        alarmFiredInPhase: false,
        clearRemaining: true,
        // The machine was reset; the next reading judges afresh.
        signalThin: false,
      ),
    );
    // A session still starting arms the watchdog when it reaches measuring.
    if (_state.status == MonitorStatus.measuring) _armWatchdog(activeSession);
  }

  /// (Re)starts the no-reading watchdog of [session]. Not armed while the
  /// own alarm output makes the controller ignore readings; output
  /// completion arms it again.
  void _armWatchdog(int session) {
    _cancelWatchdog();
    if (_alarmOutputActive || !_isCurrent(session)) return;
    final timeout = _sessionHadReading
        ? readingStallTimeout
        : firstReadingTimeout;
    _watchdog = _scheduler.schedule(timeout, () => _onNoReadings(session));
  }

  void _cancelWatchdog() {
    _watchdog?.cancel();
    _watchdog = null;
  }

  void _onNoReadings(int session) {
    _watchdog = null;
    // A watchdog of an older session must never touch a newer one, and a
    // session that is still starting or stopping has its own outcome.
    if (!_isCurrent(session) || _alarmOutputActive) return;
    if (_state.status != MonitorStatus.measuring) return;
    unawaited(_endSession(failure: MonitorFailure.noReadings));
  }

  /// Ends the session through the one stop path. With [sleep] it ends in
  /// [MonitorStatus.sleeping] and wakes again at once if the app came back
  /// while the recorder was being released – unless an explicit stop
  /// (navigation, settings, detached) arrived meanwhile.
  Future<void> _endSession({
    MonitorFailure? failure,
    bool sleep = false,
  }) async {
    // Publish the completion before notifying listeners, which may call
    // stop synchronously while the session is already being ended.
    final finished = Completer<void>();
    _pendingSessionEnd = finished.future;
    try {
      await _finishSession(failure: failure, sleep: sleep);
    } finally {
      if (identical(_pendingSessionEnd, finished.future)) {
        _pendingSessionEnd = null;
      }
      finished.complete();
    }
  }

  Future<void> _finishSession({
    MonitorFailure? failure,
    required bool sleep,
  }) async {
    _activeSession = null;
    _cancelWatchdog();
    _alarm.reset();
    _smoother.reset();
    _stars.reset();
    _emit(
      _state.copyWith(
        status: MonitorStatus.stopping,
        clearLevels: true,
        clearRemaining: true,
        alarmFiredInPhase: false,
        kittyAway: false,
        alarmPlaying: false,
        // Its warning says that the measurement continues.
        alarmOutputFailed: false,
        signalThin: false,
        starProgress: 0,
        waking: false,
      ),
    );
    await _teardown();
    if (_activeSession != null) return;
    final asleep = sleep && _resumeOnReturn && failure == null;
    _emit(
      _state.copyWith(
        status: failure != null
            ? MonitorStatus.error
            : asleep
            ? MonitorStatus.sleeping
            : MonitorStatus.stopped,
        failure: failure,
      ),
    );
    if (asleep) _wakeIfSleeping();
  }

  Future<void> _teardown() async {
    final cancelling = _subscription?.cancel();
    _subscription = null;
    if (cancelling != null) await _guard(() => cancelling);
    await _guard(_levelSource.stop);
    await _guard(() => _screenAwake.setKeepScreenOn(enabled: false));
  }

  /// Runs a cleanup/platform call; failures are reported, never swallowed,
  /// but must not leave the controller in a transitional state.
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Exception catch (error, stack) {
      _report(error, stack, 'during a measurement platform call');
    }
  }

  void _report(Object error, StackTrace stack, String context) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'raumfreund monitor',
        context: ErrorDescription(context),
      ),
    );
  }

  void _emit(MonitorState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  /// A fresh machine per session: thresholds and the configured alarm delay
  /// are fixed for its lifetime, so a settings change takes effect with the
  /// next start (Settings stop the measurement anyway).
  static AlarmStateMachine _alarmFor(AppSettings settings) => AlarmStateMachine(
    thresholds: settings.thresholds,
    alarmDelay: settings.alarmDelay,
  );

  static Duration _starIntervalFor(AppSettings settings) =>
      settings.quickStarModeEnabled
      ? const Duration(seconds: 5)
      : QuietStars.defaultMinute;

  static MonitorFailure _mapFailure(LevelFailure failure) => switch (failure) {
    LevelFailure.microphoneBusy => MonitorFailure.microphoneBusy,
    LevelFailure.recordingAborted => MonitorFailure.recordingAborted,
    LevelFailure.unavailable => MonitorFailure.unavailable,
    LevelFailure.permissionMissing => MonitorFailure.permissionDenied,
  };
}
