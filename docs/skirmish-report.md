# Skirmish report

Win % of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of 200 fights. Regenerate with tools/skirmish_report.gd.

## Border clash
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 50 | 64 | 24 | 67 | 72 | 61 | 49 | 45 | avg 54 |
| hospitaller | 29 | 53 | 55 | 19 | 41 | 42 | 55 | 73 | avg 46 |
| captain | 68 | 42 | 50 | 39 | 62 | 37 | 55 | 28 | avg 47 |
| librarian | 39 | 78 | 62 | 48 | 43 | 2 | 65 | 19 | avg 44 |
| warboss | 24 | 59 | 37 | 52 | 52 | 58 | 29 | 54 | avg 46 |
| weirdboy | 35 | 54 | 54 | 94 | 42 | 50 | 44 | 65 | avg 54 |
| chaos_lord | 48 | 42 | 41 | 38 | 70 | 57 | 58 | 17 | avg 46 |
| sorcerer | 42 | 34 | 74 | 82 | 42 | 36 | 85 | 44 | avg 55 |

## Warzone
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 48 | 77 | 86 | 74 | 59 | 31 | 55 | 9 | avg 55 |
| hospitaller | 18 | 51 | 69 | 3 | 80 | 41 | 14 | 41 | avg 39 |
| captain | 15 | 33 | 47 | 43 | 72 | 21 | 50 | 16 | avg 37 |
| librarian | 25 | 98 | 57 | 42 | 36 | 8 | 27 | 29 | avg 40 |
| warboss | 44 | 17 | 29 | 63 | 53 | 65 | 33 | 57 | avg 45 |
| weirdboy | 72 | 58 | 78 | 92 | 39 | 51 | 75 | 76 | avg 68 |
| chaos_lord | 52 | 88 | 51 | 72 | 67 | 28 | 51 | 25 | avg 54 |
| sorcerer | 90 | 55 | 87 | 74 | 42 | 24 | 76 | 49 | avg 62 |

## Apocalypse
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 55 | 55 | 56 | 22 | 83 | 25 | 53 | 37 | avg 48 |
| hospitaller | 47 | 49 | 39 | 2 | 75 | 29 | 55 | 89 | avg 48 |
| captain | 41 | 63 | 50 | 29 | 90 | 45 | 13 | 50 | avg 47 |
| librarian | 75 | 98 | 67 | 45 | 58 | 3 | 44 | 17 | avg 51 |
| warboss | 13 | 29 | 8 | 44 | 53 | 69 | 76 | 95 | avg 48 |
| weirdboy | 76 | 68 | 59 | 94 | 25 | 45 | 83 | 76 | avg 65 |
| chaos_lord | 52 | 51 | 89 | 59 | 27 | 15 | 49 | 36 | avg 47 |
| sorcerer | 61 | 9 | 49 | 85 | 5 | 19 | 57 | 49 | avg 42 |

## The new skills

Average win % of each class against all eight with one skill of decision 0034 in the build, 100 fights per pair. The skill is held at the rank a hero's second skill has at that level (Basic at level 2, Advanced at level 6, Master at level 12) and paid for with Fortitude's ranks, or the build's last ranks where it has no Fortitude (at level 12 always Fortitude's place, as in decision 0034). "Own special" is the hero's faction's special. Bands (decision 0041):

- **typical**: the class table's build, 35-65% (decision 0007).
- **takes**: the row's hero took the skill, every foe keeps the typical build. A skill must not make the class that takes it too strong: at most 65%. Below 35% only says the class's usual build is the better pick.
- **all take**: every hero at the table took it, the row's too. "All take Supply Lines" is the price of the rank alone (Supply Lines and Recruitment do nothing in a battle). In brackets, the skill's own effect: all take it, less all take Supply Lines. Added to the typical average it must not push a class the skill counters below 30%. A class it lifts is the mirror of the classes it counters; how strong the skill makes its own holder is the takes column.

### Border clash (level 2)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 54 | 21 | 24 | 14 | 17 | 42 (-6) | 42 (-6) | 45 (-3) | 55 (+7) | 48 |
| hospitaller | 46 | 12 | 17 | 7 | 8 | 39 (-3) | 38 (-4) | 39 (-3) | 44 (+2) | 42 |
| captain | 47 | 24 | 29 | 15 | 18 | 59 (-2) | 55 (-6) | 56 (-5) | 64 (+3) | 61 |
| librarian | 44 | 16 | 22 | 10 | 12 | 52 (-1) | 48 (-5) | 50 (-3) | 53 (+0) | 53 |
| warboss | 46 | 40 | 47 | 40 | 34 | 63 (+3) | 63 (+3) | 66 (+6) | 60 (+0) | 60 |
| weirdboy | 54 | 23 | 31 | 24 | 19 | 37 (+0) | 48 (+11) | 45 (+8) | 35 (-2) | 37 |
| chaos_lord | 46 | 16 | 27 | 11 | 14 | 46 (+0) | 49 (+3) | 47 (+1) | 46 (+0) | 46 |
| sorcerer | 55 | 11 | 20 | 5 | 7 | 56 (+5) | 52 (+1) | 49 (-2) | 44 (-7) | 51 |

### Warzone (level 6)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 55 | 21 | 21 | 12 | 18 | 59 (+0) | 60 (+1) | 53 (-6) | 69 (+10) | 59 |
| hospitaller | 39 | 2 | 3 | 0 | 0 | 23 (-1) | 24 (+0) | 17 (-7) | 27 (+3) | 24 |
| captain | 37 | 14 | 14 | 10 | 10 | 45 (-4) | 44 (-5) | 47 (-2) | 52 (+3) | 49 |
| librarian | 40 | 25 | 27 | 24 | 27 | 56 (+1) | 53 (-2) | 55 (+0) | 50 (-5) | 55 |
| warboss | 45 | 25 | 31 | 21 | 17 | 47 (+4) | 53 (+10) | 51 (+8) | 44 (+1) | 43 |
| weirdboy | 68 **!** | 46 | 52 | 45 | 39 | 66 (+5) | 68 (+7) | 68 (+7) | 57 (-4) | 61 |
| chaos_lord | 54 | 19 | 18 | 11 | 16 | 50 (+1) | 45 (-4) | 52 (+3) | 55 (+6) | 49 |
| sorcerer | 62 | 29 | 32 | 27 | 25 | 58 (+3) | 53 (-2) | 52 (-3) | 44 (-11) | 55 |

### Apocalypse (level 12)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 48 | 42 | 39 | 16 | 23 | 36 (-10) | 42 (-4) | 37 (-9) | 55 (+9) | 46 |
| hospitaller | 48 | 59 | 54 | 21 | 28 | 37 (-3) | 42 (+2) | 27 (-13) | 46 (+6) | 40 |
| captain | 47 | 43 | 40 | 29 | 30 | 59 (-4) | 58 (-5) | 59 (-4) | 68 (+5) | 63 |
| librarian | 51 | 53 | 42 | 34 | 38 | 51 (-10) | 52 (-9) | 53 (-8) | 50 (-11) | 61 |
| warboss | 48 | 46 | 42 | 44 | 31 | 48 (+6) | 51 (+9) | 59 (+17) | 43 (+1) | 42 |
| weirdboy | 65 | 73 **!** | 66 **!** | 68 **!** | 56 | 70 (+1) | 73 (+4) | 76 (+7) | 62 (-7) | 69 |
| chaos_lord | 47 | 44 | 28 | 19 | 23 | 48 (+10) | 39 (+1) | 43 (+5) | 46 (+8) | 38 |
| sorcerer | 42 | 51 | 35 | 31 | 26 | 47 (+7) | 37 (-3) | 41 (+1) | 32 (-8) | 40 |

Outside the band: Warzone, weirdboy, typical: 68; Apocalypse, weirdboy, takes own special: 73; Apocalypse, weirdboy, takes Fire Discipline: 66; Apocalypse, weirdboy, takes Shock Assault: 68
(**!** outside its band.)
