# 0045: The starting army is made by worth

Date: 2026-12-11

Harden night (Saša chose "Harden night": no new features, no balance change that a measurement did not ask for). After the computer stopped losing its days (decision 0039), the Orks won 2 of their 12 games against other factions in `docs/ai-report.md`. The coordinator asked whether that was the computer or the Ork numbers.

## What was measured
`tools/ai_report.gd` on The Ember Reach, Normal against Normal, seeds 1 to 4, so 48 Ork games against other factions in each line (games between two different factions only):

| Version | Orks | Sisters | Space Marines | Chaos | Decided by day |
|---|---|---|---|---|---|
| main before decision 0039 | 16 of 48 | 35 | 21 | 24 | 23 to 29 |
| main after it | 10 of 48 | 31 | 35 | 20 | 18 to 20 |
| the same, without the Orks' temper in `data/ai.json` (3 seeds) | 9 of 36 | 22 | 25 | 16 | |
| the same, only the Orks' starting army 2.2 times larger | 15 of 48 | 24 | 37 | 20 | 20 to 22 |
| **this decision** | **14 of 48** | 24 | 35 | 23 | 19 to 21 |

The temper changed nothing and the skill numbers of decision 0041 changed none of these games. The starting army did. A new game gave each hero a week and a half of its first tier's growth and three of its second tier, whatever they cost:

| Faction | Before | Worth | After | Worth |
|---|---|---|---|---|
| Adepta Sororitas | 18 Battle Sisters, 3 Seraphim | 2,190 | the same | 2,190 |
| Space Marines | 13 Scouts, 3 Tactical Marines | 2,220 | the same | 2,220 |
| Chaos Space Marines | 24 Cultists, 3 Chaos Space Marines | 1,782 | 30 Cultists, 4 Chaos Space Marines | 2,310 |
| Orks | 30 Gretchin, 3 Boyz | 915 | 72 Gretchin, 7 Boyz | 2,165 |

Since decision 0039 games are decided by about day 20 instead of 25, so a poor opening decides more of them.

## Decision
- `GameState.starting_army(faction, pct)` keeps the shape (a week and a half of tier 1, three of tier 2) and scales both stacks alike so the army is worth about `start_army_worth` in `data/world.json`, then by the handicap's `pct` as before. Worth is `Balance.value`, as everywhere else.
- `start_army_worth` is **2,200**: the campaign's own first escort (`data/campaign.json`, whose `Campaign.escort_of` already sizes escorts by worth for the same reason), and what the Sisters and the Space Marines had already, so their openings do not change at all.
- `tools/neutral_report.gd` and `tools/balance_report.gd` take their Day 1 armies from the same function instead of their own copies of the old rule. The campaign keeps its escorts.

## What changes
- **Guards on day 1** (`docs/balance-report.md`, section 4): the Orks now take the Supply Cache and the Lost Wargear every time (never before) and the Manufactorum 44 times in 100 (never); Chaos takes the Manufactorum every time (34), the Genestealer Lair 38 times (never). This was the Orks' trouble named in decision 0023.
- **Bosses** (`docs/neutral-report.md`): a week 4 Ork army now beats the Capillary Towers 70 times in 100 (15), the Brood Temple 85 (72), the Plague Rift 30 (0) and the Overlord's Vault 17 (0); risen once, the Plague Rift falls to a week 5 Ork army 72 times (17). Chaos at week 4: Brood Temple 80 (57), Capillary Towers 25 (17). The week 4 armies add 14,000 to the starting army, so the Orks' larger start shows there too. The Sisters and the Space Marines are unchanged.
- **The computer report** (`docs/ai-report.md`, seed 1): the Orks win 3 of their 12 games against other factions (2 on main). Its wins by faction, mirror games included: Sisters 8 (10 on main), Space Marines 12 (11), Orks 5 (4), Chaos 7 (7); decided by day 19 on average, as on main. One seed is a small sample: the four seeds above are the measure.
- **The skirmish maps** (`docs/map-report.md`, 8 games a line-up, against the same report made on main e175709 with the same seeds): the Orks win 8 of their 28 games (5 on main): The Ash Crossing 1 of 4 (0), The Ember Reach 2 of 4 (2), The Sundered Bastions 0 of 4 (0), The Four Spires two against two 3 of 8 (2), everyone alone 2 of 8 (1). Every game is still decided by day 150, but the large maps last longer, because the Orks are no longer swept away early: The Sundered Bastions on day 60 on average (52 on main), The Four Spires two against two 33 (24; its longest game 91 days, 34 on main), everyone alone 52 (49). The Ash Crossing and The Ember Reach end a little sooner (days 15 and 19, 17 and 20 on main).
- **The campaign** is unchanged: its heroes start with `Campaign.escort_of`. `docs/campaign/computer-report.md` and `docs/campaign/guard-report.md` print the same on main e175709 and with this change. Both stored reports were older than decision 0041's skill numbers, which change some of their games, so they are regenerated here.

## Still open
- The Orks were the weakest computer faction before decision 0039 too (16 of 48) and still are (14 of 48). The rest is not the opening; the computer's skill weights and the Ork armies at weeks 2 to 4 are the next places to look.
- Since decision 0039 the Space Marines win 35 to 37 of 48 against other factions (21 before). Worth its own look.

## Tests
`tests/start_army_tests.gd` (called from `test_handicap`): every faction's new game starts with `GameState.starting_army`, the four starting armies are within a fifth of each other, each within a tenth of `start_army_worth`. On main it fails three checks (the Orks 915, Chaos 1,782, and the spread). `tests/campaign_tests.gd` checked that an ordinary game's Ork escort was worth at least 500 less than the campaign's; it now checks that an ordinary game uses `GameState.starting_army` and not the campaign's escort. `tests/rules_fuzz.gd` checked a handicapped army against the old count (with this change it failed 5 times in 4 games); it now scales the faction's `GameState.starting_army` by the handicap.
