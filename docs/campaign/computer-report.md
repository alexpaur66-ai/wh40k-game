
# The campaign played by the computer

Made by `tools/campaign/computer_report.gd`. Two computer players (normal against normal, seed 1) play the whole campaign, chapter after chapter with their heroes carried over, once for every two different factions in each order. The faction named first is the campaign's first player: it moves first in chapters 1, 3, 5 and 7. A chapter is stopped after day 120. One that nobody has won by then is given to the first player, so that the campaign can go on, and its row says "no" under Ended.

The game itself lets only one of the two players be the computer. Both are here because a person cannot be scripted: the report shows how the computer plays these maps, not how a game against it goes.

Way open tells when a hero could first walk from one stronghold to the other without fighting a guard: from the start, on the day the last guard across some way was beaten, or never, when guards still stood across every way as the chapter stopped. Hero levels, hero falls, sites and relics are given for the first player and then the second. Hero falls are counted from the start of the campaign. Sites are every place on the map that the player owns when the chapter stops. Relics are those the player's campaign hero wears when the chapter stops, which go with it into the next; in brackets, how many of the relics that the map's guards held were taken in the chapter, by either player.

| Players | Chapter | Ended | Winner | Way open | Story objective | Hero levels | Hero falls | Sites | Relics |
|---|---|---|---|---|---|---|---|---|---|
| Adepta Sororitas, Space Marines | 1 Landfall | day 15 | Adepta Sororitas | from the start | nobody | 6, 3 | 0, 4 | 6, 3 | 2, 0 (2 of 4) |
| Adepta Sororitas, Space Marines | 2 The Ash Choirs | day 15 | Adepta Sororitas | day 12 | Adepta Sororitas, day 12 | 9, 6 | 0, 4 | 5, 5 | 3, 1 (2 of 4) |
| Adepta Sororitas, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 15 | Adepta Sororitas | day 12 | nobody | 12, 8 | 0, 5 | 5, 5 | 4, 1 (2 of 4) |
| Adepta Sororitas, Space Marines | 4 The Cinder Forges | day 16 | Adepta Sororitas | day 7 | nobody | 15, 11 | 0, 6 | 8, 4 | 4, 0 (1 of 4) |
| Adepta Sororitas, Space Marines | 5 The Sleeping Ancient | day 22 | Adepta Sororitas | day 8 | nobody | 17, 14 | 0, 6 | 2, 4 | 4, 1 (2 of 4) |
| Adepta Sororitas, Space Marines | 6 The Black Hour | day 15 | Adepta Sororitas | from the start | nobody | 19, 15 | 0, 7 | 8, 4 | 4, 0 (2 of 6) |
| Adepta Sororitas, Space Marines | 7 Crusade of Embers | day 50 | Adepta Sororitas | day 29 | none in this chapter | 22, 17 | 0, 7 | 21, 6 | 4, 1 (3 of 6) |
| Adepta Sororitas, Orks | 1 Landfall | day 17 | Adepta Sororitas | from the start | Adepta Sororitas, day 13 | 6, 3 | 0, 4 | 5, 4 | 2, 0 (2 of 4) |
| Adepta Sororitas, Orks | 2 The Ash Choirs | day 18 | Adepta Sororitas | day 10 | Adepta Sororitas, day 16 | 9, 6 | 0, 6 | 6, 4 | 3, 0 (1 of 4) |
| Adepta Sororitas, Orks | 3 The Sanctorum of Saint Ilsabet | day 15 | Adepta Sororitas | day 8 | nobody | 12, 7 | 0, 8 | 5, 5 | 3, 0 (1 of 4) |
| Adepta Sororitas, Orks | 4 The Cinder Forges | day 18 | Adepta Sororitas | day 9 | nobody | 15, 9 | 0, 8 | 7, 7 | 4, 0 (2 of 4) |
| Adepta Sororitas, Orks | 5 The Sleeping Ancient | day 20 | Adepta Sororitas | day 7 | nobody | 18, 11 | 0, 9 | 4, 2 | 4, 0 (1 of 4) |
| Adepta Sororitas, Orks | 6 The Black Hour | day 20 | Orks | from the start | Adepta Sororitas, day 19 | 19, 13 | 0, 9 | 8, 6 | 4, 1 (3 of 6) |
| Adepta Sororitas, Orks | 7 Crusade of Embers | day 24 | Orks | day 16 | none in this chapter | 21, 15 | 0, 10 | 14, 6 | 4, 1 (3 of 6) |
| Adepta Sororitas, Chaos Space Marines | 1 Landfall | day 15 | Adepta Sororitas | from the start | Adepta Sororitas, day 13 | 6, 3 | 0, 3 | 4, 5 | 2, 0 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 2 The Ash Choirs | day 38 | Adepta Sororitas | day 10 | Adepta Sororitas, day 12 | 9, 8 | 0, 6 | 7, 3 | 3, 1 (4 of 4) |
| Adepta Sororitas, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 19 | Adepta Sororitas | day 8 | nobody | 12, 11 | 0, 9 | 5, 6 | 4, 0 (4 of 4) |
| Adepta Sororitas, Chaos Space Marines | 4 The Cinder Forges | day 15 | Adepta Sororitas | day 4 | nobody | 15, 13 | 0, 9 | 7, 7 | 4, 0 (1 of 4) |
| Adepta Sororitas, Chaos Space Marines | 5 The Sleeping Ancient | day 43 | Adepta Sororitas | day 4 | nobody | 18, 15 | 1, 9 | 4, 2 | 4, 2 (4 of 4) |
| Adepta Sororitas, Chaos Space Marines | 6 The Black Hour | day 20 | Chaos Space Marines | from the start | Chaos Space Marines, day 17 | 19, 17 | 1, 9 | 5, 9 | 4, 3 (3 of 6) |
| Adepta Sororitas, Chaos Space Marines | 7 Crusade of Embers | day 32 | Chaos Space Marines | day 22 | none in this chapter | 22, 19 | 1, 10 | 21, 6 | 4, 3 (3 of 6) |
| Space Marines, Adepta Sororitas | 1 Landfall | day 21 | Adepta Sororitas | from the start | Adepta Sororitas, day 9 | 6, 4 | 0, 1 | 4, 5 | 3, 0 (4 of 4) |
| Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 18 | Space Marines | day 11 | Space Marines, day 11 | 9, 8 | 0, 1 | 5, 5 | 3, 1 (2 of 4) |
| Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 16 | Adepta Sororitas | day 9 | nobody | 11, 10 | 0, 1 | 6, 4 | 3, 2 (1 of 4) |
| Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 19 | Adepta Sororitas | day 3 | nobody | 14, 12 | 0, 1 | 5, 9 | 3, 3 (2 of 4) |
| Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 24 | Space Marines | day 9 | nobody | 15, 14 | 0, 1 | 2, 4 | 3, 3 (1 of 4) |
| Space Marines, Adepta Sororitas | 6 The Black Hour | day 38 | Adepta Sororitas | from the start | Adepta Sororitas, day 19 | 16, 20 | 5, 1 | 3, 12 | 0, 4 (4 of 6) |
| Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 39 | Space Marines | day 22 | none in this chapter | 18, 21 | 5, 1 | 6, 19 | 1, 4 (3 of 6) |
| Space Marines, Orks | 1 Landfall | day 18 | Space Marines | from the start | Orks, day 17 | 6, 4 | 1, 4 | 1, 8 | 3, 0 (3 of 4) |
| Space Marines, Orks | 2 The Ash Choirs | day 35 | Space Marines | day 11 | Space Marines, day 11 | 9, 7 | 1, 9 | 3, 7 | 4, 0 (2 of 4) |
| Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 21 | Orks | day 9 | nobody | 12, 9 | 1, 11 | 4, 7 | 4, 0 (2 of 4) |
| Space Marines, Orks | 4 The Cinder Forges | day 17 | Orks | day 8 | nobody | 14, 11 | 1, 11 | 5, 9 | 4, 0 (1 of 4) |
| Space Marines, Orks | 5 The Sleeping Ancient | day 21 | Space Marines | day 9 | nobody | 18, 13 | 1, 15 | 3, 1 | 4, 0 (0 of 4) |
| Space Marines, Orks | 6 The Black Hour | day 22 | Space Marines | from the start | nobody | 20, 14 | 1, 18 | 7, 6 | 4, 0 (2 of 6) |
| Space Marines, Orks | 7 Crusade of Embers | day 23 | Space Marines | day 22 | none in this chapter | 21, 14 | 1, 18 | 15, 6 | 4, 0 (1 of 6) |
| Space Marines, Chaos Space Marines | 1 Landfall | day 33 | Space Marines | from the start | Space Marines, day 8 | 6, 4 | 1, 2 | 6, 3 | 2, 0 (4 of 4) |
| Space Marines, Chaos Space Marines | 2 The Ash Choirs | day 17 | Space Marines | day 8 | Space Marines, day 13 | 9, 6 (Spawn) | 1, 4 | 5, 5 | 4, 0 (3 of 4) |
| Space Marines, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 16 | Space Marines | day 8 | nobody | 12, 8 (Spawn) | 1, 5 | 7, 3 | 4, 0 (2 of 4) |
| Space Marines, Chaos Space Marines | 4 The Cinder Forges | day 19 | Space Marines | day 9 | nobody | 15, 10 (Spawn) | 1, 7 | 3, 11 | 4, 0 (2 of 4) |
| Space Marines, Chaos Space Marines | 5 The Sleeping Ancient | day 15 | Space Marines | day 9 | nobody | 18, 11 (Spawn) | 1, 10 | 3, 1 | 4, 0 (0 of 4) |
| Space Marines, Chaos Space Marines | 6 The Black Hour | day 17 | Space Marines | from the start | Space Marines, day 17 | 20, 12 (Spawn) | 1, 12 | 11, 4 | 5, 0 (1 of 6) |
| Space Marines, Chaos Space Marines | 7 Crusade of Embers | day 21 | Space Marines | day 20 | none in this chapter | 21, 13 (Spawn) | 1, 12 | 9, 6 | 5, 0 (2 of 6) |
| Orks, Adepta Sororitas | 1 Landfall | day 27 | Orks | from the start | nobody | 5, 6 | 2, 0 | 5, 4 | 0, 2 (3 of 4) |
| Orks, Adepta Sororitas | 2 The Ash Choirs | day 16 | Adepta Sororitas | day 9 | Adepta Sororitas, day 10 | 7, 9 | 4, 0 | 4, 6 | 0, 3 (1 of 4) |
| Orks, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 28 | Adepta Sororitas | day 14 | Adepta Sororitas, day 16 | 9, 12 | 6, 0 | 4, 7 | 0, 4 (3 of 4) |
| Orks, Adepta Sororitas | 4 The Cinder Forges | day 18 | Orks | day 12 | nobody | 10, 15 | 6, 0 | 2, 10 | 0, 5 (2 of 4) |
| Orks, Adepta Sororitas | 5 The Sleeping Ancient | day 15 | Orks | day 11 | nobody | 12, 17 | 6, 0 | 2, 2 | 0, 5 (1 of 4) |
| Orks, Adepta Sororitas | 6 The Black Hour | day 16 | Orks | from the start | nobody | 14, 18 | 6, 0 | 7, 3 | 0, 5 (1 of 6) |
| Orks, Adepta Sororitas | 7 Crusade of Embers | day 20 | Orks | day 18 | none in this chapter | 16, 20 | 6, 0 | 6, 8 | 2, 5 (4 of 6) |
| Orks, Space Marines | 1 Landfall | day 20 | Space Marines | from the start | Space Marines, day 8 | 2, 6 | 4, 0 | 3, 5 | 0, 1 (2 of 4) |
| Orks, Space Marines | 2 The Ash Choirs | day 23 | Space Marines | day 10 | nobody | 6, 9 | 6, 0 | 7, 3 | 0, 2 (1 of 4) |
| Orks, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 26 | Space Marines | day 10 | nobody | 10, 12 | 7, 0 | 7, 3 | 0, 2 (1 of 4) |
| Orks, Space Marines | 4 The Cinder Forges | day 17 | Space Marines | day 6 | nobody | 11, 15 | 7, 0 | 9, 6 | 0, 4 (2 of 4) |
| Orks, Space Marines | 5 The Sleeping Ancient | day 18 | Space Marines | day 7 | nobody | 13, 18 | 8, 0 | 3, 3 | 0, 4 (1 of 4) |
| Orks, Space Marines | 6 The Black Hour | day 19 | Space Marines | from the start | nobody | 14, 19 | 8, 0 | 6, 7 | 1, 5 (3 of 6) |
| Orks, Space Marines | 7 Crusade of Embers | day 20 | Orks | day 18 | none in this chapter | 16, 20 | 8, 0 | 6, 8 | 2, 5 (3 of 6) |
| Orks, Chaos Space Marines | 1 Landfall | day 39 | Orks | from the start | nobody | 5, 6 | 0, 0 | 5, 4 | 2, 2 (4 of 4) |
| Orks, Chaos Space Marines | 2 The Ash Choirs | day 24 | Orks | day 8 | Orks, day 17 | 9, 9 (Spawn) | 0, 4 | 3, 7 | 4, 0 (1 of 4) |
| Orks, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 27 | Orks | day 10 | Chaos Space Marines, day 22 | 12, 11 (Spawn) | 0, 7 | 5, 6 | 5, 0 (3 of 4) |
| Orks, Chaos Space Marines | 4 The Cinder Forges | day 17 | Orks | day 8 | nobody | 15, 12 (Spawn) | 0, 9 | 9, 5 | 5, 0 (2 of 4) |
| Orks, Chaos Space Marines | 5 The Sleeping Ancient | day 46 | Orks | day 8 | nobody | 17, 14 (Spawn) | 0, 10 | 2, 2 | 5, 0 (0 of 4) |
| Orks, Chaos Space Marines | 6 The Black Hour | day 24 | Orks | from the start | nobody | 19, 14 (Spawn) | 0, 10 | 7, 7 | 5, 0 (2 of 6) |
| Orks, Chaos Space Marines | 7 Crusade of Embers | day 34 | Orks | day 25 | none in this chapter | 22, 15 (Spawn) | 0, 10 | 19, 8 | 5, 0 (3 of 6) |
| Chaos Space Marines, Adepta Sororitas | 1 Landfall | day 23 | Adepta Sororitas | from the start | Adepta Sororitas, day 11 | 4, 6 | 3, 0 | 3, 6 | 0, 2 (4 of 4) |
| Chaos Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 25 | Adepta Sororitas | day 8 | nobody | 7, 9 | 4, 0 | 5, 5 | 0, 3 (1 of 4) |
| Chaos Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 17 | Adepta Sororitas | day 9 | nobody | 11, 12 | 4, 1 | 4, 6 | 1, 2 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 18 | Chaos Space Marines | day 5 | nobody | 14, 15 | 4, 1 | 5, 9 | 1, 4 (2 of 4) |
| Chaos Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 16 | Adepta Sororitas | day 3 | nobody | 16, 17 | 5, 2 | 2, 4 | 2, 4 (3 of 4) |
| Chaos Space Marines, Adepta Sororitas | 6 The Black Hour | day 45 | Adepta Sororitas | from the start | Adepta Sororitas, day 45 | 19, 19 | 5, 5 | 6, 8 | 4, 3 (3 of 6) |
| Chaos Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 15 | Chaos Space Marines | day 11 | none in this chapter | 22, 20 | 5, 5 | 14, 10 | 4, 3 (3 of 6) |
| Chaos Space Marines, Space Marines | 1 Landfall | day 17 | Space Marines | from the start | Space Marines, day 10 | 3, 6 | 3, 0 | 3, 6 | 0, 1 (2 of 4) |
| Chaos Space Marines, Space Marines | 2 The Ash Choirs | day 16 | Chaos Space Marines | day 9 | Space Marines, day 13 | 7, 9 | 3, 0 | 5, 5 | 1, 1 (1 of 4) |
| Chaos Space Marines, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 15 | Space Marines | day 9 | nobody | 10, 12 | 3, 0 | 4, 6 | 2, 1 (1 of 4) |
| Chaos Space Marines, Space Marines | 4 The Cinder Forges | day 16 | Chaos Space Marines | day 8 | nobody | 12, 14 | 3, 0 | 2, 9 | 2, 2 (1 of 4) |
| Chaos Space Marines, Space Marines | 5 The Sleeping Ancient | day 23 | Space Marines | day 6 | nobody | 15, 16 | 4, 1 | 4, 2 | 3, 2 (2 of 4) |
| Chaos Space Marines, Space Marines | 6 The Black Hour | day 22 | Chaos Space Marines | from the start | Chaos Space Marines, day 17 | 18 (Spawn), 18 | 4, 2 | 5, 10 | 0, 2 (2 of 6) |
| Chaos Space Marines, Space Marines | 7 Crusade of Embers | day 27 | Space Marines | day 25 | none in this chapter | 19 (Spawn), 21 | 6, 2 | 6, 19 | 0, 3 (3 of 6) |
| Chaos Space Marines, Orks | 1 Landfall | day 19 | Chaos Space Marines | from the start | Orks, day 11 | 6, 5 | 1, 4 | 2, 7 | 1, 0 (2 of 4) |
| Chaos Space Marines, Orks | 2 The Ash Choirs | day 34 | Chaos Space Marines | day 14 | Chaos Space Marines, day 14 | 9 (Spawn), 8 | 2, 6 | 5, 5 | 0, 0 (2 of 4) |
| Chaos Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 39 | Orks | day 12 | nobody | 12 (Spawn), 12 | 4, 7 | 1, 9 | 0, 1 (2 of 4) |
| Chaos Space Marines, Orks | 4 The Cinder Forges | day 17 | Orks | day 9 | nobody | 13 (Spawn), 15 | 6, 7 | 7, 7 | 0, 2 (1 of 4) |
| Chaos Space Marines, Orks | 5 The Sleeping Ancient | day 20 | Orks | day 10 | nobody | 14 (Spawn), 18 | 9, 7 | 2, 2 | 0, 2 (0 of 4) |
| Chaos Space Marines, Orks | 6 The Black Hour | day 16 | Orks | from the start | nobody | 14 (Spawn), 20 | 12, 7 | 5, 10 | 0, 3 (1 of 6) |
| Chaos Space Marines, Orks | 7 Crusade of Embers | day 34 | Orks | day 19 | none in this chapter | 15 (Spawn), 22 | 13, 7 | 5, 22 | 0, 4 (2 of 6) |

12 campaigns, 84 chapters: 84 ended by day 120. How many of the 12 campaigns ended each chapter: 1 Landfall 12, 2 The Ash Choirs 12, 3 The Sanctorum of Saint Ilsabet 12, 4 The Cinder Forges 12, 5 The Sleeping Ancient 12, 6 The Black Hour 12, 7 Crusade of Embers 12.

A way counts as never opened when guards that neither computer had beaten still stood across every way between the two strongholds on the last day. That was so in 0 of the 0 chapters that did not end and in 0 of the 84 that ended. By chapter, the campaigns in which it was so: 1 Landfall 0, 2 The Ash Choirs 0, 3 The Sanctorum of Saint Ilsabet 0, 4 The Cinder Forges 0, 5 The Sleeping Ancient 0, 6 The Black Hour 0, 7 Crusade of Embers 0.

Chapters won: Adepta Sororitas 28 of 42, Space Marines 25 of 42, Orks 22 of 42, Chaos Space Marines 9 of 42. Campaigns won, which is the last chapter won: Adepta Sororitas 1, Space Marines 4, Orks 5, Chaos Space Marines 2; 0 undecided.

The story objective was completed in 27 of the 72 chapters played that have one.

Relics: the guards of these maps held 384, and the computers took 173 of them. By chapter: 1 Landfall 34 of 48, 2 The Ash Choirs 21 of 48, 3 The Sanctorum of Saint Ilsabet 24 of 48, 4 The Cinder Forges 19 of 48, 5 The Sleeping Ancient 15 of 48, 6 The Black Hour 27 of 72, 7 Crusade of Embers 33 of 72. The computer gives a relic no worth of its own: it fights such a guard when the guard's other loot is worth the fight.

Slowest single turn: 322 ms. Whole report: 298 s.
