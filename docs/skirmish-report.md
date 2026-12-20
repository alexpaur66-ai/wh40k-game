# Skirmish report

Win % of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of 200 fights. Regenerate with tools/skirmish_report.gd.

## Border clash
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 50 | 64 | 24 | 67 | 72 | 61 | 51 | 45 | avg 54 |
| hospitaller | 29 | 53 | 55 | 19 | 41 | 42 | 64 | 73 | avg 47 |
| captain | 68 | 42 | 50 | 39 | 62 | 37 | 65 | 28 | avg 49 |
| librarian | 39 | 78 | 62 | 48 | 43 | 2 | 75 | 19 | avg 46 |
| warboss | 24 | 59 | 37 | 52 | 52 | 58 | 40 | 54 | avg 47 |
| weirdboy | 35 | 54 | 54 | 94 | 42 | 50 | 49 | 65 | avg 55 |
| chaos_lord | 48 | 29 | 29 | 24 | 58 | 48 | 58 | 12 | avg 38 |
| sorcerer | 42 | 34 | 74 | 82 | 42 | 36 | 88 | 44 | avg 55 |

## Warzone
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 48 | 77 | 86 | 74 | 59 | 31 | 90 | 9 | avg 59 |
| hospitaller | 18 | 51 | 69 | 3 | 80 | 41 | 38 | 41 | avg 42 |
| captain | 15 | 33 | 47 | 43 | 72 | 21 | 59 | 16 | avg 38 |
| librarian | 25 | 98 | 57 | 42 | 36 | 8 | 41 | 29 | avg 42 |
| warboss | 44 | 17 | 29 | 63 | 53 | 65 | 46 | 57 | avg 47 |
| weirdboy | 72 | 58 | 78 | 92 | 39 | 51 | 77 | 76 | avg 68 |
| chaos_lord | 6 | 67 | 40 | 61 | 53 | 22 | 49 | 24 | avg 40 |
| sorcerer | 90 | 55 | 87 | 74 | 42 | 24 | 78 | 49 | avg 62 |

## Apocalypse
| attacker \ defender | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos_lord | sorcerer | avg |
|---|---|---|---|---|---|---|---|---|---|
| canoness | 55 | 55 | 56 | 22 | 83 | 25 | 73 | 37 | avg 50 |
| hospitaller | 47 | 49 | 39 | 2 | 75 | 29 | 68 | 89 | avg 49 |
| captain | 41 | 63 | 50 | 29 | 90 | 45 | 33 | 50 | avg 50 |
| librarian | 75 | 98 | 67 | 45 | 58 | 3 | 51 | 17 | avg 51 |
| warboss | 13 | 29 | 8 | 44 | 53 | 69 | 80 | 95 | avg 49 |
| weirdboy | 76 | 68 | 59 | 94 | 25 | 45 | 85 | 76 | avg 66 |
| chaos_lord | 33 | 40 | 71 | 55 | 20 | 15 | 49 | 35 | avg 40 |
| sorcerer | 61 | 9 | 49 | 85 | 5 | 19 | 59 | 49 | avg 42 |

## The new skills

Average win % of each class against all eight with one skill of decision 0034 in the build, 100 fights per pair. The skill is held at the rank a hero's second skill has at that level (Basic at level 2, Advanced at level 6, Master at level 12) and paid for with Fortitude's ranks, or the build's last ranks where it has no Fortitude (at level 12 always Fortitude's place, as in decision 0034). "Own special" is the hero's faction's special. Bands (decision 0041):

- **typical**: the class table's build, 35-65% (decision 0007).
- **takes**: the row's hero took the skill, every foe keeps the typical build. A skill must not make the class that takes it too strong: at most 65%. Below 35% only says the class's usual build is the better pick.
- **all take**: every hero at the table took it, the row's too. "All take Supply Lines" is the price of the rank alone (Supply Lines and Recruitment do nothing in a battle). In brackets, the skill's own effect: all take it, less all take Supply Lines. Added to the typical average it must not push a class the skill counters below 30%. A class it lifts is the mirror of the classes it counters; how strong the skill makes its own holder is the takes column.

### Border clash (level 2)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 54 | 22 | 26 | 17 | 19 | 44 (-6) | 43 (-7) | 48 (-2) | 56 (+6) | 50 |
| hospitaller | 47 | 13 | 18 | 8 | 8 | 39 (-4) | 39 (-4) | 39 (-4) | 45 (+2) | 43 |
| captain | 49 | 26 | 33 | 16 | 18 | 60 (-2) | 56 (-6) | 57 (-5) | 65 (+3) | 62 |
| librarian | 46 | 17 | 26 | 11 | 12 | 52 (-1) | 49 (-4) | 50 (-3) | 54 (+1) | 53 |
| warboss | 47 | 41 | 47 | 42 | 35 | 64 (+3) | 64 (+3) | 70 (+9) | 61 (+0) | 61 |
| weirdboy | 55 | 24 | 31 | 24 | 20 | 38 (+1) | 48 (+11) | 46 (+9) | 35 (-2) | 37 |
| chaos_lord | 38 | 14 | 26 | 10 | 12 | 40 (+1) | 43 (+4) | 36 (-3) | 39 (+0) | 39 |
| sorcerer | 55 | 12 | 22 | 6 | 8 | 57 (+5) | 53 (+1) | 51 (-1) | 44 (-8) | 52 |

### Warzone (level 6)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 59 | 23 | 25 | 14 | 21 | 61 (+0) | 63 (+2) | 56 (-5) | 71 (+10) | 61 |
| hospitaller | 42 | 2 | 3 | 0 | 0 | 24 (-2) | 25 (-1) | 19 (-7) | 29 (+3) | 26 |
| captain | 38 | 15 | 14 | 11 | 11 | 48 (-6) | 47 (-7) | 51 (-3) | 54 (+0) | 54 |
| librarian | 42 | 26 | 29 | 25 | 28 | 58 (+2) | 55 (-1) | 57 (+1) | 52 (-4) | 56 |
| warboss | 47 | 26 | 32 | 22 | 17 | 49 (+5) | 54 (+10) | 54 (+10) | 45 (+1) | 44 |
| weirdboy | 68 **!** | 46 | 53 | 45 | 40 | 66 (+5) | 69 (+8) | 69 (+8) | 59 (-2) | 61 |
| chaos_lord | 40 | 7 | 10 | 6 | 7 | 41 (+1) | 35 (-5) | 40 (+0) | 46 (+6) | 40 |
| sorcerer | 62 | 29 | 33 | 27 | 25 | 57 (+3) | 54 (+0) | 51 (-3) | 46 (-8) | 54 |

### Apocalypse (level 12)
| class | typical | takes own special | takes Fire Discipline | takes Shock Assault | takes Warding | all take own special | all take Fire Discipline | all take Shock Assault | all take Warding | all take Supply Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| canoness | 50 | 44 | 41 | 18 | 26 | 37 (-11) | 43 (-5) | 40 (-8) | 57 (+9) | 48 |
| hospitaller | 49 | 60 | 57 | 22 | 30 | 39 (-3) | 43 (+1) | 29 (-13) | 48 (+6) | 42 |
| captain | 50 | 45 | 42 | 29 | 30 | 61 (-6) | 60 (-7) | 63 (-4) | 71 (+4) | 67 |
| librarian | 51 | 54 | 43 | 35 | 39 | 53 (-10) | 53 (-10) | 56 (-7) | 52 (-11) | 63 |
| warboss | 49 | 46 | 43 | 44 | 32 | 49 (+6) | 53 (+10) | 60 (+17) | 44 (+1) | 43 |
| weirdboy | 66 **!** | 73 **!** | 67 **!** | 69 **!** | 56 | 70 (+0) | 74 (+4) | 76 (+6) | 63 (-7) | 70 |
| chaos_lord | 40 | 35 | 19 | 12 | 14 | 37 (+9) | 26 (-2) | 29 (+1) | 33 (+5) | 28 |
| sorcerer | 42 | 52 | 35 | 32 | 26 | 47 (+7) | 37 (-3) | 42 (+2) | 33 (-7) | 40 |

Outside the band: Warzone, weirdboy, typical: 68; Apocalypse, weirdboy, typical: 66; Apocalypse, weirdboy, takes own special: 73; Apocalypse, weirdboy, takes Fire Discipline: 67; Apocalypse, weirdboy, takes Shock Assault: 69
(**!** outside its band.)
