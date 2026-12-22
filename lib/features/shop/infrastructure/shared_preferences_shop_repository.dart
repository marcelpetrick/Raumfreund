// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:convert';

import '../../settings/infrastructure/preferences_store.dart';
import '../domain/kitty_accessory.dart';
import '../domain/pet_kind.dart';
import '../domain/seasonal_item.dart';
import '../domain/shop_repository.dart';
import '../domain/star_wallet.dart';

/// Thrown by [SharedPreferencesShopRepository] when the wallet could not be
/// stored, or when the storage could not be opened or read.
final class ShopStorageException implements Exception {
  /// Creates the exception.
  const ShopStorageException(this.message, [this.cause]);

  /// What failed (no user data).
  final String message;

  /// Underlying error, if any.
  final Object? cause;

  @override
  String toString() => 'ShopStorageException: $message';
}

/// Thrown by [SharedPreferencesShopRepository.load] when the stored wallet was
/// written by a newer app version and cannot be interpreted safely.
///
/// Distinct from corrupt data (decided policy: empty wallet): the data is
/// valid for a later release, so it must not be replaced. The shop controller
/// treats it like a failed load and never saves over it.
final class ShopNewerSchemaException extends ShopStorageException {
  /// Creates the exception for the found [version].
  const ShopNewerSchemaException(int version)
    : super('stored wallet has newer schema version $version');
}

/// Versioned, validating persistence of the [StarWallet] in
/// SharedPreferences, in its own `shop.` key namespace.
///
/// Balance and inventory belong together, so they are written as one JSON
/// snapshot under [snapshotKey] (atomic replace). The snapshot holds the
/// balance, lifetime earned stars, owned and equipped item names, the selected
/// pet and the schema version, plus four winter fields: owned and equipped
/// seasonal item ids, and, only while they apply, the season year of the
/// selection and the pet to return to. Nothing else is stored, and it never
/// leaves the device.
///
/// Loading follows the settings policy for *bad data* and throws for
/// *unavailable or unreadable storage* and for *newer data*, so the caller
/// never mistakes those for an empty wallet and overwrites stored stars:
///
/// * Storage that cannot be opened or read: [ShopStorageException]. The
///   stored data may be perfectly fine.
/// * A *newer* schema version (e.g. after an app downgrade):
///   [ShopNewerSchemaException]. The stored data stays untouched.
/// * Every field is validated on its own: a missing, mistyped or negative
///   balance becomes 0; unknown item names are ignored; equipped items that
///   are not owned are dropped.
/// * A malformed lifetime total is reconstructed from the balance and the
///   prices of owned items; a total below the balance is repaired to it.
/// * Unknown or still-locked pet selections fall back to Mia.
/// * Owned seasonal ids this version does not know are kept in the wallet
///   and written back unchanged, so they are never lost silently; unknown
///   equipped ids, non-string entries and inconsistent equipment are dropped
///   (selection only, never ownership). A mistyped year or prior pet is
///   ignored; the controller's reconciliation then clears the selection.
/// * An *older* version loads an empty wallet on purpose: with version 5 all
///   children start afresh (owner decision 2026-12-21). The first change
///   then replaces the old snapshot. A later version that must keep the
///   stars has to migrate version 5 explicitly.
/// * Unreadable JSON and a missing or non-integer version are genuinely
///   corrupt and load an empty wallet as well (decided policy).
final class SharedPreferencesShopRepository implements ShopRepository {
  /// Creates the repository; [openStore] defaults to the real
  /// SharedPreferences.
  SharedPreferencesShopRepository({
    Future<PreferencesStore> Function()? openStore,
  }) : _openStore = openStore ?? SharedPreferencesStore.open;

  /// Current schema version written by [save].
  static const int schemaVersion = 5;

  /// Storage key of the snapshot.
  static const String snapshotKey = 'shop.snapshot';

  final Future<PreferencesStore> Function() _openStore;
  Future<PreferencesStore>? _store;

  @override
  Future<StarWallet> load() async {
    try {
      final store = await _storeOnce();
      return decode(store.read(snapshotKey));
    } on ShopStorageException {
      rethrow;
    } on Exception catch (error) {
      throw ShopStorageException('storage unavailable', error);
    }
  }

  @override
  Future<void> save(StarWallet wallet) async {
    final PreferencesStore store;
    try {
      store = await _storeOnce();
    } on Exception catch (error) {
      throw ShopStorageException('storage unavailable', error);
    }
    final bool ok;
    try {
      ok = await store.writeString(snapshotKey, jsonEncode(encode(wallet)));
    } on Exception catch (error) {
      throw ShopStorageException('writing the wallet failed', error);
    }
    if (!ok) {
      throw const ShopStorageException('writing the wallet was rejected');
    }
  }

  /// The JSON map written by [save].
  static Map<String, Object> encode(StarWallet wallet) => {
    'schemaVersion': schemaVersion,
    'balance': wallet.balance,
    'totalEarned': wallet.totalEarned,
    'selectedPet': wallet.selectedPet.name,
    'owned': [for (final item in wallet.owned) item.name],
    'equipped': [for (final item in wallet.equipped) item.name],
    'ownedSeasonal': [
      for (final item in wallet.ownedSeasonal) item.id,
      ...wallet.unknownSeasonalIds,
    ],
    'equippedSeasonal': [for (final item in wallet.equippedSeasonal) item.id],
    'seasonYear': ?wallet.seasonYear,
    if (wallet.priorPet case final pet?) 'priorPet': pet.name,
  };

  /// Builds a valid wallet from the raw stored value (see class comment);
  /// throws [ShopNewerSchemaException] for newer data.
  static StarWallet decode(Object? raw) {
    final data = _parse(raw);
    if (data == null) return StarWallet.empty();
    final version = data['schemaVersion'];
    if (version is int && version > schemaVersion) {
      throw ShopNewerSchemaException(version);
    }
    // Corrupt, or stored before the fresh start of version 5.
    if (version != schemaVersion) return StarWallet.empty();
    final balance = data['balance'];
    final totalEarned = data['totalEarned'];
    final ownedSeasonalIds = _ids(data['ownedSeasonal']);
    final seasonYear = data['seasonYear'];
    return StarWallet.sanitized(
      balance: balance is int && balance > 0 ? balance : 0,
      owned: _items(data['owned']),
      equipped: _items(data['equipped']),
      totalEarned: totalEarned is int && totalEarned >= 0 ? totalEarned : null,
      selectedPet: _pet(data['selectedPet']) ?? PetKind.mia,
      ownedSeasonal: _seasonal(ownedSeasonalIds),
      equippedSeasonal: _seasonal(_ids(data['equippedSeasonal'])),
      unknownSeasonalIds: ownedSeasonalIds,
      seasonYear: seasonYear is int ? seasonYear : null,
      priorPet: _pet(data['priorPet']),
    );
  }

  static Map<String, dynamic>? _parse(Object? raw) {
    if (raw is! String) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static Set<KittyAccessory> _items(Object? raw) {
    if (raw is! List<Object?>) return {};
    final byName = {for (final item in KittyAccessory.values) item.name: item};
    return {for (final name in raw) ?byName[name]};
  }

  static Set<String> _ids(Object? raw) =>
      raw is List<Object?> ? raw.whereType<String>().toSet() : {};

  static Set<SeasonalItem> _seasonal(Set<String> ids) => {
    for (final id in ids) ?SeasonalItem.byId(id),
  };

  static PetKind? _pet(Object? raw) => PetKind.values.asNameMap()[raw];

  Future<PreferencesStore> _storeOnce() async {
    final pending = _store ??= _openStore();
    try {
      return await pending;
    } on Exception {
      _store = null; // allow a retry on the next call
      rethrow;
    }
  }
}
