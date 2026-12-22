// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'star_wallet.dart';

/// Persistent storage of the [StarWallet].
abstract interface class ShopRepository {
  /// Loads a valid wallet. Missing or corrupt data falls back to an empty
  /// wallet (per field where possible), and data of an older schema loads an
  /// empty wallet.
  ///
  /// Throws for data of a newer schema and for unavailable storage: the
  /// stored stars may be fine, so callers must not [save] over them until a
  /// later load succeeds.
  Future<StarWallet> load();

  /// Persists [wallet]. Throws on storage failure.
  Future<void> save(StarWallet wallet);
}
