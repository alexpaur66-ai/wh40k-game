# 0013: The campaign

Date: 2026-12-03

(Numbers 0008 to 0012 belong to work in other branches: powers, artifacts, the computer opponent and played battles.)

## Decision
- **A campaign is a chain of ordinary games.** Each chapter is a normal `GameState` on its own map. What the campaign has to remember (the two players, their heroes as they stood, Legends, results, the chronicle, story cards still to show) lives in `gs.data["campaign"]`, so every save file carries it and there is no second save format. Rules: `scripts/core/campaign.gd`. Rules data: `data/campaign.json`. Story texts: `data/campaign_script.json`. Screens: `scripts/ui/campaign_ui.gd`, `campaign_screen.gd`.
- **Five small hooks in `GameState`**, all of which do nothing outside a campaign: a turn begins, a site is captured, a battle is finished, a hero is hired, and `data["level_cap"]` in `grant_xp`. A Legend's effect reaches battles and movement through `hero["campaign_fx"]`, which `HeroStats.skill_effects` adds like a skill.
- **Two players, two different factions**, one campaign hero each: the faction's first hero class, under the story's name unless the player types another. The first hero of the second class a player hires is the companion the story speaks of (Hospitaller Amalthea and so on).
- **Carried from chapter to chapter:** level, experience, skills, Chaos boons, class (a Spawn stays a Spawn), name, a level-up still to choose, and Legends. Not carried: armies, shrine bonuses, resources. The level cap of a chapter (6, 9, 12, 15, 18, 21, none) stops experience one point short of the next level.
- **The player who moves first alternates** from chapter to chapter. "Campaign player" (0 or 1 for the whole campaign) and "seat" (index in the chapter's game) are kept apart; `Campaign.seat_of` and `cp_of` translate.
- **The story objective is separate from winning.** The first player to complete it gets the chapter's Legend. If nobody does, the chapter's winner gets it, so every Legend has a holder for the later chapters and the endings. "Hold" objectives are checked when the holder's own turn begins, so the other player always has one turn to take a site back. Both players see the objective's places through the fog from day 1.
- **Each player reads only their own side.** Openings and news decided at turn start are cards shown after the handover screen, when the other player has looked away. Things that happen on a player's own turn (a shrine's inscription, a camp beaten) are ordinary message events. A text can have paragraphs shown only for certain enemies, sub-factions, Legends held, and so on. Everything a player has read is kept in their chronicle.
- **Neutral camps can join a faction.** A lair whose definition has `join` gives half of its original guard to a hero of that faction who beats it (Feral Orks to a Warboss, the Turned to a Chaos Lord).
- **The campaign saves itself** to `user://campaign_save.tres` whenever a turn is handed over and when a chapter ends. A campaign saved between two chapters starts the next one when continued. If the next chapter is not in the build, it says so and waits.
- **Maps are generated** by `tools/campaign/make_maps.py` and are mirror images for the two players. Guard strengths are set with `tools/campaign/guard_report.gd`, which runs the game's own battle rules.
- **`SAVE_VERSION` stays at 3.** The new keys (`campaign`, `level_cap`, `campaign_fx`) are optional and read with defaults, so older saves load unchanged, and the powers branch is moving the version to 4 at the same time.

## Why
- Saša chose a versus campaign of seven chapters with full hero carry-over, a level cap per chapter and no catch-up (campaign outline, section 10).
- Building chapters from ordinary games means every rule, screen, save and test the game already has also covers the campaign. The whole campaign is played by bots in `tests/campaign_tests.gd` and through the real screens in `tests/ui_campaign.gd`.
- The outline checked "hold" objectives at the end of a turn. Then the player who moves first could win one before the other had ever had a chance to answer.

## Found while doing it
- **A chapter can end very early.** Taking an undefended stronghold wins the chapter, as in any match, and the strongholds of chapter 1 are two days' march apart (the same as on Ember Reach). Bots playing at random end chapter 1 between day 2 and day 11. Whether chapters should be protected against a walk-in on day 2 (a starting garrison, for example) is a question for the first play-test.
- **Starting escorts are worth very different amounts** (Sororitas about 2190 Requisition, Orks about 915), so the same neutral camp costs an Ork player far more early on. `docs/campaign/guard-report.md` shows it. Not changed here: it is the base game's balance.
- A script error inside a test function ends that function without failing anything. The campaign tests therefore count script errors with a `Logger` and check that every test reached its last line.
- **Still to decide when the other branches land:** which of a hero's powers and artifacts carry over (add the keys to `Campaign.HERO_KEYS`), and how a campaign against the computer opponent is started.

## Added with chapter 2 (2026-12-03)

### Decision
- **Escorts of the same worth.** A campaign hero starts each chapter with an escort worth the same Requisition for every faction (`escort` in `data/campaign.json`: 2,200 in chapter 1, 3,000 in chapter 2). This replaces the "not changed here" above: two different factions always face each other in a campaign, and the game's own escorts differ by more than two to one (about 2,200 Requisition for the Sororitas and the Space Marines, 1,800 for Chaos, 900 for the Orks). Ordinary games are untouched.
- **A purged lair no longer ends a march** (`GameState._is_stop`). This is a rule of the whole game, changed for the campaign's sake: chapter 2 is a country of single-hex passes held by guards, and a pass that still stopped every army after its guards were beaten was awkward to play and impossible for path-finding to see through. Sites, shrines, strongholds and heroes stop a march as before.
- **A chapter can have one special rule that darkens some of its days** (`rules.gloom` in the chapter's data): which days, what it does to every hero (the same effect keys as skills, through `campaign_fx`), and who is spared (whoever completed the story objective, or whoever holds all its sites). Chapter 2's Vigil uses it; chapter 6's storm will.
- **Timed story moments** (`events` in the chapter's data): a text for each player on a given day, or on the first day of the special rule.
- **A "defeat" objective** names a lair. Beating it completes the objective for whoever's hero did it. The story of the victory is told before any survivors join, and a Legend that is a unit has first claim on a place in the army.
- **A camp can join more than one faction** (`join.factions`), at its own share (`pct`).
- **The story follows a Chaos Lord into Spawndom.** The campaign notes for good when a campaign hero becomes a Chaos Spawn (`players[cp].spawn`), tells that player the moment once (`texts.spawndom`), and offers the conditions `spawn` and `enemy_spawn` to every text. Every Chaos text in which the Lord acts has a twin; the script tool checks that the twins come in pairs.
- **The guard report counts what a fight really costs:** losses by the Requisition worth of the troops, not by heads, and the whole army when the hero falls (its survivors scatter).

### Why
- The outline asks for passes held by the Choirs, a great congregation to "defeat or win over", and a night every third turn.
- A Chaos hero has a 3% chance of Spawndom at every level-up, about 46% over the twenty or so levels of a campaign. A story that went on speaking of the Lord as a man would be wrong for about every second Chaos player.

### Found while doing it
- **At level 1 a hero often falls in a fight the army wins**, and then the army is lost with him. Against the larger Choir band of chapter 1, with one week of recruits, a Captain falls in 88% of battles, a Warboss in 50%, a Chaos Lord in 43% and a Canoness in 17%, though all four win every time. Enemies pick their targets at random among the stacks and the hero, so a hero with few stacks beside him takes a large share of the blows. This is the base game's battle rule and was not changed here.
- **A week of recruits is worth different amounts by faction** (both tier 1 units, the first tier 2 and tier 3 units, at full growth): about 5,500 Requisition for the Space Marines, 6,300 for the Sororitas, 5,300 for Chaos and 4,900 for the Orks. With the Marines' durability this puts them about a week ahead of the others against every neutral guard in chapter 2 (`docs/campaign/guard-report.md`). Weekly growth belongs to the base game's economy, which decision 0002 leaves for play-testing.

## Added with chapter 3 (2026-12-03)

### Decision
- **A "hold" objective tells the other player.** Chapter 3 asks a player to take one place and still own it when three of their own turns begin. In a hotseat game the other player has looked away while it was taken, and through the fog may not see it at all, so the rules tell them: `Campaign.hold_turns_left` says how many more turns the holder needs; a chapter event with the trigger `enemy_holds` shows each player a card, once, when their turn begins and the other player holds every site of the objective, with a line that says how many turns are left; and `objective_status` adds the same count to the side panel of the player who does not hold it.
- **A place of the story objective falls with the hero who is beaten on it.** The base game leaves a site with its owner until another hero walks in, and a hero who has just won a battle cannot move. Left alone, a defender killed on the Sanctorum on the last day would still complete the objective the next morning, with the victor standing beside the shrine. So when the defender of an objective site loses a battle on it, the site becomes nobody's (`Campaign.battle_finished`); both players are told. Other sites keep the base game's rule.
- **A site can speak in each faction's voice** (`first_capture` in the chapter's texts): shown to each player the first time they capture it, after the inscription that is shown once to whoever comes first (`sites`).
- **Two kinds of place can tell one story** (`story_as` in an object's definition). The Penitent Postern uses the Penitent Gate's first telling and its lines for those who join, so a player reads "the first gate" once, whichever kind they beat first, while the map and the tooltips still tell the two kinds apart.
- **A Legend can do something else for one faction** (`faction_effects` with its own `texts`). The Unburnt Hand is the first: an army-wide blessing for the Sororitas, a ward on the hero for everybody else.
- **The side panel puts "Chapter Three" beside the Chronicle button and the chapter's name on a line of its own.** As one line, a long name ("The Sanctorum of Saint Ilsabet") made the whole panel wider than the window; "The Ash Choirs" already pushed the Chronicle button a few pixels over the edge. The UI test now checks that the panel's buttons lie inside the window in chapters 2 and 3.
- **The script tool renders each chapter's Legend from the data** (name, effect, what each faction calls it), and accepts a Chaos text with several pairs of Spawn twins.

### Why
- The outline asks for "hold the Sanctorum for three consecutive turns". Counting when the holder's turn begins keeps the rule of chapter 1: the other player always has their own turn to answer. With the card they also know that they have to.
- The gates come in two kinds so that the first player to break into the Sanctorum pays for it: the other player can answer through their own great gate, or by the cheaper postern and the gate already opened. Being first is a risk worth weighing, not a race won by whoever moves first.

### Found while doing it
- **The first numbers for the gates were too hard.** With 36 Repentia, 10 Engines and 4 Exorcists a great gate cost a three-week army 84% of its worth for the Sororitas and 64% for the Orks (37% for the Space Marines). They now stand at 28, 7 and 2, and the posterns at 22, 5 and 1; `docs/campaign/guard-report.md` has the measurements and the chapter's brief the reading of them.
- **The spread between the factions is as wide as in chapter 2.** Against the Penitent the Sororitas lose most and the Space Marines least at every army size. The Sororitas get a quarter of every beaten gate's Penitent back; whether that evens it out is for play-testing.
- **The chapter can still be won before anybody holds the Sanctorum**, by a raid through a postern on a stronghold whose army is away. Then the Legend goes to the winner without its story being told. If play-testing shows that this is the usual way the chapter ends, the cure is to make the posterns the stronger gates.
