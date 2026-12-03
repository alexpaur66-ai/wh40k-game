# 0003: Pick one of two dwellings

Date: 2026-10-31

## Decision
- **Every faction has 8 units**, two per tier: `units` (first choice) and `alt_units` in `data/factions.json`.
  - Adepta Sororitas: Novitiates, Dominions, Celestian Sacresants, Paragon Warsuits.
  - Space Marines: Intercessors, Assault Intercessors, Hellblasters, Land Raider.
  - Orks: Stormboyz, Burna Boyz, Killa Kans, Meganobz.
  - Chaos Space Marines: Raptors, Havocs, Chosen, Defiler.
- **Tier 1:** the Muster Hall recruits both tier 1 units, as in Heroes 4.
- **Tiers 2 to 4:** two dwellings per tier (`dwelling_N` and `dwelling_Nb` in `data/world.json`). Each has `blocks` pointing at the other, so building one rules out the other for good. The next tier needs either one (`requires` can be a list, and any one of the list will do).
- **Prices:** `tools/tune_costs.gd -- alt` measures each alternate and the unit it replaces against every faction's first-choice unit of that tier. It then prices the alternate so the two trade alike. On top of that, one price multiplier per faction corrects for mixed armies, the same method decision 0002 used: Sororitas ×1.02, Space Marines ×0.98, Orks ×0.92, Chaos ×0.91.
- **Growth:** five growth numbers were nudged so neither dwelling of a pair gives far more army per week (Novitiates 16, Dominions 6, Assault Intercessors 6, Celestian Sacresants 4, Chosen 2). Tier 4 dwellings all grow 1 per week, so their weekly value differs with price.

## Results
From `docs/balance-report.md` §2b, with no heroes:
- An all-alternate army needs 87–115% of a first-choice army's budget to tie. Most cells are 94–105%.
- The consistent outlier is the Ork first-choice army (cheap Gretchin hordes with Boyz and Nobz). It beats alternate lists by 7–15%. That is a counter effect rather than a price error, because each alternate unit is fair against every first-choice unit of its tier on its own.
- `tests/run_tests.gd` fails if a faction's mid-game alternates drift outside 80–125% against its own first-choice army.

## Why
- Saša asked for Heroes 4's "pick one of two" dwellings after the alpha. It was built early, in its own pull request, so it can be merged or left until after the first play-test.
- Choices per stronghold make each game different and make strategy matter more than the faction pick.

## Not done yet
- Unit stats are first guesses. Play-testing should show whether the pairs feel different enough.
- Saves from before this change still load: town buildings are plain lists of ids, so there is no new save version.
