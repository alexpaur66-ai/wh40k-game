
# The campaign played by the computer

Made by `tools/campaign/computer_report.gd`. Two computer players (normal against normal, seed 1) play the whole campaign, chapter after chapter with their heroes carried over, once for every two different factions in each order. The faction named first is the campaign's first player: it moves first in chapters 1, 3, 5 and 7. A chapter is stopped after day 120. One that nobody has won by then is given to the first player, so that the campaign can go on, and its row says "no" under Ended.

The game itself lets only one of the two players be the computer. Both are here because a person cannot be scripted: the report shows how the computer plays these maps, not how a game against it goes.

Way open tells when a hero could first walk from one stronghold to the other without fighting a guard: from the start, on the day the last guard across some way was beaten, or never, when guards still stood across every way as the chapter stopped. Hero levels, hero falls and sites are given for the first player and then the second. Hero falls are counted from the start of the campaign. Sites are every place on the map that the player owns when the chapter stops.

| Players | Chapter | Ended | Winner | Way open | Story objective | Hero levels | Hero falls | Sites |
|---|---|---|---|---|---|---|---|---|
| Adepta Sororitas, Space Marines | 1 Landfall | day 15 | Adepta Sororitas | from the start | nobody | 6, 3 | 0, 3 | 6, 3 |
| Adepta Sororitas, Space Marines | 2 The Ash Choirs | day 20 | Adepta Sororitas | day 12 | nobody | 9, 6 | 0, 5 | 3, 7 |
| Adepta Sororitas, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 18 | Adepta Sororitas | day 8 | nobody | 12, 8 | 0, 8 | 5, 5 |
| Adepta Sororitas, Space Marines | 4 The Cinder Forges | day 18 | Adepta Sororitas | day 6 | nobody | 15, 11 | 0, 9 | 7, 7 |
| Adepta Sororitas, Space Marines | 5 The Sleeping Ancient | day 17 | Adepta Sororitas | day 5 | nobody | 17, 13 | 0, 9 | 2, 2 |
| Adepta Sororitas, Space Marines | 6 The Black Hour | day 18 | Adepta Sororitas | from the start | Adepta Sororitas, day 17 | 19, 14 | 0, 10 | 8, 6 |
| Adepta Sororitas, Space Marines | 7 Crusade of Embers | day 29 | Space Marines | day 22 | none in this chapter | 21, 16 | 0, 10 | 18, 8 |
| Adepta Sororitas, Orks | 1 Landfall | day 15 | Adepta Sororitas | from the start | nobody | 5, 2 | 0, 1 | 6, 3 |
| Adepta Sororitas, Orks | 2 The Ash Choirs | day 29 | Orks | day 17 | nobody | 9, 6 | 0, 2 | 4, 6 |
| Adepta Sororitas, Orks | 3 The Sanctorum of Saint Ilsabet | day 18 | Adepta Sororitas | day 16 | nobody | 12, 8 | 0, 3 | 5, 5 |
| Adepta Sororitas, Orks | 4 The Cinder Forges | day 15 | Orks | day 8 | nobody | 14, 11 | 0, 3 | 6, 6 |
| Adepta Sororitas, Orks | 5 The Sleeping Ancient | day 45 | Adepta Sororitas | day 12 | nobody | 18, 13 | 0, 6 | 4, 2 |
| Adepta Sororitas, Orks | 6 The Black Hour | day 17 | Adepta Sororitas | from the start | nobody | 20, 14 | 0, 6 | 7, 6 |
| Adepta Sororitas, Orks | 7 Crusade of Embers | day 51 | Adepta Sororitas | day 43 | none in this chapter | 22, 17 | 1, 7 | 18, 9 |
| Adepta Sororitas, Chaos Space Marines | 1 Landfall | day 24 | Chaos Space Marines | from the start | nobody | 4, 4 | 0, 0 | 4, 5 |
| Adepta Sororitas, Chaos Space Marines | 2 The Ash Choirs | day 18 | Chaos Space Marines | day 9 | nobody | 8, 8 (Spawn) | 0, 0 | 5, 5 |
| Adepta Sororitas, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 31 | Adepta Sororitas | day 13 | nobody | 12, 10 (Spawn) | 0, 1 | 6, 4 |
| Adepta Sororitas, Chaos Space Marines | 4 The Cinder Forges | day 19 | Adepta Sororitas | day 6 | nobody | 15, 13 (Spawn) | 0, 2 | 8, 7 |
| Adepta Sororitas, Chaos Space Marines | 5 The Sleeping Ancient | day 22 | Chaos Space Marines | day 8 | nobody | 16, 15 (Spawn) | 0, 2 | 2, 2 |
| Adepta Sororitas, Chaos Space Marines | 6 The Black Hour | day 18 | Chaos Space Marines | from the start | Chaos Space Marines, day 17 | 17, 16 (Spawn) | 0, 2 | 5, 7 |
| Adepta Sororitas, Chaos Space Marines | 7 Crusade of Embers | day 25 | Adepta Sororitas | day 22 | none in this chapter | 19, 17 (Spawn) | 0, 2 | 6, 15 |
| Space Marines, Adepta Sororitas | 1 Landfall | day 26 | Adepta Sororitas | from the start | Space Marines, day 11 | 5, 4 | 1, 1 | 2, 7 |
| Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 15 | Space Marines | day 9 | nobody | 9, 7 | 1, 1 | 5, 5 |
| Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 16 | Space Marines | day 8 | nobody | 12, 9 | 1, 1 | 7, 3 |
| Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 18 | Space Marines | day 8 | nobody | 15, 11 | 1, 1 | 8, 6 |
| Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 28 | Space Marines | day 9 | nobody | 18, 12 | 1, 4 | 3, 3 |
| Space Marines, Adepta Sororitas | 6 The Black Hour | day 21 | Space Marines | from the start | nobody | 20, 13 | 1, 4 | 7, 6 |
| Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 31 | Space Marines | day 18 | none in this chapter | 23, 16 | 1, 7 | 12, 13 |
| Space Marines, Orks | 1 Landfall | day 20 | Space Marines | from the start | nobody | 6, 3 | 0, 2 | 4, 5 |
| Space Marines, Orks | 2 The Ash Choirs | day 25 | Space Marines | day 10 | Space Marines, day 23 | 9, 7 | 0, 6 | 5, 4 |
| Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 22 | Space Marines | day 9 | Orks, day 21 | 12, 8 | 0, 9 | 5, 6 |
| Space Marines, Orks | 4 The Cinder Forges | day 16 | Space Marines | day 9 | nobody | 15, 10 | 0, 10 | 9, 6 |
| Space Marines, Orks | 5 The Sleeping Ancient | day 25 | Space Marines | day 20 | nobody | 18, 11 | 0, 11 | 4, 2 |
| Space Marines, Orks | 6 The Black Hour | day 20 | Space Marines | from the start | nobody | 19, 12 | 0, 11 | 7, 7 |
| Space Marines, Orks | 7 Crusade of Embers | day 28 | Space Marines | day 27 | none in this chapter | 21, 12 | 0, 11 | 10, 6 |
| Space Marines, Chaos Space Marines | 1 Landfall | day 26 | Space Marines | from the start | nobody | 6, 4 | 0, 3 | 3, 6 |
| Space Marines, Chaos Space Marines | 2 The Ash Choirs | day 19 | Space Marines | day 8 | Space Marines, day 17 | 9, 8 (Spawn) | 0, 4 | 5, 5 |
| Space Marines, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 17 | Space Marines | day 9 | nobody | 12, 9 (Spawn) | 0, 7 | 7, 3 |
| Space Marines, Chaos Space Marines | 4 The Cinder Forges | day 30 | Space Marines | day 8 | nobody | 15, 12 (Spawn) | 0, 8 | 7, 6 |
| Space Marines, Chaos Space Marines | 5 The Sleeping Ancient | day 32 | Space Marines | day 8 | nobody | 18, 13 (Spawn) | 0, 11 | 2, 2 |
| Space Marines, Chaos Space Marines | 6 The Black Hour | day 19 | Space Marines | from the start | nobody | 20, 14 (Spawn) | 0, 14 | 7, 6 |
| Space Marines, Chaos Space Marines | 7 Crusade of Embers | day 44 | Space Marines | day 36 | none in this chapter | 22, 16 (Spawn) | 0, 16 | 21, 6 |
| Orks, Adepta Sororitas | 1 Landfall | day 18 | Adepta Sororitas | from the start | nobody | 4, 6 | 4, 0 | 5, 4 |
| Orks, Adepta Sororitas | 2 The Ash Choirs | day 20 | Adepta Sororitas | day 13 | nobody | 6, 9 | 6, 0 | 4, 5 |
| Orks, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 18 | Adepta Sororitas | day 14 | nobody | 9, 12 | 7, 0 | 5, 5 |
| Orks, Adepta Sororitas | 4 The Cinder Forges | day 17 | Orks | day 4 | nobody | 12, 14 | 7, 0 | 6, 8 |
| Orks, Adepta Sororitas | 5 The Sleeping Ancient | day 18 | Adepta Sororitas | day 8 | nobody | 14, 16 | 8, 0 | 2, 4 |
| Orks, Adepta Sororitas | 6 The Black Hour | day 33 | Adepta Sororitas | from the start | Adepta Sororitas, day 17 | 15, 20 | 12, 0 | 4, 8 |
| Orks, Adepta Sororitas | 7 Crusade of Embers | day 24 | Adepta Sororitas | day 22 | none in this chapter | 16, 22 | 12, 0 | 7, 14 |
| Orks, Space Marines | 1 Landfall | day 17 | Space Marines | from the start | Space Marines, day 8 | 3, 6 | 3, 0 | 5, 4 |
| Orks, Space Marines | 2 The Ash Choirs | day 20 | Space Marines | day 9 | nobody | 7, 9 | 6, 0 | 8, 2 |
| Orks, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 16 | Space Marines | day 9 | nobody | 9, 12 | 8, 0 | 5, 5 |
| Orks, Space Marines | 4 The Cinder Forges | day 17 | Orks | day 8 | nobody | 11, 15 | 9, 0 | 7, 5 |
| Orks, Space Marines | 5 The Sleeping Ancient | day 20 | Space Marines | day 11 | nobody | 12, 18 | 11, 0 | 2, 2 |
| Orks, Space Marines | 6 The Black Hour | day 23 | Space Marines | from the start | nobody | 13, 19 | 11, 0 | 6, 7 |
| Orks, Space Marines | 7 Crusade of Embers | day 34 | Space Marines | day 33 | none in this chapter | 13, 21 | 11, 0 | 6, 20 |
| Orks, Chaos Space Marines | 1 Landfall | day 15 | Chaos Space Marines | from the start | nobody | 3, 4 | 1, 1 | 5, 4 |
| Orks, Chaos Space Marines | 2 The Ash Choirs | day 24 | Chaos Space Marines | day 15 | Chaos Space Marines, day 23 | 7, 9 | 1, 1 | 6, 4 |
| Orks, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 24 | Chaos Space Marines | day 11 | nobody | 9, 12 | 3, 1 | 5, 5 |
| Orks, Chaos Space Marines | 4 The Cinder Forges | day 15 | Chaos Space Marines | day 9 | nobody | 10, 15 | 5, 1 | 5, 8 |
| Orks, Chaos Space Marines | 5 The Sleeping Ancient | day 31 | Chaos Space Marines | day 10 | nobody | 11, 18 | 9, 1 | 2, 4 |
| Orks, Chaos Space Marines | 6 The Black Hour | day 16 | Orks | from the start | nobody | 13, 20 | 9, 1 | 8, 6 |
| Orks, Chaos Space Marines | 7 Crusade of Embers | day 15 | Chaos Space Marines | day 9 | none in this chapter | 15, 23 | 11, 1 | 9, 10 |
| Chaos Space Marines, Adepta Sororitas | 1 Landfall | day 39 | Adepta Sororitas | from the start | Adepta Sororitas, day 10 | 3, 4 | 0, 0 | 4, 4 |
| Chaos Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 25 | Chaos Space Marines | day 16 | nobody | 8 (Spawn), 8 | 1, 0 | 4, 6 |
| Chaos Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 18 | Adepta Sororitas | day 14 | nobody | 11 (Spawn), 12 | 4, 0 | 7, 3 |
| Chaos Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 21 | Adepta Sororitas | day 6 | nobody | 13 (Spawn), 15 | 4, 0 | 8, 6 |
| Chaos Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 15 | Adepta Sororitas | day 13 | nobody | 13 (Spawn), 17 | 6, 0 | 1, 5 |
| Chaos Space Marines, Adepta Sororitas | 6 The Black Hour | day 20 | Adepta Sororitas | from the start | Adepta Sororitas, day 17 | 14 (Spawn), 19 | 8, 0 | 6, 9 |
| Chaos Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 38 | Adepta Sororitas | day 36 | none in this chapter | 16 (Spawn), 21 | 8, 0 | 6, 20 |
| Chaos Space Marines, Space Marines | 1 Landfall | day 26 | Chaos Space Marines | from the start | Chaos Space Marines, day 15 | 6 (Spawn), 6 | 1, 4 | 7, 2 |
| Chaos Space Marines, Space Marines | 2 The Ash Choirs | day 19 | Chaos Space Marines | day 10 | nobody | 9 (Spawn), 9 | 1, 4 | 4, 6 |
| Chaos Space Marines, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 19 | Space Marines | day 9 | nobody | 11 (Spawn), 12 | 3, 4 | 5, 5 |
| Chaos Space Marines, Space Marines | 4 The Cinder Forges | day 16 | Space Marines | day 5 | nobody | 13 (Spawn), 15 | 4, 4 | 8, 6 |
| Chaos Space Marines, Space Marines | 5 The Sleeping Ancient | day 18 | Space Marines | day 11 | nobody | 13 (Spawn), 18 | 6, 4 | 2, 2 |
| Chaos Space Marines, Space Marines | 6 The Black Hour | day 24 | Space Marines | from the start | Space Marines, day 19 | 14 (Spawn), 20 | 8, 4 | 7, 6 |
| Chaos Space Marines, Space Marines | 7 Crusade of Embers | day 25 | Space Marines | day 24 | none in this chapter | 16 (Spawn), 22 | 8, 4 | 6, 20 |
| Chaos Space Marines, Orks | 1 Landfall | day 15 | Chaos Space Marines | from the start | nobody | 5 (Spawn), 3 | 2, 3 | 5, 4 |
| Chaos Space Marines, Orks | 2 The Ash Choirs | day 20 | Orks | day 17 | Chaos Space Marines, day 17 | 9 (Spawn), 6 | 2, 3 | 5, 5 |
| Chaos Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 26 | Orks | day 13 | nobody | 11 (Spawn), 12 | 4, 3 | 5, 5 |
| Chaos Space Marines, Orks | 4 The Cinder Forges | day 23 | Orks | day 5 | nobody | 13 (Spawn), 15 | 6, 4 | 7, 7 |
| Chaos Space Marines, Orks | 5 The Sleeping Ancient | day 38 | Orks | day 9 | nobody | 14 (Spawn), 17 | 6, 4 | 3, 3 |
| Chaos Space Marines, Orks | 6 The Black Hour | day 20 | Orks | from the start | Orks, day 17 | 15 (Spawn), 18 | 6, 4 | 6, 8 |
| Chaos Space Marines, Orks | 7 Crusade of Embers | day 44 | Orks | day 30 | none in this chapter | 16 (Spawn), 21 | 8, 4 | 6, 20 |

12 campaigns, 84 chapters: 84 ended by day 120. How many of the 12 campaigns ended each chapter: 1 Landfall 12, 2 The Ash Choirs 12, 3 The Sanctorum of Saint Ilsabet 12, 4 The Cinder Forges 12, 5 The Sleeping Ancient 12, 6 The Black Hour 12, 7 Crusade of Embers 12.

A way counts as never opened when guards that neither computer had beaten still stood across every way between the two strongholds on the last day. That was so in 0 of the 0 chapters that did not end and in 0 of the 84 that ended. By chapter, the campaigns in which it was so: 1 Landfall 0, 2 The Ash Choirs 0, 3 The Sanctorum of Saint Ilsabet 0, 4 The Cinder Forges 0, 5 The Sleeping Ancient 0, 6 The Black Hour 0, 7 Crusade of Embers 0.

Chapters won: Adepta Sororitas 27 of 42, Space Marines 32 of 42, Orks 11 of 42, Chaos Space Marines 14 of 42. Campaigns won, which is the last chapter won: Adepta Sororitas 4, Space Marines 6, Orks 1, Chaos Space Marines 1; 0 undecided.

The story objective was completed in 15 of the 72 chapters played that have one.

Slowest single turn: 445 ms. Whole report: 330 s.
