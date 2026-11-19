# 0007: Hero class balance pass

Date: 2026-11-19

## Decision
Bring every hero class to a 35-65% average win rate in all three Skirmish stages (`tools/skirmish_report.gd`, typical build, 200 fights per cell), with no match-up at 0% or 100%. Numbers in `data/` first; four rule changes in `AutoResolver` where numbers alone could not do it.

### Rule changes (each has a check in `test_healing_and_warp_limits`)
- **Healing does not raise the dead.** Acts of Faith heal only stacks that still stand. Before, a destroyed stack came back every round, which was most of the Hospitaller's lead.
- **No healing once the hero falls.** The faith needs the hero who leads it.
- **A per-round heal cap.** The total healed per round is at most `HEAL_CAP_BASE + HEAL_CAP_PER_LEVEL x level` (90 + 1 per level); each wounded stack gets its share. Without it, percentage healing outgrew any damage at high level.
- **Warp blasts deal half damage to heroes** (`PSY_VS_HERO_PCT` 50). At full damage a Librarian or Weirdboy killed the enemy hero in the first rounds, so psyker match-ups were all-or-nothing.
- **Shield of Faith.** Acts of Faith also give `psy_resist_pct` (15/30/40/50% by rank): the hero's side takes that much less warp damage. Without it, cutting the Hospitaller's healing left the Sororitas helpless against psykers.

### Number changes
- Hero classes (`data/heroes.json`): the Canoness, Hospitaller, Captain and Chaos Lord are sturdier (base and per-level defense and hp); the Librarian and Sorcerer gain defense and hp per level; the Warboss, Weirdboy and the base Sorcerer lose or trade a little hp.
- Skills (`data/skills.json`): Acts of Faith heal [9,14,16,17]% (was [8,14,20,28]); Psychic Mastery hits harder ([35,75,140,220] + [8,14,22,30] per level) to make up for half damage on heroes; Waaagh! gives [1,2,4,5] attack and no speed (was [2,4,6,9] and +1/+2 speed); Marks of Chaos give [2,4,7,10] attack and lose less defense.

## Result (average win %, 200 fights per cell)
| Stage | Canoness | Hospitaller | Captain | Librarian | Warboss | Weirdboy | Chaos Lord | Sorcerer | Range of cells |
|---|---|---|---|---|---|---|---|---|---|
| Border clash | 37 | 64 | 49 | 40 | 59 | 55 | 43 | 50 | 9-93 |
| Warzone | 56 | 57 | 59 | 41 | 50 | 37 | 61 | 42 | 15-87 |
| Apocalypse | 41 | 55 | 55 | 39 | 49 | 54 | 55 | 46 | 14-88 |

Before (decision 0006): the Hospitaller won about 91-93% of Warzone and Apocalypse match-ups; the Librarian and Sorcerer about 11-20%.

Faction pairs without heroes (`docs/balance-report.md`) are unchanged by this pass, since it touches only heroes and hero skills. The one early-game pair outside 90-110% there (Chaos Space Marines against Orks, 112%) was already there before.

## Still open
- Some single match-ups remain lopsided (worst: Hospitaller against Canoness at Border clash, 93% one way and 9% the other). Averages are in range; single pairs wait for play-test feedback.
- The Hospitaller sits at the top of Border clash (64%) and the Librarian near the bottom everywhere (39-41%).
- The hero panel in `main.gd` does not yet show the Shield of Faith percentage.
