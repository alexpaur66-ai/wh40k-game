# 0069: Dark pacts, and the Chaos Lord's chance for glory

Date: 2026-12-20. Played battles only: the quick battle is unchanged.

## Why

After decision 0068 six units still had no rule of their own on the battlefield, two of them the core of every Chaos army (Chaos Space Marines, Possessed), and the Chaos Lord was the weakest class in played battles (31 / 28 / 44% at Border clash, Warzone and Apocalypse). On the tabletop every unit of the Chaos Space Marines has one rule in common that no other faction has: it may bargain for a stronger blow and sometimes pays for it. That is a thing to decide each time a stack acts, which is what the troops of this game lacked most (Saša, 2026-12-14: every fight feels the same).

## What changes

**Dark pacts** (trait `dark_pact` in `data/tactics.json`: Cultists, Chaos Space Marines, Possessed, Helbrute, Raptors, Havocs, Chosen, Defiler; and the Chaos Lord and the Sorcerer through the new `"hero_traits"`, a hero's traits by its class). On its own turn such a stack may make a pact as it shoots or strikes: the order `attack` or `shoot` with `"pact": true`. The blow deals 15% more damage (`"pct"`). Before it, 28 times in 100 (`"fail_pct"`), the warp takes a tenth of the stack's health (`"toll_pct"`), and what is left strikes. The toll never takes the last of a stack. A pact is made for a stack's own shot or blow only, never for a blow back or answering fire. `TacticalBattle.pact_pct`, `pact_toll`, `_make_pact`; the toll is told as a `tick` event marked `"pact"`, the `hit` carries `"pact"`.

**Unholy Bloodshed** (trait `unholy_bloodshed`: Possessed). Once a battle, their first pact adds 30% instead of 15%.

**Chance for Glory** (trait `chance_for_glory`: the Chaos Lord). Once a battle, the first blow he strikes hand to hand on his own turn deals 50% more damage, pact or no pact (`TacticalBattle.glory_mult`; the forecast's and the hit's `"glory"`).

**The forecast.** `forecast(u, target, ranged, from, true)` forecasts the sworn blow: `"pact"` (the percent), `"pact_fail"`, `"pact_toll"`, `"pact_slain"`; its `"max"` is the whole stack's blow under the pact, its `"min"` the blow of the stack the toll has thinned.

**The battle AI** swears a pact when what it adds to the blow, on the scale of its exchanges, outweighs what the warp may take from the stack (`BattleAI._with_pact`, `PACT_PRICE`): for a volley that cuts deep, not for a scratch.

**The screen.** P swears a pact for the stack whose turn it is, and P again takes it back; a stack stays sworn until told otherwise. The line under the field offers it and names its price; the plate over an enemy says "[P] to make a dark pact: +15%" or, sworn, "Dark Pact: +15%; 28 in 100 the warp takes 3 of them first" with the blow it would then deal. "Dark Pact!" rises over the blow, "The warp takes its due" over a stack that pays, "Chance for Glory!" over the Chaos Lord's first blow, which the plate and the line under the field announce beforehand. The cards name the traits. F and P are now in the settings' list of keys (F was missing since decision 0068).

**Words.** Codex rules page "Dark pacts" (eleven pages now), a sentence in the battlefield hint, showcase "Dark pacts" (build 2026-12-21: a Chaos Lord against the Orks, a Sorcerer against the Space Marines).

## Sources

On the tabletop, in the 10th edition (Wahapedia, read 2026-12-20):
- Dark Pacts, the faction's rule: each time a unit with it is selected to shoot or fight it can make a Dark Pact; it first takes a Leadership test and suffers D3 mortal wounds if it fails; its weapons then have Lethal Hits or Sustained Hits 1 until the end of the phase. Listed as the faction ability on the datasheets of the Legionaries, Possessed, Chosen, Havocs, Raptors, Helbrute, Cultist Mob, Defiler, Chaos Lord and Sorcerer (https://wahapedia.ru/wh40k10ed/factions/chaos-space-marines/Legionaries and the others beside it).
- Leadership 6+ for all of them but the Cultists (7+): a test on two dice fails 10 times in 36, the 28 in 100. D3 mortal wounds on a squad of ten with two wounds each is a tenth of it on average: the toll. The game keeps one price for every stack, the Cultists and the heroes too.
- Possessed: Unholy Bloodshed, once per battle, when the unit makes a Dark Pact its weapons also have Devastating Wounds until the end of the phase (https://wahapedia.ru/wh40k10ed/factions/chaos-space-marines/Possessed). Here: a pact worth twice as much, once.
- Chaos Lord: Chance for Glory, once per battle at the start of the Fight phase, his melee weapons gain 1 to Strength, Attacks, Armour Penetration and Damage until the end of the phase (https://wahapedia.ru/wh40k10ed/factions/chaos-space-marines/Chaos-Lord). Here: his first blow hand to hand, without a choice of when.

The numbers 15, 30 and 50 are the game's, set by what was measured.

## What was measured

Tactical report, played win % with the margin in brackets, Border clash / Warzone / Apocalypse, 20 fights a pairing:

| | before (decision 0068) | now |
|---|---|---|
| Chaos Lord | 31 (-12) / 28 (-16) / 44 (-16) | 47 (-7) / 39 (-10) / 54 (-14) |
| Sorcerer | 56 (+11) / 57 (+16) / 57 (-4) | 56 (+13) / 61 (+22) / 56 (-3) |
| Chaos Space Marines | 44 / 43 / 51 | 52 / 50 / 55 |
| Adepta Sororitas | 56 / 61 / 48 | 53 / 60 / 47 |
| Space Marines | 47 / 40 / 40 | 46 / 39 / 40 |
| Orks | 57 / 56 / 62 | 55 / 51 / 60 |
| pairings won or lost outright, of 56 | 0 / 8 / 0 | 1 / 5 / 1 |

The four factions stand closer together than before at every stage. The Hospitaller (45 / 39 / 52 to 39 / 36 / 51) and the Weirdboy at Warzone (45 to 38) pay most of what Chaos gains.

How the numbers were chosen (probes of one class against all the others, 20 fights a pairing, Chaos Lord and Sorcerer):

| pact, toll, glory | Chaos Lord | Sorcerer |
|---|---|---|
| none | 31 / 28 / 44 | 56 / 57 / 57 |
| troops only +25%, a tenth | 35 / 29 / 44 | 69 / 67 / 64 |
| troops and heroes +25%, a tenth | 44 / 34 / 48 | 69 / 67 / 62 |
| +20%, a tenth | 39 / 34 / 51 | 69 / 66 / 59 |
| +25%, a fifth | 34 / 36 / 45 | 65 / 64 / 58 |
| +20%, 15% | 33 / 32 / 48 | 65 / 65 / 59 |
| +15%, a tenth | 33 / 29 / 47 | 60 / 64 / 56 |
| no pacts, glory +100% | 49 / 39 / 51 | |
| +15%, a tenth, glory +50% (built) | 47 / 39 / 54 | 56 / 61 / 56 |
| +15%, a tenth, glory +75% | 56 / 43 / 54 | |
| +15%, a tenth, glory +100% | 58 / 42 / 57 | 56 / 61 / 56 |
| +25%, a tenth, glory +100% | 64 / 49 / 56 | |

The pact by itself lifts the Sorcerer, whose battles are long and decided by his troops, and hardly the Chaos Lord, whose battles are decided by his own duel: at the tabletop's +25% the Sorcerer became the second strongest class of the game and the Chaos Lord stayed the weakest. The Chaos Lord's own rule does what the pact does not: one stronger blow flips duels that two battle AIs otherwise play the same way every time (decision 0061). So the pact is +15% and his Chance for Glory +50%.

## Still wrong

- The Chaos Lord is still below the middle at Warzone (39), with a margin of -10: he loses his lost battles clearly.
- The Hospitaller falls to 39 / 36 / 51 and the Weirdboy to 38 at Warzone. The Librarian is still the weakest class at Warzone (26), the Canoness the strongest (84).
- The toll is one price for every stack. On the tabletop a lone hero or a Helbrute pays D3 wounds of its few, far more than a tenth, and a mob of Cultists far less.
- Chance for Glory is spent by the Chaos Lord's first blow hand to hand whether the player would keep it or not; the battle AI does not seek the best target for it.
- The Chaos Icon (a re-roll of the pact's test), the Helbrute's Dark Ascension (both of a pact's gifts for troops near it), the Defiler's Daemonforge and the Legionaries' Veterans of the Long War are not built.
- A pact is not made for a blow back or for answering fire, and the quick battle has none.
- Four units still have no rule of their own: Boyz, Nobz, Meganobz and Paragon Warsuits. The Orks' Waaagh! is the next piece of this pass, and the Orks are the strongest faction at Apocalypse (60): it will need a price.
- Lairs and sieges were not replayed by hand with these rules.

## Tests

`tests/tactical_tests.gd` `test_dark_pacts`: the data's price and the eight troops; a forecast names the price and the two ends of the sworn blow; with the test forced to pass the whole stack strikes harder and no toll is told, with it forced to fail the toll is told before the blow and the thinned stack strikes; the Possessed's Unholy Bloodshed is forecast and spent; Boyz make no pacts; the warp does not take the last of a stack; the battle AI swears for a volley into the Boyz and not for a scratch on a Land Raider; the lords' traits, the Chaos Lord's Chance for Glory forecast for a blow and not for a shot, landing as forecast, spent, and his next blow an ordinary one.

`tests/ui_pacts.gd` (run by `tests/ui_tactical.gd`, alone with `-- only=pacts`): the line under the field and the plate offer the pact, P swears it and takes it back, the plate names what it adds and what the warp may take, a sworn shot is paid for before it lands, the Possessed's first pact is forecast at +30%, and the Chaos Lord's Chance for Glory is announced, shown on the plate and spent by his blow.

`tests/showcase_tests.gd` `_pacts`, `tests/ui_explain.gd` (eleven rules pages, the pacts' page with the data's numbers).
