// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/features/settings/domain/app_language.dart';
import 'package:raumfreund/features/settings/domain/app_settings.dart';
import 'package:raumfreund/features/settings/infrastructure/preferences_store.dart';
import 'package:raumfreund/features/settings/infrastructure/shared_preferences_language_repository.dart';
import 'package:raumfreund/features/settings/infrastructure/shared_preferences_settings_repository.dart';
import 'package:raumfreund/features/shop/domain/kitty_accessory.dart';
import 'package:raumfreund/features/shop/domain/star_wallet.dart';
import 'package:raumfreund/features/shop/infrastructure/shared_preferences_shop_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Models the pinned plugin: the process cache takes the new value before
/// the platform answers and keeps it when the write fails.
final class _EagerCachePreferences extends Fake implements SharedPreferences {
  _EagerCachePreferences([Map<String, Object>? initial])
    : cache = {...?initial};

  final Map<String, Object> cache;
  final Set<String> rejectedKeys = {};
  final Set<String> throwingKeys = {};

  /// When set, platform writes wait for it.
  Completer<void>? gate;

  /// Keys in the order their platform writes started.
  final List<String> started = [];

  @override
  Object? get(String key) => cache[key];

  @override
  Future<bool> setInt(String key, int value) => _set(key, value);

  @override
  Future<bool> setBool(String key, bool value) => _set(key, value);

  @override
  Future<bool> setString(String key, String value) => _set(key, value);

  Future<bool> _set(String key, Object value) async {
    cache[key] = value;
    started.add(key);
    await gate?.future;
    if (throwingKeys.contains(key)) throw const FormatException('disk full');
    return !rejectedKeys.contains(key);
  }
}

void main() {
  group('failed writes', _failedWriteTests);
  group('write order', _orderTests);
  group('repositories', _repositoryTests);
}

void _failedWriteTests() {
  test('a rejected write keeps reporting the previous value', () async {
    final prefs = _EagerCachePreferences({'k': 1})..rejectedKeys.add('k');
    final store = SharedPreferencesStore(prefs);
    expect(await store.writeInt('k', 2), isFalse);
    expect(prefs.cache['k'], 2, reason: 'the plugin cache is polluted');
    expect(store.read('k'), 1);
  });

  test('a throwing write keeps reporting an absent value', () async {
    final prefs = _EagerCachePreferences()..throwingKeys.add('k');
    final store = SharedPreferencesStore(prefs);
    await expectLater(store.writeBool('k', value: true), throwsFormatException);
    expect(store.read('k'), isNull);
  });

  test('repeated failures keep the last durable value', () async {
    final prefs = _EagerCachePreferences({'k': 'a'})..rejectedKeys.add('k');
    final store = SharedPreferencesStore(prefs);
    expect(await store.writeString('k', 'b'), isFalse);
    expect(await store.writeString('k', 'c'), isFalse);
    expect(store.read('k'), 'a');
  });

  test('a later successful write reports the new value', () async {
    final prefs = _EagerCachePreferences({'k': 'a'})..rejectedKeys.add('k');
    final store = SharedPreferencesStore(prefs);
    expect(await store.writeString('k', 'b'), isFalse);
    prefs.rejectedKeys.clear();
    expect(await store.writeString('k', 'c'), isTrue);
    expect(store.read('k'), 'c');
  });

  test('other keys are not affected by a failed write', () async {
    final prefs = _EagerCachePreferences({'k': 1, 'other': 5})
      ..rejectedKeys.add('k');
    final store = SharedPreferencesStore(prefs);
    expect(await store.writeInt('k', 2), isFalse);
    expect(await store.writeInt('other', 6), isTrue);
    expect(store.read('other'), 6);
    expect(store.read('k'), 1);
  });
}

void _orderTests() {
  test('a pending write is not reported before it succeeds', () async {
    final prefs = _EagerCachePreferences({'k': 1})..gate = Completer<void>();
    final store = SharedPreferencesStore(prefs);
    final pending = store.writeInt('k', 2);
    await pumpEventQueue();
    expect(prefs.started, ['k']);
    expect(store.read('k'), 1);
    prefs.gate!.complete();
    expect(await pending, isTrue);
    expect(store.read('k'), 2);
  });

  test('writes run one after another, also after a failure', () async {
    final prefs = _EagerCachePreferences()
      ..gate = Completer<void>()
      ..throwingKeys.add('a');
    final store = SharedPreferencesStore(prefs);
    final first = store.writeString('a', 'x');
    final second = store.writeString('b', 'y');
    await pumpEventQueue();
    expect(prefs.started, ['a']);
    prefs.gate!.complete();
    await expectLater(first, throwsFormatException);
    expect(await second, isTrue);
    expect(prefs.started, ['a', 'b']);
    expect(store.read('a'), isNull);
    expect(store.read('b'), 'y');
  });
}

void _repositoryTests() {
  final changed = AppSettings.defaults.copyWith(calibrationCorrectionDb: 7);

  test('settings: a failed save is not loaded back', () async {
    final prefs = _EagerCachePreferences();
    final store = SharedPreferencesStore(prefs);
    final repository = SharedPreferencesSettingsRepository(
      openStore: () async => store,
    );
    await repository.save(AppSettings.defaults);
    prefs.rejectedKeys.add(SharedPreferencesSettingsRepository.snapshotKey);
    await expectLater(
      repository.save(changed),
      throwsA(isA<SettingsStorageException>()),
    );
    expect(await repository.load(), AppSettings.defaults);
  });

  test('language: a failed save is not loaded back', () async {
    final prefs = _EagerCachePreferences()
      ..throwingKeys.add(SharedPreferencesLanguageRepository.languageKey);
    final repository = SharedPreferencesLanguageRepository(
      openStore: () async => SharedPreferencesStore(prefs),
    );
    await expectLater(
      repository.save(AppLanguage.english),
      throwsA(isA<SettingsStorageException>()),
    );
    expect(await repository.load(), AppLanguage.german);
  });

  test('wallet: a failed save is not loaded back', () async {
    final prefs = _EagerCachePreferences();
    final repository = SharedPreferencesShopRepository(
      openStore: () async => SharedPreferencesStore(prefs),
    );
    final before = StarWallet(balance: 3);
    await repository.save(before);
    prefs.rejectedKeys.add(SharedPreferencesShopRepository.snapshotKey);
    await expectLater(
      repository.save(StarWallet(balance: 1, owned: {KittyAccessory.bow})),
      throwsA(isA<ShopStorageException>()),
    );
    expect(await repository.load(), before);
  });
}
