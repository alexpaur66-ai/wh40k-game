
# The campaign played by the computer

Made by `tools/campaign/computer_report.gd`. Two computer players (normal against normal, seed 1) play the whole campaign, chapter after chapter with their heroes carried over, once for every two different factions in each order. The faction named first is the campaign's first player: it moves first in chapters 1, 3, 5 and 7. A chapter is stopped after day 120. One that nobody has won by then is given to the first player, so that the campaign can go on, and its row says "no" under Ended.

The game itself lets only one of the two players be the computer. Both are here because a person cannot be scripted: the report shows how the computer plays these maps, not how a game against it goes.

Way open tells when a hero could first walk from one stronghold to the other without fighting a guard: from the start, on the day the last guard across some way was beaten, or never, when guards still stood across every way as the chapter stopped. Hero levels, hero falls, sites and relics are given for the first player and then the second. Hero falls are counted from the start of the campaign. Sites are every place on the map that the player owns when the chapter stops. Relics are those the player's campaign hero wears when the chapter stops, which go with it into the next; in brackets, how many of the relics that the map's guards held were taken in the chapter, by either player.

| Players | Chapter | Ended | Winner | Way open | Story objective | Hero levels | Hero falls | Sites | Relics |
|---|---|---|---|---|---|---|---|---|---|
| Adepta Sororitas, Space Marines | 1 Landfall | day 15 | Adepta Sororitas | from the start | nobody | 6, 3 | 0, 4 | 6, 3 | 2, 0 (2 of 2) |
| Adepta Sororitas, Space Marines | 2 The Ash Choirs | day 19 | Space Marines | day 13 | Adepta Sororitas, day 17 | 9, 7 | 0, 5 | 4, 6 | 3, 0 (2 of 2) |
| Adepta Sororitas, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 19 | Space Marines | day 12 | nobody | 12, 11 | 0, 5 | 5, 5 | 3, 1 (2 of 2) |
| Adepta Sororitas, Space Marines | 4 The Cinder Forges | day 27 | Space Marines | day 6 | nobody | 14, 14 | 0, 6 | 9, 6 | 3, 2 (2 of 2) |
| Adepta Sororitas, Space Marines | 5 The Sleeping Ancient | day 15 | Space Marines | day 11 | nobody | 15, 17 | 0, 6 | 2, 2 | 3, 3 (1 of 2) |
| Adepta Sororitas, Space Marines | 6 The Black Hour | day 15 | Space Marines | from the start | nobody | 16, 18 | 0, 6 | 6, 9 | 3, 3 (1 of 4) |
| Adepta Sororitas, Space Marines | 7 Crusade of Embers | day 33 | Space Marines | day 29 | none in this chapter | 17, 21 | 1, 6 | 5, 21 | 3, 4 (4 of 4) |
| Adepta Sororitas, Orks | 1 Landfall | day 16 | Adepta Sororitas | from the start | nobody | 6, 2 | 0, 3 | 7, 2 | 2, 0 (2 of 2) |
| Adepta Sororitas, Orks | 2 The Ash Choirs | day 15 | Adepta Sororitas | day 12 | nobody | 9, 5 | 0, 5 | 6, 4 | 2, 0 (0 of 2) |
| Adepta Sororitas, Orks | 3 The Sanctorum of Saint Ilsabet | day 16 | Adepta Sororitas | day 13 | nobody | 12, 7 | 0, 6 | 6, 4 | 3, 0 (1 of 2) |
| Adepta Sororitas, Orks | 4 The Cinder Forges | day 15 | Adepta Sororitas | day 8 | nobody | 15, 9 | 0, 8 | 8, 7 | 3, 0 (2 of 2) |
| Adepta Sororitas, Orks | 5 The Sleeping Ancient | day 26 | Orks | day 9 | nobody | 17, 12 | 0, 8 | 2, 4 | 3, 0 (0 of 2) |
| Adepta Sororitas, Orks | 6 The Black Hour | day 16 | Orks | from the start | nobody | 18, 14 | 0, 8 | 4, 11 | 3, 1 (3 of 4) |
| Adepta Sororitas, Orks | 7 Crusade of Embers | day 59 | Adepta Sororitas | day 16 | none in this chapter | 21, 17 | 0, 12 | 21, 6 | 4, 0 (4 of 4) |
| Adepta Sororitas, Chaos Space Marines | 1 Landfall | day 18 | Chaos Space Marines | from the start | nobody | 4, 4 | 0, 0 | 3, 6 | 2, 0 (2 of 2) |
| Adepta Sororitas, Chaos Space Marines | 2 The Ash Choirs | day 16 | Adepta Sororitas | day 9 | nobody | 7, 7 | 0, 0 | 4, 6 | 3, 0 (1 of 2) |
| Adepta Sororitas, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 15 | Adepta Sororitas | day 10 | nobody | 10, 9 | 0, 0 | 5, 5 | 3, 0 (0 of 2) |
| Adepta Sororitas, Chaos Space Marines | 4 The Cinder Forges | day 21 | Adepta Sororitas | day 6 | Chaos Space Marines, day 13 | 14, 15 (Spawn) | 1, 1 | 12, 3 | 3, 0 (2 of 2) |
| Adepta Sororitas, Chaos Space Marines | 5 The Sleeping Ancient | day 16 | Adepta Sororitas | day 8 | nobody | 17, 15 (Spawn) | 1, 3 | 3, 1 | 3, 0 (1 of 2) |
| Adepta Sororitas, Chaos Space Marines | 6 The Black Hour | day 20 | Adepta Sororitas | from the start | Chaos Space Marines, day 18 | 20, 16 (Spawn) | 1, 5 | 3, 9 | 3, 0 (2 of 4) |
| Adepta Sororitas, Chaos Space Marines | 7 Crusade of Embers | day 57 | Adepta Sororitas | day 37 | none in this chapter | 23, 17 (Spawn) | 1, 6 | 22, 5 | 3, 0 (4 of 4) |
| Space Marines, Adepta Sororitas | 1 Landfall | day 25 | Space Marines | from the start | Space Marines, day 11 | 6, 5 | 0, 2 | 4, 4 | 2, 0 (2 of 2) |
| Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 16 | Space Marines | day 8 | Space Marines, day 15 | 9, 8 | 0, 2 | 5, 5 | 3, 1 (2 of 2) |
| Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 24 | Space Marines | day 8 | Space Marines, day 24 | 12, 10 | 0, 3 | 5, 6 | 4, 0 (1 of 2) |
| Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 19 | Space Marines | day 3 | nobody | 15, 12 | 0, 4 | 8, 7 | 5, 0 (2 of 2) |
| Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 26 | Space Marines | day 8 | nobody | 18, 14 | 0, 5 | 5, 1 | 5, 0 (1 of 2) |
| Space Marines, Adepta Sororitas | 6 The Black Hour | day 23 | Adepta Sororitas | from the start | Adepta Sororitas, day 17 | 19, 16 | 0, 6 | 8, 7 | 5, 0 (2 of 4) |
| Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 43 | Space Marines | day 22 | none in this chapter | 21, 17 | 0, 6 | 18, 8 | 5, 1 (2 of 4) |
| Space Marines, Orks | 1 Landfall | day 18 | Space Marines | from the start | nobody | 6, 4 | 1, 5 | 5, 4 | 2, 0 (2 of 2) |
| Space Marines, Orks | 2 The Ash Choirs | day 15 | Space Marines | day 8 | Space Marines, day 11 | 9, 6 | 1, 6 | 6, 4 | 3, 0 (2 of 2) |
| Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 23 | Space Marines | day 9 | nobody | 12, 7 | 1, 8 | 5, 5 | 3, 0 (0 of 2) |
| Space Marines, Orks | 4 The Cinder Forges | day 15 | Space Marines | day 8 | nobody | 15, 9 | 1, 8 | 9, 5 | 4, 0 (2 of 2) |
| Space Marines, Orks | 5 The Sleeping Ancient | day 28 | Space Marines | day 13 | nobody | 17, 10 | 1, 8 | 4, 2 | 4, 0 (0 of 2) |
| Space Marines, Orks | 6 The Black Hour | day 19 | Space Marines | from the start | nobody | 18, 12 | 1, 8 | 7, 7 | 5, 1 (2 of 4) |
| Space Marines, Orks | 7 Crusade of Embers | day 18 | Orks | day 16 | none in this chapter | 19, 15 | 1, 8 | 8, 6 | 5, 3 (3 of 4) |
| Space Marines, Chaos Space Marines | 1 Landfall | day 15 | Space Marines | from the start | Space Marines, day 15 | 5, 6 (Spawn) | 2, 0 | 5, 2 | 0, 0 (2 of 2) |
| Space Marines, Chaos Space Marines | 2 The Ash Choirs | day 18 | Space Marines | day 9 | nobody | 9, 9 (Spawn) | 2, 1 | 6, 4 | 0, 0 (0 of 2) |
| Space Marines, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 15 | Space Marines | day 8 | nobody | 12, 10 (Spawn) | 2, 1 | 7, 3 | 1, 0 (1 of 2) |
| Space Marines, Chaos Space Marines | 4 The Cinder Forges | day 17 | Space Marines | day 8 | nobody | 15, 12 (Spawn) | 2, 3 | 8, 7 | 3, 0 (2 of 2) |
| Space Marines, Chaos Space Marines | 5 The Sleeping Ancient | day 18 | Space Marines | day 8 | nobody | 18, 13 (Spawn) | 2, 6 | 4, 2 | 3, 0 (0 of 2) |
| Space Marines, Chaos Space Marines | 6 The Black Hour | day 28 | Space Marines | from the start | nobody | 20, 14 (Spawn) | 2, 7 | 9, 6 | 4, 0 (2 of 4) |
| Space Marines, Chaos Space Marines | 7 Crusade of Embers | day 18 | Space Marines | day 17 | none in this chapter | 21, 15 (Spawn) | 2, 7 | 7, 6 | 5, 0 (2 of 4) |
| Orks, Adepta Sororitas | 1 Landfall | day 19 | Adepta Sororitas | from the start | nobody | 3, 5 | 2, 0 | 3, 6 | 0, 0 (1 of 2) |
| Orks, Adepta Sororitas | 2 The Ash Choirs | day 23 | Adepta Sororitas | day 17 | nobody | 7, 9 | 4, 0 | 5, 5 | 0, 1 (1 of 2) |
| Orks, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 16 | Adepta Sororitas | day 14 | nobody | 8, 12 | 5, 0 | 5, 5 | 0, 2 (1 of 2) |
| Orks, Adepta Sororitas | 4 The Cinder Forges | day 23 | Adepta Sororitas | day 14 | nobody | 10, 15 | 8, 0 | 5, 7 | 0, 3 (2 of 2) |
| Orks, Adepta Sororitas | 5 The Sleeping Ancient | day 19 | Adepta Sororitas | day 17 | nobody | 10, 18 | 9, 0 | 1, 3 | 0, 3 (2 of 2) |
| Orks, Adepta Sororitas | 6 The Black Hour | day 16 | Adepta Sororitas | from the start | nobody | 11, 19 | 10, 0 | 6, 9 | 0, 4 (2 of 4) |
| Orks, Adepta Sororitas | 7 Crusade of Embers | day 52 | Orks | day 39 | none in this chapter | 15, 22 | 12, 0 | 6, 21 | 0, 4 (4 of 4) |
| Orks, Space Marines | 1 Landfall | day 17 | Space Marines | from the start | Space Marines, day 8 | 4, 6 | 3, 0 | 5, 4 | 0, 1 (2 of 2) |
| Orks, Space Marines | 2 The Ash Choirs | day 20 | Space Marines | day 10 | Space Marines, day 16 | 8, 9 | 4, 0 | 6, 4 | 0, 2 (2 of 2) |
| Orks, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 17 | Orks | day 9 | nobody | 10, 12 | 5, 0 | 8, 2 | 0, 3 (1 of 2) |
| Orks, Space Marines | 4 The Cinder Forges | day 20 | Space Marines | day 5 | nobody | 12, 15 | 7, 1 | 6, 8 | 0, 4 (2 of 2) |
| Orks, Space Marines | 5 The Sleeping Ancient | day 20 | Space Marines | day 7 | nobody | 13, 18 | 9, 1 | 2, 2 | 0, 4 (1 of 2) |
| Orks, Space Marines | 6 The Black Hour | day 25 | Space Marines | from the start | nobody | 14, 20 | 10, 1 | 7, 6 | 0, 5 (3 of 4) |
| Orks, Space Marines | 7 Crusade of Embers | day 33 | Space Marines | day 22 | none in this chapter | 16, 22 | 12, 1 | 9, 15 | 0, 5 (2 of 4) |
| Orks, Chaos Space Marines | 1 Landfall | day 17 | Chaos Space Marines | from the start | nobody | 4, 6 | 2, 1 | 3, 6 | 0, 0 (2 of 2) |
| Orks, Chaos Space Marines | 2 The Ash Choirs | day 29 | Chaos Space Marines | day 12 | Orks, day 21 | 8, 9 | 5, 1 | 5, 5 | 0, 1 (1 of 2) |
| Orks, Chaos Space Marines | 3 The Sanctorum of Saint Ilsabet | day 19 | Chaos Space Marines | day 11 | nobody | 9, 12 | 7, 1 | 6, 4 | 0, 2 (1 of 2) |
| Orks, Chaos Space Marines | 4 The Cinder Forges | day 18 | Chaos Space Marines | day 5 | nobody | 12, 15 | 9, 1 | 7, 7 | 0, 2 (2 of 2) |
| Orks, Chaos Space Marines | 5 The Sleeping Ancient | day 27 | Chaos Space Marines | day 3 | nobody | 14, 18 | 13, 1 | 1, 5 | 0, 3 (1 of 2) |
| Orks, Chaos Space Marines | 6 The Black Hour | day 20 | Chaos Space Marines | from the start | Orks, day 18 | 14, 21 | 15, 1 | 7, 5 | 0, 4 (3 of 4) |
| Orks, Chaos Space Marines | 7 Crusade of Embers | day 21 | Chaos Space Marines | day 16 | none in this chapter | 16, 23 | 15, 1 | 6, 20 | 2, 4 (4 of 4) |
| Chaos Space Marines, Adepta Sororitas | 1 Landfall | day 37 | Chaos Space Marines | from the start | Adepta Sororitas, day 10 | 6, 2 | 0, 3 | 5, 4 | 2, 0 (2 of 2) |
| Chaos Space Marines, Adepta Sororitas | 2 The Ash Choirs | day 18 | Chaos Space Marines | day 13 | Chaos Space Marines, day 14 | 9, 6 | 0, 5 | 6, 4 | 3, 0 (2 of 2) |
| Chaos Space Marines, Adepta Sororitas | 3 The Sanctorum of Saint Ilsabet | day 15 | Chaos Space Marines | day 11 | nobody | 12, 7 | 0, 5 | 8, 2 | 4, 0 (2 of 2) |
| Chaos Space Marines, Adepta Sororitas | 4 The Cinder Forges | day 16 | Chaos Space Marines | day 8 | nobody | 15, 10 | 0, 5 | 7, 7 | 4, 0 (1 of 2) |
| Chaos Space Marines, Adepta Sororitas | 5 The Sleeping Ancient | day 15 | Chaos Space Marines | day 9 | nobody | 18, 10 | 0, 7 | 3, 3 | 4, 0 (1 of 2) |
| Chaos Space Marines, Adepta Sororitas | 6 The Black Hour | day 31 | Chaos Space Marines | from the start | Chaos Space Marines, day 17 | 20, 12 | 0, 7 | 5, 9 | 4, 0 (3 of 4) |
| Chaos Space Marines, Adepta Sororitas | 7 Crusade of Embers | day 17 | Chaos Space Marines | day 9 | none in this chapter | 22, 13 | 0, 9 | 8, 13 | 4, 0 (1 of 4) |
| Chaos Space Marines, Space Marines | 1 Landfall | day 16 | Chaos Space Marines | from the start | nobody | 5, 4 | 0, 0 | 4, 4 | 1, 1 (2 of 2) |
| Chaos Space Marines, Space Marines | 2 The Ash Choirs | day 21 | Space Marines | day 8 | Space Marines, day 19 | 8 (Spawn), 9 | 2, 0 | 5, 5 | 0, 2 (1 of 2) |
| Chaos Space Marines, Space Marines | 3 The Sanctorum of Saint Ilsabet | day 18 | Space Marines | day 10 | nobody | 10 (Spawn), 12 | 6, 0 | 4, 6 | 0, 2 (0 of 2) |
| Chaos Space Marines, Space Marines | 4 The Cinder Forges | day 16 | Chaos Space Marines | day 8 | nobody | 12 (Spawn), 15 | 6, 0 | 4, 8 | 0, 4 (2 of 2) |
| Chaos Space Marines, Space Marines | 5 The Sleeping Ancient | day 16 | Space Marines | day 9 | nobody | 13 (Spawn), 18 | 7, 0 | 2, 2 | 0, 4 (1 of 2) |
| Chaos Space Marines, Space Marines | 6 The Black Hour | day 21 | Chaos Space Marines | from the start | Chaos Space Marines, day 21 | 14 (Spawn), 19 | 7, 0 | 6, 8 | 0, 5 (2 of 4) |
| Chaos Space Marines, Space Marines | 7 Crusade of Embers | day 26 | Chaos Space Marines | day 22 | none in this chapter | 16 (Spawn), 20 | 7, 0 | 6, 16 | 0, 5 (2 of 4) |
| Chaos Space Marines, Orks | 1 Landfall | day 19 | Chaos Space Marines | from the start | Chaos Space Marines, day 19 | 5 (Spawn), 4 | 1, 2 | 9, 0 | 0, 0 (2 of 2) |
| Chaos Space Marines, Orks | 2 The Ash Choirs | day 34 | Orks | day 15 | Chaos Space Marines, day 29 | 9 (Spawn), 7 | 1, 3 | 7, 3 | 0, 0 (2 of 2) |
| Chaos Space Marines, Orks | 3 The Sanctorum of Saint Ilsabet | day 20 | Orks | day 15 | nobody | 12 (Spawn), 10 | 1, 5 | 3, 7 | 0, 0 (1 of 2) |
| Chaos Space Marines, Orks | 4 The Cinder Forges | day 38 | Orks | day 6 | nobody | 14 (Spawn), 14 | 2, 5 | 4, 10 | 0, 0 (1 of 2) |
| Chaos Space Marines, Orks | 5 The Sleeping Ancient | day 17 | Orks | day 15 | nobody | 15 (Spawn), 16 | 4, 5 | 2, 2 | 0, 0 (0 of 2) |
| Chaos Space Marines, Orks | 6 The Black Hour | day 19 | Orks | from the start | Orks, day 17 | 16 (Spawn), 18 | 6, 5 | 6, 7 | 0, 1 (1 of 4) |
| Chaos Space Marines, Orks | 7 Crusade of Embers | day 57 | Chaos Space Marines | day 35 | none in this chapter | 18 (Spawn), 21 | 6, 5 | 7, 20 | 0, 2 (3 of 4) |

12 campaigns, 84 chapters: 84 ended by day 120. How many of the 12 campaigns ended each chapter: 1 Landfall 12, 2 The Ash Choirs 12, 3 The Sanctorum of Saint Ilsabet 12, 4 The Cinder Forges 12, 5 The Sleeping Ancient 12, 6 The Black Hour 12, 7 Crusade of Embers 12.

A way counts as never opened when guards that neither computer had beaten still stood across every way between the two strongholds on the last day. That was so in 0 of the 0 chapters that did not end and in 0 of the 84 that ended. By chapter, the campaigns in which it was so: 1 Landfall 0, 2 The Ash Choirs 0, 3 The Sanctorum of Saint Ilsabet 0, 4 The Cinder Forges 0, 5 The Sleeping Ancient 0, 6 The Black Hour 0, 7 Crusade of Embers 0.

Chapters won: Adepta Sororitas 19 of 42, Space Marines 34 of 42, Orks 10 of 42, Chaos Space Marines 21 of 42. Campaigns won, which is the last chapter won: Adepta Sororitas 2, Space Marines 4, Orks 2, Chaos Space Marines 4; 0 undecided.

The story objective was completed in 21 of the 72 chapters played that have one.

Relics: the guards of these maps held 216, and the computers took 142 of them. By chapter: 1 Landfall 23 of 24, 2 The Ash Choirs 16 of 24, 3 The Sanctorum of Saint Ilsabet 11 of 24, 4 The Cinder Forges 22 of 24, 5 The Sleeping Ancient 9 of 24, 6 The Black Hour 26 of 48, 7 Crusade of Embers 35 of 48. The computer gives a relic no worth of its own: it fights such a guard when the guard's other loot is worth the fight.

Slowest single turn: 395 ms. Whole report: 262 s.
