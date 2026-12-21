// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'pet_kind.dart';

/// Where a seasonal item is drawn. A pet sees at most one equipped item per
/// slot (see [SeasonalItem.conflictsWith]).
enum SeasonalSlot {
  /// On the head.
  head,

  /// Around the neck.
  neck,

  /// On the body.
  body,

  /// A toy beside the pet.
  toy,

  /// The scene background.
  background,

  /// Weather such as falling snow.
  weather,

  /// An object in the sky.
  sky,

  /// The nativity scene.
  nativity,

  /// Standalone candles.
  candles,

  /// The Christmas tree.
  tree,

  /// Candles on the tree.
  treeCandles,

  /// Lights on the tree.
  treeLights,

  /// The star on top of the tree.
  treeTopper,
}

/// Purchasable winter-edition content, bought once with the regular stars.
///
/// Data-driven catalog: [id] is the stable storage id (never derived from the
/// Dart name, so renaming a value cannot lose ownership), [pet] limits an
/// accessory to one companion (null = shared by all) and [parent] must be
/// owned to buy and equipped to wear the item. Ordinary items use the
/// existing 3–12-star range; the tree is a premium goal far above it.
enum SeasonalItem {
  /// Santa hat for the reindeer.
  reindeerHat(
    id: 'reindeer_hat',
    price: 6,
    slot: SeasonalSlot.head,
    pet: PetKind.reindeer,
  ),

  /// Winter scarf for the reindeer.
  reindeerScarf(
    id: 'reindeer_scarf',
    price: 5,
    slot: SeasonalSlot.neck,
    pet: PetKind.reindeer,
  ),

  /// Christmas sweater for the reindeer.
  reindeerSweater(
    id: 'reindeer_sweater',
    price: 8,
    slot: SeasonalSlot.body,
    pet: PetKind.reindeer,
  ),

  /// Santa hat fitted to Mia.
  miaSantaHat(
    id: 'mia_santa_hat',
    price: 6,
    slot: SeasonalSlot.head,
    pet: PetKind.mia,
  ),

  /// Christmas-coloured yarn ball for Mia.
  miaYarn(id: 'mia_yarn', price: 4, slot: SeasonalSlot.toy, pet: PetKind.mia),

  /// Christmas bandana for Flocke.
  flockeBandana(
    id: 'flocke_bandana',
    price: 5,
    slot: SeasonalSlot.neck,
    pet: PetKind.flocke,
  ),

  /// Festive bone for Flocke.
  flockeBone(
    id: 'flocke_bone',
    price: 4,
    slot: SeasonalSlot.toy,
    pet: PetKind.flocke,
  ),

  /// Starry winter night background.
  winterNight(id: 'winter_night', price: 8, slot: SeasonalSlot.background),

  /// Falling snow.
  snow(id: 'snow', price: 6, slot: SeasonalSlot.weather),

  /// The star of Bethlehem.
  bethlehemStar(id: 'bethlehem_star', price: 7, slot: SeasonalSlot.sky),

  /// The nativity scene.
  nativity(id: 'nativity', price: 12, slot: SeasonalSlot.nativity),

  /// Standalone candles, independent of the tree.
  candles(id: 'candles', price: 5, slot: SeasonalSlot.candles),

  /// The premium Christmas tree.
  tree(id: 'tree', price: 40, slot: SeasonalSlot.tree),

  /// Candles on the tree.
  treeCandles(
    id: 'tree_candles',
    price: 6,
    slot: SeasonalSlot.treeCandles,
    parent: tree,
  ),

  /// Lights on the tree.
  treeLights(
    id: 'tree_lights',
    price: 10,
    slot: SeasonalSlot.treeLights,
    parent: tree,
  ),

  /// Star on top of the tree.
  treeTopper(
    id: 'tree_topper',
    price: 8,
    slot: SeasonalSlot.treeTopper,
    parent: tree,
  );

  const SeasonalItem({
    required this.id,
    required this.price,
    required this.slot,
    this.pet,
    this.parent,
  });

  /// Stable storage id.
  final String id;

  /// Price in quiet-minute stars; always positive.
  final int price;

  /// Where the item is drawn.
  final SeasonalSlot slot;

  /// The only companion that can wear the item; null for shared content.
  final PetKind? pet;

  /// Item that must be owned to buy and equipped to wear this one.
  final SeasonalItem? parent;

  /// The item stored under [id], or null for an id this version does not
  /// know.
  static SeasonalItem? byId(String id) => _byId[id];

  static final Map<String, SeasonalItem> _byId = {
    for (final item in values) item.id: item,
  };

  /// Whether [pet] can wear or show the item.
  bool isCompatibleWith(PetKind pet) => this.pet == null || this.pet == pet;

  /// Whether both items would occupy the same slot of the same companion (or
  /// of the shared scene); equipping one then replaces the other.
  bool conflictsWith(SeasonalItem other) =>
      slot == other.slot && pet == other.pet;
}
