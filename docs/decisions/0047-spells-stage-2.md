# 0047: Spells stage 2: every sub-faction's own powers, and more of each class's list

Date: 2026-12-12

Stage 2 of the spells Saša asked for (decision 0046; Saša's pick **"A: All of it, about 190"**). It adds the sub-faction powers and the own-list powers of the proposal that the engine can play now. Not in it: the five psychic schools and any change to how a hero learns powers (both wait for Saša's answers to the open choices of the doc "Spells and relics: audit and proposal"), relics and Chaos boons (stage 5).

## What is in the game now
137 powers (96 before, 41 new):

- **Two powers for every sub-faction** (20 sub-factions, 40 powers: 35 new and the 5 that were there before: Unleash Rage, Living Lightning, Miasma of Pestilence, Weaver of Fates, Delightful Agonies). `data/subfactions.json` gives each sub-faction `"powers": [a, b]` (it had one `"power"`), and its text names both. A sub-faction power has `"subfaction"` in `data/powers.json`; only that sub-faction's heroes have it, and they know it without study as soon as their rank allows its level (`Powers.sync`, as before). Most sub-factions have one power for each of their faction's two classes; the Ultramarines, Blood Angels, Space Wolves and Khorne have both for one class, because that is where their tabletop names belong.
- **Six more of the classes' own lists**: Only in Death Does Duty End (Captain), Fear of the Darkness (Librarian), Roar of Mork (Weirdboy), Careen and Orks is Never Beaten (Warboss), Terrifying Phenomena (Chaos Lord).
- Every new power has its `"text"`, a `"flavour"` line in its faction's voice, `"lore"` and `"source"` (below), and an engraved badge (`tools/art/badges.py`). The spellbook already showed sub-faction powers with "Only for the ..." under them.

| Sub-faction | Powers (class) |
|---|---|
| Our Martyred Lady | Honour the Martyrs (Canoness), Martyred (Hospitaller) |
| Valorous Heart | Inviolate Shieldwall (Canoness), Stoic Endurance (Hospitaller) |
| Bloody Rose | Holy Rage (Canoness), Quick to Anger (Hospitaller) |
| Argent Shroud | Deeds, Not Words (Canoness), Selfless Heroism (Hospitaller) |
| Sacred Rose | Holy Trinity (Canoness), Devout Serenity (Hospitaller) |
| Ebon Chalice | Terrible Knowledge (Canoness), Suffer Not the Witch (Hospitaller) |
| Ultramarines | Scions of Guilliman, Tactical Flexibility (both Captain) |
| Blood Angels | Unleash Rage (before), Wings of Sanguinius (both Librarian) |
| Space Wolves | Living Lightning (before), Jaws of the World Wolf (both Librarian) |
| White Scars | Born in the Saddle (Captain), The Howling Wind (Librarian) |
| Goffs | Unbridled Carnage (Warboss), 'Eadbutt Wave (Weirdboy) |
| Evil Sunz | Speedwaaagh! (Warboss), Zoomin' Jump (Weirdboy) |
| Bad Moons | Showin' Off (Warboss), Shiny Zzap (Weirdboy) |
| Blood Axes | Ded Sneaky (Warboss), Kunnin' Fog (Weirdboy) |
| Deathskulls | Tough as Squig-Hide (Warboss), Lucky Glow (Weirdboy) |
| Undivided | Excessive Cruelty (Chaos Lord), Infernal Power (Sorcerer) |
| Khorne | Wrathful Entreaty, Fury of Khorne (both Chaos Lord: Khorne scorns sorcery) |
| Nurgle | Cloud of Flies (Chaos Lord), Miasma of Pestilence (Sorcerer, before) |
| Tzeentch | Warp-Borne Foresight (Chaos Lord), Weaver of Fates (Sorcerer, before) |
| Slaanesh | Blissful Devotion (Chaos Lord), Delightful Agonies (Sorcerer, before) |

## New kinds of effect
In `scripts/core/powers.gd`, played the same way in the quick battle (`AutoResolver`) and on the battlefield (`TacticalBattle`); `data/powers.json` `_effects` lists every key.
- `fallen_pct`: the side's units deal that much more damage for each of its stacks destroyed (`Powers.refresh` counts them into `fallen_now`, read by `Powers.damage_bonus` through `AutoResolver.special_pct`).
- `cowed_pct`: a cursed unit that has lost models deals that much less.
- `low_ward_pct`: a ward that works only below half strength.
- `no_counter`: the unit does not strike back (fear). `Powers.may_strike_back`, used by both battles.
- `last_blow`: a unit destroyed in close combat by a blow it did not answer strikes once more as it falls (event `"back"` with `last_blow`).
- `carnage`: a unit that destroys a stack in close combat acts again, once a round.
- `power_pct`: the caster's powers are stronger for the battle.
- `fall_heal_pct`: when the hero falls, each living unit of its side heals that share of the health it began with (once; `no_heal` stops it).
- `slay_pct` (a blast also kills that share of a stack's models) and `witch_pct` (more damage to a hero who has cast this battle).

## Where the computer was wrong, and fixed
Measured with `tools/dev/power_probe.gd`, which now takes `sub=<id>` or `sub=all` (the probed hero's sub-faction) and `set=<power>.level=N`:
- **Wards were counted twice** by `Powers.auto_pick`: once by the damage model (which already applies them) and once more on their own. A short ward (Ded Sneaky, Cloud of Flies, Inviolate Shieldwall) then looked better than the hero's own blow and its sub-faction won up to 12 points fewer with it than without. A ward with `"rounds"` now counts once; one that lasts the battle (Verse of Holy Piety, Catechism of Repugnance) keeps the old worth, since the damage model only looks 2.5 rounds ahead.
- **Martyred** was worth a fifth of the whole army even to an unhurt Hospitaller; it now counts the wounds it would heal, by how likely the hero is to fall.
- Silence on an enemy hero is worth the powers it would have cast; silence on the caster is the price only when the caster is hit.
- **Fear** (`no_counter`) is worth the return blows it saves only as far as this side has units in close combat to strike the cursed: each attack draws one return blow at most. Counted for every cursed unit, Terrifying Phenomena looked worth half the enemy's whole army and the Chaos Lord cast it nearly twice a battle on the battlefield, losing his Daemonforge and the Long War for it.

## Tuning
Sub-faction by sub-faction, each class against all eight with and without its new powers (`power_probe -- class=all sub=all`), then the class tables. Changed from the first numbers:
- Roar of Mork: every enemy within 3 hexes, -30% damage and no strike back, became **next to the Weirdboy, -20%**: within 3 hexes it took the Goff Weirdboy to 67-72% at Warzone.
- 'Eadbutt Wave: stuns **3 in 10** (was every enemy next to him).
- Holy Trinity: shots ignore **60%** of armour (was all of it, +25 points for the Sacred Rose Canoness at Border clash).
- Scions of Guilliman: **two rounds** (was three; the Captain won 76% against the Warboss at Border clash, 37% without it).
- Excessive Cruelty: hurt enemies deal **20%** less (was 10%, almost never cast).
- Infernal Power: the Sorcerer's powers **20%** stronger, no price. Its first price, losing health each round, let `bleed_pct` reach heroes, and that made Daemonforge (which the Chaos Lord often lays on himself) bleed him too: on the battlefield he fell from 69% to 11% at Apocalypse. Bleeding stays for troops only, as before.

Class averages after (Skirmish stages, first sub-faction of each faction, 200 fights per pair, `docs/skirmish-report.md`), main before this stage in brackets. All within 35-65%; the skill bands of decision 0041 pass ("Outside the band: none").

| Stage | Canoness | Hospitaller | Captain | Librarian | Warboss | Weirdboy | Chaos Lord | Sorcerer |
|---|---|---|---|---|---|---|---|---|
| Border clash | 49 (49) | 46 (46) | 50 (48) | 47 (47) | 51 (56) | 53 (53) | 38 (38) | 58 (58) |
| Warzone | 58 (58) | 44 (45) | 36 (37) | 43 (44) | 43 (44) | 64 (61) | 40 (42) | 62 (62) |
| Apocalypse | 51 (50) | 49 (48) | 50 (54) | 55 (55) | 41 (42) | 51 (49) | 48 (45) | 49 (49) |

On the battlefield (`docs/tactical-report.md`) the played results stay as wide as before (they are decided by a few dice per seed); the Chaos Lord's played share at Apocalypse is 51% (69% on main), at Border clash 18% (8%).

**Seen but not changed here:** the sub-factions' own packages (decision 0015's bonuses, not their powers) spread a class far more than the powers do: without any new power, the Warboss won 6% (Evil Sunz) to 43% (Goffs) at Border clash, the Weirdboy 11% (Deathskulls) to 48% (Goffs). The reports only measure each faction's first sub-faction. A pass over the packages is its own piece of work.

## Sources
All 35 canon names were checked on 2026-12-12 on the pages of decision 0046 (codes **SoB9**, **SM8**, **SM9**, **O9**, **CSM9**, **L**). What each power does in the game is our own design, as in decision 0008, and the sub-faction it goes with is ours where the tabletop gives it to another army: Tough as Squig-Hide is a Beast Snagga stratagem (here the Deathskulls'), Cloud of Flies is a Death Guard power (here Nurgle's Chaos Lord's), Roar of Mork was dropped from the 9th edition codex. Five Weirdboy clan powers are **invented** (`"lore": "invented"`): 'Eadbutt Wave, Zoomin' Jump, Shiny Zzap, Kunnin' Fog, Lucky Glow.

Where a power differs from the proposal's spell list: Holy Rage gives one more action, not two; Selfless Heroism guards without the leap; Tactical Flexibility is a doctrine bonus; Wings of Sanguinius is speed and damage, not flight to any hex; The Howling Wind slows without the push; Ded Sneaky and Cloud of Flies are shot wards; Warp-Borne Foresight is a shield that turns powers aside; Blissful Devotion regenerates; Careen does not explode; fear is less damage and no striking back (no step back); last blow only in close combat; Terrible Knowledge silences an enemy hero for two rounds.

## Left for later
Eighteen own-list powers of the proposal need something this stage could not touch:
- **Summons** (Summoning, Incursion): wait for Saša's answer on summons (choice 5).
- **Map powers that need `game_state.gd`** (another thread's file tonight): Endless Crusade, Emperor's Deliverance, Auspex Scan, Smell Da Fight, Warp-Sight Plea, Guerrilla Tactics, Junkboss, I've Got a Plan, Desecration of Worlds, Let the Galaxy Burn.
- **Smoke that hides units** (Smokescreen, Benediction of Darkness): needs line of sight drawn on the battlefield.
- **Moves to a chosen hex** (Hammer of Wrath, Tellyporta, Temporal Surge): need aiming in `tactical_scene.gd`.
- **Grot Shields**: one unit guarding another, not only the hero.

## Tests
`tests/spells_stage2_tests.gd` (run by `run_tests.gd` as `test_spells_stage2`): every sub-faction has two powers that exist and belong to it; a hero gets its sub-faction's powers and no other's; the fallen and cowing numbers; the bloodied ward; fear and the last blow in both battles; carnage; last rites; slay and witch; the computer silencing a foe hero.
