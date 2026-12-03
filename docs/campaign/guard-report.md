
# Campaign guard report

Made by `tools/campaign/guard_report.gd`. For every guarded place on each campaign map, how the campaign hero of each faction fares against it with four armies:

- **escort**: the hero as the chapter begins, with the starting escort (worth the same Requisition for every faction);
- **+ week 1**: the same, plus the first week's recruits of both tier 1 units and the first tier 2 unit;
- **+ week 2**: two levels higher, with a second week of those and one week of the first tier 3 unit;
- **+ week 3**: three levels higher, with a third week of those, a second week of tier 3 and one week of the first tier 4 unit.

Each cell reads: battles won % / army lost % / hero falls %, over 60 quick battles. The army lost is counted by what the troops cost in Requisition, not by heads, so that factions with cheap and with costly troops can be compared. A battle in which the hero falls counts as the whole army lost, even if it is won: the survivors scatter without a commander.

## Chapter 1: Landfall (heroes start at level 1)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Ash Choir Band (50 Ash Choir Pilgrims, 24 Ash Choir Wardens) | escort | 5 / 100 / 100 | 17 / 100 / 100 | 15 / 100 / 100 | 15 / 100 / 100 |
|  | + week 1 | 100 / 35 / 17 | 100 / 90 / 88 | 100 / 70 / 50 | 100 / 62 / 43 |
|  | + week 2 | 100 / 6 / 0 | 100 / 3 / 0 | 100 / 19 / 2 | 100 / 15 / 0 |
|  | + week 3 | 100 / 2 / 0 | 100 / 1 / 0 | 100 / 11 / 2 | 100 / 9 / 0 |
| Ash Choir Band (18 Ash Choir Pilgrims, 6 Ash Choir Wardens) | escort | 100 / 8 / 0 | 100 / 8 / 3 | 100 / 29 / 15 | 100 / 11 / 0 |
|  | + week 1 | 100 / 1 / 0 | 100 / 2 / 0 | 100 / 18 / 7 | 100 / 8 / 0 |
|  | + week 2 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 4 / 0 | 100 / 4 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 3 / 0 | 100 / 2 / 0 |
| Feral Ork Camp (16 Gretchin, 4 Boyz) | escort | 100 / 4 / 0 | 100 / 2 / 0 | 100 / 11 / 5 | 100 / 5 / 0 |
|  | + week 1 | 100 / 2 / 0 | 100 / 0 / 0 | 100 / 6 / 0 | 100 / 7 / 0 |
|  | + week 2 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 2 / 0 | 100 / 2 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 1 / 0 | 100 / 1 / 0 |
| Den of the Turned (20 Cultists, 2 Chaos Space Marines) | escort | 100 / 11 / 0 | 100 / 6 / 0 | 100 / 9 / 0 | 100 / 10 / 0 |
|  | + week 1 | 100 / 1 / 0 | 100 / 2 / 0 | 100 / 5 / 0 | 100 / 6 / 0 |
|  | + week 2 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 2 / 0 | 100 / 2 / 0 |
|  | + week 3 | 100 / 0 / 0 | 100 / 0 / 0 | 100 / 1 / 0 | 100 / 1 / 0 |

## Chapter 2: The Ash Choirs (heroes start at level 6)

| Guarded place | Army | Adepta Sororitas | Space Marines | Orks | Chaos Space Marines |
|---|---|---|---|---|---|
| Choir Watch (40 Ash Choir Pilgrims, 30 Ash Choir Wardens, 6 Ash Choir Cantors) | escort | 100 / 60 / 0 | 100 / 19 / 0 | 100 / 55 / 0 | 100 / 59 / 0 |
|  | + week 1 | 100 / 21 / 0 | 100 / 7 / 0 | 100 / 32 / 0 | 100 / 34 / 0 |
|  | + week 2 | 100 / 9 / 0 | 100 / 2 / 0 | 100 / 17 / 0 | 100 / 15 / 0 |
|  | + week 3 | 100 / 4 / 0 | 100 / 1 / 0 | 100 / 10 / 0 | 100 / 5 / 0 |
| Choir Watch (70 Ash Choir Pilgrims, 50 Ash Choir Wardens, 16 Ash Choir Cantors) | escort | 100 / 100 / 0 | 33 / 98 / 92 | 2 / 100 / 100 | 28 / 98 / 80 |
|  | + week 1 | 100 / 72 / 0 | 100 / 27 / 2 | 87 / 88 / 62 | 100 / 68 / 0 |
|  | + week 2 | 100 / 28 / 0 | 100 / 8 / 0 | 100 / 36 / 0 | 100 / 38 / 0 |
|  | + week 3 | 100 / 12 / 0 | 100 / 4 / 0 | 100 / 22 / 0 | 100 / 17 / 0 |
| Great Congregation (100 Ash Choir Pilgrims, 60 Ash Choir Wardens, 22 Ash Choir Cantors) | escort | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 | 0 / 100 / 100 |
|  | + week 1 | 98 / 93 / 2 | 100 / 72 / 40 | 7 / 100 / 100 | 30 / 98 / 87 |
|  | + week 2 | 100 / 44 / 0 | 100 / 17 / 0 | 100 / 59 / 12 | 100 / 54 / 0 |
|  | + week 3 | 100 / 20 / 0 | 100 / 7 / 0 | 100 / 29 / 0 | 100 / 25 / 0 |
| Feral Ork Camp (30 Gretchin, 10 Boyz) | escort | 100 / 11 / 0 | 100 / 3 / 0 | 100 / 10 / 0 | 100 / 19 / 0 |
|  | + week 1 | 100 / 4 / 0 | 100 / 1 / 0 | 100 / 10 / 0 | 100 / 13 / 0 |
|  | + week 2 | 100 / 1 / 0 | 100 / 0 / 0 | 100 / 6 / 0 | 100 / 6 / 0 |
|  | + week 3 | 100 / 1 / 0 | 100 / 0 / 0 | 100 / 3 / 0 | 100 / 2 / 0 |
| Den of the Turned (36 Cultists, 5 Chaos Space Marines) | escort | 100 / 25 / 0 | 100 / 6 / 0 | 100 / 16 / 0 | 100 / 23 / 0 |
|  | + week 1 | 100 / 6 / 0 | 100 / 2 / 0 | 100 / 13 / 0 | 100 / 15 / 0 |
|  | + week 2 | 100 / 1 / 0 | 100 / 1 / 0 | 100 / 6 / 0 | 100 / 5 / 0 |
|  | + week 3 | 100 / 1 / 0 | 100 / 0 / 0 | 100 / 4 / 0 | 100 / 2 / 0 |
| Ash Choir Band (50 Ash Choir Pilgrims, 30 Ash Choir Wardens, 8 Ash Choir Cantors) | escort | 100 / 75 / 0 | 100 / 28 / 0 | 100 / 76 / 8 | 100 / 67 / 0 |
|  | + week 1 | 100 / 29 / 0 | 100 / 9 / 0 | 100 / 40 / 2 | 100 / 42 / 0 |
|  | + week 2 | 100 / 11 / 0 | 100 / 3 / 0 | 100 / 21 / 0 | 100 / 23 / 0 |
|  | + week 3 | 100 / 6 / 0 | 100 / 2 / 0 | 100 / 11 / 0 | 100 / 9 / 0 |
| Feral Ork Camp (50 Gretchin, 20 Boyz, 4 Nobz) | escort | 100 / 78 / 0 | 100 / 38 / 0 | 93 / 80 / 47 | 100 / 63 / 0 |
|  | + week 1 | 100 / 36 / 0 | 100 / 12 / 0 | 100 / 53 / 22 | 100 / 34 / 0 |
|  | + week 2 | 100 / 15 / 0 | 100 / 4 / 0 | 100 / 20 / 0 | 100 / 20 / 0 |
|  | + week 3 | 100 / 8 / 0 | 100 / 2 / 0 | 100 / 13 / 0 | 100 / 11 / 0 |
| Den of the Turned (50 Cultists, 10 Chaos Space Marines, 3 Havocs) | escort | 100 / 89 / 0 | 100 / 38 / 0 | 100 / 66 / 10 | 100 / 72 / 0 |
|  | + week 1 | 100 / 34 / 0 | 100 / 11 / 0 | 100 / 32 / 0 | 100 / 36 / 0 |
|  | + week 2 | 100 / 13 / 0 | 100 / 4 / 0 | 100 / 15 / 0 | 100 / 17 / 0 |
|  | + week 3 | 100 / 6 / 0 | 100 / 2 / 0 | 100 / 8 / 0 | 100 / 6 / 0 |

