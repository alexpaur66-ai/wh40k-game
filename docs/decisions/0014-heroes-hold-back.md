# 0014: Troops screen their hero, and a hero among its troops is careful

Date: 2026-12-03

## Problem
In the quick battle a new hero often fell in a fight its army won. The campaign thread found it in its first chapter (guard report on PR #14), and the played-battles thread measured the two causes with switches in `AutoResolver`: every blow picked evenly between the stacks and the hero, and the hero struck a random stack every round and took the return blow.

Measured here before the change: a level 1 hero with a second-week army (the start army plus tiers 1-2 worth 6,000) against the Genestealer Lair, 100 quick battles per class. The army won every battle, and the hero fell in this share of them:

| | Canoness | Hospitaller | Captain | Librarian | Warboss | Weirdboy | Chaos Lord | Sorcerer |
|---|---|---|---|---|---|---|---|---|
| before | 34% | 34% | 35% | 70% | 70% | 100% | 37% | 78% |
| now | 6% | 7% | 7% | 4% | 4% | 1% | 4% | 2% |

## Decision
Two rules in the quick battle (`scripts/core/auto_resolver.gd`), for every hero on either side:

1. **Troops screen their hero.** Stacks are picked evenly, as before. A hero among its troops is one fighter among many: a blow, a warp blast or an unaimed power finds it as often as its share of the health on its side, and never more often than one of the stacks (`AutoResolver.pick_target`). A hero alone is the only target. Powers that are aimed at the hero (Gift of Chaos, 'Eadbanger, Death Hex) still find it.
2. **A hero among its troops is careful.** While its troops have more health left than the hero, it strikes only a target whose return blow would cost it at most 20% of the health it has left (`HERO_CAUTION_PCT`); a return blow that is already spent costs nothing. If there is no such target it waits for the end of the round, so that its troops draw the return blows first. If there is still none, it uses a power that is worth its points, and otherwise holds back for the round; the battle log says so. A hero who is the greater part of its force fights as before, and casting is not affected.

A veteran hero has the health to take most return blows, so it still fights in the front rank. A beginner stays behind its line until the line thins.

Fights between troops alone are exactly as they were, so the faction duels of decision 0002 do not move.

## What was tried and dropped
- Picking every target by its health (the played-battles thread's first proposal). It protects the hero about as well (2 to 7% in the test above), but it changes fights between troops, so the faction duel table would have to be made and checked again.
- A flat screen (the hero counts a quarter of a stack). It shifted the hero classes further and kept a veteran with a token army as safe as a beginner behind a host.
- Caution without the "greater part of its force" clause. A hero with a few survivors then watched its last troops die instead of fighting.

## Balance
The rules help frail heroes most, because they now live to cast for the whole battle. Without retuning, the psykers gained up to 12 points a stage and Canoness and Captain lost up to 16 (Canoness 28% in the Border clash, Captain 23% in the Warzone). So the fighters got more of their own blow and the strongest blasts were trimmed:

- Close Combat: the hero's damage is +15 / 35 / 60 / 90% by rank (was +10 / 25 / 45 / 70%).
- Canoness starts with 12 attack and 10-14 damage (was 10 and 9-13). Captain starts with 9 attack and 120 health (was 8 and 100). Chaos Lord starts with 9 attack (was 8). Warboss starts with 110 health (was 100). Hospitaller gains 35 health a level (was 32), Sorcerer 20 (was 18).
- Librarius: Smite 12 + 10 a level (was 14 + 10), Fury of the Ancients 20 + 8 (was 12 + 8), Vortex of Doom 80 + 34 (was 66 + 34).
- Power of the Waaagh!: Zzap 22 + 18 (was 26 + 18), Foot of Gork 28 + 22 (was 36 + 24).
- Dark Hereticus: Gift of Chaos 16 + 28 (was 28 + 26).

Result (average win %, typical builds, 200 fights per cell, `docs/skirmish-report.md`):

| Stage | Canoness | Hospitaller | Captain | Librarian | Warboss | Weirdboy | Chaos Lord | Sorcerer | Single match-ups |
|---|---|---|---|---|---|---|---|---|---|
| Border clash | 47 | 44 | 50 | 57 | 49 | 53 | 43 | 53 | 3 to 97 |
| Warzone | 62 | 40 | 40 | 37 | 47 | 61 | 50 | 63 | 0 to 99 |
| Apocalypse | 47 | 45 | 58 | 55 | 40 | 54 | 53 | 43 | 0 to 100 |

Target as in decisions 0007 and 0008: every class between 35 and 65% in every stage. `docs/balance-report.md` now also shows, in its lair table, how often the level 1 hero falls in a won fight.

## Still open
- The played battle (decision 0012) has its own battle AI; the same idea goes into it there. Numbers for both kinds of battle are to be tuned together once both are on main.
- Single match-ups stay as lopsided as decision 0008 describes.
- A hero that holds back shows nothing in the battle scene yet; only the log says it.
