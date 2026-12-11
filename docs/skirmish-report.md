
# Skirmish report

Win % of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of 200 fights. Regenerate with tools/skirmish_report.gd.

## Border clash
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 52 | 42 | 27 | 59 | 62 | 60 | 42 | 36 | avg 47 |
| hospitaller | 48 | 53 | 58 | 18 | 40 | 54 | 68 | 63 | avg 50 |
| captain | 70 | 39 | 49 | 37 | 36 | 57 | 68 | 21 | avg 47 |
| librarian | 45 | 80 | 67 | 50 | 42 | 18 | 75 | 16 | avg 49 |
| warboss | 36 | 59 | 66 | 53 | 49 | 83 | 56 | 64 | avg 58 |
| weirdboy | 35 | 43 | 49 | 81 | 16 | 56 | 45 | 60 | avg 48 |
| chaos_lord | 60 | 28 | 34 | 20 | 45 | 54 | 46 | 19 | avg 38 |
| sorcerer | 63 | 41 | 78 | 82 | 30 | 36 | 80 | 51 | avg 57 |

## Warzone
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 49 | 80 | 70 | 71 | 67 | 34 | 71 | 12 | avg 56 |
| hospitaller | 16 | 54 | 61 | 0 | 68 | 51 | 30 | 39 | avg 40 |
| captain | 27 | 43 | 46 | 34 | 67 | 26 | 57 | 9 | avg 39 |
| librarian | 26 | 99 | 61 | 41 | 44 | 7 | 42 | 31 | avg 44 |
| warboss | 38 | 32 | 37 | 54 | 46 | 80 | 36 | 47 | avg 46 |
| weirdboy | 68 | 53 | 72 | 94 | 21 | 50 | 62 | 71 | avg 61 |
| chaos_lord | 27 | 73 | 47 | 58 | 64 | 41 | 49 | 30 | avg 48 |
| sorcerer | 90 | 62 | 90 | 68 | 50 | 26 | 69 | 52 | avg 63 |

## Apocalypse
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 51 | 31 | 8 | 18 | 73 | 27 | 44 | 35 | avg 36 |
| hospitaller | 63 | 51 | 39 | 0 | 71 | 56 | 70 | 88 | avg 55 |
| captain | 89 | 56 | 49 | 27 | 85 | 51 | 66 | 32 | avg 57 |
| librarian | 82 | 99 | 68 | 49 | 60 | 3 | 44 | 38 | avg 55 |
| warboss | 28 | 34 | 15 | 39 | 50 | 96 | 37 | 82 | avg 47 |
| weirdboy | 81 | 43 | 53 | 95 | 4 | 52 | 33 | 47 | avg 51 |
| chaos_lord | 56 | 24 | 33 | 58 | 66 | 64 | 47 | 18 | avg 45 |
| sorcerer | 65 | 9 | 65 | 58 | 14 | 49 | 81 | 52 | avg 49 |

## The new skills

Average win % of each class against all eight with one skill of decision 0034 in the build, 100 fights per pair. The skill is held at the rank a hero's second skill has at that level (Basic at level 2, Advanced at level 6, Master at level 12) and paid for with Fortitude's ranks, or the build's last ranks where it has no Fortitude (at level 12 always Fortitude's place, as in decision 0034). "Own special" is the hero's faction's special. Bands (decision 0041):

- **typical**: the class table's build, 35-65% (decision 0007).
- **takes**: the row's hero took the skill, every foe keeps the typical build. A skill must not make the class that takes it too strong: at most 65%. Below 35% only says the class's usual build is the better pick.
- **all take**: every hero at the table took it, the row's too. "All take Supply Lines" is the price of the rank alone (Supply Lines and Recruitment do nothing in a battle). In brackets, the skill's own effect: all take it, less all take Supply Lines. Added to the typical average it must not push a class the skill counters below 30%. A class it lifts is the mirror of the classes it counters; how strong the skill makes its own holder is the takes column.

### Border clash (level 2)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 47 | 18 | 22 | 13 | 15 | 35 (-4) | 37 (-2) | 37 (-2) | 41 (+2) | 39 |
| hospitaller | 50 | 15 | 20 | 8 | 10 | 43 (-2) | 40 (-5) | 42 (-3) | 47 (+2) | 45 |
| captain | 47 | 28 | 31 | 20 | 23 | 54 (+1) | 45 (-8) | 50 (-3) | 56 (+3) | 53 |
| librarian | 49 | 22 | 27 | 13 | 15 | 57 (-3) | 55 (-5) | 55 (-5) | 59 (-1) | 60 |
| warboss | 58 | 48 | 51 | 51 | 42 | 72 (+4) | 70 (+2) | 76 (+8) | 68 (+0) | 68 |
| weirdboy | 48 | 23 | 31 | 24 | 16 | 40 (+1) | 52 (+13) | 50 (+11) | 36 (-3) | 39 |
| chaos_lord | 38 | 13 | 21 | 8 | 10 | 37 (+3) | 37 (+3) | 31 (-3) | 37 (+3) | 34 |
| sorcerer | 57 | 14 | 26 | 7 | 10 | 59 (+6) | 58 (+5) | 52 (-1) | 46 (-7) | 53 |

### Warzone (level 6)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 56 | 25 | 25 | 15 | 19 | 55 (-4) | 58 (-1) | 52 (-7) | 65 (+6) | 59 |
| hospitaller | 40 | 1 | 3 | 0 | 0 | 23 (+2) | 21 (+0) | 16 (-5) | 24 (+3) | 21 |
| captain | 39 | 16 | 16 | 13 | 14 | 50 (-4) | 50 (-4) | 52 (-2) | 58 (+4) | 54 |
| librarian | 44 | 30 | 32 | 27 | 28 | 56 (+0) | 52 (-4) | 54 (-2) | 51 (-5) | 56 |
| warboss | 46 | 25 | 25 | 25 | 19 | 53 (+3) | 53 (+3) | 60 (+10) | 52 (+2) | 50 |
| weirdboy | 61 | 41 | 44 | 39 | 33 | 59 (+3) | 64 (+8) | 64 (+8) | 49 (-7) | 56 |
| chaos_lord | 48 | 8 | 13 | 6 | 8 | 41 (+1) | 39 (-1) | 36 (-4) | 44 (+4) | 40 |
| sorcerer | 63 | 37 | 40 | 34 | 34 | 61 (+0) | 61 (+0) | 59 (-2) | 55 (-6) | 61 |

### Apocalypse (level 12)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 36 | 39 | 32 | 14 | 20 | 40 (-6) | 43 (-3) | 40 (-6) | 52 (+6) | 46 |
| hospitaller | 55 | 59 | 56 | 20 | 30 | 39 (-2) | 42 (+1) | 27 (-14) | 49 (+8) | 41 |
| captain | 57 | 46 | 44 | 27 | 32 | 61 (-7) | 61 (-7) | 65 (-3) | 77 (+9) | 68 |
| librarian | 55 | 51 | 46 | 37 | 41 | 54 (-11) | 56 (-9) | 56 (-9) | 54 (-11) | 65 |
| warboss | 47 | 33 | 30 | 35 | 23 | 46 (+5) | 49 (+8) | 60 (+19) | 42 (+1) | 41 |
| weirdboy | 51 | 50 | 42 | 47 | 33 | 54 (+0) | 57 (+3) | 66 (+12) | 43 (-11) | 54 |
| chaos_lord | 45 | 35 | 17 | 12 | 16 | 48 (+9) | 38 (-1) | 36 (-3) | 46 (+7) | 39 |
| sorcerer | 49 | 47 | 34 | 34 | 27 | 47 (+0) | 45 (-2) | 48 (+1) | 29 (-18) | 47 |

Outside the band: none
(**!** outside its band.)
