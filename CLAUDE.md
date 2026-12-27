# Duo Stars - Quality of Life (`duo-stars-qol`)

Optional add-on of Duo Stars (`..\duo-stars`, its own repository), Factorio 2.1.

## Decided by the owner (2026-12-26)

- The mod is optional but **requires Duo Stars**. Duo Stars never requires it, nor names it in its code.
- Repair turrets and adjustable inserters **leave Duo Stars** for this mod: people must be able to play Duo Stars without them.
- **One checkbox per distinct option**, all visible, all startup settings (owner's choice, 2026-12-26: simpler, and they still change on a save in progress). Unticking never destroys what is built.
- Options: walk between buildings, merged chests, adjustable inserters, repair turret (its "no repair pack" alert under the same checkbox), repair of damaged items in the inventory, longer reach, larger inventory (both 2026-12-27).
- Refused, never propose again: automatic manual mode for trains, even distribution (Ctrl + drag), an alert when a drill runs out, depleted drills marked for deconstruction (tried in 0.4.0, removed in 0.4.2: the base game's behaviour is wanted).

## Conventions

- Same as Duo Stars: code, comments and commits in English; every text in `locale/en` and `locale/fr`.
- Keep the internal names of what comes from Duo Stars (`duo-stars-...`): saves keep their buildings and researches.
- This mod never depends on `wax-o`: Waxo must load after it (its field repair turret recipe), the reverse would be a loop.
- Walls and gates are never made passable.

## Tests

Close Factorio, then `powershell -ExecutionPolicy Bypass -File tools\test-load.ps1`, also with `-Off`, `-WithWaxo` and `-WithSqueak`. Each variant has its own folder, so they can run at the same time (about 15 s). Characters really walk between rows of buildings in the engine.

## Phases

- **P0, done 2026-12-26**: walk between buildings (`prototypes/walk-between.lua`) and its checkbox. Tests pass with Duo Stars, with Waxo, unticked, and beside Squeak Through 2 (ours then steps aside). Checked in game by the owner (0.1.0, installed in place of Squeak Through 2). Known: small biters (0.4 wide) fit in the gaps too, medium ones do not.
- **P1, done 2026-12-26**, checked in game by the owner: adjustable inserters and merged chests moved here from Duo Stars, with their checkboxes; the long-handed inserter is back in Duo Stars. QoL 0.2.0 requires Duo Stars 0.18.0 (its branch `feat/qol-split`). Load tests pass in every variant, Duo Stars alone (Normal, Extreme) and Waxo without this mod too; the prototypes are the same as in 0.17.2. Copies of the owner's saves updated with this mod lose nothing (`SAVE`: 8273 buildings, 763 inserters, 105 researches). Without it, the same save loses its 4 merged chests and their content, and 125 inserters go back to their normal tiles. The images and sheets of the merged chests stay in Duo Stars until its buildings pack gets a new version.
- **P2, done 2026-12-26**, checked in game by the owner (turret and alert): repair turret, its 6 tiers and researches moved here (`prototypes/repair-turret.lua`, tiers by `DuoStars.generate_tiers`), with its checkbox and its alert: one per network without any pack for 30 seconds, none for a turret without power. QoL 0.3.0 requires Duo Stars 0.18.1; wax-o 0.6.9 gets `(?) duo-stars-qol`, its field repair research only exists with this mod. Load tests pass in every variant (ticked, unticked, with Waxo), Duo Stars alone (Normal, Extreme), Waxo with and without this mod; the prototypes are the same as before the move. Copies of the owner's saves lose nothing, ticked or not (`SAVE`: 10 turrets, 466 packs); without this mod the turrets go. The turret's images stay in Duo Stars.
- **P3, done 2026-12-26**, checked in game by the owner (QoL 0.4.0, Duo Stars and Waxo unchanged): inventory repair (`scripts/inventory-repair.lua`, stands aside for the mod `inventory-repair`) and depleted drills marked for deconstruction (`scripts/depleted-drills.lua`; not those that pass a fluid on, are wired, or have another ore left; those already depleted before are left alone, 8 in the owner's `SAVE`). Repairing gives 2 health per tick and per point of durability (measured in the game). Load tests pass in every variant and copies of the saves lose nothing.
- **P4, done 2026-12-26**: every option unticked on its own, all unticked with Waxo, Extreme with and without Waxo, beside Squeak Through 2: all pass (`tools\test-load.ps1 -Untick <option>`, `-Difficulty extreme`). Copies of the owner's saves moved straight from the portal versions (Duo Stars 0.17.2, Waxo 0.6.8) to the new zips lose nothing, options ticked or not. Two players on two computers not tested.
- **P5, published 2026-12-26**: 0.4.0 on the mod portal, with Duo Stars 0.18.1 and Waxo 0.6.9 the same day; public GitHub repository `Nemcelt/duo-stars-qol` (the page's pictures come from its `main` branch). Page: `docs/portal/description.md`, pictures by `tools\showcase.ps1` in the real game then `python tools\portal-images.py`, which also draws `thumbnail.png`. Published by `python tools\publish.py --only duo-stars-qol [--images]` from `..\duo-stars`. Not tried with two players on two computers.
- **0.4.1, published 2026-12-26** (texts only, without load tests at the owner's request): name of the Long inserters researches, lost in the split (the game names `x-1`, `x-2` with the key `x`). `tools\test-load.ps1` now runs `tools\check-locale.py`; this new step has not run inside it yet.
- **0.4.2, published 2026-12-26** (without load tests, at the owner's request): the marking of depleted drills is gone, with its checkbox, texts, tests and portal picture. Drills already marked in a save stay marked. The Duo Stars page in the repository says five features; the one online follows with the next Duo Stars release.
- **0.5.0 (2026-12-27), zip built, not committed nor published**: researches Longer reach (+10, +15, +25, +30; building, opening, mining and dropping always the same, owner's rule; about 120 tiles with the missions of Duo Stars) and Larger inventory (3 x +10), `prototypes/character.lua`, each with its checkbox; asked by the owner, who had refused a longer reach the day before. Unticked, the researches already done keep their effect. Icons by `tools/make-technology-icons.py` (needs `..\duo-stars`). Load tests pass in every variant; seen on pictures of a copy of the owner's save, not played. Requires Duo Stars 0.19.0 (same reach for everything), to publish first. No portal picture of the two researches yet.
