# Christmas & Winter Edition – Feature Requirements

**Target:** Existing Android noise measurement application  
**Status:** Requirements consolidated from the feature discussion, 8 December 2026  
**Purpose:** Implementation handoff for a software engineering or coding agent

## 1. Objective

Extend the existing Android application with a recurring Christmas and winter edition. The application uses animated animals and two noise thresholds to encourage quiet behavior in classrooms and other groups. Quiet behavior earns stars that can be spent on items.

Introduce a seasonal reindeer, themed backgrounds, animal-specific accessories, animated decorations and a premium Christmas tree with dependent upgrades. The experience should be appealing to children, provide meaningful long-term rewards, and integrate with the existing application without changing its established noise measurement or reward mechanics unnecessarily.

## 2. Existing application and integration constraints

The application already has a cat and a dog, noise measurement, two noise thresholds, an animal reaction system, stars earned for quiet behavior, and a shop or unlock system. Animal-specific items already exist, such as a yarn ball for the cat and a bone for the dog.

Before implementation, inspect the existing code, asset pipeline, animation states, animal selection, shop, persistence, star earning rates and item prices. Reuse the existing architecture, visual conventions and mechanisms where appropriate. Preserve existing purchases, star balances, settings and behavior. Do not introduce a separate seasonal currency or change noise thresholds or star earning rules merely to implement this feature.

The repository was not available during this requirements discussion; existing technical details and exact pricing must be verified in the code before implementation.

## 3. Seasonal availability

### 3.1 Recurring availability window

- All Christmas and winter content introduced by this feature is available annually from 1 December through 31 December, inclusive.
- Outside this window, seasonal content is not selectable, purchasable, visible in the shop or inventory, or displayed in the active scene.
- This applies to the reindeer, seasonal items for all animals, backgrounds, environmental decorations, the Christmas tree and its upgrades.
- Evaluate availability only when the application starts or restarts. Do not perform a midnight rollover check, periodically reevaluate the date, or alter the scene merely because the running session crosses a seasonal boundary.
- Use the device's local calendar date at startup as the proposed date source. Capture one consistent availability state for that session. No network access is required for this proposed approach.

### 3.2 Startup reconciliation outside December

On startup, before presenting the active scene or shop:

1. Determine whether the Christmas season is active.
2. Validate the selected animal and all equipped items, backgrounds and decorations against availability and compatibility rules.
3. If the reindeer is selected outside December, switch back to the previously selected non-seasonal animal. If that animal is unavailable or no valid selection was recorded, use the application's normal eligible default animal (proposed fallback).
4. Unequip all unavailable seasonal accessories and decorations. Remove seasonal backgrounds and use a valid non-seasonal background or the existing default.
5. Persist the reconciled active configuration so expired content does not reappear after another restart.
6. Hide unavailable seasonal content from selection, shop and inventory views, without deleting ownership or refunding purchases.

### 3.3 Following December

- The reindeer and seasonal shop content become visible again when the application starts during December.
- Previously purchased seasonal items remain owned and must not require repurchase.
- Do **not** automatically select the reindeer or re-equip last year's seasonal items when the season starts again. Users explicitly select or equip them.
- Preserve the existing active non-seasonal configuration unless the user changes it.
- If the application never starts outside December between two seasons, the requirements do not explicitly define whether old equipped content should survive. Recommended: persist the season year associated with active seasonal selections and clear stale-year seasonal selections on the next startup, while preserving ownership. This ensures manual activation each December even if the app was unused for a year.

## 4. Reindeer and animal selection

### 4.1 Animal selection

- Add the reindeer as a new selectable animal during December.
- The reindeer is free. It must not require stars, a purchase, or another unlock.
- Allow switching between all unlocked and currently available animals, including the existing cat and dog and the seasonal reindeer.
- Existing animal unlock conditions remain unchanged.
- Remember the last eligible non-seasonal animal when switching to the reindeer so the January fallback is deterministic.

### 4.2 Reindeer design

- Cute, friendly, child-oriented cartoon character; anime-inspired features and large, expressive eyes are desired.
- Create and review several design concepts before implementing the final art and animations. AI-assisted image generation may be used (for example, via the coding agent's image generation capability, where available).
- Keep the character's proportions, silhouette, expression, line work and colors coherent across all poses and assets. The reindeer should fit naturally into the existing application rather than look like a separately pasted illustration.
- Clothing and accessories must follow the character's body and movement naturally.
- The reindeer should react to the existing noise thresholds using its own suitable visual states and animations: calm/happy during acceptable noise, frightened at the first threshold, and running away at the second threshold. Reuse the existing transition, recovery and timing behavior unless a change is explicitly justified.

## 5. Seasonal item catalog

The catalog below distinguishes agreed content from illustrative suggestions. Exact art, names and price values are implementation/design decisions to be validated against the existing app.

### 5.1 Backgrounds and environmental elements

| Content | Behavior / design intent |
|---|---|
| Falling snow | Animated snow, visibly falling within a winter scene. |
| Starry winter night | Winter night scene with a visible star-filled sky. |
| Star of Bethlehem | A distinctive prominent star, associated with the Christmas story. |
| Nativity scene / crib | Child-friendly depiction of baby Jesus in a manger; compose the scene so the reindeer can appear naturally alongside it. |
| Candles | Festive visual decoration; may include subtle animated flames. |
| Christmas lights | Animated blinking lights, with gentle, child-friendly timing. |

Additional optional concepts include snowmen, wrapped presents and other winter decorations. They are not mandatory scope.

Proposed integration: backgrounds and environmental items, including the Christmas tree, are shared across animals unless the existing scene architecture requires a different approach. The nativity scene is specifically envisioned with the reindeer; any additional animal compatibility for that scene should be checked during design.

### 5.2 Reindeer accessories

Required concepts:

- Ugly Christmas sweater, designed to fit the reindeer's body.
- Winter scarf or shawl around the neck.
- Festive hat (e.g., Santa hat).

Additional possible designs: decorated antlers, festive bells, winter blankets or other animal-appropriate seasonal items. Final selection should prioritize visual quality and coherent layering.

### 5.3 Cat and dog accessories

Add approximately two to four Christmas-specific items **for each** existing animal. They must be designed for and compatible with their respective animal. The reindeer does not have the same two-to-four-item scope restriction.

Illustrative candidates:

| Cat | Dog |
|---|---|
| Christmas-colored yarn ball | Festive bone-shaped toy |
| Festive cat collar | Christmas dog bandana |
| Santa hat fitted to the cat | Winter dog coat |
| Christmas-themed cat toy | Festive chew toy |

These are proposed concepts, not a fixed mandatory list. Choose two to four suitable items per animal after reviewing existing artwork and item types.

All cat and dog Christmas accessories follow the same December-only visibility, use and ownership rules as reindeer items.

## 6. Accessory compatibility and composition

- Animal-specific items may only be equipped on their designated animal(s). A cat's yarn ball is not usable by the dog or reindeer; a dog's bone is not usable by the cat or reindeer.
- Switching animals must not display incompatible items, nor delete their ownership. Preserve valid existing per-animal customization behavior where the application already supports it.
- Support simultaneous compatible accessories. For example, the reindeer can wear a hat, scarf and sweater at the same time.
- Proposed implementation: use independent equipment slots or an equivalent composition mechanism (head, neck, body, etc.), with deterministic layer ordering and animation attachment points. Multiple accessories in the same mutually exclusive slot need not be supported.
- Accessories must align with the character across its calm, frightened, running and any existing recovery poses. They must not detach, float, clip excessively, or remain on screen after the animal has left unless their item type explicitly represents an environmental object.
- Animated environmental decorations must coexist with the character and with other valid decorations.

## 7. Premium Christmas tree and dependent upgrades

### 7.1 Base tree

- Add a Christmas tree as a separately purchasable premium seasonal decoration.
- The tree should be substantially more expensive than ordinary seasonal items. It is an aspirational reward requiring meaningful accumulation of stars; its price should encourage sustained quiet behavior over time.
- Once purchased, allow the tree to be placed in the scene during December.

### 7.2 Dependent items

The tree is a prerequisite for purchasing and using its upgrades, including:

- Tree candles.
- Animated Christmas lights.
- A star for the top of the tree.
- Other ornaments, if selected for implementation.

Before the base tree is owned, these items remain **visible but disabled** in the December shop. The disabled state should explain the prerequisite (e.g., “Purchase the Christmas tree first”). They must not be purchasable through any alternate application flow.

Once the tree is owned, dependent items become purchasable according to the normal star balance and shop rules. Individual upgrades can be bought with stars and combined on the tree where visually compatible. Acquiring the tree does not automatically grant the upgrades.

Distinguish ownership from active placement: owning the tree unlocks upgrade purchases, but displaying an upgrade requires the tree to be placed in the current scene. Removing the tree must also remove its visible dependent decorations, without deleting any ownership. In the following December, the tree and its owned upgrades must be manually activated again.

Standalone environmental candles or lights, if provided in addition to tree-specific versions, are not necessarily tree-dependent; mark their item definitions accordingly.

## 8. Star economy and pricing

- Use the application's existing stars and reward mechanics.
- The reindeer is free; seasonal shop items are purchased with stars.
- Determine exact item prices after examining the current catalog and star earning rate. Ordinary seasonal accessories and decorations should follow the existing price range and comparable item categories.
- Price the tree above ordinary items so users must deliberately save stars to acquire it.
- Tree upgrades are individual purchases; their prices should be consistent with the established economy and significantly below the base tree where appropriate.
- Maintain the existing rules for insufficient balance, successful purchases and ownership. A previously purchased item must not be charged for again.
- No exact star values or fixed number of days to earn the tree were specified. Do not invent them in the requirements; select and document the actual prices during implementation based on the existing app.
- No additional quiet-time gate or separate seasonal progress currency is required by the agreed scope.

## 9. Shop and user experience

During December, the shop must show the seasonal catalog. Users must be able to distinguish available items, owned items, items unaffordable with their current balance and items locked by a missing prerequisite. Unavailable tree upgrades remain discoverable but disabled, not hidden.

Outside December, hide the entire seasonal catalog, including owned items and dependent items, rather than showing them disabled. The existing non-seasonal shop remains unchanged.

Use existing application navigation, localization and interaction conventions. The visual experience should remain suitable for children; avoid distracting or aggressive flashing. Use the existing accessibility and reduced-motion behavior if provided by the app.

## 10. Implementation approach (recommended, not a fixed schema)

Prefer data-driven extensions to the existing models rather than scattered December-specific checks.

| Concept | Suggested representation |
|---|---|
| Seasonal availability | Reusable recurring calendar rule (month/day start and end). |
| Animal | Stable ID, unlock rule, optional seasonal availability, animation assets. |
| Item | Stable ID, category, price, compatible animal IDs or shared scope, optional seasonal availability. |
| Equipment | Slot/layer or attachment definition, active selection and animation assets. |
| Dependencies | Required owned item IDs for purchase; required active parent object IDs for rendering. |
| Persistence | Permanent ownership and star balance separate from active animal, background and equipment configuration. |
| Startup lifecycle | A single availability evaluation and active-state reconciliation before rendering. |

Stable IDs and backwards-compatible persistence are important. Migrate legacy data only as needed, preserving ownership and progress. Keep shop eligibility, equip validation and scene rendering consistent with the same session availability snapshot. A future Halloween or Easter edition should be able to reuse these mechanisms without implementing those editions now.

Do not assume the existing project uses a particular Android UI toolkit, storage engine, image format or animation framework. Choose the integration approach after inspecting the repository.

## 11. Design and development workflow

1. Inspect the existing project and document the relevant architecture, assets, existing star economy and persistence behavior.
2. Create visual concepts for the reindeer, its reaction states, the winter scenes, clothing and tree upgrades. Review the concepts for consistency and child appeal before committing to final assets.
3. Prepare implementation-ready artwork with appropriate layers, transparency, sizes and alignment for the existing renderer. Keep generated assets and their provenance documented; use assets with appropriate usage rights.
4. Implement or extend seasonal availability, animal selection, item compatibility, equipment composition, shop prerequisites and persistence.
5. Integrate the final artwork and animations; tune pricing against the actual catalog.
6. Add automated tests using a test-driven development approach. Meet the mandatory quality gates in Section 14, and perform visual/device testing for the complete seasonal experience and existing behavior. Check performance on representative Android hardware, especially with snow, lights and multiple animated elements active together.
7. Run `/updateDependencies`, resolve any resulting compatibility issues, increment the minor version as specified in Section 14, and execute all final verification gates against the resulting release candidate.

No assets were generated or implementation performed as part of this requirements document.

## 12. Acceptance criteria and test cases

Use a controllable clock/date provider for automated tests where practical. Tests should not depend on the actual current calendar date.

| ID | Scenario | Expected result |
|---|---|---|
| S01 | Start on 30 November | Seasonal content is hidden and unavailable. |
| S02 | Start on 1 December | Reindeer is freely selectable; seasonal catalog is visible. |
| S03 | Start on 31 December | Seasonal content remains available. |
| S04 | Start on 1 January with reindeer and Christmas items active | Restore eligible prior animal; unequip seasonal content; retain ownership and stars. |
| S05 | Start on 1 January with cat/dog wearing Christmas items | Keep valid animal and non-seasonal items; remove seasonal items only. |
| S06 | Continue a running session across either seasonal boundary | No automatic availability or selection change; next startup reevaluates. |
| S07 | Start the following December after an off-season cleanup | Owned Christmas items are visible and require no repurchase; no automatic re-equip or reindeer selection. |
| S08 | Restart outside December repeatedly | No seasonal content reappears; ownership and stars remain intact. |
| S09 | Start during a later December without an intervening off-season startup | Recommended stale-season cleanup: preserve ownership, require manual seasonal activation. |
| A01 | Select free reindeer during December | Selection succeeds with zero stars; no charge. |
| A02 | Cross both noise thresholds | Reindeer displays the appropriate frightened and running reactions; existing timing and recovery work. |
| A03 | Attempt to equip an incompatible animal item | Rejected or unavailable in equipment UI; no inconsistent scene state. |
| A04 | Equip hat, scarf and sweater together | All compatible items render and move naturally with the reindeer. |
| A05 | Switch between animals | Only compatible accessories are displayed; ownership is retained. |
| T01 | View tree upgrades before owning tree | Upgrades are visible, disabled and explain prerequisite. |
| T02 | Attempt to purchase a tree upgrade without owning tree | Purchase rejected; balance and ownership unchanged. |
| T03 | Purchase tree with sufficient stars | Correct stars deducted; tree owned; dependent items become eligible for purchase. |
| T04 | Purchase and equip multiple compatible tree upgrades | Upgrades render together on the active tree. |
| T05 | Remove the tree | No dependent decorations remain visible; all ownership persists. |
| T06 | Try to buy with insufficient stars | Existing purchase rejection behavior; no unintended deductions or ownership changes. |
| P01 | Restart with a valid active December configuration | Valid purchases and active settings persist within the same season. |
| P02 | Upgrade an existing installation | Existing stars, animal unlocks, purchases and non-seasonal settings are preserved. |
| P03 | Exercise existing cat/dog noise states and rewards | No regressions in established application behavior. |
| V01 | Render winter scene, multiple accessories and animated decorations | Coherent visuals, correct layering and acceptable performance on target devices. |

**P02 changed by the owner on 2026-12-21:** version 0.12.8 starts everyone afresh. Stars, animal unlocks and purchases of earlier versions are deliberately reset once; later updates keep them again. The app settings are not affected.

S09 tests the recommended resolution of an unconfirmed edge case; other implementation recommendations should be validated against the repository before becoming final technical contracts.

## 13. Outstanding decisions and verification items

The main feature behavior is defined. The following details remain for design or repository-based verification, not reasons to block initial implementation:

- Exact star prices, relative price tiers and expected effort to acquire the tree.
- Final visual concepts, animation assets and the two to four seasonal items selected for each of cat and dog.
- Exact compatibility of shared backgrounds and environmental scenes; the proposed default is to share them across animals.
- Confirm local-device calendar time, valid fallback animal/background and stale-year cleanup for a year with no off-season startup.
- Confirm equipment slot conflict behavior, scene placement controls and per-animal customization persistence against existing conventions.
- Decide whether candles and lights also exist as standalone environmental items or only as tree upgrades; tree-specific versions are required.

The user confirmed that seasonal availability is checked only at startup, owned seasonal items persist, and seasonal items are not automatically reactivated in the following year. These are fixed requirements, not open questions.


## 14. Mandatory engineering quality and release gates

These are binding implementation requirements, not aspirational targets. Do not mark the task complete until the gates pass or explicitly report a blocker.

### 14.1 Automated tests and coverage

- Achieve **100% line coverage, 100% branch coverage and 100% mutation score for all new or modified production code introduced by this task**. Scope the measurement to the actual changed executable code, including integration changes to existing files; do not dilute the results with unrelated legacy code.
- Use suitable unit, integration and, where needed, Android instrumentation tests. Cover successful paths, failures, boundaries, persistence, migrations, seasonal date transitions, compatibility, purchase prerequisites, and state reconciliation. Add tests before or alongside implementation (TDD).
- Use the existing coverage and mutation-testing tooling where suitable; otherwise integrate tooling compatible with the project's actual language, Android build system and test environment.
- For mutation testing, require every generated mutant in scope to be killed by a test. Treat surviving, uncovered, timed-out and errored mutants as unresolved until investigated and corrected. Do not count unexecuted or failed mutation runs as success. Document any genuinely equivalent mutants and tooling limitations explicitly; do not silently exclude them or claim the gate passed if the strict requirement cannot be demonstrated.
- Do not use blanket exclusions, disabled mutation operators, artificial assertions or other metric manipulation to reach the targets. If the tooling cannot measure particular changed production code, report the gap rather than presenting a misleading 100% result.
- Preserve the existing test suite and quality gates. All existing and new tests must pass without introducing regressions. Visual assets still require visual and device validation; automated code coverage does not replace these checks.
- Produce separate line, branch and mutation reports, including the scope, absolute counts and percentages. Retain reports as CI artifacts where CI exists and enforce the three thresholds as build/CI gates for the changed code where technically supported.

### 14.2 Dependency update

- Execute the existing project or coding-agent command `/updateDependencies` as part of this task, following its established workflow.
- Review resulting dependency changes, compatibility, lockfiles, build configuration and security implications. Resolve regressions rather than ignoring them.
- If the command is unavailable or fails, document the blocker and actual actions taken; do not claim it was executed successfully or silently substitute another workflow.
- Run all final build, test, coverage and mutation checks against the final dependency versions.

### 14.3 Version increment

- Increase the application's minor version component by **at least one** compared with the version at the start of the task. For example, `1.4.3` becomes at least `1.5.0` under normal semantic versioning conventions.
- Follow the project's versioning conventions and update all authoritative version declarations consistently, including Android `versionName` and a monotonically increasing `versionCode` where applicable. Do not introduce an unnecessary major-version bump.
- Update release notes or the changelog if maintained by the project.

### 14.4 Definition of done

| Gate | Required result |
|---|---|
| Feature acceptance | All applicable acceptance criteria in Section 12 satisfied. |
| Line coverage | 100% of in-scope executable production lines covered. |
| Branch coverage | 100% of in-scope measurable production branches covered. |
| Mutation testing | 100% mutation score; no unresolved mutants or failed mutation runs. |
| Dependency update | `/updateDependencies` executed successfully and changes verified. |
| Versioning | Minor version incremented by at least one; Android build version metadata consistent. |
| Regression checks | Existing and new automated tests pass; final application build succeeds. |
| Visual validation | Seasonal artwork, animation, accessory layering and representative device performance verified. |
| Evidence | Record commands, resulting versions, coverage reports, mutation results, build/test results and any unresolved blockers. |

A successful build alone is insufficient. Report measured results, not estimates. Any unmet mandatory gate must be explicitly identified as incomplete.
