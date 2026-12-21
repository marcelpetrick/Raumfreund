// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

// Events that arrive exactly while a session begins or ends.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/monitor/application/monitor_state.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';

import '../../../fakes/monitor_harness.dart';
import '../../../fakes/settle.dart';

/// Runs [action] once, synchronously, when the controller emits [status].
void _once(MonitorHarness h, MonitorStatus status, void Function() action) {
  var done = false;
  h.controller.addListener(() {
    if (done || h.state.status != status) return;
    done = true;
    action();
  });
}

void main() {
  test('a stop during the starting notice leaves no subscription', () async {
    final h = MonitorHarness();
    _once(h, MonitorStatus.starting, () => unawaited(h.controller.stop()));
    await h.controller.start();
    await settle();
    expect(h.state.status, MonitorStatus.stopped);
    expect(h.source.startCalls, isEmpty);
    expect(h.source.hasListener, isFalse);

    await h.controller.start();
    await h.controller.stop();
    expect(h.source.hasListener, isFalse);
    h.controller.dispose();
  });

  test('a stream error while stopping is not a new failure', () async {
    final errors = captureFlutterErrors();
    final h = MonitorHarness();
    await h.controller.start();
    _once(h, MonitorStatus.stopping, () {
      h.source.emitStreamError(StateError('late'));
    });
    await h.controller.stop();
    expect(h.state.status, MonitorStatus.stopped);
    expect(h.state.failure, isNull);
    expect(errors, isEmpty);
    h.controller.dispose();
  });

  test('a stream that closes while stopping is not a new failure', () async {
    final h = MonitorHarness();
    await h.controller.start();
    _once(h, MonitorStatus.stopping, () => unawaited(h.source.close()));
    await h.controller.stop();
    expect(h.state.status, MonitorStatus.stopped);
    expect(h.state.failure, isNull);
    h.controller.dispose();
  });

  test('dispose while new settings wait for the stop emits nothing', () async {
    final h = MonitorHarness();
    await h.controller.start();
    final gate = h.source.stopGate = Completer<void>();
    final applying = h.controller.applySettings(AppSettings.defaults);
    await settle();
    final before = h.statuses.length;
    h.controller.dispose();
    gate.complete();
    await applying;
    expect(h.statuses, hasLength(before));
    expect(h.source.stopCalls, 1);
  });
}
