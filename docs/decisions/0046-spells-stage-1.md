# 0046: More spells, with lore and flavour (stage 1 of about 190)

Date: 2026-12-11

Saša found the spells too few, dull and without lore or flavour ("absolutely no lore/flavour texts"), and the icons ugly. An audit (43 powers, one discipline per class, six kinds of effect, 16 of 19 blessings a plain "+X% damage", the Canoness and the Hospitaller sharing one list, no flavour line anywhere) and a proposal of about 190 powers in five stages went to Saša in the doc "Spells and relics: audit and proposal". Saša chose **"A: All of it, about 190"**. This is stage 1: the engine for the new kinds of effect, every class's own list reworked and widened, the Hospitaller's own list, and a flavour line on every power and every relic. The other stages (each class's full list, sub-faction powers, the psychic schools, more relics and Chaos boons) come later, each with its own pull request; how a hero learns powers and the other choices of the doc are asked one at a time.

## What is in the game now
96 powers (43 kept, 53 new), one discipline per class:

| Discipline | Class | Powers | New |
|---|---|---|---|
| Acts of Faith | Canoness | 12 | 7 |
| Hymns and Rites (new) | Hospitaller | 13 | 12 (and Light of the Emperor moved here) |
| Stratagems (was Rites of Battle) | Captain | 11 | 7 |
| Librarius | Librarian | 17 | 8 |
| Power of the Waaagh! | Weirdboy | 10 | 3 |
| Da Boss's Orders | Warboss | 9 | 5 |
| Dark Hereticus | Sorcerer | 14 | 5 |
| Dark Pacts and Prayers (was Dark Pacts) | Chaos Lord | 10 | 6 |

- Every power has a **"flavour"** line in the voice of its faction (our own writing; a few well-known slogans such as "Blood for the Blood God" are Warhammer phrases, not quotes) beside its **"text"**, which says plainly what it does, and a **"source"** code saying where its name was checked (below). Every relic in `data/artifacts.json` has a "flavour" line too.
- Renamed to their tabletop names: Get Stuck In! is "Get Stuck In, Ladz!", Mob Rule is "Da Bigga Dey Iz", Green Tide is "Unstoppable Green Tide". All 43 old ids are kept, so saves, the campaign's carry-over and the great scenes of decision 0036 (keyed to the level 4 ids) still find them.
- Shown in the spellbook, the codex (power and relic pages and lists), the hero screen and the tooltips (`Spellbook.where_words` says "in battle", "on the map" or "in battle and on the map"). 53 new engraved badges (`tools/art/badges.py`); battle looks for 19 of the new powers in `FxRecipes.POWERS`, the others take their family's.

## New kinds of effect
All in `scripts/core/powers.gd`, played the same way in the quick battle (`AutoResolver`) and on the battlefield (`TacticalBattle`); `data/powers.json` `_effects` lists every key.
- **Whom a power reaches**: `area` (the aimed enemy and everyone within `radius`; `friendly_fire` takes your own too), `line` (from the hero through an enemy up to `length` hexes away), `chain` (the aimed enemy, then the nearest other within 3 hexes, `jumps` times, `falloff_pct` weaker each time), `near` (everyone within `radius` of the hero). In a quick battle nobody stands anywhere, so an area takes the aim and `radius` more of the largest stacks, a line one more, a chain the largest others (`Powers._quick_hits`). The battlefield lights the struck hexes and rings the struck units while aiming, and says how many it strikes and for how much.
- **Over time**: `burn` (damage for `burn_rounds` rounds, ignoring armour), `burn_shots` (a unit's shots set their targets burning), `regen_pct`, `bleed_pct`, `rounds` (a blessing or curse that runs out). They tick at the end of each round (event `"tick"`).
- **Turns**: `stun_pct` / `stun_turns` (the unit loses its next turn, event `"stunned"`; `immune_stun` protects), `again` (another action at once, or next if the unit has acted), `speed`, `charge_pct` (harder on the first round's charge).
- **Defence**: `shield_pct` (soaks damage first), `ward_pct`, `shot_ward_pct`, `melee_ward_pct`, `resist_pct`, `deny_pct` (an enemy power aimed at the unit fails, "Turned aside"), `reprieve` (a hero who would fall keeps half its health once), `guard` (the hero takes every blow aimed at the unit), `counters` (strikes back more than once a round), `first_strike` (its return blow lands first).
- **Attack**: `armour_pierce`, `vehicle_pct` (walkers and tanks, now marked `"vehicle"` in `data/units.json`), `hero_bane_pct`, `power_vuln_pct`, `doctrine_pct` and `mob_pct` (the Space Marine and Ork rules of decision 0034, given for a battle), `long_range`.
- **The price and the points**: `self_damage_pct`, `drain_pct` (the caster heals by part of the damage), `drain_pp_pct` (the enemy hero loses points), `refund` and `refund_pp_now`, `silenced` (no more powers this battle), `cleanse` and `strip` (lift curses or blessings), `no_heal`.
- **Raising the fallen**: `revive_pct` brings a destroyed stack back with that share of what it began with; `only` limits whom a power fits (`ranged`, `melee`, `vehicle`, `troops`, `hero`, `cheap`).
- **On the map**: `prepare` (Rites of Restoration: after the hero's next won battle, `restore_pct` of the fallen return) and `bless` (Blessings of the Faithful: the stronghold the hero stands in musters `growth_pct` more this week). A power whose `"use"` is `"both"` works in battle with `"effect"` and on the map with `"map_effect"` (Warptime: another action in battle, a march on the map).

Loading a save runs `Powers.sync` on every hero (drops powers no longer on its list, keeps the pool in bounds), so `SAVE_VERSION` stays 8.

## The computer casts better
The automatic caster (`Powers.auto_pick`, used by quick battles, the battlefield's officers and the computer player) was measured with `tools/dev/power_probe.gd` (a class's win rate, how often each power is cast, and the win rate with each one held back) and changed where a power did the caster harm:
- Its own blow counts 1.25 times its damage this round (`Powers.blow_weight`): a blow lands now and its kills weaken every later round. Before this a Captain at Apocalypse won 8 points more with Linebreaker Bombardment held back, because casting it cost blows and points that Orbital Bombardment and Combat Revival needed.
- Turning powers aside or shrugging them off is weighed by the share of the enemy hero's powers that strike its side, and the warp blast only for protection (`resist_pct`), not for denial.
- A guard is worth casting only while the hero can carry the blows with room to spare; striking back more than once only against close combat.

## Balance
Every class's average against all eight typical builds (`docs/skirmish-report.md`), 35-65% in every stage (decision 0007):

| Class | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| Canoness | 49 | 58 | 50 |
| Hospitaller | 46 | 45 | 48 |
| Captain | 48 | 37 | 54 |
| Librarian | 47 | 44 | 55 |
| Warboss | 56 | 44 | 42 |
| Weirdboy | 53 | 61 | 49 |
| Chaos Lord | 38 | 42 | 45 |
| Sorcerer | 58 | 62 | 49 |

Single match-ups stay as one-sided as they were on main where one class's powers answer another's (the Librarian beats the Hospitaller about 97 to 3 in the later stages, the Weirdboy the Librarian 90 to 97 out of 100, as before this change).

The skill bands of decision 0041 hold (`tests/skill_balance_tests.gd`): the Hospitaller with Fire Discipline or Martyrdom at Master stays at or under 65%, the Sorcerer at a table where everyone took Warding at or over 30%.

Played battles (`docs/tactical-report.md`, the battle AI on both sides) still spread wider than quick battles, as decision 0012 found: at the Border the Chaos Lord wins 8% played (18% on main before this), the Warboss 77%; in the Warzone the Sorcerer 90% and the Weirdboy 21%. These are not banded; they are where a later tuning of the battle AI should look first. The faction pairs and lairs of `docs/balance-report.md` did not move outside their bands; alone against Genestealers a level 20 Canoness now beats armies worth about 54,000 (40,000 before) and a Captain 41,000 (36,000), the others stay near where they were.

Where the numbers differ from the doc: Orbital Bombardment strikes an area of radius 2 and your own troops in it; Rites of Battle gives +1 attack and +1 defence to everyone within three hexes; Da Bigga Dey Iz gives 1% more damage for every two models, up to 25%; Combat Revival brings back the largest destroyed unit at half its numbers; Final Redemption the largest at two fifths (all units at a small share made too many small stacks that drew blows away, in the quick battle); the Litany of Enduring Faith heals 1% a round; the Gift of Chaos strikes for 44 a level less 60, so it grows faster late than early; Armour of Contempt shields a quarter of the unit's health (the Captain fell to 35% in the Warzone once raising worked for his foes); Daemonforge gives 50% more damage (the Chaos Lord's 40% was not worth casting at the Border); Death to the False Emperor is +15% damage for the army (the extra return blows were worth less than they cost); Pure Faith turns aside one power in four, not nine in ten; Divine Guidance gives one unit 50% more damage and no longer long range as well (the Canoness won too many played battles at the Border with both); a line power reaches only as far as its length, so it is aimed at an enemy up to that many hexes away; the Hospitaller's hymns and the Weirdboy's Foot of Gork were lowered and her first hymns raised, so that she is not too weak in the Warzone stage and not too strong late. Possession gives +3 defence and a shield of a seventh of the Sorcerer's health (not +6 and a third): with more, a lone possessed Sorcerer and a Hospitaller who heals each round could not finish their duel in 40 rounds.

## Review fixes
The Codex review of the pull request found three faults, each now held by `test_power_aims_and_extra_turns` in `tests/tactical_tests.gd`:
- Powers that only raise the fallen (Combat Revival, Final Redemption, Tide of Traitors) were offered living wounded units too, and "biggest" counted a destroyed stack as nothing, so the computer spent them on a living stack that got nothing. They now take only the destroyed, the greatest by what it began with. With raising working, Final Redemption was lowered from three quarters to two fifths and the Litany from 2% to 1%, so that the Hospitaller with Martyrdom stays inside decision 0041's band.
- A chain (Jabbin' Fingerz) was never aimed when the computer weighed its powers, so no computer and no quick battle cast it. It is now tried on every enemy, like areas and lines.
- On the battlefield a unit that had waited lost the extra action a power gave it (Holy Fusillade, Warptime, Quickening). It now takes it.

## Not in stage 1
Summons, fear, smoke and walls, moving units on the battlefield, scrying, recall, veils, blights, looting, "last blow" powers, Endless Crusade, "I've Got a Plan", powers for the sub-factions that have none yet, the five psychic schools, new relics and Chaos boons. The icons are badges; painted icons per the doc's style plan are a later stage.

## Where the names come from
Each power's `"source"`. All names in stage 1 are tabletop names (`"lore": "canon"`); what each power does in the game is our own design, as in decision 0008. Pages opened on 2026-12-11:
- **today**: in the game before, sourced in decision 0008.
- **L**: [Lexicanum, Imperial Psychic Powers](https://wh40k.lexicanum.com/wiki/Purgatus).
- **B7**: Bell of Lost Souls, 7th edition disciplines: [Biomancy, Divination](https://www.belloflostsouls.net/?p=28740), [Pyromancy, Telekinesis, Telepathy](https://www.belloflostsouls.net/?p=28667), [Daemonology](https://belloflostsouls.net/?p=28611).
- **SM9**: [Goonhammer, Codex Space Marines 9th edition](https://www.goonhammer.com/the-goonhammer-review-codex-space-marines-9th-edition).
- **SM8**: [Frontline Gaming, Space Marine stratagems](https://frontlinegaming.org/2017/09/12/space-marine-review-stratagems/).
- **SoB9**: [Goonhammer, Codex Adepta Sororitas 9th edition](https://goonhammer.com/codex-adepta-sororitas-9th-edition-the-goonhammer-review).
- **O9**: [Goonhammer, Codex Orks 9th edition](https://www.goonhammer.com/codex-orks-9th-edition-the-goonhammer-review).
- **CSM9**: [Goonhammer, Codex Chaos Space Marines 9th edition](https://goonhammer.com/codex-chaos-space-marines-9th-edition-review-part-1-overview-and-army-rules).
- **C10** (added by decision 0082): [Wargamer, the 10th edition's core stratagems](https://www.wargamer.com/warhammer-40k/stratagems), for Smokescreen.
- **O8** (added by decision 0084): [Frontline Gaming, Ork codex review: stratagems](https://frontlinegaming.org/2018/11/20/ork-codex-review-stratagems/), for the Tellyporta.
- **CSM10** (added by decision 0084): the 10th edition Chaos Space Marines Index, as told in [a Bolter and Chainsword thread](https://bolterandchainsword.com/topic/379990-becoming-untargetable-after-being-selected-as-a-target), for Dark Obscuration.

## Tools
- `tools/dev/power_probe.gd -- class=weirdboy stage=1 n=20 worth`: a class's win rate, casts per battle, and with `worth` each power held back. `set=<power>.<key>=<json>` tries another number without editing the data (several can run side by side), `knob=blow_weight=1.0` tries the caster's weights, `take=fire_discipline` has the hero take a skill as decision 0041's tests do, `off=all` shows the class without powers.
- `tools/dev/power_shots.gd -- out=DIR` (under xvfb): stills of an area, a line and a chain being aimed, a guard, and three spellbooks.
