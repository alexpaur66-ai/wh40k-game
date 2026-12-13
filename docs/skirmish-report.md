# Skirmish report

Win % of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of 200 fights. Regenerate with tools/skirmish_report.gd.

## Border clash
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 50 | 64 | 24 | 66 | 72 | 61 | 51 | 36 | avg 53 |
| hospitaller | 29 | 53 | 55 | 18 | 41 | 42 | 64 | 66 | avg 46 |
| captain | 68 | 42 | 50 | 39 | 62 | 37 | 65 | 25 | avg 48 |
| librarian | 38 | 78 | 62 | 49 | 35 | 2 | 74 | 18 | avg 44 |
| warboss | 24 | 59 | 37 | 57 | 52 | 58 | 40 | 65 | avg 49 |
| weirdboy | 35 | 54 | 54 | 96 | 42 | 50 | 49 | 73 | avg 56 |
| chaos_lord | 48 | 29 | 29 | 24 | 58 | 48 | 58 | 10 | avg 38 |
| sorcerer | 60 | 37 | 73 | 83 | 33 | 25 | 89 | 55 | avg 57 |

## Warzone
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 48 | 77 | 86 | 76 | 59 | 31 | 90 | 10 | avg 59 |
| hospitaller | 18 | 51 | 69 | 3 | 80 | 41 | 38 | 47 | avg 43 |
| captain | 15 | 33 | 47 | 42 | 72 | 21 | 59 | 12 | avg 37 |
| librarian | 24 | 98 | 58 | 43 | 35 | 8 | 38 | 31 | avg 42 |
| warboss | 44 | 17 | 29 | 63 | 53 | 65 | 46 | 58 | avg 47 |
| weirdboy | 72 | 58 | 78 | 92 | 39 | 51 | 77 | 75 | avg 68 |
| chaos_lord | 6 | 67 | 40 | 59 | 53 | 22 | 49 | 20 | avg 39 |
| sorcerer | 88 | 49 | 87 | 66 | 40 | 23 | 71 | 50 | avg 59 |

## Apocalypse
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 55 | 55 | 56 | 22 | 83 | 25 | 73 | 34 | avg 50 |
| hospitaller | 47 | 49 | 39 | 1 | 75 | 29 | 68 | 85 | avg 49 |
| captain | 41 | 63 | 50 | 30 | 90 | 45 | 33 | 44 | avg 49 |
| librarian | 75 | 98 | 65 | 46 | 55 | 3 | 51 | 40 | avg 54 |
| warboss | 13 | 29 | 8 | 46 | 53 | 69 | 80 | 91 | avg 48 |
| weirdboy | 76 | 68 | 59 | 95 | 25 | 45 | 85 | 70 | avg 65 |
| chaos_lord | 33 | 40 | 71 | 54 | 20 | 15 | 49 | 33 | avg 39 |
| sorcerer | 63 | 13 | 56 | 61 | 8 | 28 | 63 | 51 | avg 43 |

## The new skills

Average win % of each class against all eight with one skill of decision 0034 in the build, 100 fights per pair. The skill is held at the rank a hero's second skill has at that level (Basic at level 2, Advanced at level 6, Master at level 12) and paid for with Fortitude's ranks, or the build's last ranks where it has no Fortitude (at level 12 always Fortitude's place, as in decision 0034). "Own special" is the hero's faction's special. Bands (decision 0041):

- **typical**: the class table's build, 35-65% (decision 0007).
- **takes**: the row's hero took the skill, every foe keeps the typical build. A skill must not make the class that takes it too strong: at most 65%. Below 35% only says the class's usual build is the better pick.
- **all take**: every hero at the table took it, the row's too. "All take Supply Lines" is the price of the rank alone (Supply Lines and Recruitment do nothing in a battle). In brackets, the skill's own effect: all take it, less all take Supply Lines. Added to the typical average it must not push a class the skill counters below 30%. A class it lifts is the mirror of the classes it counters; how strong the skill makes its own holder is the takes column.

### Border clash (level 2)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 53 | 23 | 25 | 17 | 19 | 44 (-6) | 43 (-7) | 47 (-3) | 55 (+5) | 50 |
| hospitaller | 46 | 13 | 19 | 7 | 8 | 39 (-4) | 39 (-4) | 40 (-3) | 45 (+2) | 43 |
| captain | 48 | 27 | 33 | 16 | 19 | 60 (-2) | 56 (-6) | 57 (-5) | 65 (+3) | 62 |
| librarian | 44 | 17 | 25 | 11 | 12 | 53 (-2) | 49 (-6) | 52 (-3) | 56 (+1) | 55 |
| warboss | 49 | 43 | 49 | 45 | 37 | 64 (+3) | 64 (+3) | 70 (+9) | 61 (+0) | 61 |
| weirdboy | 56 | 25 | 32 | 25 | 20 | 38 (+1) | 47 (+10) | 46 (+9) | 35 (-2) | 37 |
| chaos_lord | 38 | 14 | 26 | 10 | 12 | 39 (+0) | 43 (+4) | 36 (-3) | 39 (+0) | 39 |
| sorcerer | 57 | 12 | 23 | 6 | 8 | 59 (+6) | 53 (+0) | 51 (-2) | 43 (-10) | 53 |

### Warzone (level 6)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 59 | 24 | 25 | 15 | 20 | 60 (-1) | 62 (+1) | 56 (-5) | 70 (+9) | 61 |
| hospitaller | 43 | 2 | 2 | 0 | 0 | 26 (-1) | 25 (-2) | 20 (-7) | 30 (+3) | 27 |
| captain | 37 | 15 | 14 | 11 | 11 | 47 (-6) | 47 (-6) | 51 (-2) | 53 (+0) | 53 |
| librarian | 42 | 26 | 29 | 25 | 27 | 55 (+2) | 51 (-2) | 52 (-1) | 48 (-5) | 53 |
| warboss | 47 | 25 | 32 | 22 | 18 | 49 (+4) | 54 (+9) | 55 (+10) | 45 (+0) | 45 |
| weirdboy | 68 **!** | 46 | 54 | 45 | 40 | 67 (+6) | 68 (+7) | 69 (+8) | 59 (-2) | 61 |
| chaos_lord | 39 | 8 | 10 | 6 | 8 | 41 (+1) | 35 (-5) | 39 (-1) | 46 (+6) | 40 |
| sorcerer | 59 | 34 | 35 | 31 | 31 | 58 (+0) | 55 (-3) | 55 (-3) | 49 (-9) | 58 |

### Apocalypse (level 12)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 50 | 43 | 40 | 18 | 24 | 39 (-8) | 42 (-5) | 40 (-7) | 57 (+10) | 47 |
| hospitaller | 49 | 56 | 53 | 20 | 29 | 37 (-2) | 41 (+2) | 26 (-13) | 47 (+8) | 39 |
| captain | 49 | 41 | 40 | 26 | 32 | 62 (-2) | 59 (-5) | 62 (-2) | 73 (+9) | 64 |
| librarian | 54 | 51 | 44 | 37 | 40 | 52 (-11) | 55 (-8) | 56 (-7) | 53 (-10) | 63 |
| warboss | 48 | 46 | 43 | 43 | 31 | 49 (+6) | 53 (+10) | 60 (+17) | 43 (+0) | 43 |
| weirdboy | 65 | 73 **!** | 66 **!** | 68 **!** | 55 | 70 (+0) | 74 (+4) | 75 (+5) | 63 (-7) | 70 |
| chaos_lord | 39 | 36 | 19 | 12 | 14 | 37 (+9) | 26 (-2) | 29 (+1) | 32 (+4) | 28 |
| sorcerer | 43 | 48 | 35 | 29 | 25 | 45 (+4) | 40 (-1) | 46 (+5) | 29 (-12) | 41 |

Outside the band: Warzone, weirdboy, typical: 68; Apocalypse, weirdboy, takes own special: 73; Apocalypse, weirdboy, takes Fire Discipline: 66; Apocalypse, weirdboy, takes Shock Assault: 68
(**!** outside its band.)
