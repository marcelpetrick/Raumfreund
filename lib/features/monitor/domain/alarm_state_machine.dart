// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

/// Zone phases and the "10 seconds too loud" alarm (vision §3).
///
/// Timing model:
///
/// * The native recorder delivers one RMS level per ~100 ms window. Each
///   level is stamped with the monotonic clock when it reaches Dart, so the
///   time resolution of all decisions is one sample interval (~100 ms).
/// * Only *valid* samples (finite, see `Calibration.estimate`) are fed in.
///   Time is measured exclusively between samples: the start of a phase is
///   the timestamp of its first valid sample, and the elapsed phase time is
///   `latest loud sample (yellow or red) - first sample`. Dips between such
///   samples count; a quiet tail after the last one does not. No time is
///   counted without samples.
/// * Phases follow the *confirmed* zone of a [ZoneDebouncer] (ADR 0004),
///   not the raw per-sample zone: fast attack (a zone is entered when it
///   covers 50 % of the last [AlarmStateMachine.holdTime], default 1 s),
///   slow release (it is left when it covers less than 15 % of the last
///   3 s). Pauses and dips while the zone holds neither change the zone nor
///   restart the phase.
/// * One phase covers the whole noise zone, yellow and red (owner decision
///   2026-12-21): it starts at the first sample of the contiguous loud run
///   that led to the first confirmed loud zone (never at a green sample). The
///   alarm therefore never fires before [AlarmStateMachine.alarmDelay] of
///   such samples; after confirmation, dips are tolerated by the hysteresis.
/// * Two consecutive valid samples more than [AlarmStateMachine.maxGap]
///   (default 1 s) apart break continuity; the later sample is adopted
///   immediately as the confirmed zone and starts a new phase. A gap of
///   exactly `maxGap` is still continuous. The same holds for the first
///   sample after construction or [AlarmStateMachine.reset].
/// * The alarm fires once per phase when the elapsed phase time
///   reaches [AlarmStateMachine.alarmDelay] (default 10 s): never earlier,
///   only on a loud sample, and only while the debouncer's
///   release window is usable ([ZoneDecision.usable]); otherwise with the
///   first such sample at or after 10 s.
/// * Confirmed green resets the phase and the fired flag. A confirmed
///   yellow ↔ red change keeps both: the countdown runs on.
///
/// Own alarm tone: the tone can reach the microphone and would otherwise keep
/// the room "loud". Between [AlarmStateMachine.onAlarmOutputStarted] and
/// [AlarmStateMachine.onAlarmOutputFinished] all samples are ignored (no
/// phase progress, no further alarm; the snapshot reports `suppressed`).
/// When the tone ends the machine is reset, so a new phase starts only with
/// valid samples taken after the tone. This short measurement pause is
/// intended and never reported as a thin signal. If it turns out that nothing
/// could be put out, [AlarmStateMachine.onAlarmOutputSkipped] ends the pause
/// without a reset: the phase and its fired alarm go on.
///
/// Thin signal: [AlarmSnapshot.signalThin] reports when samples arrive too
/// sparsely to judge the room ([ZoneDecision.signalThin]); the alarm rules
/// are unchanged by it, it only makes the blocked alarm visible.
///
/// Evidence: [AlarmSnapshot.usable] and [AlarmSnapshot.zoneStarted] expose
/// the rule the alarm itself applies to sparse samples (it fires only on a
/// usable sample, and a run of too sparse samples is restarted like a gap),
/// so other rewards such as the quiet stars can follow the same rule.
///
/// The class is pure Dart: no Flutter, no platform, no real clock.
library;

import 'thresholds.dart';
import 'zone.dart';
import 'zone_debouncer.dart';

/// Read-only view of the [AlarmStateMachine] after the latest event.
final class AlarmSnapshot {
  /// Creates a snapshot.
  const AlarmSnapshot({
    required this.zone,
    required this.phaseElapsed,
    required this.remainingUntilAlarm,
    required this.alarmFiredInPhase,
    required this.suppressed,
    required this.shouldFireAlarm,
    this.zoneSettled = false,
    this.signalThin = false,
    this.usable = false,
    this.zoneStarted = false,
  });

  /// State before the first sample or after a reset.
  static const AlarmSnapshot idle = AlarmSnapshot(
    zone: null,
    phaseElapsed: Duration.zero,
    remainingUntilAlarm: null,
    alarmFiredInPhase: false,
    suppressed: false,
    shouldFireAlarm: false,
  );

  /// Confirmed zone of the current phase (see [ZoneDebouncer]); null before
  /// the first sample/after reset.
  final Zone? zone;

  /// Time since the first sample of the current yellow/red phase; zero in
  /// green or without a phase.
  final Duration phaseElapsed;

  /// Time left until the alarm of this phase; null in green, without a
  /// phase, or after the alarm of this phase has fired.
  final Duration? remainingUntilAlarm;

  /// Whether [zone] is backed by at least the hold time of raw samples (see
  /// [ZoneDecision.settled]); false right after a reset or gap.
  final bool zoneSettled;

  /// Whether samples have been too sparse to judge the room for a while
  /// (see [ZoneDecision.signalThin]); false while the alarm tone suppresses
  /// samples and after a reset.
  final bool signalThin;

  /// Whether recent samples cover enough of the release window to judge the
  /// room ([ZoneDecision.usable]). The alarm fires only on such a sample;
  /// false while the alarm tone suppresses samples and after a reset.
  final bool usable;

  /// Whether this sample began a new confirmed zone run: the first sample,
  /// a gap, a stretch of too sparse samples or a confirmed zone change
  /// ([ZoneDecision.started]). Continuity of anything that follows the zone
  /// restarts here.
  final bool zoneStarted;

  /// Whether the alarm of the current phase has already fired.
  final bool alarmFiredInPhase;

  /// Whether samples are currently ignored because the alarm is playing.
  final bool suppressed;

  /// True only for the sample that triggers the alarm of a phase.
  final bool shouldFireAlarm;
}

/// Pure state machine deciding when the alarm fires. See the library
/// documentation for the exact rules.
///
/// Thresholds are fixed per instance: when they change, create a new machine
/// or call [reset] (the measurement is stopped anyway).
final class AlarmStateMachine {
  /// Creates a machine for [thresholds]. Throws an [ArgumentError] if
  /// [alarmDelay] is shorter than [holdTime]. The controller passes the
  /// configured delay (Settings allow 3–60 s, see `AppSettings`).
  AlarmStateMachine({
    required this.thresholds,
    this.alarmDelay = defaultAlarmDelay,
    this.maxGap = defaultMaxGap,
    this.holdTime = ZoneDebouncer.defaultHoldTime,
  }) : _debouncer = ZoneDebouncer(holdTime: holdTime, maxGap: maxGap) {
    // A confirmation can lie up to one hold time after the phase start, so a
    // shorter delay would fire late (at confirmation) instead of on time.
    if (alarmDelay < holdTime) {
      throw ArgumentError.value(
        alarmDelay,
        'alarmDelay',
        'must not be shorter than holdTime ($holdTime)',
      );
    }
  }

  /// Default loud time that triggers the alarm; the user can change it in
  /// Settings.
  static const Duration defaultAlarmDelay = Duration(seconds: 10);

  /// Largest distance between two samples that still counts as continuous.
  static const Duration defaultMaxGap = Duration(seconds: 1);

  /// Zone limits used to classify samples.
  final Thresholds thresholds;

  /// See [defaultAlarmDelay].
  final Duration alarmDelay;

  /// See [defaultMaxGap].
  final Duration maxGap;

  /// Length of the zone hysteresis window (see [ZoneDebouncer.holdTime]).
  final Duration holdTime;

  final ZoneDebouncer _debouncer;
  Zone? _zone;
  Duration? _phaseStart;
  Duration? _lastLoud;
  bool _fired = false;
  bool _settled = false;
  bool _signalThin = false;
  bool _usable = false;
  bool _started = false;
  bool _suppressed = false;
  AlarmSnapshot _snapshot = AlarmSnapshot.idle;

  /// State after the latest event.
  AlarmSnapshot get snapshot => _snapshot;

  /// Feeds one valid sample (estimated level [levelDb] at monotonic
  /// [timestamp]) and returns the new snapshot.
  ///
  /// Non-finite levels are ignored like invalid samples. While the alarm
  /// output is playing the sample is ignored as well.
  AlarmSnapshot onSample({
    required Duration timestamp,
    required double levelDb,
  }) {
    if (_suppressed || !levelDb.isFinite) {
      return _snapshot = _copy(shouldFire: false);
    }
    final raw = thresholds.classify(levelDb);
    final decision = _debouncer.onSample(timestamp: timestamp, zone: raw);
    final wasLoud = _phaseStart != null;
    _zone = decision.zone;
    _settled = decision.settled;
    _signalThin = decision.signalThin;
    _usable = decision.usable;
    _started = decision.started;
    if (decision.zone == Zone.green) {
      _phaseStart = null;
      _lastLoud = null;
      _fired = false;
      return _snapshot = _build(shouldFire: false);
    }
    if (!wasLoud || decision.runStarted) {
      // Start of the loud run that led to the confirmation. A change between
      // yellow and red keeps the phase: the room has been too loud all along.
      // The debouncer enters a loud zone only on a loud sample, so the raw
      // loud run always has a start here.
      _phaseStart = decision.loudSince!;
      _lastLoud = null;
      _fired = false;
    }
    // Only loud samples advance the phase: dips between them count, a quiet
    // tail after the last of them does not.
    final loud = raw != Zone.green;
    if (loud) _lastLoud = timestamp;
    final elapsed = _elapsed();
    final fireNow = !_fired && loud && decision.usable && elapsed >= alarmDelay;
    if (fireNow) _fired = true;
    return _snapshot = _build(shouldFire: fireNow);
  }

  /// Forgets the current phase (stop, background, error, threshold change).
  /// Also ends a suppression.
  void reset() {
    _zone = null;
    _phaseStart = null;
    _lastLoud = null;
    _debouncer.reset();
    _settled = false;
    _signalThin = false;
    _usable = false;
    _started = false;
    _fired = false;
    _suppressed = false;
    _snapshot = AlarmSnapshot.idle;
  }

  /// The alarm output has started: ignore samples until
  /// [onAlarmOutputFinished] or [onAlarmOutputSkipped].
  void onAlarmOutputStarted() {
    _suppressed = true;
    _snapshot = _copy(shouldFire: false);
  }

  /// The alarm output has ended: reset, so a new phase starts only with
  /// samples taken after the tone.
  void onAlarmOutputFinished() => reset();

  /// Nothing was put out, so no sample was falsified: go on with the phase,
  /// whose alarm has fired.
  void onAlarmOutputSkipped() {
    _suppressed = false;
    _snapshot = _copy(shouldFire: false);
  }

  /// Phase time: from the phase start to the latest loud sample (zero
  /// without a phase).
  Duration _elapsed() {
    final start = _phaseStart;
    if (start == null) return Duration.zero;
    return (_lastLoud ?? start) - start;
  }

  AlarmSnapshot _build({required bool shouldFire}) {
    final start = _phaseStart;
    final elapsed = _elapsed();
    final left = alarmDelay - elapsed;
    // Can stay at zero while thin data blocks the alarm decision.
    final remaining = start == null || _fired
        ? null
        : (left.isNegative ? Duration.zero : left);
    return AlarmSnapshot(
      zone: _zone,
      phaseElapsed: elapsed,
      remainingUntilAlarm: remaining,
      alarmFiredInPhase: _fired,
      suppressed: _suppressed,
      shouldFireAlarm: shouldFire,
      zoneSettled: _settled,
      signalThin: _signalThin,
      usable: _usable,
      zoneStarted: _started,
    );
  }

  AlarmSnapshot _copy({required bool shouldFire}) => AlarmSnapshot(
    zone: _snapshot.zone,
    phaseElapsed: _snapshot.phaseElapsed,
    remainingUntilAlarm: _snapshot.remainingUntilAlarm,
    alarmFiredInPhase: _snapshot.alarmFiredInPhase,
    suppressed: _suppressed,
    shouldFireAlarm: shouldFire,
    zoneSettled: _snapshot.zoneSettled,
    // Ignored samples are not judged at all, so nothing is thin then.
    signalThin: !_suppressed && _snapshot.signalThin,
    usable: !_suppressed && _snapshot.usable,
    // zoneStarted stays false: an ignored sample is no part of any run.
  );
}
