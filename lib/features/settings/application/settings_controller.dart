// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter/foundation.dart';

import '../domain/app_settings.dart';
import '../domain/settings_repository.dart';

/// Holds the current [AppSettings] for the UI: loads them once at startup
/// and saves edits.
///
/// Until [load] has succeeded, [settings] are the defaults. Saves are
/// serialized; a failed save keeps the previous settings.
final class SettingsController extends ChangeNotifier {
  /// Creates a controller backed by the given settings repository.
  SettingsController(this._repository);

  final SettingsRepository _repository;

  AppSettings _settings = AppSettings.defaults;
  bool _loadFailed = false;
  bool _disposed = false;
  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _saveQueue = Future<void>.value();

  /// Current (last loaded or successfully saved) settings.
  AppSettings get settings => _settings;

  /// Whether loading threw (defaults are used then).
  bool get loadFailed => _loadFailed;

  /// Loads the stored settings. Calls share a pending or successful load;
  /// a failed load can be retried.
  Future<void> load() => _loading ??= _load();

  /// Persists [settings]; returns whether it worked. On failure the current
  /// settings stay unchanged.
  Future<bool> save(AppSettings settings) {
    final result = _saveQueue.then((_) => _save(settings));
    _saveQueue = result;
    return result;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _settings = await _repository.load();
      _loaded = true;
      _loadFailed = false;
    } on Exception {
      // Storage unavailable or data of a newer version: keep it untouched
      // (nothing is saved) and allow a retry.
      _loadFailed = true;
      _loading = null;
    }
    _notify();
  }

  Future<bool> _save(AppSettings settings) async {
    if (!_loaded) return false;
    try {
      await _repository.save(settings);
    } on Exception {
      return false;
    }
    _settings = settings;
    _notify();
    return true;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
