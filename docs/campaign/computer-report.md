
# The campaign played by the computer

Made by `tools/campaign/computer_report.gd`. Two computer players (normal against normal, seed 1) play the whole campaign, chapter after chapter with their heroes carried over, once for every two different factions in each order. The faction named first is the campaign's first player: it moves first in chapters 1, 3, 5 and 7. A chapter is stopped after day 120. One that nobody has won by then is given to the first player, so that the campaign can go on, and its row says "no" under Ended.

The game itself lets only one of the two players be the computer. Both are here because a person cannot be scripted: the report shows how the computer plays these maps, not how a game against it goes.

Way open tells when a hero could first walk from one stronghold to the other without fighting a guard: from the start, on the day the last guard across some way was beaten, or never, when guards still stood across every way as the chapter stopped. Hero levels, hero falls and sites are given for the first player and then the second. Hero falls are counted from the start of the campaign. Sites are every place on the map that the player owns when the chapter stops.

| Players | Chapter | Ended | Winner | Way open | Story objective | Hero levels | Hero falls | Sites |
|---|---|---|---|---|---|---|---|---|
| Adepta Sororitas, Space Marines | 1 Landfall | day 15 | Adepta Sororitas | from the start | nobody | 6, 3 | 0, 3 | 6, 3 |
| Adepta Sororitas, Space Marines | 2 The Ash Choirs | day 18 | Adepta Sororitas | day 12 | nobody | 9, 6 | 0, 4 | 3, 7 |
| Adepta Sororitas, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 16 | Adepta Sororitas | day 8 | nobody | 12, 8 | 0, 6 | 5, 5 |
| Adepta Sororitas, Space Marines | 4 The Cinder Forges | day 46 | Adepta Sororitas | day 5 | nobody | 15, 12 | 0, 8 | 11, 3 |
| Adepta Sororitas, Space Marines | 5 The Sleeping Ancient | day 18 | Adepta Sororitas | day 8 | nobody | 17, 15 | 0, 8 | 3, 3 |
| Adepta Sororitas, Space Marines | 6 The Black Hour | day 45 | Adepta Sororitas | from the start | Adepta Sororitas, day 41 | 19, 16 | 0, 8 | 11, 3 |
| Adepta Sororitas, Space Marines | 7 Crusade of Embers | day 60 | Adepta Sororitas | day 22 | none in this chapter | 23, 18 | 0, 12 | 20, 7 |
| Adepta Sororitas, Orks | 1 Landfall | day 15 | Adepta Sororitas | from the start | nobody | 5, 2 | 0, 1 | 6, 3 |
| Adepta Sororitas, Orks | 2 The Ash Choirs | day 21 | Adepta Sororitas | day 16 | nobody | 9, 6 | 0, 2 | 6, 4 |
| Adepta Sororitas, Orks | 3 The Sanctorum of Saint Ilsabet | day 27 | Adepta Sororitas | day 15 | nobody | 12, 8 | 0, 6 | 7, 3 |
| Adepta Sororitas, Orks | 4 The Cinder Forges | day 67 | Adepta Sororitas | day 8 | Adepta Sororitas, day 39 | 15, 12 | 0, 12 | 11, 4 |
| Adepta Sororitas, Orks | 5 The Sleeping Ancient | day 15 | Adepta Sororitas | day 9 | nobody | 18, 14 | 0, 14 | 4, 2 |
| Adepta Sororitas, Orks | 6 The Black Hour | day 23 | Adepta Sororitas | from the start | Adepta Sororitas, day 18 | 19, 16 | 0, 14 | 10, 5 |
| Adepta Sororitas, Orks | 7 Crusade of Embers | no | nobody | day 16 | none in this chapter | 23, 20 | 0, 21 | 12, 13 |
| Adepta Sororitas, Chaos Space Marines | 1 Landfall | day 32 | Chaos Space Marines | from the start | nobody | 5, 6 | 2, 0 | 4, 5 |
| Adepta Sororitas, Chaos Space Marines | 2 The Ash Choirs | day 38 | Chaos Space Marines | day 9 | Chaos Space Marines, day 17 | 8, 9 | 4, 0 | 4, 6 |
| Adepta Sororitas, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 26 | Adepta Sororitas | day 11 | Chaos Space Marines, day 19 | 12, 12 | 4, 0 | 3, 8 |
| Adepta Sororitas, Chaos Space Marines | 4 The Cinder Forges | no | nobody | day 3 | Adepta Sororitas, day 17 | 15, 15 | 9, 0 | 11, 4 |
| Adepta Sororitas, Chaos Space Marines | 5 The Sleeping Ancient | day 20 | Chaos Space Marines | day 7 | nobody | 16, 18 | 13, 0 | 3, 3 |
| Adepta Sororitas, Chaos Space Marines | 6 The Black Hour | day 20 | Chaos Space Marines | from the start | nobody | 17, 21 | 16, 0 | 5, 9 |
| Adepta Sororitas, Chaos Space Marines | 7 Crusade of Embers | day 39 | Chaos Space Marines | day 20 | none in this chapter | 18, 24 | 16, 0 | 8, 19 |
| Space Marines, Adepta Sororitas | 1 Landfall | day 30 | Space Marines | from the start | Space Marines, day 11 | 6, 3 | 0, 1 | 3, 6 |
| Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 26 | Space Marines | day 10 | Space Marines, day 14 | 9, 7 | 0, 3 | 5, 5 |
| Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 39 | Space Marines | day 9 | Space Marines, day 36 | 12, 10 | 0, 6 | 8, 3 |
| Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 80 | Adepta Sororitas | day 4 | Adepta Sororitas, day 29 | 15, 15 | 0, 8 | 3, 12 |
| Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 16 | Space Marines | day 5 | nobody | 17, 18 | 2, 8 | 2, 3 |
| Space Marines, Adepta Sororitas | 6 The Black Hour | day 99 | Adepta Sororitas | from the start | Space Marines, day 24 | 18, 20 | 3, 8 | 3, 12 |
| Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 84 | Space Marines | day 22 | none in this chapter | 21, 23 | 6, 8 | 17, 9 |
| Space Marines, Orks | 1 Landfall | day 20 | Space Marines | from the start | nobody | 6, 3 | 0, 2 | 4, 5 |
| Space Marines, Orks | 2 The Ash Choirs | day 43 | Space Marines | day 10 | Space Marines, day 25 | 9, 7 | 0, 12 | 8, 2 |
| Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 29 | Orks | day 9 | Space Marines, day 28 | 12, 10 | 0, 15 | 5, 6 |
| Space Marines, Orks | 4 The Cinder Forges | day 43 | Orks | day 9 | nobody | 15, 13 | 0, 18 | 4, 11 |
| Space Marines, Orks | 5 The Sleeping Ancient | day 26 | Orks | day 8 | nobody | 18, 15 | 0, 21 | 3, 3 |
| Space Marines, Orks | 6 The Black Hour | day 40 | Orks | from the start | Orks, day 20 | 21, 16 | 0, 25 | 5, 10 |
| Space Marines, Orks | 7 Crusade of Embers | day 31 | Space Marines | day 29 | none in this chapter | 23, 17 | 0, 25 | 20, 6 |
| Space Marines, Chaos Space Marines | 1 Landfall | day 18 | Space Marines | from the start | nobody | 6, 4 | 0, 0 | 4, 5 |
| Space Marines, Chaos Space Marines | 2 The Ash Choirs | day 25 | Space Marines | day 8 | Space Marines, day 18 | 9, 7 | 0, 1 | 6, 4 |
| Space Marines, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 31 | Chaos Space Marines | day 9 | Space Marines, day 20 | 12, 12 | 3, 1 | 4, 7 |
| Space Marines, Chaos Space Marines | 4 The Cinder Forges | day 60 | Chaos Space Marines | day 5 | Chaos Space Marines, day 18 | 15, 15 | 6, 1 | 8, 7 |
| Space Marines, Chaos Space Marines | 5 The Sleeping Ancient | day 19 | Chaos Space Marines | day 3 | nobody | 16, 18 | 6, 1 | 2, 3 |
| Space Marines, Chaos Space Marines | 6 The Black Hour | day 25 | Chaos Space Marines | from the start | Chaos Space Marines, day 17 | 18, 20 | 6, 1 | 4, 11 |
| Space Marines, Chaos Space Marines | 7 Crusade of Embers | day 36 | Chaos Space Marines | day 18 | none in this chapter | 19, 24 | 10, 1 | 6, 21 |
| Orks, Adepta Sororitas | 1 Landfall | day 23 | Adepta Sororitas | from the start | nobody | 4, 6 | 4, 0 | 3, 6 |
| Orks, Adepta Sororitas | 2 The Ash Choirs | day 17 | Adepta Sororitas | day 11 | Adepta Sororitas, day 16 | 7, 9 | 5, 0 | 5, 5 |
| Orks, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 26 | Adepta Sororitas | day 14 | nobody | 11, 12 | 7, 0 | 3, 8 |
| Orks, Adepta Sororitas | 4 The Cinder Forges | day 33 | Adepta Sororitas | day 7 | nobody | 13, 15 | 9, 0 | 3, 12 |
| Orks, Adepta Sororitas | 5 The Sleeping Ancient | day 39 | Adepta Sororitas | day 8 | nobody | 15, 18 | 11, 0 | 1, 5 |
| Orks, Adepta Sororitas | 6 The Black Hour | day 75 | Adepta Sororitas | from the start | Orks, day 17 | 17, 21 | 15, 0 | 7, 8 |
| Orks, Adepta Sororitas | 7 Crusade of Embers | day 91 | Orks | day 15 | none in this chapter | 20, 24 | 18, 0 | 10, 16 |
| Orks, Space Marines | 1 Landfall | day 17 | Space Marines | from the start | Space Marines, day 8 | 3, 6 | 3, 0 | 5, 4 |
| Orks, Space Marines | 2 The Ash Choirs | day 21 | Orks | day 9 | Space Marines, day 17 | 8, 9 | 4, 0 | 7, 3 |
| Orks, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 27 | Orks | day 9 | nobody | 11, 12 | 6, 0 | 7, 4 |
| Orks, Space Marines | 4 The Cinder Forges | day 62 | Space Marines | day 8 | Orks, day 30 | 14, 15 | 9, 0 | 4, 11 |
| Orks, Space Marines | 5 The Sleeping Ancient | day 16 | Orks | day 3 | nobody | 16, 17 | 9, 0 | 2, 2 |
| Orks, Space Marines | 6 The Black Hour | day 55 | Space Marines | from the start | Space Marines, day 52 | 17, 21 | 18, 0 | 4, 11 |
| Orks, Space Marines | 7 Crusade of Embers | day 94 | Orks | day 25 | none in this chapter | 21, 25 | 29, 0 | 19, 8 |
| Orks, Chaos Space Marines | 1 Landfall | day 41 | Chaos Space Marines | from the start | nobody | 3, 6 | 2, 0 | 3, 6 |
| Orks, Chaos Space Marines | 2 The Ash Choirs | day 26 | Orks | day 9 | Orks, day 23 | 9, 9 (Spawn) | 3, 0 | 5, 5 |
| Orks, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 75 | Orks | day 58 | Chaos Space Marines, day 61 | 12, 12 (Spawn) | 3, 1 | 6, 5 |
| Orks, Chaos Space Marines | 4 The Cinder Forges | no | nobody | day 7 | Orks, day 80 | 15, 15 (Spawn) | 3, 5 | 13, 2 |
| Orks, Chaos Space Marines | 5 The Sleeping Ancient | day 20 | Orks | day 11 | nobody | 16, 17 (Spawn) | 3, 5 | 2, 2 |
| Orks, Chaos Space Marines | 6 The Black Hour | day 50 | Orks | from the start | Orks, day 31 | 21, 18 (Spawn) | 3, 13 | 13, 2 |
| Orks, Chaos Space Marines | 7 Crusade of Embers | day 97 | Orks | day 25 | none in this chapter | 25, 19 (Spawn) | 3, 22 | 20, 7 |
| Chaos Space Marines, Adepta Sororitas | 1 Landfall | day 36 | Chaos Space Marines | from the start | Adepta Sororitas, day 10 | 6, 3 | 0, 1 | 5, 3 |
| Chaos Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 36 | Adepta Sororitas | day 13 | Adepta Sororitas, day 19 | 9 (Spawn), 9 | 5, 2 | 3, 7 |
| Chaos Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 24 | Adepta Sororitas | day 9 | nobody | 12 (Spawn), 12 | 7, 2 | 4, 7 |
| Chaos Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 18 | Adepta Sororitas | day 6 | nobody | 14 (Spawn), 15 | 7, 2 | 8, 4 |
| Chaos Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 16 | Adepta Sororitas | day 15 | nobody | 14 (Spawn), 17 | 7, 2 | 1, 3 |
| Chaos Space Marines, Adepta Sororitas | 6 The Black Hour | day 22 | Adepta Sororitas | from the start | Adepta Sororitas, day 18 | 15 (Spawn), 20 | 10, 2 | 2, 13 |
| Chaos Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 27 | Adepta Sororitas | day 24 | none in this chapter | 16 (Spawn), 22 | 11, 2 | 5, 21 |
| Chaos Space Marines, Space Marines | 1 Landfall | day 26 | Chaos Space Marines | from the start | Chaos Space Marines, day 15 | 6 (Spawn), 6 | 1, 4 | 7, 2 |
| Chaos Space Marines, Space Marines | 2 The Ash Choirs | day 33 | Space Marines | day 10 | Space Marines, day 18 | 9 (Spawn), 9 | 6, 4 | 3, 7 |
| Chaos Space Marines, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 19 | Chaos Space Marines | day 9 | nobody | 12 (Spawn), 12 | 6, 4 | 5, 5 |
| Chaos Space Marines, Space Marines | 4 The Cinder Forges | no | nobody | day 9 | Space Marines, day 115 | 14 (Spawn), 15 | 30, 4 | 2, 13 |
| Chaos Space Marines, Space Marines | 5 The Sleeping Ancient | day 19 | Space Marines | day 8 | nobody | 15 (Spawn), 17 | 30, 4 | 2, 2 |
| Chaos Space Marines, Space Marines | 6 The Black Hour | day 27 | Space Marines | from the start | Space Marines, day 22 | 16 (Spawn), 20 | 32, 4 | 5, 9 |
| Chaos Space Marines, Space Marines | 7 Crusade of Embers | day 25 | Space Marines | day 24 | none in this chapter | 16 (Spawn), 22 | 32, 4 | 6, 20 |
| Chaos Space Marines, Orks | 1 Landfall | day 15 | Chaos Space Marines | from the start | nobody | 5 (Spawn), 3 | 2, 3 | 5, 4 |
| Chaos Space Marines, Orks | 2 The Ash Choirs | day 35 | Chaos Space Marines | day 17 | Chaos Space Marines, day 17 | 9 (Spawn), 7 | 2, 3 | 7, 3 |
| Chaos Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 54 | Orks | day 18 | Orks, day 21 | 12 (Spawn), 12 | 9, 3 | 3, 8 |
| Chaos Space Marines, Orks | 4 The Cinder Forges | day 69 | Orks | day 5 | nobody | 15 (Spawn), 15 | 16, 3 | 3, 11 |
| Chaos Space Marines, Orks | 5 The Sleeping Ancient | day 30 | Orks | day 12 | Orks, day 27 | 16 (Spawn), 18 | 20, 3 | 2, 3 |
| Chaos Space Marines, Orks | 6 The Black Hour | day 36 | Orks | from the start | Orks, day 17 | 17 (Spawn), 21 | 24, 3 | 6, 9 |
| Chaos Space Marines, Orks | 7 Crusade of Embers | day 61 | Orks | day 22 | none in this chapter | 18 (Spawn), 24 | 27, 3 | 7, 20 |

12 campaigns, 84 chapters: 80 ended by day 120. How many of the 12 campaigns ended each chapter: 1 Landfall 12, 2 The Ash Choirs 12, 3 The Sanctorum of Saint Ilsabet 12, 4 The Cinder Forges 9, 5 The Sleeping Ancient 12, 6 The Black Hour 12, 7 Crusade of Embers 11.

A way counts as never opened when guards that neither computer had beaten still stood across every way between the two strongholds on the last day. That was so in 0 of the 4 chapters that did not end and in 0 of the 80 that ended. By chapter, the campaigns in which it was so: 1 Landfall 0, 2 The Ash Choirs 0, 3 The Sanctorum of Saint Ilsabet 0, 4 The Cinder Forges 0, 5 The Sleeping Ancient 0, 6 The Black Hour 0, 7 Crusade of Embers 0.

Chapters won: Adepta Sororitas 28 of 42, Space Marines 17 of 42, Orks 19 of 42, Chaos Space Marines 16 of 42. Campaigns won, which is the last chapter won: Adepta Sororitas 2, Space Marines 3, Orks 4, Chaos Space Marines 2; 1 undecided.

The story objective was completed in 39 of the 72 chapters played that have one.

Slowest single turn: 560 ms. Whole report: 601 s.
