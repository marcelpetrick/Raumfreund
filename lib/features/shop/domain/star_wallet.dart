// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'kitty_accessory.dart';
import 'pet_kind.dart';
import 'season.dart';
import 'seasonal_item.dart';

/// Why [StarWallet.buy] did not buy an item.
enum PurchaseFailure {
  /// The item is already in the inventory; purchases are one-time.
  alreadyOwned,

  /// The balance is lower than the price.
  notEnoughStars,

  /// The wallet is not loaded yet (reported by the shop controller only).
  notReady,

  /// Seasonal content outside its season.
  outOfSeason,

  /// The item needs another item (e.g. the tree) that is not owned yet.
  missingPrerequisite,
}

/// Result of [StarWallet.buy] and [StarWallet.buySeasonal]: the new wallet, or the reason it failed.
final class PurchaseResult {
  const PurchaseResult._(this.wallet, this.failure);

  /// A successful purchase leading to [wallet].
  const PurchaseResult.bought(StarWallet wallet) : this._(wallet, null);

  /// A refused purchase; [wallet] is the unchanged wallet.
  const PurchaseResult.failed(StarWallet wallet, PurchaseFailure failure)
    : this._(wallet, failure);

  /// Wallet after the operation (unchanged on failure).
  final StarWallet wallet;

  /// Reason of the failure, null on success.
  final PurchaseFailure? failure;

  /// Whether the item was bought.
  bool get isSuccess => failure == null;
}

/// Immutable stars balance plus inventory of the child's shop.
///
/// Invariants (enforced in the constructor): the balance is not negative,
/// every equipped item is owned, the selected pet is unlocked, an equipped
/// seasonal item's parent is equipped too and the prior pet is an unlocked
/// regular pet. All operations return new values, so the wallet is trivially
/// safe to share and to compare in tests. Pure domain code: no Flutter, no
/// storage, no clock; seasonal rules take the session's [SeasonSnapshot].
///
/// Seasonal ownership is permanent (only the teacher reset clears it). The
/// seasonal *selection* (reindeer, equipped seasonal items) belongs to the
/// season [seasonYear]; [reconciled] clears it off season or in a later year.
final class StarWallet {
  /// Creates a wallet; throws [ArgumentError] if an invariant is violated.
  ///
  /// [seasonYear] is kept only while a seasonal selection is active and
  /// [priorPet] only while the reindeer is selected, so equal states compare
  /// equal.
  StarWallet({
    this.balance = 0,
    int? totalEarned,
    this.selectedPet = PetKind.mia,
    Set<KittyAccessory> owned = const {},
    Set<KittyAccessory> equipped = const {},
    Set<SeasonalItem> ownedSeasonal = const {},
    Set<SeasonalItem> equippedSeasonal = const {},
    Set<String> unknownSeasonalIds = const {},
    int? seasonYear,
    PetKind? priorPet,
  }) : totalEarned =
           totalEarned ?? _reconstructedTotal(balance, owned, ownedSeasonal),
       owned = Set.unmodifiable(owned),
       equipped = Set.unmodifiable(equipped),
       ownedSeasonal = Set.unmodifiable(ownedSeasonal),
       equippedSeasonal = Set.unmodifiable(equippedSeasonal),
       unknownSeasonalIds = Set.unmodifiable(unknownSeasonalIds),
       seasonYear =
           selectedPet == PetKind.reindeer || equippedSeasonal.isNotEmpty
           ? seasonYear
           : null,
       priorPet = selectedPet == PetKind.reindeer ? priorPet : null {
    _validate();
  }

  /// A wallet without stars and items.
  factory StarWallet.empty() => StarWallet();

  /// Repairing factory for persisted data; never throws. A negative balance
  /// becomes 0, equipped items that are not owned are dropped, a locked
  /// selected pet is replaced by Mia, an invalid prior pet is forgotten,
  /// seasonal equipment without its equipped parent is dropped, and ids the
  /// catalog knows are not kept as unknown.
  factory StarWallet.sanitized({
    required int balance,
    required Set<KittyAccessory> owned,
    required Set<KittyAccessory> equipped,
    int? totalEarned,
    PetKind selectedPet = PetKind.mia,
    Set<SeasonalItem> ownedSeasonal = const {},
    Set<SeasonalItem> equippedSeasonal = const {},
    Set<String> unknownSeasonalIds = const {},
    int? seasonYear,
    PetKind? priorPet,
  }) {
    final safeBalance = balance < 0 ? 0 : balance;
    final effectiveTotal = totalEarned == null
        ? _reconstructedTotal(safeBalance, owned, ownedSeasonal)
        : totalEarned < safeBalance
        ? safeBalance
        : totalEarned;
    final flockeUnlocked = _levelOf(effectiveTotal) >= flockeUnlockLevel;
    return StarWallet(
      balance: safeBalance,
      owned: owned,
      equipped: equipped.intersection(owned),
      totalEarned: effectiveTotal,
      selectedPet: selectedPet == PetKind.flocke && !flockeUnlocked
          ? PetKind.mia
          : selectedPet,
      ownedSeasonal: ownedSeasonal,
      equippedSeasonal: _repairedEquipment(
        equippedSeasonal.intersection(ownedSeasonal),
      ),
      unknownSeasonalIds: {
        for (final id in unknownSeasonalIds)
          if (SeasonalItem.byId(id) == null) id,
      },
      seasonYear: seasonYear,
      priorPet:
          priorPet == PetKind.mia ||
              (priorPet == PetKind.flocke && flockeUnlocked)
          ? priorPet
          : null,
    );
  }

  /// Validating factory for persisted data: null if an invariant is
  /// violated.
  static StarWallet? tryCreate({
    required int balance,
    required Set<KittyAccessory> owned,
    required Set<KittyAccessory> equipped,
  }) {
    if (balance < 0 || !owned.containsAll(equipped)) return null;
    return StarWallet(balance: balance, owned: owned, equipped: equipped);
  }

  /// Number of earned stars needed to advance each level.
  static const int starsPerLevel = 5;

  /// Flocke becomes available after ten earned stars.
  static const int flockeUnlockLevel = 3;

  /// Companion shown on the monitor; Flocke must be unlocked first.
  final PetKind selectedPet;

  /// Stars available to spend.
  final int balance;

  /// Bought items.
  final Set<KittyAccessory> owned;

  /// Items Mia currently wears; always a subset of [owned].
  final Set<KittyAccessory> equipped;

  /// Stars earned since the last reset, including those spent on items.
  ///
  /// When omitted on construction, the total is reconstructed from the
  /// balance and item prices for migration from the original wallet format.
  /// Purchases never change it, so spending stars on seasonal items cannot
  /// lower the level or lock Flocke again.
  final int totalEarned;

  /// Bought seasonal items; kept all year, cleared only by [reset].
  final Set<SeasonalItem> ownedSeasonal;

  /// Seasonal items switched on, per companion and for the shared scene;
  /// always a subset of [ownedSeasonal], an item's parent is always in it,
  /// and at most one item per slot and companion ([SeasonalItem.conflictsWith]).
  final Set<SeasonalItem> equippedSeasonal;

  /// Owned seasonal ids this version does not know (e.g. stored by a later
  /// build of the same schema). Never shown, but stored again unchanged so
  /// the purchase is not lost; cleared by [reset].
  final Set<String> unknownSeasonalIds;

  /// Season year of the active seasonal selection; null without one.
  final int? seasonYear;

  /// Regular companion to return to when the reindeer's season ends; null
  /// unless the reindeer is selected (then null means Mia).
  final PetKind? priorPet;

  static int _levelOf(int totalEarned) => totalEarned ~/ starsPerLevel + 1;

  static int _reconstructedTotal(
    int balance,
    Set<KittyAccessory> owned,
    Set<SeasonalItem> ownedSeasonal,
  ) => [
    ...owned.map((item) => item.price),
    ...ownedSeasonal.map((item) => item.price),
  ].fold(balance, (total, price) => total + price);

  /// Keeps one item per slot (later catalog entries win) and drops items
  /// whose parent is not equipped.
  static Set<SeasonalItem> _repairedEquipment(Set<SeasonalItem> equipped) =>
      _withParents(
        SeasonalItem.values
            .where(equipped.contains)
            .fold(const <SeasonalItem>{}, _replacing),
      );

  static Set<SeasonalItem> _replacing(
    Set<SeasonalItem> equipped,
    SeasonalItem item,
  ) => {...equipped.where((other) => !other.conflictsWith(item)), item};

  static Set<SeasonalItem> _withParents(Set<SeasonalItem> equipped) => {
    for (final item in equipped)
      if (item.parent == null || equipped.contains(item.parent)) item,
  };

  void _validate() {
    if (balance < 0) {
      throw ArgumentError.value(balance, 'balance', 'must not be negative');
    }
    if (!owned.containsAll(equipped)) {
      throw ArgumentError.value(equipped, 'equipped', 'must be owned');
    }
    if (totalEarned < balance) {
      throw ArgumentError.value(
        totalEarned,
        'totalEarned',
        'must cover balance',
      );
    }
    if (selectedPet == PetKind.flocke && !isFlockeUnlocked) {
      throw ArgumentError.value(selectedPet, 'selectedPet', 'is locked');
    }
    if (!ownedSeasonal.containsAll(equippedSeasonal) ||
        _withParents(equippedSeasonal).length != equippedSeasonal.length) {
      throw ArgumentError.value(
        equippedSeasonal,
        'equippedSeasonal',
        'must be owned and have their parent equipped',
      );
    }
    if (priorPet == PetKind.reindeer ||
        (priorPet == PetKind.flocke && !isFlockeUnlocked)) {
      throw ArgumentError.value(priorPet, 'priorPet', 'is not selectable');
    }
  }

  /// Mia starts at level one and advances for every [starsPerLevel] stars.
  int get level => _levelOf(totalEarned);

  /// Whether Flocke may be selected without spending stars.
  bool get isFlockeUnlocked => level >= flockeUnlockLevel;

  /// Earned stars in the current level, from zero to [starsPerLevel] minus one.
  int get starsTowardNextLevel => totalEarned % starsPerLevel;

  /// Whether the reindeer or any seasonal item is active.
  bool get hasSeasonalSelection =>
      selectedPet == PetKind.reindeer || equippedSeasonal.isNotEmpty;

  /// Equipped seasonal items the selected companion shows: shared items plus
  /// its own. (Parents are always equipped, see [equippedSeasonal].)
  Set<SeasonalItem> get visibleSeasonal => Set.unmodifiable(
    equippedSeasonal.where((item) => item.isCompatibleWith(selectedPet)),
  );

  StarWallet _copy({
    int? balance,
    int? totalEarned,
    PetKind? selectedPet,
    Set<KittyAccessory>? owned,
    Set<KittyAccessory>? equipped,
    Set<SeasonalItem>? ownedSeasonal,
    Set<SeasonalItem>? equippedSeasonal,
    int? seasonYear,
    PetKind? priorPet,
  }) => StarWallet(
    balance: balance ?? this.balance,
    totalEarned: totalEarned ?? this.totalEarned,
    selectedPet: selectedPet ?? this.selectedPet,
    owned: owned ?? this.owned,
    equipped: equipped ?? this.equipped,
    ownedSeasonal: ownedSeasonal ?? this.ownedSeasonal,
    equippedSeasonal: equippedSeasonal ?? this.equippedSeasonal,
    unknownSeasonalIds: unknownSeasonalIds,
    seasonYear: seasonYear ?? this.seasonYear,
    priorPet: priorPet ?? this.priorPet,
  );

  /// Adds [stars] (> 0) to the balance.
  StarWallet earn(int stars) {
    if (stars <= 0) {
      throw ArgumentError.value(stars, 'stars', 'must be positive');
    }
    return _copy(balance: balance + stars, totalEarned: totalEarned + stars);
  }

  /// Buys [item] for its price. Bought items are not equipped
  /// automatically.
  PurchaseResult buy(KittyAccessory item) {
    if (owned.contains(item)) {
      return PurchaseResult.failed(this, PurchaseFailure.alreadyOwned);
    }
    if (balance < item.price) {
      return PurchaseResult.failed(this, PurchaseFailure.notEnoughStars);
    }
    return PurchaseResult.bought(
      _copy(balance: balance - item.price, owned: {...owned, item}),
    );
  }

  /// Puts an owned [item] on; returns this wallet if it is not owned.
  StarWallet equip(KittyAccessory item) =>
      owned.contains(item) ? _copy(equipped: {...equipped, item}) : this;

  /// Takes [item] off (free); returns this wallet if it is not worn.
  StarWallet unequip(KittyAccessory item) => equipped.contains(item)
      ? _copy(equipped: equipped.difference({item}))
      : this;

  /// Buys seasonal [item] in [season]. Checked here, independent of any
  /// UI: the season, a double purchase, the parent item and the balance.
  /// Bought items are not equipped automatically.
  PurchaseResult buySeasonal(SeasonalItem item, SeasonSnapshot season) {
    final failure = _seasonalPurchaseFailure(item, season);
    if (failure != null) return PurchaseResult.failed(this, failure);
    return PurchaseResult.bought(
      _copy(
        balance: balance - item.price,
        ownedSeasonal: {...ownedSeasonal, item},
      ),
    );
  }

  PurchaseFailure? _seasonalPurchaseFailure(
    SeasonalItem item,
    SeasonSnapshot season,
  ) {
    final parent = item.parent;
    if (!season.isWinter) return PurchaseFailure.outOfSeason;
    if (ownedSeasonal.contains(item)) return PurchaseFailure.alreadyOwned;
    if (parent != null && !ownedSeasonal.contains(parent)) {
      return PurchaseFailure.missingPrerequisite;
    }
    if (balance < item.price) return PurchaseFailure.notEnoughStars;
    return null;
  }

  /// Switches seasonal [item] off, or on in [season]; returns this wallet if
  /// that is not allowed. Switching on needs the season, ownership, a
  /// compatible selected companion and the equipped parent; it replaces an
  /// item in the same slot. Switching a parent off also switches its
  /// dependent items off (ownership stays; they are not remembered).
  StarWallet toggleSeasonal(SeasonalItem item, SeasonSnapshot season) {
    if (!season.isWinter) return this;
    if (equippedSeasonal.contains(item)) {
      return _copy(
        equippedSeasonal: _withParents(equippedSeasonal.difference({item})),
      );
    }
    final parent = item.parent;
    if (!ownedSeasonal.contains(item) ||
        !item.isCompatibleWith(selectedPet) ||
        (parent != null && !equippedSeasonal.contains(parent))) {
      return this;
    }
    return _copy(
      equippedSeasonal: _withParents(_replacing(equippedSeasonal, item)),
      seasonYear: season.year,
    );
  }

  /// Whether [pet] can be selected in [season]: Mia always, Flocke once
  /// unlocked, the reindeer (free) only in winter.
  bool canSelectPet(PetKind pet, SeasonSnapshot season) => switch (pet) {
    PetKind.mia => true,
    PetKind.flocke => isFlockeUnlocked,
    PetKind.reindeer => season.isWinter,
  };

  /// Selects a selectable companion; a locked or unchanged selection is a
  /// no-op, as is the reindeer without a winter [season]. Selecting the
  /// reindeer remembers the current companion for the end of the season.
  StarWallet selectPet(PetKind pet, {SeasonSnapshot? season}) {
    if (pet == selectedPet) return this;
    return switch (pet) {
      PetKind.mia => _copy(selectedPet: pet),
      PetKind.flocke => isFlockeUnlocked ? _copy(selectedPet: pet) : this,
      PetKind.reindeer =>
        season != null && season.isWinter
            ? _copy(
                selectedPet: pet,
                priorPet: selectedPet,
                seasonYear: season.year,
              )
            : this,
    };
  }

  /// This wallet with its seasonal selection checked against [season] (run
  /// once after loading). Off season, or for a selection of another season
  /// year, the reindeer returns to [priorPet] (or Mia) and every seasonal
  /// item is switched off; ownership, stars and regular items stay. Nothing
  /// is ever switched on. Returns this wallet when nothing changes.
  StarWallet reconciled(SeasonSnapshot season) {
    if (!hasSeasonalSelection ||
        (season.isWinter && seasonYear == season.year)) {
      return this;
    }
    return _copy(
      selectedPet: selectedPet == PetKind.reindeer
          ? priorPet ?? PetKind.mia
          : selectedPet,
      equippedSeasonal: const {},
    );
  }

  /// Teacher reset: no stars, no items (seasonal ones included), Mia.
  StarWallet reset() => StarWallet.empty();

  static bool _sameSet<T>(Set<T> a, Set<T> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  bool operator ==(Object other) =>
      other is StarWallet &&
      other.balance == balance &&
      other.totalEarned == totalEarned &&
      other.selectedPet == selectedPet &&
      other.seasonYear == seasonYear &&
      other.priorPet == priorPet &&
      _sameSet(other.owned, owned) &&
      _sameSet(other.equipped, equipped) &&
      _sameSet(other.ownedSeasonal, ownedSeasonal) &&
      _sameSet(other.equippedSeasonal, equippedSeasonal) &&
      _sameSet(other.unknownSeasonalIds, unknownSeasonalIds);

  @override
  int get hashCode => Object.hash(
    balance,
    totalEarned,
    selectedPet,
    seasonYear,
    priorPet,
    Object.hashAllUnordered(owned),
    Object.hashAllUnordered(equipped),
    Object.hashAllUnordered(ownedSeasonal),
    Object.hashAllUnordered(equippedSeasonal),
    Object.hashAllUnordered(unknownSeasonalIds),
  );

  @override
  String toString() =>
      'StarWallet($balance stars, owned: ${owned.map((e) => e.name)}, '
      'equipped: ${equipped.map((e) => e.name)}, '
      'seasonal: ${ownedSeasonal.map((e) => e.id)}, '
      'worn: ${equippedSeasonal.map((e) => e.id)})';
}
