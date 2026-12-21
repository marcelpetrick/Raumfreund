<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# ADR 0007 – Seasonal content: session snapshot, wallet rules and storage schema

- Status: accepted (winter edition, 2026-12)
- Date: 2026-12-21
- Source: [winter edition requirements](../christmas-winter-edition-requirements.md)
  sections 3, 4.1, 5–8 and 10; acceptance IDs S01–S09, A01, A03, A05,
  T01–T06, P01–P03

## Context

The winter edition adds a free reindeer, seasonal accessories, shared scene
decorations and a premium tree with dependent upgrades. They are available
from 1 to 31 December only. Children's stars and purchases must never be lost,
and a running session must not change when midnight crosses a season boundary.

## Decision

### Season snapshot

- `SeasonWindow(startMonth, startDay, endMonth, endDay)` is a reusable,
  inclusive calendar rule. A window whose end lies before its start crosses
  the new year and belongs to the year it starts in. Winter is
  `SeasonWindow.winter` (12-1 to 12-31).
- `SeasonSnapshot.fromDate(localDate)` reads only year, month and day of the
  given date. `RaumfreundApp` reads its injectable `clock` (default
  `DateTime.now`) exactly once in `initState`. `ShopController` keeps that
  snapshot for its lifetime, so load retries and purchases after midnight use
  the same season (S06). No timer or rollover check exists.

### Catalog

- `SeasonalItem` is a data-driven enum with a stable storage `id`
  (independent of the Dart name), `price`, `slot`, optional `pet` (null =
  shared) and optional `parent` (tree upgrades).
- Prices: ordinary items 4–12 stars stay inside the existing 3–12 range of
  `KittyAccessory`. The tree costs 40 stars, more than three times the most
  expensive regular item. Its upgrades cost 6–10, well below the tree. No
  price is out of line with the existing catalog; a test pins these ranges.
- The nativity scene is shared, so it is compatible with the reindeer and the
  regular companions.

### Wallet rules (pure domain, `StarWallet`)

- Ownership (`ownedSeasonal`) is permanent; only the teacher reset clears it.
  The *selection* (reindeer, `equippedSeasonal`) carries the `seasonYear` in
  which it was made. The reindeer also records `priorPet`, the regular
  companion to return to.
- `reconciled(season)` runs once after loading. Off season, or when the
  stored `seasonYear` differs from the snapshot's year (S09, also a clock set
  backwards or a missing year), the reindeer returns to `priorPet` (or Mia)
  and every seasonal item is switched off. Stars, ownership and regular
  `KittyAccessory` items stay. Nothing is ever switched on or selected
  automatically (S07).
- `buySeasonal` rejects, in this order: off season (`outOfSeason`), double
  purchase (`alreadyOwned`), missing parent (`missingPrerequisite`) and
  balance (`notEnoughStars`). The wallet is unchanged on failure, so no UI
  check is needed for safety (T02, T06).
- `toggleSeasonal` is rejected off season. Switching on needs ownership, a
  compatible selected companion (A03) and, for an upgrade, the equipped tree.
- **One item per slot.** Two items conflict when they share slot *and* pet
  scope (`conflictsWith`). Equipping replaces a conflicting item. Today's
  catalog has at most one item per slot and companion (tested), so per-pet
  outfits coexist: Mia's Santa hat and the reindeer's hat stay equipped
  together and `visibleSeasonal` shows only the selected companion's own and
  the shared items (A05).
- **Tree upgrades are not remembered.** Switching the tree off also switches
  its upgrades off; ownership stays (T05). Invariant: an equipped upgrade
  always has its tree equipped. This avoids hidden state that a child cannot
  see. It also matches the requirement that the tree and its upgrades are
  activated manually again.
- Regular head and neck items stay equipped; drawing a seasonal item over them
  is a presentation decision.
- Selecting the reindeer is free and only possible in winter (A01). Reset
  returns to Mia and clears seasonal ownership, including unknown ids.
- Level and the Flocke unlock depend on `totalEarned`, which purchases never
  change, so seasonal spending cannot lower them. A lost total is rebuilt
  from balance plus the prices of all known owned items, seasonal included.

### Load and persistence

- `ShopController` loads, reconciles and merges stars earned while loading
  before it publishes and notifies, so no listener sees expired content. It
  saves once if reconciliation changed anything or stars were merged. A failed
  load (unavailable storage or a newer schema) neither reconciles nor saves.
  A failed save keeps the reconciled wallet in memory and is retried. A
  restart reconciles again from the unchanged stored data.
- Schema 4 adds `ownedSeasonal`, `equippedSeasonal` (ids), `seasonYear` and
  `priorPet` (written only when set). Schemas 1–3 load without seasonal
  content and keep all existing data (P02). Superseded 2026-12-21: schema 5
  has the same fields, but the owner decided that everyone starts afresh, so
  schemas 1–4 load an empty wallet. A newer schema is still refused
  and never overwritten.
- Unknown owned ids are kept in `StarWallet.unknownSeasonalIds` and written
  back unchanged, so a purchase known to a later build of the same schema is
  not lost silently. Unknown *equipped* ids and non-string entries are
  dropped, because equipment is a selection, not property.
- Decoding never throws on bad data. `StarWallet.sanitized` repairs
  equipment that is not owned or lacks its parent, invalid prior pets and
  known ids listed as unknown.

## Consequences

- A future seasonal edition can reuse `SeasonWindow`, the catalog shape, the
  reconciliation and the storage format. The snapshot and the catalog
  currently assume one season, winter.
- The presentation draws only `visibleSeasonal` and never reads the date; see
  [Architecture: Winter edition](../architecture.md#winter-edition).
- Real-device checks of the season boundaries remain open for the owner.
