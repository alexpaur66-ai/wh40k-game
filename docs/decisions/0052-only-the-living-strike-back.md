# 0052: Only the living strike back; greater, livelier hosts

Date: 2026-12-12

Saša, after playing the evening build: "remove the attacking after death unless it is part of the flavour; add more animations, they are great; more units in the fights by their number is great too, it can be taken further." This records the rule change and what was added to the hosts of decision 0035.

## The rule: a destroyed stack strikes nothing back

Before, an attack and the blow struck back were both rolled from the strengths before either landed, as in Heroes 4, and the blow back was struck even when the attack had destroyed the stack. On the battlefield that read as dead troops attacking: a stack lay down in its death pose, and then hit its attacker.

Now the attack lands first. A stack it leaves standing strikes back as before (rolled from its strength before the blow, once per round). A stack it destroys strikes nothing (`TacticalBattle._strike`, `AutoResolver._blow`; the forecast and the attack tooltip know it: `back` is false when even the weakest blow destroys the target).

Three versions were weighed with `tools/skirmish_report.gd -- brief n=60 noskills` (class averages, band 35 to 65%, decision 0007):

| | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| main before | 38 to 58 | 38 to 64 | 40 to 56 |
| destroyed strike nothing, survivors at full strength (taken) | 39 to 57 | 39 to 67 | 37 to 66 |
| survivors strike back by the models left | 33 to 65 | 34 to 71 | 36 to 72 |

Scaling the blow back by the models left is closer to the tabletop, but it moved the Weirdboy and the Warboss to 60 to 72% (a big blow then takes most of the answer away), so it was left. The version taken changes only the case Saša saw. Sixty battles a cell is noisy: the Weirdboy's 64 to 67 in the Warzone is within a few points of main.

The full `skirmish_report.gd` on the merged tree (main c1b816a, with spells stage 2 of decision 0047; 200 fights a cell): every class average in 35 to 65% except the Weirdboy, 68 in the Warzone (64 in 0047's table, before this rule) and 65 at Apocalypse (51); in the skills part, the Apocalypse Weirdboy who takes the Orks' special is at 73, Fire Discipline 66, Shock Assault 68 (main: 57, 48, 51). The largest moves are Ork heroes against Chaos heroes at Apocalypse (Weirdboy against Chaos Lord 41 to 85, Warboss against Chaos Lord 28 to 80; the Chaos Lord's average 48 to 39) and the Ork mirror evening out (Weirdboy against Warboss 19 to 39 in the Warzone, 7 to 25 at Apocalypse). Big mobs are seldom destroyed by one blow and keep their answer; small elite stacks are, and lose it, as on the tabletop, where a destroyed unit does not fight back. Heroes still striking back as they die gave the same numbers, so it is the troops: a horde that wipes out a small elite stack no longer takes its answer. No single power carries it (`power_probe.gd -- class=weirdboy worth`: holding each back moves it as before), and a smaller Zzap (18 to 15 a level) took one point off; it was left as it is, because a cut to the Weirdboy's list also hits the other clans, which sat 10 to 25 points below the Goffs in the spells thread's probes before this rule. The Weirdboy is the one class to tune in the next balance pass. `balance_report.gd`'s faction duels moved at most 3 points; the Genestealer lair is harder for a day 1 army (Chaos 62 to 36% won, Space Marines 22 to 12%).

The computer's caution for its heroes (`AutoResolver.return_blow`, `HERO_CAUTION_PCT`) still counts the full blow back; it does not gamble on destroying the stack first.

The campaign played by two computers (`tools/campaign/computer_report.gd`, 42 chapters a faction) had Chaos winning 12 of 42 on main c2cdc4d. That came before this rule and before spells stage 2: the chapters Chaos won with seed 1 were 20 on main 6d9035a (before spells stage 1, decision 0046), 11 on d02b97f (after it), 12 on c2cdc4d (spells stage 2 and the roaming bands) and 10 with this rule. One seed says little: a changed chapter changes the heroes carried into the next, so whole campaigns flip, and main alone gives Chaos 12, 18 and 14 of 42 with seeds 1, 2 and 3, and Orks 19, 3 and 10. Over the three seeds, chapters won on main and with this rule (of 126): Sororitas 97 and 73, Space Marines 79 and 91, Orks 32 and 41, Chaos 44 and 47. `docs/campaign/computer-report.md` is the seed 1 run with this rule; all 84 chapters end by day 120.

## Where the lore gives it: two exceptions

- **Martyr's Last Blow** (`"martyr"` in `data/tactics.json`): the Sisters' infantry (Battle Sisters, Seraphim, Retributors, Novitiates, Dominions, Celestian Sacresants). Once a battle for each side, the first Sisters' stack destroyed by a blow it could answer still strikes back as it falls, and then falls. Canon: the Adepta Sororitas stratagem "Spirit of the Martyr" (10th edition, Hallowed Martyrs detachment) lets a destroyed Sister fight before she is removed. It is called "Martyr's Last Blow" here because a hero power is already named Spirit of the Martyr (`spirit_of_the_martyr`, decision 0046). The tabletop's once a phase became once a battle so it stays a moment, not the rule. On the battlefield the stack stands up in a gold light under the stamp "Martyr's Last Blow", strikes, and falls with the soul effect of a hero's death (`scripts/ui/death_throes.gd`, DeathThroes).
- **Deadly Demise** (`"deadly_demise"`): the vehicles and walkers (Exorcist, Dreadnought, Land Raider, Deff Dread, Killa Kans, Helbrute, Defiler). When one is destroyed its wreck may blow apart: every unit on a hex next to it, friend or foe, takes a quarter of one machine's health, which no armour turns. A wreck can set off the next. In a quick battle it can only hit the stack that destroyed it in hand-to-hand fighting. Canon: the 10th edition core rule Deadly Demise (8th edition "Explodes"): roll a D6 when the model is destroyed, on a 6 units nearby take mortal wounds. The chance here is 1 in 2 (`"chance": 50`) instead of 1 in 6 so a player sees it more than once a war. The numbers are invented. On the battlefield: a glow and embers, a blast, shrapnel, a ring on the ground, a scorch mark, smoke left smouldering, a screen shake and the stamp "Deadly Demise"; the units around flash and reel.

A power may give the same: "last_blow" (decision 0047, the Orks' "Orks is Never Beaten" and the like) lets a unit destroyed in close combat strike as it falls, even with no return blow left; the battlefield shows it like the martyr's (the stack stands for its blow, stamp "Strikes as it falls"). A first strike in close combat (decision 0046) lands before the blow, so it is answered whatever the blow does, and the forecast says so.

The Hive Tyrant's Death Throes (8th edition) was left out: the monsters thread owns the bosses tonight.

## Greater hosts

- **More pictures.** `FigureRig.host_pictures` is 6 + 14 ln(n/6) pictures for n pictures' worth (was 9 ln), at most `HOST_MAX` 64 (was 36); big machines at most `BIG_MAX` 6 (was 4). 30 models stand as 13 pictures (was 11), 94 as 29 (21), 500 as 53 (36), about 1,100 and more as 64. Each is smaller the more there are (`size_k` 0.42 at 64; it was 0.47 at 36), and the ranks spread wider and deeper (up to 7 ranks, about 2.6 hexes wide and 1.15 deep for the largest). Decision 0035 found 40 pictures read as a dark mass; the larger spread and the standards keep 64 reading as ranks in the stills.
- **Standards.** A host of 12 pictures carries its faction's standard in its second rank, one of 30 two (`BANNER_AT`, `BANNER_TWO`; the cloth is the hero banner of decision 0035, `HeroHonours.faction_banner`).
- **Volleys.** When a host shoots, figures across its ranks fire one after another with a muzzle flash each (`FigureRig.fire`), not only the shot from the stack's centre.
- **Hits ripple.** A blow reaches the near figures first and runs back through the ranks.
- **Small life.** Figures shift and raise their weapons now and then; a stack under 40% of its health stoops and sways; a marching host raises dust; the winners raise their weapons and cheer when a battle is won (`"cheer"` pose).
- **The fallen stay.** A figure that falls lies where it fell, warmed toward the ash and over a dark stain (a scorched patch under a wreck), until the battle ends; a whole stack destroyed leaves its bodies too (at most `BODY_MAX` 96 a stack). A stack healed or raised stands its bodies up again. They are drawn under everyone standing (`draw_fallen`, called by `TacticalScene._paint_units`).

## Play-test fixes in the same files

- F25: the battle's hint cards (retreat, the battlefield) go when the result shows (`Hints.put_away`, called by `TacticalScene._outcome`).
- F31: a floating name over a unit in the outer column is kept clear of the side panels (`TacticalScene._float_text`).

## In the codex

A unit's codex page lists its traits with their text and, for these two, their flavour line.

## Tests and tools

- `tests/run_tests.gd` `test_only_the_living_strike_back` and `tests/tactical_tests.gd` `test_both_sides_falling_together`: the rule and both exceptions, in both kinds of battle.
- `tests/ui_death_throes.gd` (run by `ui_tactical.gd`): plays the martyr, a wreck blowing apart, a volley, the fallen and the cheer through the battlefield screen.
- `tools/dev/death_throes_shots.gd -- out=DIR [film=1]`: stills and frames of the same.

## Not done

- The frame rate of the largest hosts on a real PC is not measured (the cloud renders in software).
