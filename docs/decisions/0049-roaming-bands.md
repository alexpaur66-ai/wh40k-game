# 0049: Roaming bands that strike, flee or join, and new guards each month

Date: 2026-12-12

## Why
Saša picked option C of the monster proposal, "Full Heroes 4" (2026-12-10, decision 0023): four families with bosses, guards everywhere, and then monsters that roam, flee or join and new guards every month. Decision 0023 built the first part and left the second for after the map-screen work ("Not yet"). This is the second part, the third brief of the night of 12 to 13 December, on Saša's earlier yes.

In the Heroes games a wandering stack holds a road, a weak one runs or offers to join, and the map fills again each month, so the land is never simply cleared. Here the guards stood still and, once purged, a lair stayed empty for the rest of the game.

## Decision
All numbers are in `data/neutrals.json` `"bands"`; the rules are `scripts/core/bands.gd` (Bands), called from `GameState`.

**Where.** Bands roam on maps whose monsters roam: a map may say `"monsters_roam"`, otherwise it follows `"guards_grow"`, so every skirmish map and never the campaign, whose guards stay where the story put them. A game saved before this (version 8 or older) keeps its monsters in their lairs. Bands are spawned by rule, not placed in map files; they live in `data["bands"]`, not among the map's objects.

**Going out.** From week 2, at the start of each week, every lair of a family that is not a monster lord's (Plague Pit, Genestealer Lair, Necron Tomb, Spore Crater: `Bands.breeds`) and has no band of its own out sends one: a third (`share_pct` 34) of each guard stack leaves, if at least `min_models` 3 go, and the lair keeps the rest. A boss lair sends none. A guarded site, cache or relic find sends none.

**Roaming.** A band never strays more than `leash` 4 hexes from its lair. Each morning, before the first player's turn, it marches up to its family's move points (`"roam"`: plague and Necrons 10, cult and Tyranids 14; a hero has 18). It does one of three things, in this order:
- **Hunts.** A hero in its reach that it would beat (the hero's forecast wins at most `strike_win` half of `strike_sims` 5 battles; the weakest prey first) and that stands within the leash and one hex of its lair, and that no other band strikes this morning: the band marches up beside the hero and falls upon them when their side's turn begins. The player is asked as for any battle (take command, quick battle, or retreat when the hero may). The hero fights where it stands and keeps the day's march. A hero inside a stronghold is safe.
- **Raids.** Otherwise, at most once a week (`raid_days` 7), a site held by a player with no hero within `raid_guard` 2 hexes of it: the band marches beside it and tears down the banner (the site is nobody's again). The owner is told in the news.
- **Wanders**, `wander_pct` 60 mornings in 100, to another cell in its reach that is not next to a stronghold's gate.

**Flee or join.** A band does not fight an army worth `flee_ratio` 3 times its own or more, the hero counted (the army's worth as the computer counts it, `AIPlayer.army_value`, plus 1,200 a hero level). Walked into, it flees: the player lets it go (it runs as far as twice its march takes it; with nowhere to run it scatters and is gone) or hunts it down, which is a battle and costs the rest of the day's march. A plague band offers to join a Chaos army that has room for its stacks (`"join"`: Nurgle's servants fight for the Dark Gods); the player may take it in, send it away or attack it. No other band takes service with anyone. A band beaten is gone; its lair sends another the next week.

**New guards each month.** At the start of weeks 5, 9, 13 and on, every purged lair that is not a lord's is held again by the guards it began the game with, grown as if it had never been purged (the weekly growth of decision 0023, at most eight weeks), with `month.loot_pct` 50 percent of its first spoils and no relic. A hero standing in the ruins keeps the monsters out. Players who know the lair hear of it. Monster lords already rise on their own clock (decision 0023). `month.weeks` sets how often (0: never) and `month.grow` false fills a lair with its first guards ungrown.

**Battles.** A battle with a band is a lair battle (`context` "lair", `"band": true`, the band's id as `object_id`, `"ambush": true` when it fell upon the hero), with no relic and no spoils but the experience. The band fights under its family's name. A hero that beats a band it marched into stands where the band stood.

**The computer** (`scripts/core/ai_player.gd`, `docs/ai-opponent.md`, `data/ai.json` `band_join_share` 0.8 and `band_nuisance` 600): fights an ambush first, running home when a level-2 hero would surely lose; weighs a band in sight like a lair with no spoils, with 600 more for each of its own sites the band can reach; takes a joining band in; lets a fleeing band go. It remembers every band it has seen (`bands_seen` in its player's data), as a person would, and a hero that such a band would beat keeps out of where it can be fallen upon: next to where the band can march in a morning when it is in sight, or anywhere within the leash and one hex of its lair when it is not. Such a hero picks no goal there and stops at the edge rather than end a day's march inside (it crosses when it can do so in one day). The main hero is never held back this way: when it was, it waited out the bands near its road and games on the large maps grew long (see Measured). Once at war (a foe's stronghold known and day `no_assault_before_day` passed), the main hero leaves alone the lairs that a new month filled again and the bands that threaten none of its sites, so the monsters do not keep it from the enemy.

**On the screens.** A band stands on the map as its family's figures with its own threat badge, or "Would join"/"Would flee" over it, and blades when a march ends in it; in the fog it is not shown and a march into the fog does not give it away. The hover line names it and where it roams. The turn opens with the ambush's question; walking into a band that flees or joins asks the offer (Escape lets it go). Three first-time hints ("band", "band_ambush", "band_offer"), a codex page under the rules of war ("Roaming bands", its numbers read from the data) and a codex entry under Lairs. A battle report names a band or a family's guards by name, no longer "Neutral guards".

**Saves.** `SAVE_VERSION` is 9 (`monsters_roam`, `bands`, a lair's `origin`, `grown`, `retaken`, `origin_loot`). `tests/fixtures/` gains three version-8 saves written by main before this change.

## Measured
Computer against computer, normal level unless said (`tools/map_report.gd`, `tools/ai_report.gd`, `tools/ai_duel.gd`, `tools/neutral_report.gd`):
- **Every computer game still ends.** Map report, 8 games a line-up: The Ash Crossing day 17 on average (15 to 21; main 260aebb before this: 16), The Ember Reach 18 (15 to 31; the report on main: 19), The Sundered Bastions 62 (27 to 91; main 260aebb: 51), The Four Spires two against two 25 (16 to 43; main: 25), everyone alone 46 (28 to 77; main: 31). Games on the large maps swing widely from run to run: the report made on main e175709 had 60 days for the Sundered Bastions and 52 for the Four Spires everyone alone, and with other dice (`seed=2`, 4 games) the Four Spires everyone alone took 52 days here and 46 on main, two against two 22 here and 28 on main. Over 16 games the Sundered Bastions take about two weeks longer than on main (61.6 days against 45.7), all decided.
- **The Ember Reach, every faction pairing** (`ai_report`, 32 games): all decided, day 20 on average (19 before), the first seat 16 and the second 16.
- **The Hard computer is not worse**: `ai_duel a=hard b=normal games=2`, Hard won 44 of 64 here, 42 of 64 on main 3f9fbc9.
- **How often bands matter**, 8 games a map: The Ash Crossing 31 bands out, 2 strikes on a hero, 29 banners torn down; The Ember Reach 60, 9, 44; The Sundered Bastions 120, 23, 173; the Four Spires 85, 5, 91 (two against two) and 105, 16, 174 (everyone alone).
- **How strong a band is** (neutral report): every band leaving in week 2 flees from any faction's week-2 army (a plague band offers itself to Chaos). The Necron war band beats any army of day 1; of week 5 it still fights a week-2 army, and loses. So a band threatens the small armies of a second or third hero, not the main army, which is what Heroes players know from the wandering stacks.

The reports in `docs/` were made again once spells stage 2 (PR 75) and the strongholds' fabric (PR 78) were merged in: map report The Ash Crossing 17, The Ember Reach 19, The Sundered Bastions 63 (25 to 115), the Four Spires 31 (two against two) and 39 (everyone alone), every game decided; `ai_report` 32 games all decided, day 20 on average; the campaign's computer report 84 of 84 chapters ended by day 120 (the campaign has no bands).

Tuning on the way, The Sundered Bastions, 16 games each:
- Before a band struck only a hero that no other band strikes the same morning, and before the computer remembered bands, a lone support hero was struck about 20 times in one game. After: one or two.
- When the main army also kept out of a band's ground, it waited out the bands along its road and games took 74 days on average; with the main army not held back, 61.6.
- With raids switched off the games took 60 days, with the monthly guards switched off about 61: neither is what makes games longer; the strikes on lesser heroes and the bands in the way are.

Checks: `rules_fuzz` games=20, ai=1 games=10 and map=campaign games=2 pass. The campaign run first failed on a fault that main has too ("a hex the player or an ally sees is not on the player's map", chapter six): a visit could widen a hero's sight (holding the place the chapter's gloom spares, or a relic that sees further) after the march had looked around, so the march now looks again after a visit.

## Tests
`tests/band_tests.gd` (run by `run_tests.gd` as `test_bands`): no bands in the campaign or an old save; bands going out from week 2, a third of each stack, one per lair; roaming within the leash; a strike on a weak hero and none on a strong or walled one; two bands never striking one hero; a raid, at most once a week; flee and join and their answers; a hero beating a band; the new guards of a month; a v8 save loading with its monsters still; the computer fighting an ambush, taking in a joining band, going out past a band at its gate, and keeping a lesser hero out of a remembered band's ground while the main army is not held back. `tests/sanity.gd` checks every band after every order in `rules_fuzz` (passable, one to a hex, never on a place, a stronghold or a hero, within the leash), and a fallen hero's power points (a hero whose relic is taken as a trophy kept points above its new pool, so a save did not read back the same game: fixed in `_take_trophy`). `tests/ui_bands.gd` (run by `ui_smoke.gd`): the ambush's question and retreat, the flee offer, the hover line, the figure, the cursor and the codex page.

## Left out
- Bands do not attack strongholds or garrisons, and do not hunt heroes far from their lair; a hero in a stronghold is always safe.
- The campaign has no bands and no new monthly guards; its briefs and reports stay as they were.
- Bands of a boss's family do not come out of a boss lair, and a monster lord never roams.
- The band's map picture is code-drawn (`tools/art/make_art.py` `obj_band`, a standard of skulls and bones) and is used only where a place picture is needed (the codex); the map shows the family's own figures.

## Lore
The family names and units are those of decision 0023. "Tyranid brood" is established usage; "plague band", "cult band" and "Necron war band" are our own plain words. That a plague band offers to serve a Chaos army is our own rule, in the spirit of the setting (Nurgle's servants serve the Dark Gods), not a canon event. The codex line "What crawls out of the pits does not stay in them." is our own.
