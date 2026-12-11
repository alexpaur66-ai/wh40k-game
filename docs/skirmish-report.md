
# Skirmish report

Win % of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of 200 fights. Regenerate with tools/skirmish_report.gd.

## Border clash
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 54 | 59 | 22 | 59 | 69 | 64 | 40 | 31 | avg 49 |
| hospitaller | 34 | 53 | 53 | 18 | 40 | 43 | 66 | 63 | avg 46 |
| captain | 74 | 42 | 49 | 36 | 37 | 50 | 77 | 22 | avg 48 |
| librarian | 44 | 80 | 64 | 50 | 42 | 3 | 76 | 16 | avg 47 |
| warboss | 28 | 59 | 65 | 53 | 49 | 83 | 45 | 64 | avg 56 |
| weirdboy | 35 | 56 | 53 | 97 | 15 | 52 | 45 | 68 | avg 53 |
| chaos_lord | 56 | 27 | 23 | 19 | 59 | 56 | 54 | 10 | avg 38 |
| sorcerer | 67 | 41 | 76 | 82 | 30 | 26 | 92 | 51 | avg 58 |

## Warzone
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 52 | 68 | 83 | 74 | 59 | 34 | 88 | 10 | avg 58 |
| hospitaller | 21 | 51 | 69 | 3 | 82 | 43 | 45 | 51 | avg 45 |
| captain | 15 | 28 | 47 | 37 | 67 | 28 | 69 | 10 | avg 37 |
| librarian | 25 | 97 | 61 | 41 | 44 | 9 | 43 | 31 | avg 44 |
| warboss | 41 | 13 | 37 | 54 | 46 | 80 | 36 | 48 | avg 44 |
| weirdboy | 72 | 57 | 74 | 90 | 21 | 50 | 56 | 70 | avg 61 |
| chaos_lord | 6 | 61 | 29 | 57 | 65 | 47 | 47 | 22 | avg 42 |
| sorcerer | 91 | 47 | 88 | 67 | 50 | 26 | 77 | 52 | avg 62 |

## Apocalypse
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 53 | 53 | 58 | 21 | 87 | 34 | 67 | 32 | avg 50 |
| hospitaller | 45 | 51 | 35 | 1 | 75 | 38 | 56 | 87 | avg 48 |
| captain | 49 | 63 | 47 | 32 | 96 | 46 | 62 | 40 | avg 54 |
| librarian | 78 | 97 | 65 | 49 | 60 | 3 | 47 | 43 | avg 55 |
| warboss | 11 | 28 | 5 | 39 | 50 | 96 | 29 | 79 | avg 42 |
| weirdboy | 75 | 57 | 54 | 95 | 4 | 51 | 29 | 30 | avg 49 |
| chaos_lord | 28 | 37 | 36 | 49 | 70 | 63 | 53 | 27 | avg 45 |
| sorcerer | 63 | 13 | 56 | 58 | 18 | 70 | 69 | 50 | avg 49 |

## The new skills

Average win % of each class against all eight with one skill of decision 0034 in the build, 100 fights per pair. The skill is held at the rank a hero's second skill has at that level (Basic at level 2, Advanced at level 6, Master at level 12) and paid for with Fortitude's ranks, or the build's last ranks where it has no Fortitude (at level 12 always Fortitude's place, as in decision 0034). "Own special" is the hero's faction's special. Bands (decision 0041):

- **typical**: the class table's build, 35-65% (decision 0007).
- **takes**: the row's hero took the skill, every foe keeps the typical build. A skill must not make the class that takes it too strong: at most 65%. Below 35% only says the class's usual build is the better pick.
- **all take**: every hero at the table took it, the row's too. "All take Supply Lines" is the price of the rank alone (Supply Lines and Recruitment do nothing in a battle). In brackets, the skill's own effect: all take it, less all take Supply Lines. Added to the typical average it must not push a class the skill counters below 30%. A class it lifts is the mirror of the classes it counters; how strong the skill makes its own holder is the takes column.

### Border clash (level 2)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 49 | 21 | 23 | 15 | 17 | 39 (-5) | 42 (-2) | 42 (-2) | 50 (+6) | 44 |
| hospitaller | 46 | 13 | 18 | 7 | 8 | 39 (-1) | 37 (-3) | 37 (-3) | 42 (+2) | 40 |
| captain | 48 | 27 | 36 | 19 | 21 | 58 (-1) | 49 (-10) | 56 (-3) | 61 (+2) | 59 |
| librarian | 47 | 21 | 26 | 12 | 13 | 55 (-3) | 51 (-7) | 53 (-5) | 57 (-1) | 58 |
| warboss | 56 | 45 | 49 | 48 | 40 | 69 (+4) | 68 (+3) | 73 (+8) | 64 (-1) | 65 |
| weirdboy | 53 | 22 | 30 | 23 | 15 | 39 (+2) | 50 (+13) | 48 (+11) | 35 (-2) | 37 |
| chaos_lord | 38 | 16 | 24 | 12 | 13 | 41 (+3) | 44 (+6) | 35 (-3) | 41 (+3) | 38 |
| sorcerer | 58 | 12 | 24 | 6 | 8 | 57 (+5) | 54 (+2) | 51 (-1) | 46 (-6) | 52 |

### Warzone (level 6)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 58 | 23 | 23 | 14 | 20 | 59 (-2) | 59 (-2) | 56 (-5) | 71 (+10) | 61 |
| hospitaller | 45 | 2 | 4 | 0 | 1 | 28 (+1) | 27 (+0) | 20 (-7) | 31 (+4) | 27 |
| captain | 37 | 14 | 13 | 12 | 12 | 49 (-2) | 47 (-4) | 50 (-1) | 55 (+4) | 51 |
| librarian | 44 | 28 | 30 | 26 | 29 | 57 (+2) | 54 (-1) | 52 (-3) | 51 (-4) | 55 |
| warboss | 44 | 24 | 25 | 23 | 18 | 50 (+3) | 51 (+4) | 57 (+10) | 47 (+0) | 47 |
| weirdboy | 61 | 39 | 43 | 41 | 33 | 60 (+4) | 64 (+8) | 64 (+8) | 52 (-4) | 56 |
| chaos_lord | 42 | 9 | 13 | 8 | 11 | 37 (-3) | 36 (-4) | 38 (-2) | 47 (+7) | 40 |
| sorcerer | 62 | 37 | 38 | 34 | 33 | 59 (-1) | 59 (-1) | 56 (-4) | 52 (-8) | 60 |

### Apocalypse (level 12)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 50 | 42 | 38 | 18 | 21 | 42 (-7) | 45 (-4) | 41 (-8) | 58 (+9) | 49 |
| hospitaller | 48 | 58 | 55 | 21 | 32 | 42 (+2) | 42 (+2) | 28 (-12) | 48 (+8) | 40 |
| captain | 54 | 45 | 40 | 27 | 35 | 63 (-5) | 63 (-5) | 65 (-3) | 78 (+10) | 68 |
| librarian | 55 | 49 | 44 | 37 | 40 | 55 (-9) | 57 (-7) | 57 (-7) | 54 (-10) | 64 |
| warboss | 42 | 30 | 29 | 32 | 22 | 42 (+3) | 47 (+8) | 56 (+17) | 40 (+1) | 39 |
| weirdboy | 49 | 55 | 47 | 50 | 36 | 57 (+0) | 61 (+4) | 68 (+11) | 45 (-12) | 57 |
| chaos_lord | 45 | 36 | 20 | 16 | 18 | 46 (+8) | 38 (+0) | 36 (-2) | 44 (+6) | 38 |
| sorcerer | 49 | 49 | 35 | 32 | 28 | 48 (+2) | 40 (-6) | 47 (+1) | 30 (-16) | 46 |

Outside the band: none
(**!** outside its band.)
