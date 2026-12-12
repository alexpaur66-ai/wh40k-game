# The campaign played by the computer

Made by `tools/campaign/computer_report.gd`. Two computer players (normal against normal, seed 1) play the whole campaign, chapter after chapter with their heroes carried over, once for every two different factions in each order. The faction named first is the campaign's first player: it moves first in chapters 1, 3, 5 and 7. A chapter is stopped after day 120. One that nobody has won by then is given to the first player, so that the campaign can go on, and its row says "no" under Ended.

The game itself lets only one of the two players be the computer. Both are here because a person cannot be scripted: the report shows how the computer plays these maps, not how a game against it goes.

Way open tells when a hero could first walk from one stronghold to the other without fighting a guard: from the start, on the day the last guard across some way was beaten, or never, when guards still stood across every way as the chapter stopped. Hero levels, hero falls, sites and relics are given for the first player and then the second. Hero falls are counted from the start of the campaign. Sites are every place on the map that the player owns when the chapter stops. Relics are those the player's campaign hero wears when the chapter stops, which go with it into the next; in brackets, how many of the relics that the map's guards held were taken in the chapter, by either player.

| Players | Chapter | Ended | Winner | Way open | Story objective | Hero levels | Hero falls | Sites | Relics |
|---|---|---|---|---|---|---|---|---|---|
| Adepta Sororitas, Space Marines | 1 Landfall | day 15 | Adepta Sororitas | from the start | Adepta Sororitas, day 6 | 5, 3 | 0, 3 | 4, 5 | 2, 0 (2 of 4) |
| Adepta Sororitas, Space Marines | 2 The Ash Choirs | day 19 | Adepta Sororitas | day 13 | Adepta Sororitas, day 18 | 9, 7 | 1, 4 | 4, 6 | 3, 1 (3 of 4) |
| Adepta Sororitas, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 15 | Adepta Sororitas | day 9 | nobody | 12, 9 | 1, 6 | 7, 3 | 4, 0 (1 of 4) |
| Adepta Sororitas, Space Marines | 4 The Cinder Forges | day 24 | Adepta Sororitas | day 5 | nobody | 15, 13 | 1, 9 | 8, 6 | 4, 0 (3 of 4) |
| Adepta Sororitas, Space Marines | 5 The Sleeping Ancient | day 17 | Adepta Sororitas | day 9 | nobody | 17, 15 | 1, 10 | 1, 3 | 4, 0 (2 of 4) |
| Adepta Sororitas, Space Marines | 6 The Black Hour | day 21 | Adepta Sororitas | from the start | Space Marines, day 19 | 19, 17 | 1, 10 | 10, 3 | 4, 1 (3 of 6) |
| Adepta Sororitas, Space Marines | 7 Crusade of Embers | day 25 | Adepta Sororitas | day 22 | none in this chapter | 20, 18 | 1, 10 | 7, 7 | 4, 3 (4 of 6) |
| Adepta Sororitas, Orks | 1 Landfall | day 16 | Adepta Sororitas | from the start | Adepta Sororitas, day 10 | 6, 2 | 0, 2 | 7, 2 | 3, 0 (3 of 4) |
| Adepta Sororitas, Orks | 2 The Ash Choirs | day 20 | Adepta Sororitas | day 10 | Adepta Sororitas, day 18 | 9, 5 | 0, 3 | 5, 5 | 4, 0 (2 of 4) |
| Adepta Sororitas, Orks | 3 The Sanctorum of Saint Ilsabet | day 15 | Adepta Sororitas | day 13 | nobody | 12, 6 | 0, 4 | 6, 4 | 4, 0 (1 of 4) |
| Adepta Sororitas, Orks | 4 The Cinder Forges | day 15 | Adepta Sororitas | day 14 | nobody | 15, 7 | 0, 5 | 8, 2 | 4, 0 (0 of 4) |
| Adepta Sororitas, Orks | 5 The Sleeping Ancient | day 20 | Adepta Sororitas | day 19 | nobody | 17, 8 | 0, 6 | 3, 1 | 4, 0 (0 of 4) |
| Adepta Sororitas, Orks | 6 The Black Hour | day 23 | Adepta Sororitas | from the start | nobody | 18, 9 | 0, 7 | 7, 5 | 4, 0 (1 of 6) |
| Adepta Sororitas, Orks | 7 Crusade of Embers | day 40 | Adepta Sororitas | day 39 | none in this chapter | 21, 10 | 0, 8 | 21, 6 | 4, 0 (2 of 6) |
| Adepta Sororitas, Chaos Space Marines | 1 Landfall | day 15 | Adepta Sororitas | from the start | Adepta Sororitas, day 13 | 5, 2 | 0, 1 | 7, 2 | 2, 0 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 2 The Ash Choirs | day 22 | Adepta Sororitas | day 14 | Adepta Sororitas, day 15 | 9, 5 | 0, 1 | 4, 6 | 3, 0 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 15 | Adepta Sororitas | day 9 | nobody | 12, 8 | 0, 2 | 7, 3 | 3, 0 (1 of 4) |
| Adepta Sororitas, Chaos Space Marines | 4 The Cinder Forges | day 21 | Adepta Sororitas | day 7 | nobody | 14, 11 | 0, 2 | 6, 6 | 3, 1 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 5 The Sleeping Ancient | day 18 | Adepta Sororitas | day 9 | nobody | 16, 14 | 0, 3 | 2, 4 | 3, 1 (1 of 4) |
| Adepta Sororitas, Chaos Space Marines | 6 The Black Hour | day 16 | Adepta Sororitas | from the start | nobody | 18, 15 | 0, 3 | 7, 6 | 3, 3 (3 of 6) |
| Adepta Sororitas, Chaos Space Marines | 7 Crusade of Embers | day 26 | Adepta Sororitas | day 22 | none in this chapter | 20, 17 (Spawn) | 0, 4 | 7, 6 | 3, 0 (4 of 6) |
| Space Marines, Adepta Sororitas | 1 Landfall | day 26 | Space Marines | from the start | Adepta Sororitas, day 13 | 6, 4 | 1, 1 | 4, 5 | 3, 0 (3 of 4) |
| Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 16 | Space Marines | day 9 | nobody | 9, 6 | 1, 2 | 6, 4 | 3, 0 (2 of 4) |
| Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 19 | Space Marines | day 9 | nobody | 12, 8 | 1, 3 | 5, 5 | 4, 0 (2 of 4) |
| Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 19 | Space Marines | day 3 | nobody | 15, 10 | 1, 3 | 6, 8 | 4, 0 (2 of 4) |
| Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 15 | Space Marines | day 11 | nobody | 17, 11 | 1, 4 | 3, 1 | 4, 0 (0 of 4) |
| Space Marines, Adepta Sororitas | 6 The Black Hour | day 20 | Space Marines | from the start | nobody | 18, 12 | 1, 4 | 5, 5 | 4, 0 (1 of 6) |
| Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 38 | Space Marines | day 32 | none in this chapter | 21, 14 | 1, 5 | 19, 7 | 5, 1 (4 of 6) |
| Space Marines, Orks | 1 Landfall | day 18 | Space Marines | from the start | Space Marines, day 13 | 6, 2 | 0, 3 | 6, 3 | 3, 0 (4 of 4) |
| Space Marines, Orks | 2 The Ash Choirs | day 20 | Space Marines | day 11 | Space Marines, day 17 | 9, 5 | 0, 5 | 6, 4 | 4, 0 (2 of 4) |
| Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 15 | Space Marines | day 8 | nobody | 12, 7 | 0, 6 | 6, 4 | 4, 0 (1 of 4) |
| Space Marines, Orks | 4 The Cinder Forges | day 16 | Orks | day 10 | nobody | 15, 9 | 0, 6 | 9, 4 | 4, 0 (2 of 4) |
| Space Marines, Orks | 5 The Sleeping Ancient | day 15 | Space Marines | day 13 | nobody | 17, 10 | 0, 7 | 5, 1 | 4, 0 (1 of 4) |
| Space Marines, Orks | 6 The Black Hour | day 21 | Orks | from the start | Orks, day 21 | 20, 11 | 0, 9 | 2, 9 | 5, 0 (2 of 6) |
| Space Marines, Orks | 7 Crusade of Embers | day 27 | Space Marines | day 23 | none in this chapter | 21, 15 | 0, 10 | 6, 8 | 5, 1 (4 of 6) |
| Space Marines, Chaos Space Marines | 1 Landfall | day 17 | Space Marines | from the start | Space Marines, day 8 | 6, 4 | 0, 2 | 6, 3 | 3, 0 (4 of 4) |
| Space Marines, Chaos Space Marines | 2 The Ash Choirs | day 18 | Space Marines | day 8 | Space Marines, day 14 | 9, 6 (Spawn) | 0, 3 | 7, 3 | 5, 0 (3 of 4) |
| Space Marines, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 15 | Space Marines | day 8 | nobody | 12, 8 (Spawn) | 0, 5 | 7, 3 | 5, 0 (1 of 4) |
| Space Marines, Chaos Space Marines | 4 The Cinder Forges | day 15 | Space Marines | day 5 | nobody | 15, 9 (Spawn) | 0, 6 | 7, 6 | 5, 0 (2 of 4) |
| Space Marines, Chaos Space Marines | 5 The Sleeping Ancient | day 16 | Space Marines | day 9 | nobody | 18, 10 (Spawn) | 0, 8 | 3, 1 | 5, 0 (1 of 4) |
| Space Marines, Chaos Space Marines | 6 The Black Hour | day 19 | Space Marines | from the start | nobody | 20, 11 (Spawn) | 0, 8 | 9, 4 | 5, 0 (2 of 6) |
| Space Marines, Chaos Space Marines | 7 Crusade of Embers | day 24 | Space Marines | day 23 | none in this chapter | 22, 13 (Spawn) | 0, 9 | 20, 6 | 5, 0 (2 of 6) |
| Orks, Adepta Sororitas | 1 Landfall | day 19 | Adepta Sororitas | from the start | Adepta Sororitas, day 13 | 3, 4 | 2, 2 | 2, 7 | 0, 0 (2 of 4) |
| Orks, Adepta Sororitas | 2 The Ash Choirs | day 24 | Adepta Sororitas | day 16 | Adepta Sororitas, day 19 | 6, 9 | 4, 2 | 3, 7 | 0, 1 (1 of 4) |
| Orks, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 29 | Adepta Sororitas | day 24 | nobody | 10, 12 | 5, 2 | 5, 5 | 1, 3 (4 of 4) |
| Orks, Adepta Sororitas | 4 The Cinder Forges | day 17 | Adepta Sororitas | day 7 | nobody | 11, 14 | 5, 2 | 4, 9 | 1, 3 (1 of 4) |
| Orks, Adepta Sororitas | 5 The Sleeping Ancient | day 23 | Adepta Sororitas | day 22 | nobody | 12, 16 | 6, 2 | 1, 2 | 0, 3 (1 of 4) |
| Orks, Adepta Sororitas | 6 The Black Hour | day 24 | Adepta Sororitas | from the start | nobody | 13, 18 | 6, 2 | 5, 9 | 0, 3 (1 of 6) |
| Orks, Adepta Sororitas | 7 Crusade of Embers | day 33 | Adepta Sororitas | day 32 | none in this chapter | 14, 20 | 7, 2 | 6, 9 | 0, 3 (3 of 6) |
| Orks, Space Marines | 1 Landfall | day 21 | Orks | from the start | Orks, day 19 | 4, 6 | 0, 0 | 6, 3 | 1, 3 (4 of 4) |
| Orks, Space Marines | 2 The Ash Choirs | day 16 | Space Marines | day 14 | nobody | 5, 9 | 1, 0 | 2, 6 | 0, 4 (1 of 4) |
| Orks, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 22 | Space Marines | day 12 | nobody | 6, 12 | 1, 0 | 6, 4 | 0, 4 (1 of 4) |
| Orks, Space Marines | 4 The Cinder Forges | day 17 | Orks | day 15 | nobody | 9, 15 | 1, 0 | 3, 10 | 0, 5 (1 of 4) |
| Orks, Space Marines | 5 The Sleeping Ancient | day 15 | Orks | day 11 | nobody | 10, 16 | 1, 0 | 2, 2 | 0, 5 (0 of 4) |
| Orks, Space Marines | 6 The Black Hour | day 26 | Space Marines | from the start | nobody | 11, 18 | 2, 0 | 6, 7 | 0, 5 (1 of 6) |
| Orks, Space Marines | 7 Crusade of Embers | day 32 | Space Marines | day 29 | none in this chapter | 13, 20 | 3, 0 | 6, 16 | 0, 5 (2 of 6) |
| Orks, Chaos Space Marines | 1 Landfall | day 15 | Chaos Space Marines | from the start | nobody | 3, 5 (Spawn) | 0, 0 | 4, 5 | 1, 0 (2 of 4) |
| Orks, Chaos Space Marines | 2 The Ash Choirs | day 20 | Orks | day 16 | nobody | 6, 9 (Spawn) | 0, 0 | 4, 6 | 1, 0 (1 of 4) |
| Orks, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 18 | Orks | day 16 | nobody | 12, 11 (Spawn) | 0, 1 | 5, 5 | 2, 0 (3 of 4) |
| Orks, Chaos Space Marines | 4 The Cinder Forges | day 15 | Orks | day 9 | nobody | 15, 13 (Spawn) | 0, 1 | 9, 5 | 4, 0 (2 of 4) |
| Orks, Chaos Space Marines | 5 The Sleeping Ancient | day 15 | Orks | day 11 | nobody | 17, 13 (Spawn) | 0, 2 | 3, 1 | 4, 0 (0 of 4) |
| Orks, Chaos Space Marines | 6 The Black Hour | day 21 | Orks | from the start | Orks, day 21 | 18, 14 (Spawn) | 0, 2 | 6, 8 | 4, 0 (0 of 6) |
| Orks, Chaos Space Marines | 7 Crusade of Embers | day 24 | Orks | day 20 | none in this chapter | 21, 15 (Spawn) | 0, 2 | 19, 5 | 4, 0 (2 of 6) |
| Chaos Space Marines, Adepta Sororitas | 1 Landfall | day 15 | Adepta Sororitas | from the start | nobody | 4, 3 | 0, 0 | 6, 3 | 2, 0 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 21 | Chaos Space Marines | day 16 | Chaos Space Marines, day 16 | 9, 6 | 0, 0 | 7, 3 | 3, 1 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 17 | Adepta Sororitas | day 10 | Chaos Space Marines, day 13 | 12, 9 | 0, 0 | 3, 8 | 3, 2 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 16 | Chaos Space Marines | day 9 | nobody | 15, 10 | 0, 1 | 6, 8 | 4, 1 (1 of 4) |
| Chaos Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 18 | Chaos Space Marines | day 8 | nobody | 17, 12 | 0, 3 | 4, 1 | 4, 0 (0 of 4) |
| Chaos Space Marines, Adepta Sororitas | 6 The Black Hour | day 18 | Chaos Space Marines | from the start | nobody | 19, 13 | 0, 4 | 8, 3 | 4, 0 (0 of 6) |
| Chaos Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 16 | Chaos Space Marines | day 15 | none in this chapter | 22, 14 | 0, 5 | 19, 6 | 4, 0 (2 of 6) |
| Chaos Space Marines, Space Marines | 1 Landfall | day 16 | Chaos Space Marines | from the start | Chaos Space Marines, day 12 | 6, 4 | 0, 1 | 7, 2 | 1, 0 (2 of 4) |
| Chaos Space Marines, Space Marines | 2 The Ash Choirs | day 20 | Chaos Space Marines | day 10 | Chaos Space Marines, day 18 | 9, 7 | 0, 2 | 6, 4 | 2, 0 (1 of 4) |
| Chaos Space Marines, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 17 | Chaos Space Marines | day 11 | nobody | 12 (Spawn), 10 | 0, 3 | 5, 5 | 0, 0 (1 of 4) |
| Chaos Space Marines, Space Marines | 4 The Cinder Forges | day 20 | Space Marines | day 8 | nobody | 13 (Spawn), 14 | 1, 3 | 5, 7 | 0, 1 (1 of 4) |
| Chaos Space Marines, Space Marines | 5 The Sleeping Ancient | day 18 | Space Marines | day 8 | nobody | 15 (Spawn), 17 | 2, 3 | 2, 2 | 0, 3 (2 of 4) |
| Chaos Space Marines, Space Marines | 6 The Black Hour | day 18 | Space Marines | from the start | nobody | 15 (Spawn), 19 | 2, 3 | 5, 7 | 0, 4 (2 of 6) |
| Chaos Space Marines, Space Marines | 7 Crusade of Embers | day 38 | Space Marines | day 37 | none in this chapter | 17 (Spawn), 22 | 3, 3 | 6, 21 | 0, 4 (4 of 6) |
| Chaos Space Marines, Orks | 1 Landfall | day 17 | Chaos Space Marines | from the start | nobody | 6 (Spawn), 3 | 0, 0 | 6, 3 | 0, 0 (2 of 4) |
| Chaos Space Marines, Orks | 2 The Ash Choirs | day 25 | Chaos Space Marines | day 14 | nobody | 9 (Spawn), 6 | 0, 2 | 6, 4 | 0, 0 (1 of 4) |
| Chaos Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 29 | Orks | day 25 | nobody | 12 (Spawn), 10 | 1, 2 | 5, 5 | 0, 1 (3 of 4) |
| Chaos Space Marines, Orks | 4 The Cinder Forges | day 16 | Orks | day 8 | nobody | 13 (Spawn), 13 | 2, 2 | 5, 8 | 0, 2 (1 of 4) |
| Chaos Space Marines, Orks | 5 The Sleeping Ancient | day 21 | Orks | day 19 | nobody | 15 (Spawn), 14 | 3, 2 | 3, 1 | 0, 2 (0 of 4) |
| Chaos Space Marines, Orks | 6 The Black Hour | day 26 | Orks | from the start | nobody | 16 (Spawn), 15 | 3, 2 | 5, 8 | 0, 2 (0 of 6) |
| Chaos Space Marines, Orks | 7 Crusade of Embers | day 33 | Orks | day 29 | none in this chapter | 17 (Spawn), 17 | 4, 2 | 11, 6 | 0, 3 (3 of 6) |

12 campaigns, 84 chapters: 84 ended by day 120. How many of the 12 campaigns ended each chapter: 1 Landfall 12, 2 The Ash Choirs 12, 3 The Sanctorum of Saint Ilsabet 12, 4 The Cinder Forges 12, 5 The Sleeping Ancient 12, 6 The Black Hour 12, 7 Crusade of Embers 12.

A way counts as never opened when guards that neither computer had beaten still stood across every way between the two strongholds on the last day. That was so in 0 of the 0 chapters that did not end and in 0 of the 84 that ended. By chapter, the campaigns in which it was so: 1 Landfall 0, 2 The Ash Choirs 0, 3 The Sanctorum of Saint Ilsabet 0, 4 The Cinder Forges 0, 5 The Sleeping Ancient 0, 6 The Black Hour 0, 7 Crusade of Embers 0.

Chapters won: Adepta Sororitas 30 of 42, Space Marines 27 of 42, Orks 16 of 42, Chaos Space Marines 11 of 42. Campaigns won, which is the last chapter won: Adepta Sororitas 4, Space Marines 5, Orks 2, Chaos Space Marines 1; 0 undecided.

The story objective was completed in 21 of the 72 chapters played that have one.

Relics: the guards of these maps held 384, and the computers took 152 of them. By chapter: 1 Landfall 32 of 48, 2 The Ash Choirs 21 of 48, 3 The Sanctorum of Saint Ilsabet 21 of 48, 4 The Cinder Forges 18 of 48, 5 The Sleeping Ancient 8 of 48, 6 The Black Hour 16 of 72, 7 Crusade of Embers 36 of 72. The computer gives a relic no worth of its own: it fights such a guard when the guard's other loot is worth the fight.

Slowest single turn: 1428 ms. Whole report: 455 s.
