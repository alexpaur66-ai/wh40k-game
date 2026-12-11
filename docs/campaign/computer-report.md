
# The campaign played by the computer

Made by `tools/campaign/computer_report.gd`. Two computer players (normal against normal, seed 1) play the whole campaign, chapter after chapter with their heroes carried over, once for every two different factions in each order. The faction named first is the campaign's first player: it moves first in chapters 1, 3, 5 and 7. A chapter is stopped after day 120. One that nobody has won by then is given to the first player, so that the campaign can go on, and its row says "no" under Ended.

The game itself lets only one of the two players be the computer. Both are here because a person cannot be scripted: the report shows how the computer plays these maps, not how a game against it goes.

Way open tells when a hero could first walk from one stronghold to the other without fighting a guard: from the start, on the day the last guard across some way was beaten, or never, when guards still stood across every way as the chapter stopped. Hero levels, hero falls, sites and relics are given for the first player and then the second. Hero falls are counted from the start of the campaign. Sites are every place on the map that the player owns when the chapter stops. Relics are those the player's campaign hero wears when the chapter stops, which go with it into the next; in brackets, how many of the relics that the map's guards held were taken in the chapter, by either player.

| Players | Chapter | Ended | Winner | Way open | Story objective | Hero levels | Hero falls | Sites | Relics |
|---|---|---|---|---|---|---|---|---|---|
| Adepta Sororitas, Space Marines | 1 Landfall | day 20 | Adepta Sororitas | from the start | Adepta Sororitas, day 6 | 6, 3 | 0, 2 | 6, 3 | 3, 0 (4 of 4) |
| Adepta Sororitas, Space Marines | 2 The Ash Choirs | day 18 | Adepta Sororitas | day 8 | Adepta Sororitas, day 17 | 9, 6 | 0, 2 | 6, 4 | 4, 1 (3 of 4) |
| Adepta Sororitas, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 19 | Adepta Sororitas | day 9 | nobody | 12, 8 | 0, 2 | 3, 7 | 4, 1 (1 of 4) |
| Adepta Sororitas, Space Marines | 4 The Cinder Forges | day 16 | Adepta Sororitas | day 7 | nobody | 15, 12 | 0, 3 | 5, 9 | 4, 1 (2 of 4) |
| Adepta Sororitas, Space Marines | 5 The Sleeping Ancient | day 18 | Adepta Sororitas | day 9 | nobody | 17, 14 | 0, 4 | 3, 3 | 4, 1 (2 of 4) |
| Adepta Sororitas, Space Marines | 6 The Black Hour | day 18 | Adepta Sororitas | from the start | nobody | 18, 16 | 0, 5 | 9, 6 | 4, 1 (2 of 6) |
| Adepta Sororitas, Space Marines | 7 Crusade of Embers | day 24 | Adepta Sororitas | day 22 | none in this chapter | 20, 17 | 0, 5 | 14, 7 | 4, 2 (3 of 6) |
| Adepta Sororitas, Orks | 1 Landfall | day 15 | Adepta Sororitas | from the start | Adepta Sororitas, day 14 | 6, 2 | 0, 1 | 7, 2 | 2, 0 (2 of 4) |
| Adepta Sororitas, Orks | 2 The Ash Choirs | day 22 | Adepta Sororitas | day 16 | nobody | 9, 6 | 0, 2 | 5, 5 | 3, 0 (2 of 4) |
| Adepta Sororitas, Orks | 3 The Sanctorum of Saint Ilsabet | day 15 | Adepta Sororitas | day 14 | nobody | 12, 8 | 0, 3 | 5, 5 | 3, 0 (1 of 4) |
| Adepta Sororitas, Orks | 4 The Cinder Forges | day 19 | Orks | day 10 | nobody | 15, 10 | 0, 3 | 8, 6 | 5, 0 (2 of 4) |
| Adepta Sororitas, Orks | 5 The Sleeping Ancient | day 17 | Adepta Sororitas | day 12 | nobody | 17, 11 | 0, 5 | 2, 2 | 5, 0 (0 of 4) |
| Adepta Sororitas, Orks | 6 The Black Hour | day 15 | Adepta Sororitas | from the start | nobody | 19, 12 | 0, 6 | 6, 6 | 5, 0 (0 of 6) |
| Adepta Sororitas, Orks | 7 Crusade of Embers | day 31 | Adepta Sororitas | day 30 | none in this chapter | 22, 13 | 0, 7 | 21, 6 | 5, 0 (2 of 6) |
| Adepta Sororitas, Chaos Space Marines | 1 Landfall | day 15 | Adepta Sororitas | from the start | Adepta Sororitas, day 8 | 6, 2 | 0, 2 | 8, 1 | 2, 0 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 2 The Ash Choirs | day 15 | Chaos Space Marines | day 11 | nobody | 9, 7 | 0, 2 | 5, 5 | 2, 1 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 20 | Chaos Space Marines | day 11 | nobody | 12, 10 | 0, 2 | 4, 6 | 3, 1 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 4 The Cinder Forges | day 18 | Adepta Sororitas | day 7 | nobody | 14, 13 | 0, 2 | 7, 7 | 3, 3 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 5 The Sleeping Ancient | day 16 | Chaos Space Marines | day 9 | nobody | 14, 16 | 1, 2 | 3, 3 | 2, 4 (1 of 4) |
| Adepta Sororitas, Chaos Space Marines | 6 The Black Hour | day 20 | Adepta Sororitas | from the start | nobody | 16, 18 (Spawn) | 1, 2 | 6, 7 | 3, 0 (3 of 6) |
| Adepta Sororitas, Chaos Space Marines | 7 Crusade of Embers | day 24 | Adepta Sororitas | day 22 | none in this chapter | 18, 19 (Spawn) | 1, 2 | 6, 11 | 3, 0 (3 of 6) |
| Space Marines, Adepta Sororitas | 1 Landfall | day 27 | Space Marines | from the start | Adepta Sororitas, day 13 | 6, 4 | 1, 1 | 4, 5 | 4, 0 (4 of 4) |
| Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 15 | Space Marines | day 9 | Space Marines, day 14 | 9, 6 | 1, 1 | 5, 5 | 4, 1 (2 of 4) |
| Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 18 | Space Marines | day 8 | nobody | 12, 7 | 1, 2 | 3, 7 | 4, 0 (0 of 4) |
| Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 16 | Space Marines | day 3 | nobody | 14, 11 | 1, 2 | 7, 7 | 4, 1 (2 of 4) |
| Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 17 | Adepta Sororitas | day 8 | nobody | 15, 15 | 4, 2 | 1, 4 | 1, 2 (0 of 4) |
| Space Marines, Adepta Sororitas | 6 The Black Hour | day 17 | Space Marines | from the start | nobody | 16, 17 | 4, 2 | 9, 3 | 2, 2 (1 of 6) |
| Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 30 | Adepta Sororitas | day 22 | none in this chapter | 18, 20 | 5, 2 | 14, 7 | 3, 3 (4 of 6) |
| Space Marines, Orks | 1 Landfall | day 34 | Space Marines | from the start | Orks, day 31 | 6, 4 | 0, 0 | 5, 4 | 3, 1 (4 of 4) |
| Space Marines, Orks | 2 The Ash Choirs | day 16 | Orks | day 10 | nobody | 9, 7 | 0, 0 | 5, 5 | 4, 1 (1 of 4) |
| Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 18 | Space Marines | day 9 | nobody | 11, 9 | 0, 0 | 6, 4 | 4, 1 (0 of 4) |
| Space Marines, Orks | 4 The Cinder Forges | day 20 | Orks | day 9 | nobody | 14, 11 | 0, 0 | 10, 4 | 5, 2 (2 of 4) |
| Space Marines, Orks | 5 The Sleeping Ancient | day 23 | Space Marines | day 9 | nobody | 16, 13 | 0, 1 | 4, 2 | 5, 1 (0 of 4) |
| Space Marines, Orks | 6 The Black Hour | day 20 | Orks | from the start | nobody | 17, 14 | 0, 1 | 6, 7 | 5, 1 (1 of 6) |
| Space Marines, Orks | 7 Crusade of Embers | day 43 | Space Marines | day 36 | none in this chapter | 21, 17 | 0, 3 | 19, 8 | 5, 1 (3 of 6) |
| Space Marines, Chaos Space Marines | 1 Landfall | day 22 | Space Marines | from the start | nobody | 4, 3 | 1, 1 | 3, 6 | 1, 0 (4 of 4) |
| Space Marines, Chaos Space Marines | 2 The Ash Choirs | day 19 | Space Marines | day 9 | Chaos Space Marines, day 16 | 8, 9 | 1, 1 | 7, 3 | 2, 2 (3 of 4) |
| Space Marines, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 26 | Space Marines | day 10 | nobody | 11, 12 | 2, 1 | 8, 3 | 1, 3 (2 of 4) |
| Space Marines, Chaos Space Marines | 4 The Cinder Forges | day 15 | Chaos Space Marines | day 3 | nobody | 12, 15 | 3, 1 | 7, 6 | 0, 3 (2 of 4) |
| Space Marines, Chaos Space Marines | 5 The Sleeping Ancient | day 21 | Chaos Space Marines | day 3 | nobody | 14, 18 | 4, 1 | 3, 3 | 0, 3 (1 of 4) |
| Space Marines, Chaos Space Marines | 6 The Black Hour | day 17 | Chaos Space Marines | from the start | Chaos Space Marines, day 17 | 14, 20 | 7, 1 | 2, 7 | 0, 4 (1 of 6) |
| Space Marines, Chaos Space Marines | 7 Crusade of Embers | day 15 | Chaos Space Marines | day 9 | none in this chapter | 15, 22 | 7, 1 | 8, 11 | 0, 4 (1 of 6) |
| Orks, Adepta Sororitas | 1 Landfall | day 21 | Adepta Sororitas | from the start | Adepta Sororitas, day 13 | 4, 6 | 1, 0 | 2, 6 | 1, 1 (3 of 4) |
| Orks, Adepta Sororitas | 2 The Ash Choirs | day 16 | Adepta Sororitas | day 14 | Adepta Sororitas, day 14 | 6, 9 | 1, 0 | 3, 5 | 1, 3 (2 of 4) |
| Orks, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 17 | Adepta Sororitas | day 15 | Adepta Sororitas, day 16 | 8, 12 | 1, 0 | 5, 6 | 1, 3 (2 of 4) |
| Orks, Adepta Sororitas | 4 The Cinder Forges | day 16 | Orks | day 10 | nobody | 10, 15 | 1, 0 | 7, 8 | 1, 4 (2 of 4) |
| Orks, Adepta Sororitas | 5 The Sleeping Ancient | day 15 | Adepta Sororitas | day 9 | nobody | 12, 17 | 1, 0 | 2, 2 | 1, 5 (2 of 4) |
| Orks, Adepta Sororitas | 6 The Black Hour | day 18 | Adepta Sororitas | from the start | Orks, day 17 | 13, 19 | 2, 0 | 8, 6 | 0, 5 (1 of 6) |
| Orks, Adepta Sororitas | 7 Crusade of Embers | day 31 | Adepta Sororitas | day 28 | none in this chapter | 14, 22 | 2, 0 | 6, 21 | 0, 5 (2 of 6) |
| Orks, Space Marines | 1 Landfall | day 19 | Space Marines | from the start | Orks, day 12 | 3, 6 | 1, 0 | 5, 3 | 0, 1 (2 of 4) |
| Orks, Space Marines | 2 The Ash Choirs | day 16 | Space Marines | day 9 | Space Marines, day 15 | 6, 9 | 1, 0 | 3, 6 | 0, 2 (1 of 4) |
| Orks, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 16 | Space Marines | day 10 | nobody | 8, 12 | 3, 0 | 3, 7 | 0, 3 (2 of 4) |
| Orks, Space Marines | 4 The Cinder Forges | day 18 | Space Marines | day 13 | nobody | 9, 15 | 4, 0 | 7, 7 | 0, 4 (2 of 4) |
| Orks, Space Marines | 5 The Sleeping Ancient | day 19 | Space Marines | day 10 | nobody | 10, 17 | 4, 0 | 2, 2 | 0, 4 (1 of 4) |
| Orks, Space Marines | 6 The Black Hour | day 15 | Space Marines | from the start | nobody | 11, 19 | 6, 0 | 3, 8 | 0, 5 (1 of 6) |
| Orks, Space Marines | 7 Crusade of Embers | day 25 | Space Marines | day 24 | none in this chapter | 12, 21 | 7, 0 | 6, 20 | 0, 5 (1 of 6) |
| Orks, Chaos Space Marines | 1 Landfall | day 18 | Chaos Space Marines | from the start | Chaos Space Marines, day 9 | 3, 6 (Spawn) | 2, 0 | 5, 4 | 0, 0 (2 of 4) |
| Orks, Chaos Space Marines | 2 The Ash Choirs | day 24 | Orks | day 16 | Chaos Space Marines, day 19 | 6, 9 (Spawn) | 2, 0 | 3, 7 | 0, 0 (2 of 4) |
| Orks, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 21 | Orks | day 13 | nobody | 11, 12 (Spawn) | 2, 1 | 5, 5 | 1, 0 (2 of 4) |
| Orks, Chaos Space Marines | 4 The Cinder Forges | day 22 | Orks | day 9 | nobody | 13, 14 (Spawn) | 4, 2 | 6, 8 | 1, 0 (0 of 4) |
| Orks, Chaos Space Marines | 5 The Sleeping Ancient | day 15 | Orks | day 12 | nobody | 14, 15 (Spawn) | 4, 2 | 2, 2 | 1, 0 (0 of 4) |
| Orks, Chaos Space Marines | 6 The Black Hour | day 27 | Orks | from the start | nobody | 15, 16 (Spawn) | 4, 2 | 7, 7 | 2, 0 (1 of 6) |
| Orks, Chaos Space Marines | 7 Crusade of Embers | day 35 | Orks | day 31 | none in this chapter | 20, 17 (Spawn) | 4, 3 | 21, 6 | 4, 0 (3 of 6) |
| Chaos Space Marines, Adepta Sororitas | 1 Landfall | day 15 | Adepta Sororitas | from the start | nobody | 3, 3 | 1, 0 | 4, 5 | 1, 1 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 20 | Chaos Space Marines | day 16 | Chaos Space Marines, day 18 | 9, 8 | 1, 0 | 5, 5 | 2, 2 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 15 | Chaos Space Marines | day 10 | nobody | 12, 10 | 1, 0 | 7, 3 | 3, 2 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 23 | Chaos Space Marines | day 8 | nobody | 15, 13 | 1, 1 | 8, 6 | 3, 3 (3 of 4) |
| Chaos Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 16 | Chaos Space Marines | day 4 | nobody | 18, 14 | 1, 3 | 3, 2 | 3, 1 (3 of 4) |
| Chaos Space Marines, Adepta Sororitas | 6 The Black Hour | day 15 | Chaos Space Marines | from the start | nobody | 20, 15 | 1, 3 | 8, 6 | 4, 1 (2 of 6) |
| Chaos Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 17 | Chaos Space Marines | day 13 | none in this chapter | 22, 15 | 1, 5 | 14, 6 | 4, 0 (2 of 6) |
| Chaos Space Marines, Space Marines | 1 Landfall | day 20 | Space Marines | from the start | Chaos Space Marines, day 15 | 4, 3 | 2, 2 | 4, 5 | 1, 1 (2 of 4) |
| Chaos Space Marines, Space Marines | 2 The Ash Choirs | day 17 | Space Marines | day 12 | Space Marines, day 15 | 7 (Spawn), 9 | 3, 2 | 4, 6 | 0, 3 (2 of 4) |
| Chaos Space Marines, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 18 | Space Marines | day 9 | nobody | 9 (Spawn), 12 | 4, 2 | 4, 6 | 0, 3 (1 of 4) |
| Chaos Space Marines, Space Marines | 4 The Cinder Forges | day 21 | Space Marines | day 15 | nobody | 10 (Spawn), 15 | 5, 2 | 5, 9 | 0, 3 (1 of 4) |
| Chaos Space Marines, Space Marines | 5 The Sleeping Ancient | day 18 | Chaos Space Marines | day 8 | nobody | 12 (Spawn), 17 | 5, 2 | 2, 4 | 0, 3 (0 of 4) |
| Chaos Space Marines, Space Marines | 6 The Black Hour | day 21 | Space Marines | from the start | Space Marines, day 17 | 13 (Spawn), 18 | 5, 2 | 6, 9 | 0, 4 (1 of 6) |
| Chaos Space Marines, Space Marines | 7 Crusade of Embers | day 32 | Space Marines | day 31 | none in this chapter | 15 (Spawn), 21 | 6, 2 | 6, 18 | 0, 5 (4 of 6) |
| Chaos Space Marines, Orks | 1 Landfall | day 27 | Chaos Space Marines | from the start | Orks, day 19 | 5, 4 | 2, 1 | 3, 6 | 0, 0 (2 of 4) |
| Chaos Space Marines, Orks | 2 The Ash Choirs | day 16 | Chaos Space Marines | day 14 | nobody | 9, 6 | 2, 2 | 5, 5 | 1, 0 (1 of 4) |
| Chaos Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 17 | Chaos Space Marines | day 7 | nobody | 12, 8 | 2, 3 | 3, 7 | 2, 0 (1 of 4) |
| Chaos Space Marines, Orks | 4 The Cinder Forges | day 15 | Orks | day 11 | nobody | 14, 10 | 2, 3 | 9, 5 | 3, 0 (1 of 4) |
| Chaos Space Marines, Orks | 5 The Sleeping Ancient | day 20 | Chaos Space Marines | day 15 | nobody | 16, 11 | 2, 4 | 5, 1 | 3, 0 (1 of 4) |
| Chaos Space Marines, Orks | 6 The Black Hour | day 28 | Orks | from the start | nobody | 17, 13 | 2, 4 | 4, 9 | 3, 0 (0 of 6) |
| Chaos Space Marines, Orks | 7 Crusade of Embers | day 74 | Orks | day 72 | none in this chapter | 21 (Spawn), 15 | 2, 4 | 20, 7 | 0, 2 (4 of 6) |

12 campaigns, 84 chapters: 84 ended by day 120. How many of the 12 campaigns ended each chapter: 1 Landfall 12, 2 The Ash Choirs 12, 3 The Sanctorum of Saint Ilsabet 12, 4 The Cinder Forges 12, 5 The Sleeping Ancient 12, 6 The Black Hour 12, 7 Crusade of Embers 12.

A way counts as never opened when guards that neither computer had beaten still stood across every way between the two strongholds on the last day. That was so in 0 of the 0 chapters that did not end and in 0 of the 84 that ended. By chapter, the campaigns in which it was so: 1 Landfall 0, 2 The Ash Choirs 0, 3 The Sanctorum of Saint Ilsabet 0, 4 The Cinder Forges 0, 5 The Sleeping Ancient 0, 6 The Black Hour 0, 7 Crusade of Embers 0.

Chapters won: Adepta Sororitas 26 of 42, Space Marines 25 of 42, Orks 14 of 42, Chaos Space Marines 19 of 42. Campaigns won, which is the last chapter won: Adepta Sororitas 5, Space Marines 3, Orks 2, Chaos Space Marines 2; 0 undecided.

The story objective was completed in 22 of the 72 chapters played that have one.

Relics: the guards of these maps held 384, and the computers took 150 of them. By chapter: 1 Landfall 33 of 48, 2 The Ash Choirs 23 of 48, 3 The Sanctorum of Saint Ilsabet 16 of 48, 4 The Cinder Forges 21 of 48, 5 The Sleeping Ancient 11 of 48, 6 The Black Hour 14 of 72, 7 Crusade of Embers 32 of 72. The computer gives a relic no worth of its own: it fights such a guard when the guard's other loot is worth the fight.

Slowest single turn: 670 ms. Whole report: 349 s.
