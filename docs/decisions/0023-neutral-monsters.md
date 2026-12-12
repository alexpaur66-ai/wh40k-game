# 0023: Neutral monsters and their bosses

Date: 2026-12-10

## Decision
- **Four neutral families hold the wilds**, each with three ordinary units and a boss (`data/neutrals.json`; units in `data/units.json` with `"faction": "neutral"` and `"family"`). They grow out of the three neutrals Saša has already painted:

  | Family | Tier 1 | Tier 2 | Tier 3 | Boss (tier 4) | Boss lair |
  |---|---|---|---|---|---|
  | Plague of Nurgle | Plague Zombies | Plaguebearers | Beasts of Nurgle | Great Unclean One | Plague Rift |
  | Genestealer Cult | Neophyte Hybrids | Genestealers | Aberrants | Patriarch | Brood Temple |
  | Necrons | Canoptek Scarabs | Necron Warriors | Lychguard | Necron Overlord | Overlord's Vault |
  | Tyranids | Termagants | Tyranid Warriors | Carnifex | Hive Tyrant | Capillary Towers |

  None of them can be recruited (no cost, no growth). A guard fights under its family's name ("Necrons" rather than "Neutral").
- **Each boss has one rule of its own**, a trait in `data/tactics.json` with a `pct`, played by `scripts/core/monsters.gd` (Monsters) in both the quick battle and the played battle:
  - Great Unclean One, *Disgustingly resilient*: heals a tenth of its health at the end of every round.
  - Necron Overlord, *Reanimation protocols*: at the end of every round every Necron unit on its side, itself included, regains a tenth of its health, so fallen warriors stand up again. It stops when the Overlord falls.
  - Patriarch, *Brood mind*: while it stands, the cult's units on its side deal a third more damage.
  - Hive Tyrant, *Shadow in the Warp*: the enemy hero's warp blast and its powers that wound or heal are half as strong for the whole battle.
  Regeneration and reanimation come as `heal` events, which both battle screens already play, and the battle log names the rule.
- **Guards on The Ember Reach** (`tools/make_map.py`): the existing lairs get mixed stacks of their family (the Necron Tomb: Scarabs, Warriors and Lychguard), a new Spore Crater lair holds Tyranids, and guards now stand on each side's refinery, the far manufactorum, the reliquary, the central relic cache and the rare relic find. A guarded site, cache or relic find is fought for like a lair (`GameState.is_guarded`); beaten, it is taken at once by the victor. The map shows the crossed blades on it and the hover text names the guards.
- **Guards grow** on maps that say `"guards_grow"` (only The Ember Reach): every week each stack of a guard that has not been beaten grows by a tenth (at least one model), for at most eight weeks. Bosses do not grow. The campaign's maps keep their guards as they are.
- **Four boss lairs**, one of each, two in each far corner at the same walking distance from both strongholds (24 and 28 moves). A `"twin"` key in `make_map.py` puts a different lair at the mirrored cell, so the map stays fair. Each holds its boss, an escort of its family, 5,000 Requisition, 5 Promethium, 2 Relics and a legendary relic.
- **The map says what relic a lair holds**, with the map object's `"artifact"` (as the campaign's guards already did), not the lair's definition in `data/world.json`. So the same lair can hold a common relic on one map and a legendary one on another. The Ember Reach keeps what its lairs held before: the Plague Pit a common relic, the Genestealer Lair and the Spore Crater a common or rare one, the Necron Tomb a rare or legendary one, the boss lairs a legendary one.
- **A beaten boss rises again** (Saša's pick, 2026-12-10, "Big prize, boss returns"): four weeks after it falls it is back in its lair at the start of the week (`GameState._bosses_rise`, `data/neutrals.json` `"rise"`), with the host that fell beside it (the boss too, even if it was slain in an earlier assault that failed), each escort stack a quarter larger, itself a quarter stronger in health and damage for every time it has risen (a stack's own `hp_pct` and `dmg_pct`, `docs/battle-interface.md`), its loot again and a new relic of the kind it held. The victor is told the week, the hover text shows it, and every player hears when it rises. A hero standing in the lair keeps it from rising until the hero leaves.
- `SAVE_VERSION` is 5: an older save loads with its guards as they were and no growth.

## Why
- Saša asked (2026-12-10): "we need neutral monsters and neutral bosses too right?" The game had three neutral units in tiers 1 and 2, eight fixed lairs and no boss outside the campaign. Saša picked option C of the proposal (four families with bosses, guards everywhere, and later monsters that roam, flee or join and new guards every month).
- Guarded mines and treasure, guards that grow, and creature banks that hold the best rewards are how the Heroes games make the map a series of choices about when a hero is strong enough. Heroes 3 grows wandering stacks by a tenth a week.
- Shadow in the Warp was proposed as "powers cost more". It became "powers are half as strong" because the quick battle does not spend power points the way the battlefield does, so a cost rule would have worked in one kind of battle only.

## How hard they are
`tools/neutral_report.gd` writes `docs/neutral-report.md`: the share of quick battles a faction's first hero class wins with the hero alive, at Day 1, Week 2, 4, 5, 7 and 10 armies.
- Ordinary guards: the refinery, the Infested Hab-Block, the Plague Pit and most caches fall to a starting army; everything except the Necron Tomb falls to a week-2 army; the Tomb falls at week 4.
- Bosses: none falls to a week-2 army. At week 4 the Brood Temple falls in 12 to 72 battles in 100 and the others in 0 to 17; at week 5 most fall (the Overlord's Vault in 52 to 100); at week 7 all do. Risen once, a boss falls at week 5 only to some factions (Chaos does best) and to every faction at weeks 7 and 10, where a boss beaten in week 5 is back.
- The Orks' starting army is the weakest against guards: it cannot take the guarded cache, relic find or manufactorum on day 1. The Plague Pit keeps its 35 Plague Zombies for this reason: with Plaguebearers in it the Orks could not take it on day 1 either, and the computer report gave them 2 wins instead of 7. Since decision 0045 every faction starts with an army worth about 2,200, and the Orks take the guarded cache and relic find every time on day 1 and the manufactorum 44 times in 100.
- Computer against computer (`docs/ai-report.md`, three seeds each against main): Orks 5, 6 and 7 wins against 7, 7 and 5 on main; the other factions are within the same spread. The computer already judges every guard with the battle forecast, so it waits until it is strong enough.
- The faction pairs (`docs/balance-report.md`) and the battlefield report (`docs/tactical-report.md`, identical when rerun) do not change: the boss rules act only where a boss stands.

## In the campaign
Saša's pick (2026-12-10, "Monsters in every chapter"): the campaign gets the families too, in `tools/campaign/make_maps.py`. What each chapter holds, and how hard it is, is in the chapter's brief (`docs/campaign/briefs/chapter-N.md`, "Monsters") and in `docs/campaign/guard-report.md`.
- **One easy camp a side becomes a lair of a family**, about as hard as the camp it replaces. Chapter 1 adds a small Necron Tomb beside its camps. In chapters 2, 4 and 6 the easy Den of the Turned becomes a Genestealer Lair, a Genestealer Lair and a Plague Pit; in chapters 3, 5 and 7 the easy Feral Ork camp becomes a Plague Pit, a Necron Tomb and a Spore Crater. A Chaos Lord and a Warboss each lose one camp that would have joined them, three times each. Monsters join nobody.
- **Each chapter has a boss lair in each half**, the same boss in both: the Overlord's Vault in chapters 1 and 5, the Brood Temple in 2 and 4, the Plague Rift in 3 and 6, the Capillary Towers in 7. The campaign's maps are cut in two by walls, wings and passes, so a single lair would sit in one player's half. Each is 21 to 38 moves from its own stronghold and further from the other's.
- **A boss is set to the heroes' levels in its chapter** by the map's `"boss_pct"`, a share added to its health and damage (`GameState.boss_strength_pct`): -60 in chapter 1, then -45, -10, +40, +60, +120 and +250 in chapter 7. The hover text and the chapter's map table say how strong it is. Its escort grows from 10 to 90 models. The prize grows with it: a rare relic in chapters 1 and 2, a rare or legendary one in 3 and 4 and a legendary one from 5, with 2,500 to 6,000 Requisition, 2 to 6 Promethium and 1 to 3 Relics as loot. What a campaign hero wears goes into the next chapter.
- **Measured** (`docs/campaign/guard-report.md`, quick battles, heroes without relics): no boss falls to a chapter's starting escort, except to the strongest heroes. A Canoness beats the bosses of chapters 4 and 6 with the escort alone and loses all of it; a Chaos Lord the Brood Temple of chapter 4 three times in four and the Capillary Towers six in ten, often falling. With two weeks of recruits most heroes win; a Captain and a Warboss need three weeks from chapter 3 on, and a Warboss wins 70 to 93 fights in 100 then in chapters 5 to 7. The campaign's hero balance is uneven in the same way in every fight (`docs/decisions/0013-campaign.md`, "Measured again on main"); a boss shows it more, because it is the first guard that can beat a campaign hero.
- A beaten boss rises again after four weeks as on any map; campaign guards do not grow. The story texts name each chapter's monsters when a boss lair is first seen and when one first falls (decision 0031).
- **Computer against computer** (`docs/campaign/computer-report.md`, seed 1, and a second run with seed 2, both against main): every chapter of the twelve campaigns still ends, between days 15 and 54 (on main 15 and 59). In a logged run the computers beat a boss 28 times and never lost a fight or a hero at a monster lair: the forecast sees the boss's strength. Chapters won over the two seeds, of 84 each: Adepta Sororitas 64 (main 47), Space Marines 43 (62), Orks 33 (20), Chaos Space Marines 28 (39). Campaigns won: 6, 8, 6 and 4 (main 6, 8, 5 and 5). The Canoness beats bosses soonest and wears their relics into the next chapter; the Orks gain most from the swapped camps, which the computer clears without loss.

## Lore
Unit names, the Capillary Towers and the rule names *Disgustingly resilient*, *Reanimation protocols* and *Shadow in the Warp* are established Warhammer 40,000 names; what the rules do here is our own. *Brood mind*, the Plague Rift, the Brood Temple, the Overlord's Vault and the Spore Crater are our own names.

## Art still needed
Every new unit and lair is drawn in code until painted (`tools/art/make_art.py`). The prompts are in the proposal (lines in the style of ART_TODO.md): a card `U-<unit>.png` (Tall) and a pose sheet `BM-<unit>.png` (Wide) for each of the 13 new units (neophyte_hybrids, aberrants, patriarch, plaguebearers, beasts_of_nurgle, great_unclean_one, canoptek_scarabs, lychguard, necron_overlord, termagants, tyranid_warriors, carnifex, hive_tyrant), and a map painting `O-<lair>.png` (Square) for plague_rift, brood_temple, overlord_vault, capillary_towers and spore_crater: 31 pictures. Optional: a battle backdrop `S-BATTLE-lair_<lair>.png` for each boss lair.

## Not yet
- Monsters that roam a small area and attack heroes who come near, weak bands that flee or offer to join, and new guards every month: a second step, after the map-screen pull requests 28 and 29. Done in decision 0049 (`docs/decisions/0049-roaming-bands.md`), on the skirmish maps.
