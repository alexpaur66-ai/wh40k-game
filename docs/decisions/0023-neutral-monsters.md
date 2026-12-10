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
- **A beaten boss rises again** (Saša's pick, 2026-12-10, "Big prize, boss returns"): four weeks after it falls it is back in its lair at the start of the week (`GameState._bosses_rise`, `data/neutrals.json` `"rise"`), with the host that fell beside it, each escort stack a quarter larger, itself a quarter stronger in health and damage for every time it has risen (a stack's own `hp_pct` and `dmg_pct`, `docs/battle-interface.md`), its loot again and a new legendary relic. The victor is told the week, the hover text shows it, and every player hears when it rises. A hero standing in the lair keeps it from rising until the hero leaves.
- `SAVE_VERSION` is 5: an older save loads with its guards as they were and no growth.

## Why
- Saša asked (2026-12-10): "we need neutral monsters and neutral bosses too right?" The game had three neutral units in tiers 1 and 2, eight fixed lairs and no boss outside the campaign. Saša picked option C of the proposal (four families with bosses, guards everywhere, and later monsters that roam, flee or join and new guards every month).
- Guarded mines and treasure, guards that grow, and creature banks that hold the best rewards are how the Heroes games make the map a series of choices about when a hero is strong enough. Heroes 3 grows wandering stacks by a tenth a week.
- Shadow in the Warp was proposed as "powers cost more". It became "powers are half as strong" because the quick battle does not spend power points the way the battlefield does, so a cost rule would have worked in one kind of battle only.

## How hard they are
`tools/neutral_report.gd` writes `docs/neutral-report.md`: the share of quick battles a faction's first hero class wins with the hero alive, at Day 1, Week 2, 4, 5, 7 and 10 armies.
- Ordinary guards: the refinery, the Infested Hab-Block, the Plague Pit and most caches fall to a starting army; everything except the Necron Tomb falls to a week-2 army; the Tomb falls at week 4.
- Bosses: none falls to a week-2 army. At week 4 the Brood Temple falls in 12 to 72 battles in 100 and the others in 0 to 17; at week 5 most fall (the Overlord's Vault in 52 to 100); at week 7 all do. Risen once, a boss falls at week 5 only to some factions (Chaos does best) and to every faction at weeks 7 and 10, where a boss beaten in week 5 is back.
- The Orks' starting army is the weakest against guards: it cannot take the guarded cache, relic find or manufactorum on day 1. The Plague Pit keeps its 35 Plague Zombies for this reason: with Plaguebearers in it the Orks could not take it on day 1 either, and the computer report gave them 2 wins instead of 7.
- Computer against computer (`docs/ai-report.md`, three seeds each against main): Orks 5, 6 and 7 wins against 7, 7 and 5 on main; the other factions are within the same spread. The computer already judges every guard with the battle forecast, so it waits until it is strong enough.
- The faction pairs (`docs/balance-report.md`) and the battlefield report (`docs/tactical-report.md`, identical when rerun) do not change: the boss rules act only where a boss stands.

## Lore
Unit names, the Capillary Towers and the rule names *Disgustingly resilient*, *Reanimation protocols* and *Shadow in the Warp* are established Warhammer 40,000 names; what the rules do here is our own. *Brood mind*, the Plague Rift, the Brood Temple, the Overlord's Vault and the Spore Crater are our own names.

## Art still needed
Every new unit and lair is drawn in code until painted (`tools/art/make_art.py`). The prompts are in the proposal (lines in the style of ART_TODO.md): a card `U-<unit>.png` (Tall) and a pose sheet `BM-<unit>.png` (Wide) for each of the 13 new units (neophyte_hybrids, aberrants, patriarch, plaguebearers, beasts_of_nurgle, great_unclean_one, canoptek_scarabs, lychguard, necron_overlord, termagants, tyranid_warriors, carnifex, hive_tyrant), and a map painting `O-<lair>.png` (Square) for plague_rift, brood_temple, overlord_vault, capillary_towers and spore_crater: 31 pictures. Optional: a battle backdrop `S-BATTLE-lair_<lair>.png` for each boss lair.

## Not yet
- Monsters that roam a small area and attack heroes who come near, weak bands that flee or offer to join, and new guards every month: a second step, after the map-screen pull requests 28 and 29.
- The campaign keeps its own guards and story bosses.
