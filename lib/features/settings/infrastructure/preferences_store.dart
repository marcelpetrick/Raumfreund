// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:shared_preferences/shared_preferences.dart';

/// Minimal key-value storage used by the settings, language and shop
/// repositories.
///
/// Kept this narrow so the repositories' validation, migration and error
/// handling can be tested against a fake (including writes that report
/// failure), independent of the shared_preferences plugin.
abstract interface class PreferencesStore {
  /// Raw stored value of [key] (any type) or null if absent.
  Object? read(String key);

  /// Writes an int; returns false if the platform rejected the write.
  Future<bool> writeInt(String key, int value);

  /// Writes a bool; returns false if the platform rejected the write.
  Future<bool> writeBool(String key, {required bool value});

  /// Writes a string; returns false if the platform rejected the write.
  Future<bool> writeString(String key, String value);
}

/// [PreferencesStore] backed by Android SharedPreferences.
///
/// The pinned plugin stores a value in its process-wide cache before the
/// platform write completes and keeps it when the write fails, so a plain
/// read could report an unsaved value as durable until the app restarts.
/// This store therefore runs its writes one at a time and, from the start of
/// a write until it is confirmed, reports the key's last durable value
/// (including "absent"). After a rejected or failed write that value stays
/// in effect until a later write of the key succeeds. A platform write that
/// never completes blocks the later writes of this store until the app
/// restarts; reads keep returning the last durable values.
///
/// Each key is owned by exactly one store: the settings, language and shop
/// repositories each open their own store and write disjoint keys.
final class SharedPreferencesStore implements PreferencesStore {
  /// Wraps an opened [SharedPreferences] instance.
  SharedPreferencesStore(this._preferences);

  /// Opens the app's SharedPreferences.
  static Future<PreferencesStore> open() async =>
      SharedPreferencesStore(await SharedPreferences.getInstance());

  final SharedPreferences _preferences;

  /// Last durable value of every key whose newest write is pending or failed.
  final Map<String, Object?> _durable = {};

  /// Completes when the most recently queued write has finished.
  Future<void> _lastWrite = Future<void>.value();

  @override
  Object? read(String key) =>
      _durable.containsKey(key) ? _durable[key] : _preferences.get(key);

  @override
  Future<bool> writeInt(String key, int value) =>
      _enqueue(key, () => _preferences.setInt(key, value));

  @override
  Future<bool> writeBool(String key, {required bool value}) =>
      _enqueue(key, () => _preferences.setBool(key, value));

  @override
  Future<bool> writeString(String key, String value) =>
      _enqueue(key, () => _preferences.setString(key, value));

  Future<bool> _enqueue(String key, Future<bool> Function() write) {
    final result = _lastWrite.then((_) => _guarded(key, write));
    // The caller receives the outcome through [result]; the queue only needs
    // to know that the write has finished, successfully or not.
    _lastWrite = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<bool> _guarded(String key, Future<bool> Function() write) async {
    _durable.putIfAbsent(key, () => _preferences.get(key));
    final ok = await write();
    if (ok) _durable.remove(key);
    return ok;
  }
}
