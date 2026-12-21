<!--
SPDX-License-Identifier: GPL-3.0-only
Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>
-->

# Winter edition: acceptance evidence

Source: [winter edition requirements](../christmas-winter-edition-requirements.md)
section 12. Rules: [ADR 0007](../adr/0007-seasonal-content.md). Design:
[reindeer options](../design/reindeer/README.md); the owner chose option B,
"Kitz".

| ID | Evidence |
| --- | --- |
| S01 | `raumfreund_app_winter_test` (30 November); `winter_shop_section_test` (nothing shows outside December) |
| S02 | `raumfreund_app_winter_test` (1 December); `winter_shop_section_test` (the items of the selected companion and the shared decorations are listed) |
| S03 | `season_test` (window ends); `raumfreund_app_winter_test` (kept to 31 December) |
| S04, S08 | `raumfreund_app_winter_test` (1 January, later restarts); `star_wallet_seasonal_test` |
| S05 | `star_wallet_seasonal_test` (cat keeps regular items) |
| S06 | `raumfreund_app_winter_test` (a session crossing a boundary keeps its season) |
| S07, S09 | `raumfreund_app_winter_test` (next December, with and without a start in between) |
| A01 | `star_wallet_seasonal_test`; `winter_shop_section_test` (Rudi is free) |
| A02 | `monitor_page_test` (Rudi follows the measurement); `reindeer_test` (runs away, returns, wakes up) |
| A03, A05 | `star_wallet_seasonal_test`; `winter_wear_test` and `reindeer_test` (only own items are drawn) |
| A04 | `star_wallet_seasonal_test`; `reindeer_test` (full outfit in every mood, inside the stage) |
| T01, T03–T05 | `winter_shop_section_test` (tree parts); `winter_scene_test` (parts need the tree) |
| T02, T06 | `star_wallet_seasonal_test`; `winter_shop_section_test` (missing stars) |
| P01 | `shop_repository_seasonal_test`; `shop_controller_season_test`; `raumfreund_app_winter_test` |
| P02 | changed by the owner on 2026-12-21: earlier stars and purchases are reset once (0.12.8); `shared_preferences_shop_repository_test` (schemas 1–4 load empty), `raumfreund_app_winter_test` |
| P03 | the unchanged suites for Mia, Flocke, stars and alarms |
| V01 | rendered scenes in [`winter.png`](../screenshots/winter.png), inspected; **open:** performance and look on real devices |

## Catalog and prices

A quiet minute earns one star. Regular items cost 3 to 12 stars.

| Item | Stars | For |
| --- | --- | --- |
| Santa hat, scarf, Christmas sweater | 6, 5, 8 | Rudi |
| Santa hat, Christmas yarn ball | 6, 4 | Mia |
| Christmas bandana, festive bone | 5, 4 | Flocke |
| Winter night, falling snow | 8, 6 | scene |
| Star of Bethlehem, nativity scene, candles | 7, 12, 5 | scene |
| Christmas tree | 40 | scene |
| Tree candles, tree lights, tree-top star | 6, 10, 8 | tree |

## Quality gates of section 14

| Gate | Status |
| --- | --- |
| Line and branch coverage of the changed Dart code | 100 % measured with `flutter test --coverage --branch-coverage`; Dart does not report `??` as a branch |
| Mutation testing | **not met:** not run, excluded by the owner for this cycle |
| Dependency update | done before the feature (0.11.5) |
| Minor version | 0.12.0 |
| Regression | the whole suite passes; also run once with the default date moved to January, where only the test that compares with today's date differs |
| Device validation | **open** for the owner, see [testing](../testing.md) |
