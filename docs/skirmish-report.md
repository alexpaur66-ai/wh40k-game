
# Skirmish report

Win % of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of 200 fights. Regenerate with tools/skirmish_report.gd.

## Border clash
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 54 | 59 | 22 | 59 | 70 | 58 | 42 | 31 | avg 49 |
| hospitaller | 34 | 53 | 53 | 18 | 41 | 42 | 65 | 63 | avg 46 |
| captain | 74 | 42 | 51 | 36 | 71 | 38 | 67 | 22 | avg 50 |
| librarian | 44 | 80 | 64 | 50 | 42 | 2 | 78 | 16 | avg 47 |
| warboss | 28 | 59 | 36 | 53 | 49 | 80 | 40 | 64 | avg 51 |
| weirdboy | 36 | 56 | 55 | 96 | 21 | 46 | 50 | 69 | avg 53 |
| chaos_lord | 53 | 28 | 26 | 20 | 63 | 48 | 57 | 10 | avg 38 |
| sorcerer | 67 | 41 | 76 | 82 | 30 | 27 | 92 | 51 | avg 58 |

## Warzone
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 52 | 70 | 83 | 74 | 60 | 32 | 85 | 10 | avg 58 |
| hospitaller | 19 | 51 | 70 | 3 | 82 | 42 | 42 | 47 | avg 44 |
| captain | 15 | 28 | 47 | 37 | 73 | 21 | 61 | 10 | avg 36 |
| librarian | 24 | 98 | 61 | 41 | 44 | 9 | 42 | 29 | avg 43 |
| warboss | 40 | 13 | 25 | 54 | 46 | 81 | 36 | 48 | avg 43 |
| weirdboy | 72 | 58 | 78 | 91 | 19 | 52 | 70 | 70 | avg 64 |
| chaos_lord | 7 | 60 | 38 | 56 | 65 | 28 | 47 | 20 | avg 40 |
| sorcerer | 91 | 50 | 88 | 67 | 50 | 26 | 78 | 52 | avg 62 |

## Apocalypse
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 53 | 53 | 58 | 22 | 88 | 31 | 72 | 33 | avg 51 |
| hospitaller | 45 | 50 | 35 | 1 | 75 | 34 | 65 | 86 | avg 49 |
| captain | 49 | 63 | 47 | 32 | 96 | 44 | 33 | 40 | avg 50 |
| librarian | 78 | 97 | 64 | 50 | 60 | 3 | 46 | 43 | avg 55 |
| warboss | 10 | 28 | 5 | 39 | 50 | 94 | 28 | 79 | avg 41 |
| weirdboy | 73 | 58 | 54 | 95 | 7 | 51 | 41 | 31 | avg 51 |
| chaos_lord | 31 | 37 | 66 | 48 | 72 | 52 | 50 | 28 | avg 48 |
| sorcerer | 63 | 13 | 56 | 58 | 18 | 70 | 68 | 50 | avg 49 |

## The new skills

Average win % of each class against all eight with one skill of decision 0034 in the build, 100 fights per pair. The skill is held at the rank a hero's second skill has at that level (Basic at level 2, Advanced at level 6, Master at level 12) and paid for with Fortitude's ranks, or the build's last ranks where it has no Fortitude (at level 12 always Fortitude's place, as in decision 0034). "Own special" is the hero's faction's special. Bands (decision 0041):

- **typical**: the class table's build, 35-65% (decision 0007).
- **takes**: the row's hero took the skill, every foe keeps the typical build. A skill must not make the class that takes it too strong: at most 65%. Below 35% only says the class's usual build is the better pick.
- **all take**: every hero at the table took it, the row's too. "All take Supply Lines" is the price of the rank alone (Supply Lines and Recruitment do nothing in a battle). In brackets, the skill's own effect: all take it, less all take Supply Lines. Added to the typical average it must not push a class the skill counters below 30%. A class it lifts is the mirror of the classes it counters; how strong the skill makes its own holder is the takes column.

### Border clash (level 2)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 49 | 21 | 24 | 16 | 17 | 40 (-5) | 42 (-3) | 42 (-3) | 51 (+6) | 45 |
| hospitaller | 46 | 13 | 18 | 7 | 8 | 39 (-2) | 38 (-3) | 39 (-2) | 43 (+2) | 41 |
| captain | 50 | 30 | 35 | 19 | 22 | 62 (-3) | 59 (-6) | 61 (-4) | 67 (+2) | 65 |
| librarian | 47 | 21 | 27 | 13 | 14 | 55 (-4) | 52 (-7) | 54 (-5) | 59 (+0) | 59 |
| warboss | 51 | 39 | 44 | 41 | 33 | 64 (+5) | 63 (+4) | 69 (+10) | 59 (+0) | 59 |
| weirdboy | 53 | 20 | 28 | 21 | 14 | 37 (+2) | 46 (+11) | 45 (+10) | 32 (-3) | 35 |
| chaos_lord | 38 | 17 | 28 | 11 | 14 | 42 (+2) | 43 (+3) | 36 (-4) | 41 (+1) | 40 |
| sorcerer | 58 | 13 | 24 | 6 | 9 | 59 (+7) | 54 (+2) | 51 (-1) | 44 (-8) | 52 |

### Warzone (level 6)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 58 | 23 | 23 | 15 | 19 | 58 (-3) | 59 (-2) | 56 (-5) | 70 (+9) | 61 |
| hospitaller | 44 | 2 | 3 | 1 | 1 | 28 (+1) | 26 (-1) | 19 (-8) | 30 (+3) | 27 |
| captain | 36 | 16 | 16 | 12 | 13 | 47 (-4) | 46 (-5) | 49 (-2) | 55 (+4) | 51 |
| librarian | 43 | 28 | 31 | 26 | 29 | 57 (+2) | 54 (-1) | 52 (-3) | 51 (-4) | 55 |
| warboss | 43 | 23 | 23 | 22 | 18 | 48 (+3) | 49 (+4) | 54 (+9) | 44 (-1) | 45 |
| weirdboy | 64 | 42 | 47 | 43 | 36 | 63 (+1) | 66 (+4) | 68 (+6) | 57 (-5) | 62 |
| chaos_lord | 40 | 10 | 13 | 8 | 10 | 40 (+0) | 37 (-3) | 40 (+0) | 46 (+6) | 40 |
| sorcerer | 62 | 37 | 38 | 34 | 33 | 60 (-1) | 59 (-2) | 57 (-4) | 52 (-9) | 61 |

### Apocalypse (level 12)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 51 | 42 | 38 | 18 | 24 | 42 (-7) | 45 (-4) | 41 (-8) | 58 (+9) | 49 |
| hospitaller | 49 | 57 | 53 | 21 | 30 | 41 (+1) | 42 (+2) | 27 (-13) | 48 (+8) | 40 |
| captain | 50 | 43 | 38 | 26 | 33 | 62 (-4) | 61 (-5) | 64 (-2) | 76 (+10) | 66 |
| librarian | 55 | 50 | 44 | 38 | 41 | 55 (-9) | 57 (-7) | 57 (-7) | 54 (-10) | 64 |
| warboss | 41 | 31 | 28 | 31 | 22 | 42 (+4) | 46 (+8) | 56 (+18) | 39 (+1) | 38 |
| weirdboy | 51 | 57 | 48 | 51 | 38 | 60 (+2) | 61 (+3) | 67 (+9) | 46 (-12) | 58 |
| chaos_lord | 48 | 36 | 19 | 13 | 18 | 46 (+9) | 37 (+0) | 35 (-2) | 40 (+3) | 37 |
| sorcerer | 49 | 50 | 35 | 32 | 28 | 48 (+3) | 40 (-5) | 47 (+2) | 31 (-14) | 45 |

Outside the band: none
(**!** outside its band.)
