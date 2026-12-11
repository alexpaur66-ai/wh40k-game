
# Campaign guard report

Made by `tools/campaign/guard_report.gd`. For every guarded place on each campaign map, how the campaign hero of each faction fares against it with four armies:

- **escort**: the hero as the chapter begins, with the starting escort (worth the same Requisition for every faction);
- **+ week 1**: the same, plus the first week's recruits of both tier 1 units and the first tier 2 unit;
- **+ week 2**: two levels higher, with a second week of those and one week of the first tier 3 unit;
- **+ week 3**: three levels higher, with a third week of those, a second week of tier 3 and one week of the first tier 4 unit.

Each cell reads: battles won % / army lost % / hero falls %, over 60 quick battles. The army lost is counted by what the troops cost in Requisition, not by heads, so that factions with cheap and with costly troops can be compared. A battle in which the hero falls counts as the whole army lost, even if it is won: the survivors scatter without a commander.

A chapter's warden is listed last. It is the one who attacks, and the hero defends the place. Two more armies are tried against it: **+ week 4**, with a fourth week of every unit, and **hero alone**, the hero of week 3 without any troops.

The heroes wear no relics here. A guarded place that holds a relic for the hero who beats it says so after its guards.

## Chapter 1: Landfall (heroes start at level 1)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Ash Choir Band (50 Ash Choir Pilgrims, 24 Ash Choir Wardens); holds a common relic | escort | 38 / 92 / 70 | 47 / 93 / 72 | 37 / 97 / 67 | 42 / 94 / 70 |
|  | + week 1 | 100 / 26 / 0 | 100 / 20 / 0 | 100 / 52 / 10 | 100 / 33 / 0 |
|  | + week 2 | 100 / 7 / 0 | 100 / 3 / 0 | 100 / 20 / 0 | 100 / 13 / 0 |
|  | + week 3 | 100 / 2 / 0 | 100 / 1 / 0 | 100 / 12 / 0 | 100 / 6 / 0 |
| Ash Choir Band (18 Ash Choir Pilgrims, 6 Ash Choir Wardens) | escort | 100 / 6 / 0 | 100 / 7 / 0 | 100 / 16 / 0 | 100 / 14 / 0 |
|  | + week 1 | 100 / 3 / 0 | 100 / 2 / 0 | 100 / 13 / 0 | 100 / 7 / 0 |
|  | + week 2 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 5 / 0 | 100 / 2 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 3 / 0 | 100 / 1 / 0 |
| Necron Tomb (14 Canoptek Scarabs, 3 Necron Warriors) | escort | 100 / 13 / 0 | 100 / 14 / 0 | 100 / 20 / 0 | 100 / 19 / 0 |
|  | + week 1 | 100 / 2 / 0 | 100 / 3 / 0 | 100 / 9 / 0 | 100 / 6 / 0 |
|  | + week 2 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 3 / 0 | 100 / 2 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 2 / 0 | 100 / 1 / 0 |
| Overlord's Vault (1 Necron Overlord at 40% strength, 8 Necron Warriors, 2 Lychguard); holds a rare relic | escort | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 2 | 50 / 85 / 50 | 100 / 34 / 0 | 100 / 41 / 2 | 100 / 45 / 0 |
|  | + week 3 | 100 / 14 / 0 | 100 / 5 / 0 | 100 / 15 / 0 | 100 / 12 / 0 |
| Feral Ork Camp (16 Gretchin, 4 Boyz) | escort | 100 / 5 / 0 | 100 / 2 / 0 | 100 / 4 / 0 | 100 / 7 / 0 |
|  | + week 1 | 100 / 4 / 0 | 100 / 0 / 0 | 100 / 5 / 0 | 100 / 5 / 0 |
|  | + week 2 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 2 / 0 | 100 / 1 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 1 / 0 | 100 / 1 / 0 |
| Den of the Turned (20 Cultists, 2 Chaos Space Marines) | escort | 100 / 14 / 0 | 100 / 8 / 0 | 100 / 18 / 0 | 100 / 16 / 0 |
|  | + week 1 | 100 / 1 / 0 | 100 / 2 / 0 | 100 / 8 / 0 | 100 / 5 / 0 |
|  | + week 2 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 2 / 0 | 100 / 2 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 1 / 0 | 100 / 1 / 0 |

## Chapter 2: The Ash Choirs (heroes start at level 6)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Choir Watch (40 Ash Choir Pilgrims, 30 Ash Choir Wardens, 6 Ash Choir Cantors) | escort | 100 / 53 / 0 | 100 / 20 / 0 | 100 / 69 / 0 | 100 / 61 / 0 |
|  | + week 1 | 100 / 22 / 0 | 100 / 7 / 0 | 100 / 37 / 0 | 100 / 39 / 0 |
|  | + week 2 | 100 / 8 / 0 | 100 / 3 / 0 | 100 / 17 / 0 | 100 / 12 / 0 |
|  | + week 3 | 100 / 3 / 0 | 100 / 1 / 0 | 100 / 9 / 0 | 100 / 4 / 0 |
| Choir Watch (70 Ash Choir Pilgrims, 50 Ash Choir Wardens, 16 Ash Choir Cantors) | escort | 100 / 97 / 0 | 35 / 92 / 65 | 3 / 100 / 97 | 47 / 98 / 55 |
|  | + week 1 | 100 / 68 / 0 | 100 / 29 / 0 | 82 / 83 / 18 | 100 / 70 / 0 |
|  | + week 2 | 100 / 27 / 0 | 100 / 11 / 0 | 100 / 40 / 0 | 100 / 39 / 0 |
|  | + week 3 | 100 / 12 / 0 | 100 / 4 / 0 | 100 / 21 / 0 | 100 / 14 / 0 |
| Great Congregation (100 Ash Choir Pilgrims, 60 Ash Choir Wardens, 22 Ash Choir Cantors) | escort | 42 / 100 / 58 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 100 / 92 / 0 | 100 / 48 / 0 | 25 / 98 / 82 | 57 / 96 / 45 |
|  | + week 2 | 100 / 48 / 0 | 100 / 21 / 0 | 100 / 58 / 0 | 100 / 59 / 0 |
|  | + week 3 | 100 / 21 / 0 | 100 / 8 / 0 | 100 / 30 / 0 | 100 / 20 / 0 |
| Feral Ork Camp (30 Gretchin, 10 Boyz) | escort | 100 / 8 / 0 | 100 / 1 / 0 | 100 / 9 / 0 | 100 / 16 / 0 |
|  | + week 1 | 100 / 4 / 0 | 100 / 1 / 0 | 100 / 9 / 0 | 100 / 12 / 0 |
|  | + week 2 | 100 / 1 / 0 | 100 / 0 / 0 | 100 / 6 / 0 | 100 / 4 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 3 / 0 | 100 / 2 / 0 |
| Genestealer Lair (24 Neophyte Hybrids, 8 Genestealers) | escort | 100 / 31 / 0 | 100 / 10 / 0 | 100 / 27 / 0 | 100 / 28 / 0 |
|  | + week 1 | 100 / 14 / 0 | 100 / 5 / 0 | 100 / 20 / 0 | 100 / 16 / 0 |
|  | + week 2 | 100 / 7 / 0 | 100 / 2 / 0 | 100 / 12 / 0 | 100 / 10 / 0 |
|  | + week 3 | 100 / 4 / 0 | 100 / 1 / 0 | 100 / 6 / 0 | 100 / 4 / 0 |
| Brood Temple (1 Patriarch at 55% strength, 14 Genestealers, 2 Aberrants); holds a rare relic | escort | 47 / 98 / 85 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 100 / 90 / 3 | 77 / 83 / 30 | 5 / 100 / 100 | 45 / 92 / 60 |
|  | + week 2 | 100 / 49 / 0 | 100 / 25 / 0 | 100 / 67 / 0 | 100 / 56 / 0 |
|  | + week 3 | 100 / 22 / 0 | 100 / 11 / 0 | 100 / 30 / 0 | 100 / 26 / 0 |
| Ash Choir Band (50 Ash Choir Pilgrims, 30 Ash Choir Wardens, 8 Ash Choir Cantors) | escort | 100 / 66 / 0 | 100 / 28 / 0 | 100 / 81 / 0 | 100 / 69 / 0 |
|  | + week 1 | 100 / 29 / 0 | 100 / 10 / 0 | 100 / 48 / 0 | 100 / 45 / 0 |
|  | + week 2 | 100 / 11 / 0 | 100 / 4 / 0 | 100 / 20 / 0 | 100 / 16 / 0 |
|  | + week 3 | 100 / 6 / 0 | 100 / 2 / 0 | 100 / 12 / 0 | 100 / 6 / 0 |
| Feral Ork Camp (50 Gretchin, 20 Boyz, 4 Nobz) | escort | 100 / 64 / 0 | 100 / 38 / 0 | 90 / 74 / 10 | 100 / 68 / 0 |
|  | + week 1 | 100 / 35 / 0 | 100 / 10 / 0 | 100 / 43 / 0 | 100 / 39 / 0 |
|  | + week 2 | 100 / 14 / 0 | 100 / 4 / 0 | 100 / 23 / 0 | 100 / 20 / 0 |
|  | + week 3 | 100 / 8 / 0 | 100 / 2 / 0 | 100 / 12 / 0 | 100 / 9 / 0 |
| Den of the Turned (50 Cultists, 10 Chaos Space Marines, 3 Havocs); holds a common relic | escort | 100 / 87 / 0 | 100 / 42 / 0 | 100 / 87 / 0 | 100 / 80 / 0 |
|  | + week 1 | 100 / 34 / 0 | 100 / 12 / 0 | 100 / 39 / 0 | 100 / 38 / 0 |
|  | + week 2 | 100 / 12 / 0 | 100 / 6 / 0 | 100 / 17 / 0 | 100 / 12 / 0 |
|  | + week 3 | 100 / 6 / 0 | 100 / 2 / 0 | 100 / 8 / 0 | 100 / 5 / 0 |

## Chapter 3: The Sanctorum of Saint Ilsabet (heroes start at level 9)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Penitent Gate (28 Sisters Repentia, 7 Penitent Engines, 2 Exorcist) | escort | 100 / 100 / 0 | 0 / 100 / 100 | 3 / 100 / 98 | 8 / 100 / 93 |
|  | + week 1 | 100 / 98 / 0 | 32 / 97 / 72 | 22 / 99 / 80 | 85 / 93 / 30 |
|  | + week 2 | 100 / 73 / 0 | 100 / 40 / 0 | 100 / 72 / 0 | 100 / 48 / 0 |
|  | + week 3 | 100 / 37 / 0 | 100 / 16 / 0 | 100 / 38 / 0 | 100 / 20 / 0 |
| Penitent Postern (22 Sisters Repentia, 5 Penitent Engines, 1 Exorcist) | escort | 100 / 94 / 0 | 38 / 97 / 63 | 68 / 94 / 42 | 100 / 89 / 2 |
|  | + week 1 | 100 / 78 / 0 | 100 / 50 / 0 | 100 / 75 / 2 | 100 / 68 / 0 |
|  | + week 2 | 100 / 44 / 0 | 100 / 19 / 0 | 100 / 42 / 0 | 100 / 27 / 0 |
|  | + week 3 | 100 / 21 / 0 | 100 / 10 / 0 | 100 / 25 / 0 | 100 / 14 / 0 |
| Plague Pit (24 Plague Zombies, 8 Plaguebearers) | escort | 100 / 3 / 0 | 100 / 1 / 0 | 100 / 5 / 0 | 100 / 3 / 0 |
|  | + week 1 | 100 / 4 / 0 | 100 / 0 / 0 | 100 / 9 / 0 | 100 / 5 / 0 |
|  | + week 2 | 100 / 1 / 0 | 100 / 0 / 0 | 100 / 5 / 0 | 100 / 2 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 3 / 0 | 100 / 1 / 0 |
| Plague Rift (1 Great Unclean One at 90% strength, 20 Plaguebearers, 4 Beasts of Nurgle); holds a rare or legendary relic | escort | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 2 | 100 / 83 / 0 | 0 / 100 / 100 | 32 / 98 / 77 | 100 / 61 / 0 |
|  | + week 3 | 100 / 40 / 0 | 100 / 21 / 0 | 100 / 36 / 0 | 100 / 20 / 0 |
| Den of the Turned (44 Cultists, 7 Chaos Space Marines) | escort | 100 / 27 / 0 | 100 / 6 / 0 | 100 / 15 / 0 | 100 / 11 / 0 |
|  | + week 1 | 100 / 12 / 0 | 100 / 3 / 0 | 100 / 13 / 0 | 100 / 9 / 0 |
|  | + week 2 | 100 / 3 / 0 | 100 / 1 / 0 | 100 / 8 / 0 | 100 / 2 / 0 |
|  | + week 3 | 100 / 2 / 0 | 100 / 1 / 0 | 100 / 5 / 0 | 100 / 1 / 0 |
| Feral Ork Camp (60 Gretchin, 26 Boyz, 6 Nobz); holds a common or rare relic | escort | 100 / 73 / 0 | 100 / 54 / 0 | 100 / 73 / 0 | 100 / 70 / 0 |
|  | + week 1 | 100 / 45 / 0 | 100 / 20 / 0 | 100 / 46 / 0 | 100 / 42 / 0 |
|  | + week 2 | 100 / 19 / 0 | 100 / 7 / 0 | 100 / 25 / 0 | 100 / 13 / 0 |
|  | + week 3 | 100 / 11 / 0 | 100 / 3 / 0 | 100 / 16 / 0 | 100 / 7 / 0 |
| Den of the Turned (60 Cultists, 12 Chaos Space Marines, 4 Havocs) | escort | 100 / 86 / 0 | 100 / 38 / 0 | 100 / 81 / 0 | 100 / 67 / 0 |
|  | + week 1 | 100 / 43 / 0 | 100 / 13 / 0 | 100 / 37 / 0 | 100 / 36 / 0 |
|  | + week 2 | 100 / 18 / 0 | 100 / 6 / 0 | 100 / 17 / 0 | 100 / 6 / 0 |
|  | + week 3 | 100 / 7 / 0 | 100 / 3 / 0 | 100 / 10 / 0 | 100 / 2 / 0 |

## Chapter 4: The Cinder Forges (heroes start at level 12)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Forge Door (70 Cultists, 18 Chaos Space Marines, 6 Havocs, 4 Possessed) | escort | 100 / 98 / 0 | 95 / 88 / 5 | 100 / 87 / 0 | 100 / 47 / 0 |
|  | + week 1 | 100 / 87 / 0 | 100 / 38 / 0 | 100 / 78 / 0 | 100 / 36 / 0 |
|  | + week 2 | 100 / 39 / 0 | 100 / 16 / 0 | 100 / 36 / 0 | 100 / 15 / 0 |
|  | + week 3 | 100 / 20 / 0 | 100 / 6 / 0 | 100 / 21 / 0 | 100 / 8 / 0 |
| Works Gate (70 Cultists, 16 Chaos Space Marines, 5 Havocs) | escort | 100 / 90 / 0 | 100 / 42 / 0 | 100 / 81 / 0 | 100 / 25 / 0 |
|  | + week 1 | 100 / 53 / 0 | 100 / 19 / 0 | 100 / 50 / 0 | 100 / 15 / 0 |
|  | + week 2 | 100 / 21 / 0 | 100 / 7 / 0 | 100 / 21 / 0 | 100 / 7 / 0 |
|  | + week 3 | 100 / 11 / 0 | 100 / 3 / 0 | 100 / 14 / 0 | 100 / 4 / 0 |
| Scrap Gate (70 Gretchin, 30 Boyz, 6 Nobz) | escort | 100 / 61 / 0 | 100 / 49 / 0 | 100 / 68 / 0 | 100 / 36 / 0 |
|  | + week 1 | 100 / 40 / 0 | 100 / 16 / 0 | 100 / 46 / 0 | 100 / 25 / 0 |
|  | + week 2 | 100 / 20 / 0 | 100 / 6 / 0 | 100 / 23 / 0 | 100 / 11 / 0 |
|  | + week 3 | 100 / 11 / 0 | 100 / 2 / 0 | 100 / 15 / 0 | 100 / 7 / 0 |
| Feral Ork Camp (50 Gretchin, 18 Boyz) | escort | 100 / 13 / 0 | 100 / 5 / 0 | 100 / 10 / 0 | 100 / 7 / 0 |
|  | + week 1 | 100 / 7 / 0 | 100 / 2 / 0 | 100 / 9 / 0 | 100 / 7 / 0 |
|  | + week 2 | 100 / 3 / 0 | 100 / 1 / 0 | 100 / 7 / 0 | 100 / 3 / 0 |
|  | + week 3 | 100 / 1 / 0 | 100 / 0 / 0 | 100 / 6 / 0 | 100 / 2 / 0 |
| Genestealer Lair (30 Neophyte Hybrids, 12 Genestealers, 1 Aberrants) | escort | 100 / 35 / 0 | 100 / 9 / 0 | 100 / 31 / 0 | 100 / 13 / 0 |
|  | + week 1 | 100 / 22 / 0 | 100 / 6 / 0 | 100 / 23 / 0 | 100 / 9 / 0 |
|  | + week 2 | 100 / 12 / 0 | 100 / 3 / 0 | 100 / 12 / 0 | 100 / 5 / 0 |
|  | + week 3 | 100 / 7 / 0 | 100 / 1 / 0 | 100 / 8 / 0 | 100 / 3 / 0 |
| Brood Temple (1 Patriarch at 140% strength, 36 Genestealers, 8 Aberrants); holds a rare or legendary relic | escort | 100 / 100 / 0 | 0 / 100 / 100 | 0 / 100 / 100 | 73 / 99 / 52 |
|  | + week 1 | 100 / 99 / 0 | 0 / 100 / 100 | 0 / 100 / 100 | 98 / 91 / 2 |
|  | + week 2 | 100 / 99 / 0 | 32 / 99 / 85 | 8 / 100 / 98 | 100 / 73 / 0 |
|  | + week 3 | 100 / 81 / 0 | 100 / 42 / 0 | 100 / 87 / 3 | 100 / 53 / 0 |
| Feral Ork Camp (80 Gretchin, 36 Boyz, 9 Nobz) | escort | 100 / 83 / 0 | 100 / 77 / 0 | 100 / 83 / 0 | 100 / 45 / 0 |
|  | + week 1 | 100 / 63 / 0 | 100 / 32 / 0 | 100 / 62 / 0 | 100 / 33 / 0 |
|  | + week 2 | 100 / 33 / 0 | 100 / 13 / 0 | 100 / 37 / 0 | 100 / 17 / 0 |
|  | + week 3 | 100 / 17 / 0 | 100 / 4 / 0 | 100 / 22 / 0 | 100 / 9 / 0 |
| Den of the Turned (80 Cultists, 16 Chaos Space Marines, 6 Havocs); holds a rare relic | escort | 100 / 92 / 0 | 100 / 50 / 0 | 100 / 88 / 0 | 100 / 29 / 0 |
|  | + week 1 | 100 / 60 / 0 | 100 / 21 / 0 | 100 / 56 / 0 | 100 / 24 / 0 |
|  | + week 2 | 100 / 24 / 0 | 100 / 8 / 0 | 100 / 23 / 0 | 100 / 8 / 0 |
|  | + week 3 | 100 / 12 / 0 | 100 / 3 / 0 | 100 / 15 / 0 | 100 / 4 / 0 |
| The Chained One (1 Chained One), who attacks the hero at the Great Forge | escort | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 0 / 100 / 100 | 0 / 100 / 100 | 2 / 100 / 100 | 0 / 100 / 100 |
|  | + week 2 | 90 / 80 / 17 | 13 / 99 / 97 | 100 / 73 / 0 | 98 / 78 / 2 |
|  | + week 3 | 100 / 35 / 0 | 100 / 45 / 0 | 100 / 31 / 0 | 100 / 51 / 0 |
|  | + week 4 | 100 / 19 / 0 | 100 / 23 / 0 | 100 / 19 / 0 | 100 / 31 / 0 |
|  | hero alone | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |

## Chapter 5: The Sleeping Ancient (heroes start at level 15)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Sanctum Stair (24 Sentry Guns, 8 Lascannon Turrets, 1 Brother Ancient Thaddeon) | escort | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 2 | 30 / 98 / 70 | 15 / 99 / 88 | 38 / 96 / 65 | 75 / 91 / 35 |
|  | + week 3 | 100 / 63 / 0 | 100 / 49 / 0 | 100 / 55 / 0 | 100 / 61 / 0 |
| Gun Gallery (30 Sentry Guns, 6 Lascannon Turrets) | escort | 100 / 99 / 0 | 100 / 70 / 0 | 100 / 84 / 0 | 100 / 82 / 0 |
|  | + week 1 | 100 / 91 / 0 | 100 / 37 / 0 | 100 / 54 / 0 | 100 / 53 / 0 |
|  | + week 2 | 100 / 52 / 0 | 100 / 16 / 0 | 100 / 38 / 0 | 100 / 36 / 0 |
|  | + week 3 | 100 / 22 / 0 | 100 / 7 / 0 | 100 / 22 / 0 | 100 / 21 / 0 |
| Sluice Gate (80 Cultists, 18 Chaos Space Marines, 6 Havocs) | escort | 100 / 90 / 0 | 100 / 28 / 0 | 100 / 79 / 0 | 100 / 60 / 0 |
|  | + week 1 | 100 / 56 / 0 | 100 / 14 / 0 | 100 / 53 / 0 | 100 / 37 / 0 |
|  | + week 2 | 100 / 20 / 0 | 100 / 6 / 0 | 100 / 23 / 0 | 100 / 19 / 0 |
|  | + week 3 | 100 / 8 / 0 | 100 / 3 / 0 | 100 / 16 / 0 | 100 / 12 / 0 |
| Sump Tribe (90 Gretchin, 40 Boyz, 10 Nobz) | escort | 100 / 77 / 0 | 100 / 45 / 0 | 100 / 79 / 0 | 100 / 69 / 0 |
|  | + week 1 | 100 / 61 / 0 | 100 / 23 / 0 | 100 / 61 / 0 | 100 / 55 / 0 |
|  | + week 2 | 100 / 31 / 0 | 100 / 9 / 0 | 100 / 38 / 0 | 100 / 33 / 0 |
|  | + week 3 | 100 / 12 / 0 | 100 / 4 / 0 | 100 / 24 / 0 | 100 / 17 / 0 |
| Necron Tomb (30 Canoptek Scarabs, 15 Necron Warriors, 1 Lychguard) | escort | 100 / 37 / 0 | 100 / 9 / 0 | 100 / 20 / 0 | 100 / 28 / 0 |
|  | + week 1 | 100 / 23 / 0 | 100 / 4 / 0 | 100 / 17 / 0 | 100 / 15 / 0 |
|  | + week 2 | 100 / 6 / 0 | 100 / 2 / 0 | 100 / 10 / 0 | 100 / 8 / 0 |
|  | + week 3 | 100 / 2 / 0 | 100 / 1 / 0 | 100 / 6 / 0 | 100 / 6 / 0 |
| Overlord's Vault (1 Necron Overlord at 160% strength, 30 Necron Warriors, 10 Lychguard); holds a legendary relic | escort | 2 / 100 / 98 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 2 | 98 / 100 / 2 | 30 / 97 / 70 | 0 / 100 / 100 | 100 / 97 / 0 |
|  | + week 3 | 100 / 97 / 0 | 100 / 47 / 0 | 70 / 86 / 32 | 100 / 78 / 0 |
| Den of the Turned (60 Cultists, 11 Chaos Space Marines) | escort | 100 / 30 / 0 | 100 / 7 / 0 | 100 / 17 / 0 | 100 / 23 / 0 |
|  | + week 1 | 100 / 16 / 0 | 100 / 4 / 0 | 100 / 14 / 0 | 100 / 14 / 0 |
|  | + week 2 | 100 / 5 / 0 | 100 / 2 / 0 | 100 / 11 / 0 | 100 / 8 / 0 |
|  | + week 3 | 100 / 2 / 0 | 100 / 1 / 0 | 100 / 7 / 0 | 100 / 5 / 0 |
| Feral Ork Camp (90 Gretchin, 40 Boyz, 12 Nobz); holds a rare relic | escort | 100 / 82 / 0 | 100 / 52 / 0 | 100 / 84 / 0 | 100 / 73 / 0 |
|  | + week 1 | 100 / 64 / 0 | 100 / 28 / 0 | 100 / 65 / 0 | 100 / 57 / 0 |
|  | + week 2 | 100 / 34 / 0 | 100 / 11 / 0 | 100 / 47 / 0 | 100 / 35 / 0 |
|  | + week 3 | 100 / 14 / 0 | 100 / 5 / 0 | 100 / 26 / 0 | 100 / 20 / 0 |

## Chapter 6: The Black Hour (heroes start at level 18)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Ring Wardens (150 Ash Choir Pilgrims, 110 Ash Choir Wardens, 40 Ash Choir Cantors) | escort | 100 / 99 / 0 | 100 / 87 / 0 | 100 / 100 / 0 | 100 / 86 / 0 |
|  | + week 1 | 100 / 88 / 0 | 100 / 51 / 0 | 100 / 94 / 0 | 100 / 57 / 0 |
|  | + week 2 | 100 / 42 / 0 | 100 / 24 / 0 | 100 / 72 / 0 | 100 / 36 / 0 |
|  | + week 3 | 100 / 18 / 0 | 100 / 10 / 0 | 100 / 38 / 0 | 100 / 22 / 0 |
| Feral Ork Camp (70 Gretchin, 26 Boyz) | escort | 100 / 10 / 0 | 100 / 4 / 0 | 100 / 13 / 0 | 100 / 12 / 0 |
|  | + week 1 | 100 / 11 / 0 | 100 / 2 / 0 | 100 / 11 / 0 | 100 / 9 / 0 |
|  | + week 2 | 100 / 3 / 0 | 100 / 1 / 0 | 100 / 9 / 0 | 100 / 5 / 0 |
|  | + week 3 | 100 / 1 / 0 | 100 / 0 / 0 | 100 / 6 / 0 | 100 / 3 / 0 |
| Plague Pit (40 Plague Zombies, 13 Plaguebearers, 1 Beasts of Nurgle) | escort | 100 / 3 / 0 | 100 / 1 / 0 | 100 / 12 / 0 | 100 / 2 / 0 |
|  | + week 1 | 100 / 5 / 0 | 100 / 1 / 0 | 100 / 12 / 0 | 100 / 2 / 0 |
|  | + week 2 | 100 / 2 / 0 | 100 / 0 / 0 | 100 / 8 / 0 | 100 / 1 / 0 |
|  | + week 3 | 100 / 1 / 0 | 100 / 0 / 0 | 100 / 3 / 0 | 100 / 1 / 0 |
| Plague Rift (1 Great Unclean One at 220% strength, 60 Plaguebearers, 15 Beasts of Nurgle); holds a legendary relic | escort | 100 / 100 / 0 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 100 / 100 / 0 | 0 / 100 / 100 | 0 / 100 / 100 | 18 / 100 / 92 |
|  | + week 2 | 100 / 100 / 0 | 10 / 100 / 95 | 5 / 100 / 98 | 100 / 93 / 0 |
|  | + week 3 | 100 / 96 / 0 | 100 / 85 / 0 | 93 / 99 / 15 | 100 / 73 / 0 |
| Feral Ork Camp (110 Gretchin, 50 Boyz, 14 Nobz); holds a rare or legendary relic | escort | 100 / 82 / 0 | 100 / 63 / 0 | 100 / 88 / 0 | 100 / 61 / 0 |
|  | + week 1 | 100 / 63 / 0 | 100 / 34 / 0 | 100 / 79 / 0 | 100 / 43 / 0 |
|  | + week 2 | 100 / 30 / 0 | 100 / 15 / 0 | 100 / 53 / 0 | 100 / 27 / 0 |
|  | + week 3 | 100 / 13 / 0 | 100 / 7 / 0 | 100 / 28 / 0 | 100 / 14 / 0 |
| Den of the Turned (100 Cultists, 22 Chaos Space Marines, 8 Havocs, 5 Possessed); holds a rare relic | escort | 100 / 90 / 0 | 100 / 59 / 0 | 100 / 87 / 0 | 100 / 54 / 0 |
|  | + week 1 | 100 / 71 / 0 | 100 / 31 / 0 | 100 / 66 / 0 | 100 / 41 / 0 |
|  | + week 2 | 100 / 30 / 0 | 100 / 16 / 0 | 100 / 42 / 0 | 100 / 17 / 0 |
|  | + week 3 | 100 / 12 / 0 | 100 / 8 / 0 | 100 / 22 / 0 | 100 / 10 / 0 |
| Feral Ork Camp (90 Gretchin, 40 Boyz, 10 Nobz) | escort | 100 / 72 / 0 | 100 / 39 / 0 | 100 / 76 / 0 | 100 / 45 / 0 |
|  | + week 1 | 100 / 42 / 0 | 100 / 18 / 0 | 100 / 58 / 0 | 100 / 34 / 0 |
|  | + week 2 | 100 / 18 / 0 | 100 / 8 / 0 | 100 / 32 / 0 | 100 / 16 / 0 |
|  | + week 3 | 100 / 8 / 0 | 100 / 5 / 0 | 100 / 20 / 0 | 100 / 10 / 0 |

## Chapter 7: Crusade of Embers (heroes start at level 21)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Ash Choir Band (200 Ash Choir Pilgrims, 150 Ash Choir Wardens, 60 Ash Choir Cantors) | escort | 100 / 99 / 0 | 100 / 97 / 0 | 100 / 100 / 0 | 100 / 97 / 0 |
|  | + week 1 | 100 / 95 / 0 | 100 / 77 / 0 | 100 / 95 / 0 | 100 / 91 / 0 |
|  | + week 2 | 100 / 42 / 0 | 100 / 45 / 0 | 100 / 55 / 0 | 100 / 62 / 0 |
|  | + week 3 | 100 / 19 / 0 | 100 / 23 / 0 | 100 / 28 / 0 | 100 / 34 / 0 |
| Garrison Redoubt (160 Cultists, 40 Chaos Space Marines, 14 Havocs, 10 Possessed) | escort | 100 / 100 / 0 | 100 / 97 / 0 | 100 / 99 / 0 | 100 / 99 / 0 |
|  | + week 1 | 100 / 97 / 0 | 100 / 80 / 0 | 100 / 96 / 0 | 100 / 87 / 0 |
|  | + week 2 | 100 / 44 / 0 | 100 / 44 / 0 | 100 / 51 / 0 | 100 / 51 / 0 |
|  | + week 3 | 100 / 16 / 0 | 100 / 20 / 0 | 100 / 25 / 0 | 100 / 25 / 0 |
| Feral Stockade (200 Gretchin, 90 Boyz, 26 Nobz) | escort | 100 / 98 / 0 | 100 / 95 / 0 | 100 / 97 / 0 | 100 / 90 / 0 |
|  | + week 1 | 100 / 89 / 0 | 100 / 80 / 0 | 100 / 92 / 0 | 100 / 84 / 0 |
|  | + week 2 | 100 / 47 / 0 | 100 / 51 / 0 | 100 / 60 / 0 | 100 / 63 / 0 |
|  | + week 3 | 100 / 26 / 0 | 100 / 27 / 0 | 100 / 32 / 0 | 100 / 41 / 0 |
| Spore Crater (50 Termagants, 20 Tyranid Warriors, 1 Carnifex) | escort | 100 / 27 / 0 | 100 / 11 / 0 | 100 / 30 / 0 | 100 / 30 / 0 |
|  | + week 1 | 100 / 18 / 0 | 100 / 7 / 0 | 100 / 25 / 0 | 100 / 21 / 0 |
|  | + week 2 | 100 / 5 / 0 | 100 / 4 / 0 | 100 / 10 / 0 | 100 / 8 / 0 |
|  | + week 3 | 100 / 2 / 0 | 100 / 3 / 0 | 100 / 4 / 0 | 100 / 4 / 0 |
| Capillary Towers (1 Hive Tyrant at 350% strength, 70 Tyranid Warriors, 20 Carnifex); holds a legendary relic | escort | 22 / 100 / 78 | 0 / 100 / 100 | 0 / 100 / 100 | 63 / 100 / 37 |
|  | + week 1 | 50 / 100 / 50 | 0 / 100 / 100 | 0 / 100 / 100 | 67 / 100 / 33 |
|  | + week 2 | 100 / 100 / 0 | 33 / 100 / 72 | 0 / 100 / 100 | 100 / 100 / 0 |
|  | + week 3 | 100 / 98 / 0 | 100 / 99 / 0 | 77 / 98 / 45 | 100 / 96 / 0 |
| Den of the Turned (80 Cultists, 15 Chaos Space Marines) | escort | 100 / 17 / 0 | 100 / 8 / 0 | 100 / 16 / 0 | 100 / 17 / 0 |
|  | + week 1 | 100 / 9 / 0 | 100 / 5 / 0 | 100 / 12 / 0 | 100 / 12 / 0 |
|  | + week 2 | 100 / 4 / 0 | 100 / 3 / 0 | 100 / 5 / 0 | 100 / 6 / 0 |
|  | + week 3 | 100 / 1 / 0 | 100 / 2 / 0 | 100 / 3 / 0 | 100 / 2 / 0 |
| Den of the Turned (120 Cultists, 26 Chaos Space Marines, 10 Havocs, 6 Possessed); holds a rare or legendary relic | escort | 100 / 91 / 0 | 100 / 67 / 0 | 100 / 84 / 0 | 100 / 85 / 0 |
|  | + week 1 | 100 / 66 / 0 | 100 / 39 / 0 | 100 / 72 / 0 | 100 / 57 / 0 |
|  | + week 2 | 100 / 20 / 0 | 100 / 20 / 0 | 100 / 28 / 0 | 100 / 26 / 0 |
|  | + week 3 | 100 / 8 / 0 | 100 / 9 / 0 | 100 / 12 / 0 | 100 / 12 / 0 |
| Feral Ork Camp (130 Gretchin, 60 Boyz, 18 Nobz); holds a legendary relic | escort | 100 / 83 / 0 | 100 / 70 / 0 | 100 / 84 / 0 | 100 / 69 / 0 |
|  | + week 1 | 100 / 62 / 0 | 100 / 40 / 0 | 100 / 77 / 0 | 100 / 60 / 0 |
|  | + week 2 | 100 / 24 / 0 | 100 / 23 / 0 | 100 / 41 / 0 | 100 / 39 / 0 |
|  | + week 3 | 100 / 12 / 0 | 100 / 10 / 0 | 100 / 19 / 0 | 100 / 18 / 0 |
| Den of the Turned (130 Cultists, 30 Chaos Space Marines, 12 Havocs, 8 Possessed) | escort | 100 / 97 / 0 | 100 / 86 / 0 | 100 / 93 / 0 | 100 / 90 / 0 |
|  | + week 1 | 100 / 80 / 0 | 100 / 55 / 0 | 100 / 88 / 0 | 100 / 73 / 0 |
|  | + week 2 | 100 / 28 / 0 | 100 / 28 / 0 | 100 / 37 / 0 | 100 / 36 / 0 |
|  | + week 3 | 100 / 11 / 0 | 100 / 13 / 0 | 100 / 16 / 0 | 100 / 16 / 0 |
| Feral Ork Camp (150 Gretchin, 70 Boyz, 22 Nobz) | escort | 100 / 88 / 0 | 100 / 85 / 0 | 100 / 92 / 0 | 100 / 82 / 0 |
|  | + week 1 | 100 / 74 / 0 | 100 / 58 / 0 | 100 / 86 / 0 | 100 / 74 / 0 |
|  | + week 2 | 100 / 32 / 0 | 100 / 33 / 0 | 100 / 48 / 0 | 100 / 50 / 0 |
|  | + week 3 | 100 / 18 / 0 | 100 / 16 / 0 | 100 / 25 / 0 | 100 / 26 / 0 |

