# 0008: Hero powers (the game's spells)

Date: 2026-12-03

## Decision
Every hero class gets one **discipline** of powers, driven by one of its skills. This is the game's spell system, and it keeps heroes at the centre: a hero's rank in the skill decides which powers it may use and how large its pool of points is, so a veteran caster changes a battle in a way a beginner cannot.

| Class | Discipline | Skill | Points | Kind |
|---|---|---|---|---|
| Canoness, Hospitaller | Acts of Faith | Acts of Faith | Faith | miracles: guard, heal, raise |
| Librarian | Librarius | Psychic Mastery | Warp Charge | psychic: blasts, wards, curses |
| Captain | Rites of Battle | Command | Command | orders and oaths, no witchery |
| Weirdboy | Power of the Waaagh! | Psychic Mastery | Waaagh! Energy | psychic: big blasts that can backfire |
| Warboss | Da Boss's Orders | Waaagh! | Waaagh! Energy | bellowed orders |
| Sorcerer | Dark Hereticus | Psychic Mastery | Warp Charge | psychic: curses and one huge blessing |
| Chaos Lord | Dark Pacts | Marks of Chaos | Favour | bargains paid in blood |

A Chaos Spawn has no powers. The data is `data/powers.json` (7 disciplines, 43 powers), the rules are `scripts/core/powers.gd`.

### Rules
- **Levels and ranks.** Powers have levels 1 to 4 and cost 3, 5, 8 and 12 points. The skill's rank (Basic to Master) opens the level of the same number. Level 1 needs no rank at all, so every hero casts from its first day.
- **The pool.** 5 points without the skill, then 8, 12, 18 and 24 by rank, plus 1 per hero level, plus relics and sub-faction. A quarter of the pool comes back each morning in the field (at least 2), all of it when the day starts in one of your own strongholds.
- **Learning.** A hero starts with its discipline's starter power. Every other power is studied in an own stronghold of the hero's faction: the Shrine of Powers (levels 1 and 2) and the Great Shrine of Powers (levels 3 and 4), each named for its faction (Scriptorium and Convent-Shrine, Reclusiam and Librarius, Weirdboy Tower and Idol of Gork, Dark Fane and Sorcerer's Spire). The hero remembers the best shrine it has studied in, so a power above its rank arrives when the rank does. Sub-faction signature powers (decision 0011) come with rank alone.
- **In battle.** Casting takes the hero's action for the round instead of its own blow. Effects last until the battle ends; the same power never stacks on a unit. Blasts ignore defence and deal half damage to a hero. The old free passives stay as they were: the warp blast of Psychic Mastery and the healing of Acts of Faith cost nothing and happen every round.
- **Who picks.** In a played battle the player picks (Saša, 2026-12-03: "picking each round first"; that battle mode is decision 0012 and calls the same `Powers` functions). In the quick battle `Powers.auto_pick` chooses: it works out what each power is worth this fight, casts the best one if it beats the hero's own blow and is worth its points, and casts nothing when the enemy falls this round anyway. In the hero screen a battle power can be switched off, and the quick battle then never casts it.
- **On the map.** Four powers work on the map, once a day each: Hand of the Emperor and Warptime add movement; Gate of Infinity and Da Jump carry the hero and army to an explored, open hex in range.
- **Backfire.** A Weirdboy's powers kick back one cast in ten for a tenth of its health. It never kills.
- **Protection.** Harm from enemy powers and warp blasts is lowered by the target side's resistance (Shield of Faith, relics, Aegis of the Emperor), capped at 75%. Null Zone strips it, down to none.

### Balance
Flat attack and defence bonuses turned out far too strong on cheap troops, because the battle formula multiplies damage by attack over defence. So army-wide powers give percentages (damage dealt, damage taken), level 1 blessings touch one unit, and blast numbers grow with hero level. To make room for powers, the passives were trimmed: Psychic Mastery's warp blast is [14, 30, 56, 88] + [3, 6, 9, 12] per level (was [35, 75, 140, 220] + [8, 14, 22, 30]); Acts of Faith heal [6, 7, 7, 7]%, resist [10, 20, 25, 25]% and add [1, 2, 2, 3] defence (was [9, 14, 16, 17]%, [15, 30, 40, 50]% and [1, 2, 3, 4]). The Canoness gained attack and health (10 attack and 135 health at the start, was 9 and 125; +3 attack and +28 health per level, was +2 and +25), the Warboss gains 28 health per level (was 26), and two Sororitas titles were retuned.

`tools/power_report.gd` prints what each class's powers are worth as extra army size, and with `base` the class table with every power held back.

## Result (average win %, typical builds, 200 fights per cell)
| Stage | Canoness | Hospitaller | Captain | Librarian | Warboss | Weirdboy | Chaos Lord | Sorcerer | Single match-ups |
|---|---|---|---|---|---|---|---|---|---|
| Border clash | 44 | 51 | 44 | 58 | 48 | 54 | 46 | 55 | 6 to 92 |
| Warzone | 62 | 43 | 37 | 36 | 46 | 58 | 50 | 63 | 0 to 99 |
| Apocalypse | 48 | 46 | 59 | 52 | 38 | 57 | 56 | 44 | 0 to 99 |

Target as in decision 0007: every class between 35 and 65% in every stage.

Decision 0014 changed who is hit in the quick battle later the same day and retuned some of the numbers above. Its table and `docs/skirmish-report.md` are the current ones; this section records the pass as it stood.

## Names and where they come from
The rule for this project is no invented facts, so every power carries a `lore` field. **What each power does in this game is our own design in every case.** Only the names are taken from the setting.

- **canon (41):** an established Warhammer 40,000 name, found in the project's sourced research notes (`/mnt/project-files/research/wh40k/`) or checked on the web on 2026-12-03.
  - Space Marines: Smite, Might of Heroes, Veil of Time, Null Zone, Fury of the Ancients, Gate of Infinity ("The Gate of Infinity"), Vortex of Doom, and the Chapter powers Unleash Rage (Blood Angels) and Living Lightning (Space Wolves): [Lexicanum, Imperial Psychic Powers](https://wh40k.lexicanum.com/wiki/Purgatus). Rites of Battle (a Captain's ability) and Oath of Moment (the army rule): [Wahapedia, Captain](https://wahapedia.ru/wh40k10ed/factions/space-marines/Captain). Combat Doctrines (an army rule): research notes. Orbital Bombardment: seen only as the title of a Dawn of War II: Retribution wiki page in a web search; not checked in a tabletop source.
  - Adepta Sororitas: Divine Guidance, Hand of the Emperor, Light of the Emperor, Aegis of the Emperor, The Passion, Spirit of the Martyr: listed as Sacred Rites in a Bolter and Chainsword forum summary from 2019, read on 2026-12-03. (The research notes had left two of them unverified.)
  - Orks: Frazzle, Warpath, Da Jump, 'Eadbanger, Zzap, Power Vomit (older name: Psychic Vomit), Foot of Gork: research notes and a Bell of Lost Souls article on Ork powers from 2018, read on 2026-12-03. WAAAGH!: research notes. Green Tide: the name of an Ork detachment ([Warhammer Community](https://www.warhammer-community.com/en-gb/articles/oF9lqBJE/green-tides-and-dread-mobs-new-ork-detachments-go-back-to-their-roots/)), used here for a power.
  - Chaos Space Marines: Infernal Gaze, Prescience, Warptime, Death Hex, Diabolic Strength, Gift of Chaos, Weaver of Fates (Tzeentch), Miasma of Pestilence (Nurgle), Delightful Agonies (Slaanesh): research notes and a Bell of Lost Souls article on Chaos powers from 2017, read on 2026-12-03. Dark Pact, Death to the False Emperor, The Long War, Dark Apotheosis: research notes, where they are the Dark Pacts army rule, a battle cry and two terms of the lore (the ten-thousand-year war, and ascension to daemonhood). Here they name powers.
- **unverified (1):** Mob Rule. The research notes use it for the idea that bigger mobs fight better, but the name was not confirmed as a rule in this pass.
- **invented (1):** Get Stuck In!

Discipline names: Acts of Faith, Librarius, Dark Hereticus and Dark Pacts are in the research notes; Rites of Battle is the Captain's ability used as a discipline name; **Power of the Waaagh!** is believed to be the tabletop name of the Ork discipline but was not confirmed; **Da Boss's Orders** is invented. The names of the point pools (Faith, Warp Charge, Command, Waaagh! Energy, Favour) are our own choice of words.

## Still open
- Numbers were tuned with typical builds and the first sub-faction of each faction, in the quick battle only.
- **Single match-ups are more lopsided than before this pass.** The last column of the table shows the lowest and highest cell of each stage; before powers they ran from 9 to 93, 15 to 87 and 14 to 88. The worst are a Hospitaller against a Librarian (0 to 6% in every stage) and a Librarian against a Weirdboy. Part of this is how the quick battle works: its fights vary little, so a small edge wins nearly every time. Measured on the worst pair: without Null Zone's 8% extra damage and with half its stripping, the Hospitaller wins 63% of the Warzone fights instead of none. Blasts also ignore defence, which probably costs a small, expensive army more than a horde. The class averages hide all this, and it should be looked at again once battles are played by hand.
- Powers are worth very different amounts by class (`docs/power-report.md`): the Librarian's are worth an army 40 to 48% larger, while the Canoness's (-2 to +5%) and the Captain's before the late game (-2 to -1%) are worth close to nothing in the quick battle.
- Powers are learned automatically at a shrine. Choosing which power to learn (as Heroes 4's mage guilds roll different spells per town) could come later.
- The computer opponent builds the shrines and visits them, but does not yet cast map powers.

2026-12-11: decision 0046 widens this to 96 powers (stage 1 of about 190), with new kinds of effect, a list of the Hospitaller's own, and a flavour line and a name source on every power.
