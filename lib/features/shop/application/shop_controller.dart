// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'package:flutter/foundation.dart';

import '../domain/kitty_accessory.dart';
import '../domain/pet_kind.dart';
import '../domain/season.dart';
import '../domain/seasonal_item.dart';
import '../domain/shop_repository.dart';
import '../domain/star_wallet.dart';

/// Holds the child's [StarWallet] for the UI and keeps it persisted.
///
/// Operations change the wallet immediately (so rapid taps and earned
/// stars always build on the latest state) and are then written in the
/// background. Saves are serialized and coalesced: each one writes the
/// newest wallet. A failed save never throws; it sets [saveFailed], keeps
/// the in-memory wallet (a star earned must not vanish from the screen) and
/// is retried together with the next change. Use [flush] to await pending
/// saves.
///
/// Until [load] has succeeded, [wallet] only holds the stars earned so far
/// and every other change is refused ([PurchaseFailure.notReady] / false),
/// because it would act on data the child has not seen yet. Nothing is
/// saved before that: a failed [load] (storage unavailable, [loadFailed])
/// must never lead to stored stars being overwritten. Stars keep being
/// earned in memory; a later successful [load] merges them into the stored
/// wallet and saves once. ([isLoading] is true only until the first attempt
/// has finished.)
///
/// The [season] is fixed for the controller's lifetime (one app session). A
/// successful load reconciles the stored wallet with it before anyone sees
/// the wallet (expired or stale-year seasonal selections are cleared, see
/// [StarWallet.reconciled]) and saves the cleanup.
final class ShopController extends ChangeNotifier {
  /// Creates a controller backed by [_repository] for [season] (default: the
  /// season of the current local date, evaluated once here).
  ShopController(this._repository, {SeasonSnapshot? season})
    : season = season ?? SeasonSnapshot.fromDate(DateTime.now());

  final ShopRepository _repository;

  /// Season of this session; never re-evaluated.
  final SeasonSnapshot season;

  StarWallet _wallet = StarWallet.empty();
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _isSaving = false;
  bool _saveFailed = false;
  bool _disposed = false;
  bool _loaded = false;
  int _unsavedStars = 0;
  int _levelUpSequence = 0;
  int _revision = 0;
  int _savedRevision = 0;
  Future<void>? _loading;
  Future<void> _saveQueue = Future<void>.value();

  /// Current stars and inventory.
  StarWallet get wallet => _wallet;

  /// Changes only when newly earned stars cross a level after loading.
  int get levelUpSequence => _levelUpSequence;

  /// True until the first [load] has completed.
  bool get isLoading => _isLoading;

  /// Whether loading threw (an empty wallet is used then).
  bool get loadFailed => _loadFailed;

  /// Whether stored stars and inventory have been loaded successfully.
  /// Purchases, equipment changes and reset are allowed only then.
  bool get isReady => _loaded;

  /// Whether a save is in progress.
  bool get isSaving => _isSaving;

  /// Whether the most recent save failed.
  bool get saveFailed => _saveFailed;

  /// Loads the stored wallet. Repeated calls share the first load.
  Future<void> load() => _loading ??= _load();

  /// Adds [stars] (> 0), e.g. one quiet-minute star from the monitor.
  void earn(int stars) {
    final next = _wallet.earn(stars);
    if (_loaded && next.level > _wallet.level) _levelUpSequence++;
    if (!_loaded) _unsavedStars += stars;
    _apply(next);
  }

  /// Buys [item]; the result says why it failed, if it did.
  PurchaseResult buy(KittyAccessory item) {
    if (!_loaded) {
      return PurchaseResult.failed(_wallet, PurchaseFailure.notReady);
    }
    final result = _wallet.buy(item);
    if (result.isSuccess) _apply(result.wallet);
    return result;
  }

  /// Buys seasonal [item]; the wallet rejects it off season, when already
  /// owned, without its parent item or without enough stars.
  PurchaseResult buySeasonal(SeasonalItem item) {
    if (!_loaded) {
      return PurchaseResult.failed(_wallet, PurchaseFailure.notReady);
    }
    final result = _wallet.buySeasonal(item, season);
    if (result.isSuccess) _apply(result.wallet);
    return result;
  }

  /// Switches seasonal [item] on or off (see [StarWallet.toggleSeasonal]).
  /// Returns false if that is not allowed or the wallet is not loaded.
  bool toggleSeasonal(SeasonalItem item) {
    if (!_loaded) return false;
    final next = _wallet.toggleSeasonal(item, season);
    if (identical(next, _wallet)) return false;
    _apply(next);
    return true;
  }

  /// Puts an owned [item] on or takes it off. Returns false if it is not
  /// owned (or the wallet is not loaded).
  bool toggleEquipped(KittyAccessory item) {
    if (!_loaded || !_wallet.owned.contains(item)) return false;
    _apply(
      _wallet.equipped.contains(item)
          ? _wallet.unequip(item)
          : _wallet.equip(item),
    );
    return true;
  }

  /// Selects a pet that is selectable in [season] (the reindeer only in
  /// winter, for free) after the stored wallet has loaded.
  bool selectPet(PetKind pet) {
    if (!_loaded || !_wallet.canSelectPet(pet, season)) return false;
    final next = _wallet.selectPet(pet, season: season);
    if (next != _wallet) _apply(next);
    return true;
  }

  /// Teacher reset: clears stars and items. Returns false while loading.
  bool resetAll() {
    if (!_loaded) return false;
    _apply(_wallet.reset());
    return true;
  }

  /// Retries what failed earlier: loads the wallet if that has not worked
  /// yet, otherwise saves again if the last save failed. Call it when the app
  /// resumes or the shop opens. Completes when the retry has finished.
  Future<void> retryPending() async {
    if (!_loaded) return load();
    if (_revision != _savedRevision) _enqueueSave();
    return flush();
  }

  /// Completes when all pending saves have finished.
  Future<void> flush() => _saveQueue;

  /// Hides a shown save error.
  void clearSaveError() {
    if (!_saveFailed) return;
    _saveFailed = false;
    _notify();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }

  void _apply(StarWallet wallet) {
    _wallet = wallet;
    _notify();
    if (_loaded) _scheduleSave();
  }

  Future<void> _load() async {
    var succeeded = false;
    try {
      final loaded = await _repository.load();
      // Reconcile before publishing, so no listener sees expired content.
      final reconciled = loaded.reconciled(season);
      _wallet = _unsavedStars > 0 ? reconciled.earn(_unsavedStars) : reconciled;
      _loaded = true;
      _loadFailed = false;
      if (_unsavedStars > 0 || !identical(reconciled, loaded)) {
        _scheduleSave();
      }
      _unsavedStars = 0;
      succeeded = true;
    } on Exception {
      // Storage unavailable or data from a newer app version: keep what is
      // stored untouched (nothing is saved) and allow a retry.
    } finally {
      // Also runs for an Error, so the state never hangs in "loading".
      if (!succeeded) {
        _loadFailed = true;
        _loading = null;
      }
      _isLoading = false;
      _notify();
    }
  }

  void _scheduleSave() {
    _revision++;
    _enqueueSave();
  }

  void _enqueueSave() {
    _saveQueue = _saveQueue.then<void>((_) => _save()).onError<Object>((
      error,
      stack,
    ) {
      // Keep the queue alive after an unexpected failure, but report it.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'raumfreund shop',
          context: ErrorDescription('while saving the star wallet'),
        ),
      );
    });
  }

  Future<void> _save() async {
    final revision = _revision;
    if (revision == _savedRevision) return; // a later save covered it
    _isSaving = true;
    _notify();
    var succeeded = false;
    try {
      await _repository.save(_wallet);
      _savedRevision = revision;
      succeeded = true;
    } on Exception {
      // Reported through saveFailed; retried by retryPending.
    } finally {
      _saveFailed = !succeeded;
      _isSaving = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
