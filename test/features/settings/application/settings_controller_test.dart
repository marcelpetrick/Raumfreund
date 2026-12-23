// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/monitor/domain/thresholds.dart';
import 'package:raumfreund/features/settings/application/settings_controller.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';

import '../../../fakes/in_memory_settings_repository.dart';
import '../../../fakes/settle.dart';

final AppSettings custom = AppSettings.defaults.copyWith(
  thresholds: Thresholds(yellowDb: 50, redDb: 70),
  calibrationCorrectionDb: 4,
  alarmDelaySeconds: 30,
);

void main() {
  late InMemorySettingsRepository repository;
  late SettingsController controller;
  late int notifications;

  setUp(() {
    repository = InMemorySettingsRepository(custom);
    controller = SettingsController(repository);
    notifications = 0;
    controller.addListener(() => notifications++);
  });

  test('has the defaults until loaded', () async {
    expect(controller.settings, AppSettings.defaults);
    await controller.load();
    expect(controller.loadFailed, isFalse);
    expect(controller.settings, custom);
    expect(notifications, 1);
  });

  test('repeated load calls share one load', () async {
    repository.gate = Completer<void>();
    final first = controller.load();
    final second = controller.load();
    expect(identical(first, second), isTrue);
    repository.gate!.complete();
    await first;
    expect(notifications, 1);
  });

  test('a failing load keeps defaults and flags it', () async {
    repository.loadException = const FormatException('broken');
    await controller.load();
    expect(controller.loadFailed, isTrue);
    expect(controller.settings, AppSettings.defaults);
    expect(notifications, 1);
  });

  test('save stores and exposes the new settings', () async {
    await controller.load();
    final edited = custom.copyWith(alarmDelaySeconds: 12);
    final seen = <AppSettings>[];
    controller.addListener(() => seen.add(controller.settings));
    expect(await controller.save(edited), isTrue);
    expect(controller.settings, edited);
    expect(repository.stored, edited);
    expect(seen, [edited]);
  });

  test('a failing save keeps the old settings and reports it', () async {
    await controller.load();
    repository.saveException = const FormatException('disk');
    expect(await controller.save(AppSettings.defaults), isFalse);
    expect(controller.settings, custom);
    expect(repository.stored, custom);
  });

  test('the alarm delay is loaded, saved and kept on failure', () async {
    await controller.load();
    expect(controller.settings.alarmDelaySeconds, 30);
    final faster = custom.copyWith(alarmDelaySeconds: 5);
    expect(await controller.save(faster), isTrue);
    expect(repository.stored.alarmDelaySeconds, 5);
    repository.saveException = const FormatException('disk');
    expect(await controller.save(AppSettings.defaults), isFalse);
    expect(controller.settings.alarmDelaySeconds, 5);
  });

  test('saves are serialized in call order', () async {
    await controller.load();
    repository.gate = Completer<void>();
    final first = controller.save(custom);
    final second = controller.save(AppSettings.defaults);
    await settle();
    expect(repository.saveCalls, 1);
    repository.gate!.complete();
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(repository.stored, AppSettings.defaults);
    expect(controller.settings, AppSettings.defaults);
  });

  _loadRecoveryTest();

  _disposeTest();
}

void _disposeTest() {
  test('dispose is idempotent and silences late completions', () async {
    final repository = InMemorySettingsRepository(custom)
      ..gate = Completer<void>();
    final controller = SettingsController(repository);
    var notifications = 0;
    controller.addListener(() => notifications++);
    final loading = controller.load();
    controller
      ..dispose()
      ..dispose();
    repository.gate!.complete();
    await loading;
    expect(notifications, 0);
    expect(controller.settings, custom);
  });
}

void _loadRecoveryTest() {
  test('failed load blocks writes until a fresh successful load', () async {
    final repository = InMemorySettingsRepository(custom)
      ..loadException = const FormatException('unavailable');
    final controller = SettingsController(repository);
    await controller.load();
    expect(controller.loadFailed, isTrue);
    expect(await controller.save(AppSettings.defaults), isFalse);
    expect(repository.saveCalls, 0);
    expect(repository.stored, custom);
    repository.loadException = null;
    await controller.load();
    expect(controller.loadFailed, isFalse);
    expect(controller.settings, custom);
    expect(await controller.save(custom), isTrue);
    controller.dispose();
  });
}
