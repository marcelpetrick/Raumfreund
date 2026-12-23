// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The stored preferences of one device. They survive a restart of the app.
///
/// Answers the method-channel fallback of the shared_preferences plugin. On
/// Android the plugin uses JNI instead, which these tests do not cover.
final class DeviceStore {
  /// Creates the store and connects it to the plugin channel of [messenger].
  DeviceStore(TestDefaultBinaryMessenger messenger) {
    messenger.setMockMethodCallHandler(_channel, _onCall);
  }

  static const _channel = MethodChannel(
    'plugins.flutter.io/shared_preferences',
  );

  /// The plugin stores every key with this prefix.
  static const _prefix = 'flutter.';

  /// Stored values by the app's own keys.
  final Map<String, Object> values = {};

  /// Keys whose writes Android rejects.
  final Set<String> rejectedKeys = {};

  /// Every key the app ever wrote.
  final Set<String> writtenKeys = {};

  /// Whether reading the preferences fails.
  bool unreadable = false;

  /// The JSON object stored under [key].
  Map<String, Object?> json(String key) =>
      jsonDecode(values[key]! as String) as Map<String, Object?>;

  /// The stored settings.
  Map<String, Object?> get settings => json('settings.snapshot');

  /// The stored star wallet.
  Map<String, Object?> get wallet => json('shop.snapshot');

  /// Stores a wallet of the current format before the app starts.
  void putWallet({
    required int balance,
    int? totalEarned,
    int schemaVersion = 5,
    Map<String, Object> more = const {},
  }) => values['shop.snapshot'] = jsonEncode({
    'schemaVersion': schemaVersion,
    'balance': balance,
    'totalEarned': totalEarned ?? balance,
    ...more,
  });

  /// Stores settings of the current format; missing ones use the defaults.
  void putSettings(Map<String, Object> settings) =>
      values['settings.snapshot'] = jsonEncode({
        'settings.schemaVersion': 3,
        for (final MapEntry(:key, :value) in settings.entries)
          'settings.$key': value,
      });

  Future<Object?> _onCall(MethodCall call) async {
    if (call.method.startsWith('getAll')) {
      if (unreadable) throw PlatformException(code: 'unreadable');
      return {
        for (final MapEntry(:key, :value) in values.entries)
          '$_prefix$key': value,
      };
    }
    final arguments = call.arguments as Map<Object?, Object?>;
    final key = (arguments['key']! as String).substring(_prefix.length);
    writtenKeys.add(key);
    if (rejectedKeys.contains(key)) return false;
    values[key] = arguments['value']!;
    return true;
  }
}
