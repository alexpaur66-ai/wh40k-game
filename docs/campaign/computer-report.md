
# The campaign played by the computer

Made by `tools/campaign/computer_report.gd`. Two computer players (normal against normal, seed 1) play the whole campaign, chapter after chapter with their heroes carried over, once for every two different factions in each order. The faction named first is the campaign's first player: it moves first in chapters 1, 3, 5 and 7. A chapter is stopped after day 120. One that nobody has won by then is given to the first player, so that the campaign can go on, and its row says "no" under Ended.

The game itself lets only one of the two players be the computer. Both are here because a person cannot be scripted: the report shows how the computer plays these maps, not how a game against it goes.

Way open tells when a hero could first walk from one stronghold to the other without fighting a guard: from the start, on the day the last guard across some way was beaten, or never, when guards still stood across every way as the chapter stopped. Hero levels, hero falls, sites and relics are given for the first player and then the second. Hero falls are counted from the start of the campaign. Sites are every place on the map that the player owns when the chapter stops. Relics are those the player's campaign hero wears when the chapter stops, which go with it into the next; in brackets, how many of the relics that the map's guards held were taken in the chapter, by either player.

| Players | Chapter | Ended | Winner | Way open | Story objective | Hero levels | Hero falls | Sites | Relics |
|---|---|---|---|---|---|---|---|---|---|
| Adepta Sororitas, Space Marines | 1 Landfall | day 21 | Space Marines | from the start | nobody | 4, 4 | 0, 1 | 4, 4 | 2, 0 (2 of 4) |
| Adepta Sororitas, Space Marines | 2 The Ash Choirs | day 24 | Space Marines | day 8 | Adepta Sororitas, day 17 | 9, 9 | 0, 3 | 6, 4 | 3, 0 (1 of 4) |
| Adepta Sororitas, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 22 | Space Marines | day 8 | nobody | 12, 12 | 0, 4 | 4, 6 | 3, 0 (0 of 4) |
| Adepta Sororitas, Space Marines | 4 The Cinder Forges | day 16 | Space Marines | day 8 | nobody | 15, 14 | 0, 6 | 8, 4 | 3, 0 (2 of 4) |
| Adepta Sororitas, Space Marines | 5 The Sleeping Ancient | day 17 | Space Marines | day 8 | nobody | 16, 16 | 0, 7 | 3, 2 | 3, 0 (0 of 4) |
| Adepta Sororitas, Space Marines | 6 The Black Hour | day 16 | Space Marines | from the start | nobody | 17, 18 | 0, 7 | 6, 8 | 4, 1 (2 of 6) |
| Adepta Sororitas, Space Marines | 7 Crusade of Embers | day 29 | Space Marines | day 18 | none in this chapter | 18, 19 | 0, 7 | 6, 20 | 4, 2 (2 of 6) |
| Adepta Sororitas, Orks | 1 Landfall | day 28 | Orks | from the start | nobody | 4, 6 | 1, 0 | 5, 4 | 0, 3 (4 of 4) |
| Adepta Sororitas, Orks | 2 The Ash Choirs | day 33 | Orks | day 10 | Orks, day 13 | 9, 9 | 1, 3 | 4, 6 | 2, 2 (4 of 4) |
| Adepta Sororitas, Orks | 3 The Sanctorum of Saint Ilsabet | day 20 | Adepta Sororitas | day 6 | nobody | 12, 12 | 1, 6 | 5, 5 | 2, 0 (1 of 4) |
| Adepta Sororitas, Orks | 4 The Cinder Forges | day 15 | Adepta Sororitas | day 8 | nobody | 15, 15 | 1, 7 | 6, 8 | 2, 1 (2 of 4) |
| Adepta Sororitas, Orks | 5 The Sleeping Ancient | day 17 | Adepta Sororitas | day 9 | nobody | 18, 16 | 1, 10 | 2, 3 | 2, 0 (2 of 4) |
| Adepta Sororitas, Orks | 6 The Black Hour | day 20 | Adepta Sororitas | from the start | Orks, day 17 | 20, 17 | 1, 13 | 6, 8 | 2, 0 (1 of 6) |
| Adepta Sororitas, Orks | 7 Crusade of Embers | day 35 | Adepta Sororitas | day 22 | none in this chapter | 22, 21 | 1, 16 | 8, 18 | 2, 0 (4 of 6) |
| Adepta Sororitas, Chaos Space Marines | 1 Landfall | day 17 | Adepta Sororitas | from the start | Adepta Sororitas, day 13 | 6, 3 | 0, 4 | 7, 1 | 3, 0 (3 of 4) |
| Adepta Sororitas, Chaos Space Marines | 2 The Ash Choirs | day 15 | Chaos Space Marines | day 10 | nobody | 9, 7 | 0, 4 | 5, 5 | 3, 1 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 22 | Adepta Sororitas | day 9 | Chaos Space Marines, day 19 | 12, 9 | 0, 8 | 5, 6 | 3, 0 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 4 The Cinder Forges | day 18 | Chaos Space Marines | day 3 | nobody | 14, 13 | 0, 8 | 9, 6 | 3, 1 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 5 The Sleeping Ancient | day 19 | Chaos Space Marines | day 4 | nobody | 18, 15 | 0, 11 | 2, 2 | 3, 0 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 6 The Black Hour | day 18 | Adepta Sororitas | from the start | Adepta Sororitas, day 17 | 19, 16 (Spawn) | 0, 12 | 11, 3 | 3, 0 (3 of 6) |
| Adepta Sororitas, Chaos Space Marines | 7 Crusade of Embers | day 27 | Adepta Sororitas | day 22 | none in this chapter | 21, 18 (Spawn) | 0, 12 | 10, 8 | 3, 0 (4 of 6) |
| Space Marines, Adepta Sororitas | 1 Landfall | day 15 | Space Marines | from the start | Adepta Sororitas, day 9 | 6, 3 | 0, 2 | 4, 5 | 2, 0 (2 of 4) |
| Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 18 | Space Marines | day 11 | nobody | 9, 6 | 0, 4 | 7, 3 | 3, 0 (1 of 4) |
| Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 18 | Space Marines | day 8 | nobody | 12, 7 | 0, 6 | 8, 2 | 3, 0 (1 of 4) |
| Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 25 | Adepta Sororitas | day 5 | nobody | 15, 11 | 0, 7 | 8, 5 | 4, 0 (2 of 4) |
| Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 19 | Adepta Sororitas | day 9 | nobody | 16, 13 | 0, 7 | 3, 1 | 4, 1 (1 of 4) |
| Space Marines, Adepta Sororitas | 6 The Black Hour | day 19 | Space Marines | from the start | Adepta Sororitas, day 17 | 17, 16 | 0, 7 | 8, 7 | 4, 2 (2 of 6) |
| Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 62 | Adepta Sororitas | day 22 | none in this chapter | 19, 21 | 3, 7 | 7, 20 | 2, 4 (3 of 6) |
| Space Marines, Orks | 1 Landfall | day 33 | Orks | from the start | nobody | 6, 6 | 2, 4 | 4, 5 | 1, 1 (4 of 4) |
| Space Marines, Orks | 2 The Ash Choirs | day 17 | Space Marines | day 10 | nobody | 9, 9 | 2, 6 | 5, 5 | 3, 0 (2 of 4) |
| Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 17 | Space Marines | day 9 | nobody | 12, 10 | 2, 8 | 5, 5 | 4, 0 (2 of 4) |
| Space Marines, Orks | 4 The Cinder Forges | day 21 | Space Marines | day 9 | nobody | 15, 11 | 2, 10 | 9, 6 | 4, 0 (1 of 4) |
| Space Marines, Orks | 5 The Sleeping Ancient | day 19 | Space Marines | day 9 | nobody | 18, 12 | 2, 11 | 4, 2 | 4, 0 (0 of 4) |
| Space Marines, Orks | 6 The Black Hour | day 17 | Space Marines | from the start | nobody | 19, 13 | 2, 11 | 8, 6 | 4, 0 (1 of 6) |
| Space Marines, Orks | 7 Crusade of Embers | day 30 | Space Marines | day 29 | none in this chapter | 21, 14 | 2, 11 | 16, 6 | 5, 0 (2 of 6) |
| Space Marines, Chaos Space Marines | 1 Landfall | day 19 | Space Marines | from the start | Space Marines, day 8 | 6, 3 | 1, 3 | 7, 2 | 3, 0 (3 of 4) |
| Space Marines, Chaos Space Marines | 2 The Ash Choirs | day 16 | Chaos Space Marines | day 10 | nobody | 9, 7 (Spawn) | 1, 3 | 6, 4 | 4, 0 (2 of 4) |
| Space Marines, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 21 | Space Marines | day 9 | nobody | 12, 9 (Spawn) | 1, 4 | 5, 5 | 4, 0 (0 of 4) |
| Space Marines, Chaos Space Marines | 4 The Cinder Forges | day 15 | Space Marines | day 9 | nobody | 15, 11 (Spawn) | 1, 6 | 6, 9 | 4, 0 (2 of 4) |
| Space Marines, Chaos Space Marines | 5 The Sleeping Ancient | day 17 | Space Marines | day 9 | nobody | 18, 12 (Spawn) | 1, 7 | 2, 2 | 4, 0 (1 of 4) |
| Space Marines, Chaos Space Marines | 6 The Black Hour | day 21 | Space Marines | from the start | nobody | 19, 12 (Spawn) | 1, 7 | 7, 7 | 4, 0 (2 of 6) |
| Space Marines, Chaos Space Marines | 7 Crusade of Embers | day 26 | Space Marines | day 24 | none in this chapter | 21, 15 (Spawn) | 1, 9 | 15, 6 | 4, 0 (3 of 6) |
| Orks, Adepta Sororitas | 1 Landfall | day 15 | Adepta Sororitas | from the start | Adepta Sororitas, day 14 | 3, 6 | 2, 0 | 2, 6 | 0, 1 (2 of 4) |
| Orks, Adepta Sororitas | 2 The Ash Choirs | day 37 | Orks | day 17 | Adepta Sororitas, day 37 | 8, 9 | 2, 0 | 7, 3 | 0, 3 (2 of 4) |
| Orks, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 19 | Adepta Sororitas | day 12 | nobody | 10, 12 | 4, 0 | 3, 7 | 0, 4 (1 of 4) |
| Orks, Adepta Sororitas | 4 The Cinder Forges | day 18 | Orks | day 15 | nobody | 11, 15 | 4, 0 | 3, 12 | 0, 4 (2 of 4) |
| Orks, Adepta Sororitas | 5 The Sleeping Ancient | day 24 | Adepta Sororitas | day 8 | nobody | 13, 18 | 6, 0 | 3, 3 | 0, 5 (2 of 4) |
| Orks, Adepta Sororitas | 6 The Black Hour | day 25 | Adepta Sororitas | from the start | Adepta Sororitas, day 20 | 14, 21 | 8, 0 | 6, 9 | 0, 5 (1 of 6) |
| Orks, Adepta Sororitas | 7 Crusade of Embers | day 40 | Adepta Sororitas | day 23 | none in this chapter | 14, 22 | 8, 0 | 5, 21 | 0, 5 (2 of 6) |
| Orks, Space Marines | 1 Landfall | day 16 | Orks | from the start | Space Marines, day 8 | 3, 5 | 4, 0 | 4, 5 | 0, 1 (2 of 4) |
| Orks, Space Marines | 2 The Ash Choirs | day 20 | Space Marines | day 10 | Space Marines, day 19 | 5, 9 | 6, 0 | 2, 8 | 0, 2 (1 of 4) |
| Orks, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 19 | Space Marines | day 8 | nobody | 6, 12 | 10, 0 | 3, 7 | 0, 2 (0 of 4) |
| Orks, Space Marines | 4 The Cinder Forges | day 15 | Space Marines | day 13 | nobody | 8, 15 | 12, 0 | 2, 12 | 0, 4 (2 of 4) |
| Orks, Space Marines | 5 The Sleeping Ancient | day 17 | Space Marines | day 8 | nobody | 8, 18 | 16, 0 | 1, 3 | 0, 4 (1 of 4) |
| Orks, Space Marines | 6 The Black Hour | day 17 | Space Marines | from the start | nobody | 10, 20 | 16, 0 | 5, 9 | 0, 4 (2 of 6) |
| Orks, Space Marines | 7 Crusade of Embers | day 25 | Space Marines | day 24 | none in this chapter | 12, 21 | 16, 0 | 6, 20 | 1, 5 (2 of 6) |
| Orks, Chaos Space Marines | 1 Landfall | day 27 | Chaos Space Marines | from the start | Orks, day 14 | 4, 6 | 1, 0 | 5, 4 | 0, 2 (3 of 4) |
| Orks, Chaos Space Marines | 2 The Ash Choirs | day 17 | Orks | day 8 | nobody | 7, 9 (Spawn) | 1, 0 | 3, 7 | 0, 0 (1 of 4) |
| Orks, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 24 | Chaos Space Marines | day 12 | Orks, day 13 | 10, 11 (Spawn) | 1, 0 | 3, 8 | 1, 0 (1 of 4) |
| Orks, Chaos Space Marines | 4 The Cinder Forges | day 18 | Orks | day 9 | nobody | 14, 13 (Spawn) | 1, 2 | 9, 5 | 2, 0 (1 of 4) |
| Orks, Chaos Space Marines | 5 The Sleeping Ancient | day 15 | Orks | day 10 | nobody | 17, 13 (Spawn) | 1, 4 | 2, 2 | 2, 0 (0 of 4) |
| Orks, Chaos Space Marines | 6 The Black Hour | day 26 | Orks | from the start | Chaos Space Marines, day 19 | 19, 14 (Spawn) | 1, 7 | 4, 10 | 2, 0 (0 of 6) |
| Orks, Chaos Space Marines | 7 Crusade of Embers | day 25 | Orks | day 23 | none in this chapter | 22, 15 (Spawn) | 1, 9 | 21, 6 | 4, 0 (3 of 6) |
| Chaos Space Marines, Adepta Sororitas | 1 Landfall | day 19 | Adepta Sororitas | from the start | nobody | 5 (Spawn), 6 | 3, 0 | 5, 4 | 0, 1 (3 of 4) |
| Chaos Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 16 | Adepta Sororitas | day 8 | Adepta Sororitas, day 11 | 9 (Spawn), 9 | 5, 0 | 5, 5 | 0, 2 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 19 | Adepta Sororitas | day 9 | nobody | 11 (Spawn), 12 | 7, 0 | 2, 8 | 0, 2 (1 of 4) |
| Chaos Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 24 | Adepta Sororitas | day 14 | nobody | 12 (Spawn), 15 | 9, 0 | 6, 6 | 0, 2 (3 of 4) |
| Chaos Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 20 | Adepta Sororitas | day 19 | nobody | 12 (Spawn), 17 | 9, 0 | 1, 3 | 0, 3 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 6 The Black Hour | day 29 | Chaos Space Marines | from the start | Chaos Space Marines, day 21 | 14 (Spawn), 20 | 12, 0 | 10, 5 | 0, 4 (3 of 6) |
| Chaos Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 26 | Chaos Space Marines | day 21 | none in this chapter | 15 (Spawn), 23 | 13, 0 | 6, 21 | 0, 4 (2 of 6) |
| Chaos Space Marines, Space Marines | 1 Landfall | day 16 | Space Marines | from the start | Space Marines, day 13 | 3, 5 | 1, 0 | 1, 8 | 0, 1 (2 of 4) |
| Chaos Space Marines, Space Marines | 2 The Ash Choirs | day 16 | Space Marines | day 11 | nobody | 7, 9 | 2, 0 | 5, 5 | 0, 3 (2 of 4) |
| Chaos Space Marines, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 26 | Space Marines | day 8 | Chaos Space Marines, day 21 | 9, 12 | 5, 0 | 6, 5 | 0, 4 (1 of 4) |
| Chaos Space Marines, Space Marines | 4 The Cinder Forges | day 36 | Space Marines | day 8 | nobody | 11, 15 | 7, 0 | 8, 6 | 0, 4 (2 of 4) |
| Chaos Space Marines, Space Marines | 5 The Sleeping Ancient | day 15 | Chaos Space Marines | day 7 | nobody | 13, 17 | 7, 0 | 2, 2 | 1, 4 (2 of 4) |
| Chaos Space Marines, Space Marines | 6 The Black Hour | day 32 | Space Marines | from the start | nobody | 16 (Spawn), 19 | 7, 1 | 7, 5 | 0, 4 (2 of 6) |
| Chaos Space Marines, Space Marines | 7 Crusade of Embers | day 24 | Space Marines | day 23 | none in this chapter | 17 (Spawn), 20 | 7, 1 | 6, 18 | 0, 4 (3 of 6) |
| Chaos Space Marines, Orks | 1 Landfall | day 19 | Chaos Space Marines | from the start | nobody | 6, 3 | 0, 5 | 5, 4 | 3, 0 (3 of 4) |
| Chaos Space Marines, Orks | 2 The Ash Choirs | day 16 | Chaos Space Marines | day 14 | nobody | 9, 6 | 0, 7 | 4, 6 | 3, 0 (2 of 4) |
| Chaos Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 20 | Orks | day 10 | nobody | 12, 8 | 0, 8 | 5, 6 | 3, 0 (2 of 4) |
| Chaos Space Marines, Orks | 4 The Cinder Forges | day 16 | Chaos Space Marines | day 14 | nobody | 15, 9 | 0, 9 | 10, 2 | 4, 0 (2 of 4) |
| Chaos Space Marines, Orks | 5 The Sleeping Ancient | day 18 | Chaos Space Marines | day 9 | nobody | 18, 10 | 0, 10 | 3, 1 | 4, 0 (1 of 4) |
| Chaos Space Marines, Orks | 6 The Black Hour | day 19 | Chaos Space Marines | from the start | Chaos Space Marines, day 19 | 20 (Spawn), 11 | 0, 11 | 8, 6 | 0, 0 (2 of 6) |
| Chaos Space Marines, Orks | 7 Crusade of Embers | day 50 | Chaos Space Marines | day 36 | none in this chapter | 21 (Spawn), 14 | 0, 12 | 19, 6 | 0, 1 (4 of 6) |

12 campaigns, 84 chapters: 84 ended by day 120. How many of the 12 campaigns ended each chapter: 1 Landfall 12, 2 The Ash Choirs 12, 3 The Sanctorum of Saint Ilsabet 12, 4 The Cinder Forges 12, 5 The Sleeping Ancient 12, 6 The Black Hour 12, 7 Crusade of Embers 12.

A way counts as never opened when guards that neither computer had beaten still stood across every way between the two strongholds on the last day. That was so in 0 of the 0 chapters that did not end and in 0 of the 84 that ended. By chapter, the campaigns in which it was so: 1 Landfall 0, 2 The Ash Choirs 0, 3 The Sanctorum of Saint Ilsabet 0, 4 The Cinder Forges 0, 5 The Sleeping Ancient 0, 6 The Black Hour 0, 7 Crusade of Embers 0.

Chapters won: Adepta Sororitas 22 of 42, Space Marines 35 of 42, Orks 12 of 42, Chaos Space Marines 15 of 42. Campaigns won, which is the last chapter won: Adepta Sororitas 4, Space Marines 5, Orks 1, Chaos Space Marines 2; 0 undecided.

The story objective was completed in 22 of the 72 chapters played that have one.

Relics: the guards of these maps held 384, and the computers took 159 of them. By chapter: 1 Landfall 33 of 48, 2 The Ash Choirs 22 of 48, 3 The Sanctorum of Saint Ilsabet 12 of 48, 4 The Cinder Forges 23 of 48, 5 The Sleeping Ancient 14 of 48, 6 The Black Hour 21 of 72, 7 Crusade of Embers 34 of 72. The computer gives a relic no worth of its own: it fights such a guard when the guard's other loot is worth the fight.

Slowest single turn: 668 ms. Whole report: 412 s.
