
# Skirmish report

Win % of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of 200 fights. Regenerate with tools/skirmish_report.gd.

## Border clash
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 52 | 62 | 33 | 40 | 54 | 55 | 43 | 41 | avg 47 |
| hospitaller | 33 | 53 | 35 | 3 | 68 | 60 | 53 | 51 | avg 44 |
| captain | 67 | 70 | 45 | 25 | 44 | 54 | 66 | 29 | avg 50 |
| librarian | 58 | 97 | 73 | 51 | 40 | 4 | 81 | 53 | avg 57 |
| warboss | 41 | 28 | 51 | 58 | 50 | 80 | 38 | 46 | avg 49 |
| weirdboy | 41 | 39 | 49 | 92 | 21 | 56 | 52 | 77 | avg 53 |
| chaos_lord | 62 | 46 | 34 | 12 | 69 | 49 | 46 | 30 | avg 43 |
| sorcerer | 63 | 46 | 71 | 48 | 53 | 23 | 71 | 48 | avg 53 |

## Warzone
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 49 | 85 | 92 | 81 | 66 | 30 | 83 | 16 | avg 62 |
| hospitaller | 8 | 50 | 41 | 0 | 86 | 55 | 27 | 55 | avg 40 |
| captain | 12 | 61 | 46 | 42 | 57 | 24 | 60 | 18 | avg 40 |
| librarian | 23 | 99 | 59 | 54 | 14 | 1 | 31 | 16 | avg 37 |
| warboss | 35 | 15 | 42 | 87 | 48 | 79 | 30 | 43 | avg 47 |
| weirdboy | 70 | 44 | 83 | 98 | 21 | 53 | 65 | 55 | avg 61 |
| chaos_lord | 19 | 71 | 42 | 75 | 72 | 35 | 51 | 37 | avg 50 |
| sorcerer | 82 | 43 | 85 | 85 | 53 | 42 | 66 | 48 | avg 63 |

## Apocalypse
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 50 | 96 | 28 | 12 | 89 | 24 | 30 | 51 | avg 47 |
| hospitaller | 6 | 50 | 3 | 0 | 85 | 87 | 29 | 98 | avg 45 |
| captain | 66 | 96 | 53 | 13 | 94 | 34 | 48 | 65 | avg 58 |
| librarian | 88 | 100 | 90 | 46 | 51 | 5 | 45 | 14 | avg 55 |
| warboss | 10 | 17 | 5 | 47 | 53 | 81 | 31 | 78 | avg 40 |
| weirdboy | 77 | 9 | 65 | 96 | 19 | 50 | 74 | 45 | avg 54 |
| chaos_lord | 71 | 74 | 55 | 60 | 63 | 23 | 48 | 34 | avg 53 |
| sorcerer | 43 | 4 | 32 | 85 | 20 | 48 | 65 | 49 | avg 43 |

## The new skills

Average win % of each class against all eight with one skill of decision 0034 in the build, 100 fights per pair. The skill is held at the rank a hero's second skill has at that level (Basic at level 2, Advanced at level 6, Master at level 12) and paid for with Fortitude's ranks, or the build's last ranks where it has no Fortitude (at level 12 always Fortitude's place, as in decision 0034). "Own special" is the hero's faction's special. Bands (decision 0041):

- **typical**: the class table's build, 35-65% (decision 0007).
- **takes**: the row's hero took the skill, every foe keeps the typical build. A skill must not make the class that takes it too strong: at most 65%. Below 35% only says the class's usual build is the better pick.
- **all take**: every hero at the table took it, the row's too. "All take Supply Lines" is the price of the rank alone (Supply Lines and Recruitment do nothing in a battle). In brackets, the skill's own effect: all take it, less all take Supply Lines. Added to the typical average it must not push a class the skill counters below 30%. A class it lifts is the mirror of the classes it counters; how strong the skill makes its own holder is the takes column.

### Border clash (level 2)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 47 | 18 | 20 | 13 | 12 | 39 (-2) | 37 (-4) | 38 (-3) | 43 (+2) | 41 |
| hospitaller | 44 | 17 | 27 | 13 | 15 | 40 (-4) | 42 (-2) | 40 (-4) | 46 (+2) | 44 |
| captain | 50 | 27 | 31 | 18 | 21 | 55 (+2) | 43 (-10) | 50 (-3) | 57 (+4) | 53 |
| librarian | 57 | 36 | 42 | 25 | 28 | 68 (-4) | 63 (-9) | 66 (-6) | 71 (-1) | 72 |
| warboss | 49 | 32 | 41 | 36 | 27 | 54 (+3) | 65 (+14) | 59 (+8) | 51 (+0) | 51 |
| weirdboy | 53 | 23 | 31 | 27 | 17 | 41 (-1) | 54 (+12) | 53 (+11) | 39 (-3) | 42 |
| chaos_lord | 43 | 19 | 26 | 13 | 15 | 46 (+4) | 42 (+0) | 40 (-2) | 43 (+1) | 42 |
| sorcerer | 53 | 14 | 23 | 8 | 9 | 50 (+4) | 47 (+1) | 44 (-2) | 44 (-2) | 46 |

### Warzone (level 6)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 62 | 25 | 29 | 16 | 20 | 60 (-6) | 65 (-1) | 59 (-7) | 69 (+3) | 66 |
| hospitaller | 40 | 2 | 4 | 1 | 1 | 27 (+0) | 26 (-1) | 18 (-9) | 30 (+3) | 27 |
| captain | 40 | 13 | 15 | 13 | 12 | 48 (-4) | 48 (-4) | 53 (+1) | 55 (+3) | 52 |
| librarian | 37 | 26 | 24 | 22 | 23 | 41 (-2) | 41 (-2) | 42 (-1) | 42 (-1) | 43 |
| warboss | 47 | 27 | 28 | 30 | 21 | 60 (+5) | 53 (-2) | 67 (+12) | 55 (+0) | 55 |
| weirdboy | 61 | 47 | 46 | 44 | 38 | 59 (+3) | 60 (+4) | 65 (+9) | 49 (-7) | 56 |
| chaos_lord | 50 | 10 | 13 | 9 | 11 | 41 (+0) | 40 (-1) | 38 (-3) | 45 (+4) | 41 |
| sorcerer | 63 | 31 | 35 | 27 | 27 | 59 (+2) | 53 (-4) | 55 (-2) | 51 (-6) | 57 |

### Apocalypse (level 12)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 47 | 40 | 32 | 19 | 27 | 46 (-3) | 45 (-4) | 40 (-9) | 56 (+7) | 49 |
| hospitaller | 45 | 62 | 62 | 32 | 40 | 51 (-1) | 58 (+6) | 38 (-14) | 55 (+3) | 52 |
| captain | 58 | 52 | 42 | 30 | 35 | 63 (-5) | 59 (-9) | 63 (-5) | 73 (+5) | 68 |
| librarian | 55 | 48 | 41 | 31 | 36 | 54 (-1) | 53 (-2) | 49 (-6) | 51 (-4) | 55 |
| warboss | 40 | 29 | 22 | 32 | 18 | 44 (+6) | 46 (+8) | 58 (+20) | 38 (+0) | 38 |
| weirdboy | 54 | 50 | 42 | 47 | 33 | 55 (+4) | 58 (+7) | 64 (+13) | 45 (-6) | 51 |
| chaos_lord | 53 | 30 | 13 | 12 | 13 | 42 (+7) | 34 (-1) | 40 (+5) | 46 (+11) | 35 |
| sorcerer | 43 | 40 | 28 | 25 | 23 | 46 (+5) | 45 (+4) | 42 (+1) | 33 (-8) | 41 |

Outside the band: none
(**!** outside its band.)
