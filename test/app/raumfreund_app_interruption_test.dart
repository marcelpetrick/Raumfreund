// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raumfreund/app/raumfreund_app.dart';
import 'package:raumfreund/features/about/domain/app_info.dart';
import 'package:raumfreund/features/monitor/application/monitor_state.dart';
import 'package:raumfreund/features/monitor/application/ports.dart';
import 'package:raumfreund/features/settings/application/settings_controller.dart';
import 'package:raumfreund/features/settings/presentation/settings_page.dart';

import '../fakes/in_memory_settings_repository.dart';
import '../fakes/in_memory_shop_repository.dart';
import '../fakes/monitor_harness.dart';
import '../shared/widgets/test_app.dart';

/// App-level behaviour when recording fails or the app is left while an
/// asynchronous step is still pending.
void main() {
  _recorderFailureTests();
  _pendingLoadTests();
  _pendingNavigationTests();
}

void _recorderFailureTests() {
  testWidgets(
    'a declined microphone permission is explained before recording',
    (tester) async {
      final monitor = MonitorHarness();
      monitor.permission
        ..currentStatus = MicrophonePermissionStatus.denied
        ..requestResult = MicrophonePermissionStatus.denied;
      await tester.pumpWidget(_app(monitor));
      await _finishAsyncWork(tester);

      await tester.tap(find.text(l10nDe.measureStart));
      await _finishAsyncWork(tester);

      expect(find.text(l10nDe.errorPermissionDeniedTitle), findsOneWidget);
      expect(find.text(l10nDe.errorRetry), findsOneWidget);
      expect(monitor.permission.requestCalls, 1);
      expect(monitor.source.startCalls, isEmpty);
    },
  );

  final recorderFailures = {
    LevelFailure.microphoneBusy: l10nDe.errorMicrophoneBusyTitle,
    LevelFailure.unavailable: l10nDe.errorUnavailableTitle,
    LevelFailure.recordingAborted: l10nDe.errorRecordingAbortedTitle,
  };
  for (final MapEntry(key: failure, value: title) in recorderFailures.entries) {
    testWidgets('the app explains recorder failure ${failure.name}', (
      tester,
    ) async {
      final monitor = MonitorHarness();
      await tester.pumpWidget(_app(monitor));
      await _finishAsyncWork(tester);
      await tester.tap(find.text(l10nDe.measureStart));
      await _finishAsyncWork(tester);
      expect(find.text(l10nDe.measureStop), findsOneWidget);

      monitor.source.emitError(monitor.controller.lastSessionId, failure);
      await _finishWithRealAsync(tester);

      expect(find.text(title), findsOneWidget);
      expect(find.text(l10nDe.errorRetry), findsOneWidget);
      expect(monitor.source.recordingSession, isNull);
    });
  }
}

void _pendingLoadTests() {
  testWidgets('leaving the app during initial settings load is safe', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository()..gate = Completer<void>();
    final monitor = MonitorHarness();
    await tester.pumpWidget(_app(monitor, repository: repository));
    expect(_measurementButton(tester).onPressed, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    repository.gate!.complete();
    await _finishAsyncWork(tester);

    expect(tester.takeException(), isNull);
    expect(monitor.source.startCalls, isEmpty);
  });

  testWidgets('a warning is dropped when a retry succeeded before it shows', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository()
      ..loadException = Exception('storage unavailable')
      ..gate = Completer<void>();
    final settings = SettingsController(repository);
    await tester.pumpWidget(
      RaumfreundApp(
        settingsController: settings,
        monitorController: MonitorHarness().controller,
        shopRepository: InMemoryShopRepository(),
        appInfoPort: const _FakeAppInfoPort(),
      ),
    );
    await tester.pump();

    // Let the failed load and the app's follow-up run without a frame, so
    // the warning is still waiting for the next frame.
    repository.gate!.complete();
    await _flushMicrotasks();
    expect(settings.loadFailed, isTrue);
    // A retry succeeds before that frame: the stale warning must not appear.
    repository.loadException = null;
    await settings.load();
    expect(settings.loadFailed, isFalse);
    await _finishAsyncWork(tester);

    expect(find.text(l10nDe.settingsLoadWarning), findsNothing);
    expect(_measurementButton(tester).onPressed, isNotNull);
  });

  testWidgets('a failed load is announced once the app is shown', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository()
      ..loadException = Exception('storage unavailable')
      ..gate = Completer<void>();
    await tester.pumpWidget(_app(MonitorHarness(), repository: repository));
    await tester.pump();

    repository.gate!.complete();
    await _finishAsyncWork(tester);

    expect(find.text(l10nDe.settingsLoadWarning), findsOneWidget);
  });
}

void _pendingNavigationTests() {
  testWidgets('leaving the app while measuring stops for navigation is safe', (
    tester,
  ) async {
    final monitor = MonitorHarness();
    await tester.pumpWidget(_app(monitor));
    await _finishAsyncWork(tester);
    await tester.tap(find.text(l10nDe.measureStart));
    await _finishAsyncWork(tester);
    expect(monitor.source.recordingSession, isNotNull);

    final stopGate = monitor.source.stopGate = Completer<void>();
    await tester.tap(find.byTooltip(l10nDe.actionSettings));
    await _finishWithRealAsync(tester);
    expect(monitor.state.status, MonitorStatus.stopping);
    expect(monitor.source.stopCalls, 1);
    expect(find.byType(SettingsPage), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    stopGate.complete();
    await _finishAsyncWork(tester);

    expect(tester.takeException(), isNull);
    expect(monitor.source.recordingSession, isNull);
    expect(monitor.source.startCalls, [1]);
  });

  testWidgets('leaving the app during a settings retry cancels navigation', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository()
      ..loadException = Exception('storage unavailable');
    final monitor = MonitorHarness();
    await tester.pumpWidget(_app(monitor, repository: repository));
    await _finishAsyncWork(tester);
    expect(find.text(l10nDe.settingsLoadWarning), findsOneWidget);

    repository
      ..loadException = null
      ..gate = Completer<void>();
    await tester.tap(find.byTooltip(l10nDe.actionSettings));
    await tester.pump();
    expect(find.byType(SettingsPage), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    repository.gate!.complete();
    await _finishAsyncWork(tester);

    expect(tester.takeException(), isNull);
  });
}

RaumfreundApp _app(
  MonitorHarness monitor, {
  InMemorySettingsRepository? repository,
}) => RaumfreundApp(
  settingsController: SettingsController(
    repository ?? InMemorySettingsRepository(),
  ),
  monitorController: monitor.controller,
  shopRepository: InMemoryShopRepository(),
  appInfoPort: const _FakeAppInfoPort(),
);

FilledButton _measurementButton(WidgetTester tester) =>
    tester.widget(find.widgetWithText(FilledButton, l10nDe.measureStart));

/// Stopping a live measurement cancels a real stream subscription whose
/// future completes outside of FakeAsync, so the test must let real time pass.
Future<void> _finishWithRealAsync(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await _finishAsyncWork(tester);
}

/// Runs pending microtasks only; no frame is rendered in between.
Future<void> _flushMicrotasks() async {
  for (var i = 0; i < 50; i++) {
    await Future<void>.value();
  }
}

Future<void> _finishAsyncWork(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

final class _FakeAppInfoPort implements AppInfoPort {
  const _FakeAppInfoPort();

  @override
  Future<AppInfo> load() async =>
      const AppInfo(versionName: '0.1.0', buildNumber: 12, gitCommit: 'test');
}
