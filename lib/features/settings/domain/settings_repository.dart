// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'app_settings.dart';

/// Persistent storage of [AppSettings].
abstract interface class SettingsRepository {
  /// Loads validated settings. Missing or invalid fields in a readable schema
  /// fall back to [AppSettings.defaults]. A malformed snapshot or a version
  /// below 1 counts as absent and yields the defaults, so the next [save]
  /// replaces it. A newer or unmigratable schema and storage failures throw,
  /// so callers can avoid overwriting data they cannot read.
  Future<AppSettings> load();

  /// Persists [settings]. Throws on storage failure.
  Future<void> save(AppSettings settings);
}
