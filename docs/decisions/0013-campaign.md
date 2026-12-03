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

## Added with chapter 4 (2026-12-03)

### Decision
- **A place can have a warden** (`rules.warden` in a chapter: a name, a site, its guards and the text of the rule). The Chained One of chapter 4 is bound to the Great Forge. When a turn begins, `Campaign._warden_strikes` runs before the hold objective is counted: if the player whose turn begins owns the site, the warden attacks the hero who stands on it, as the attacker and without a hero of its own (`Campaign.warden_battle`). A hero who wins has destroyed it for good, and the objective is counted in the same morning. A beaten hero, or a site with no hero on it, loses the site, and the warden waits as strong as before. Its state is `c["warden"]`.
- **The fight is settled when the turn begins, and then shown as a battle.** It happens inside `end_turn()`, where there is no screen to play it on. So the quick-battle rules settle it there, and the battle with its result is queued as the first card of the turn. `CampaignUI.turn_cards` announces it in one line and plays it in the game's battle scene before the map opens; the story's cards follow. The player's news holds only what the fight and those cards do not show.
- **The player is told before it costs them.** Taking the Forge shows a message, every time while the warden stands, that names the hero it will attack and rates the fight in the game's threat words, from a few battles simulated with the army as it stands (`Campaign.warden_forecast`, kept until the army changes). The side panel keeps a line (`Campaign.warden_notice`): where the warden waits and how the selected hero would fare, whom it attacks next, a warning when no hero stands on the Forge, and for the other player what is coming and what is at stake.
- **Two more conditions for texts**: `warden` (true while the chapter's warden stands) and `fell` (true if the reader's own campaign hero fell in the warden's last fight). The script tool renders both and refuses them in a chapter without a warden.
- **The story is told about the campaign hero.** If another hero of the player stands on the Forge, the fight is played and has its consequences, but it is not counted as the campaign hero's fall and his narrator does not tell a defeat of him.
- **`Campaign.warden_resolver`** lets a test decide the fight. Left empty, the quick-battle rules decide it.
- **A Legend can pay every day** (`daily` in a Legend: the Forge Writ pays 2 Promethium). `GameState.daily_income` starts from `Campaign.daily_gifts`, so the payment is part of the day's income and the top bar shows it.
- **The battle scene names a side that is no player by its own name** if the battle gives it one (`Side.name` in `docs/battle-interface.md`), and shrinks a title that is too wide. "The Chained One against Chaos Lord Vorkan the Unbound" was cut off at both ends, and so is any fight between two campaign heroes, whose names are long.
- **The UI test plays four chapters**, with the Forge taken, the other player warned, the Chained One's attack played at the start of the turn, and the endings of both players.

### Why
- The outline asks the player to "capture the Great Forge and survive the Chained One's attack". An attack when the owner's next turn begins keeps the clock of every hold objective so far: the other player has exactly one turn to answer, and the hall's second door is there for it.
- A guard that stands in front of the Forge would have made this chapter 2 again, a camp to beat on the way in. An attack that comes after the place is taken asks something else of the player: what to bring, and whether to stay.
- The Chained One is one unit with very much health and almost no defence, so that it is the army that brings it down and not the hero. The numbers and their measurements are in the chapter's brief.
- The Forge Writ pays Promethium daily instead of making fourth-tier units cheaper, as the outline has it. Prices are shown in the stronghold and paid in `GameState`, both shared with other work in progress; a daily payment is one line of data and serves the same end.

### Found while doing it
- **At level 12 a campaign hero beats every ordinary guard with the starting escort.** The gates and doors of this chapter cost troops and a day each and stop nobody. Twice the guards would make a door a fight for the second week again; that was measured and not done. The brief says why.
- **With the quick battle as it is on this branch, the Marines' Captain falls in every fight with the Chained One that his army of three weeks wins**, and the other three heroes stand. The Chained One was set on a trial merge with the powers and relics work, whose quick battle lets troops screen their hero: there no hero falls with three weeks of recruits, and the army loses a third to a half of its worth. `docs/campaign/guard-report.md` shows this branch; it is to be made again after that merge.
- **Three things the screenshots showed.** The other player's side panel said twice that the Chained One attacks; the battle's title was cut off; and "While you were away" repeated a fight the player had just watched. All three are put right, and the checks are in the tests.
- **The battle scene shows the fight's experience on a hero who is at the chapter's level cap** and gains none of it. Left as it is.

## Added with chapter 5 (2026-12-03)

### Decision
- **A guard can mend** (`"mends": true` in a place's definition: the Sanctum Stair). `Campaign._start_chapter` keeps the guard as the map has it (`guards_full`), and `Campaign.battle_finished` puts it back after every assault that failed, with a line that says so. Every other guard keeps its losses, as in an ordinary game.
- **A failed assault can be told** (`repulsed` in a chapter's texts, by the kind of place). The first time a player's campaign hero falls in a failed assault on such a place, their narrator tells it, once. Later failures, and assaults led by another hero, get only the line about the guard.
- **A Legend can be a unit** (`unit` in a Legend: one unit for every faction under `default`, or one of its own for some). `Campaign._grant_legend_unit` gives it to the hero who completed the objective, else to the campaign hero, else to the garrison of a stronghold, and returns one sentence that says where it went; the card that announces the Legend ends with it. If nothing has room it is owed (`owed` in the campaign's state) and `_pay_owed` tries again when each turn of that player begins. It joins again when every later chapter starts.
- **The fight that completes a "defeat" objective is told as it went.** `fell`, the condition of chapter 4, now also works in a chapter without a warden: it is true for a reader whose campaign hero fell in the fight that took the place.
- **Three conditions that look back**: `did`, `enemy_did` and `nobody_did`, each with the id of an earlier chapter, ask who completed that chapter's story objective (`Campaign.objective_by`). A chapter's result now records its id. The script tool refuses them for a chapter that is not earlier or has no objective.
- **Story cards are told in pages** (`CampaignUI.read`, `pages` and `text_height`). A text taller than `PAGE_HEIGHT` (700 pixels) is split between paragraphs into pages of about equal height. A paged dialog keeps one size on every page and has "Read on", "Back" and a page count. Story texts told over the map go the same way (`CampaignUI.show_news`, called from `main.show_events`). The Chronicle is unchanged.
- **Six units and six places** in `data/campaign.json`, with stand-in art: the art tool has two new groups, "guns" (a turret rig) and "ancient".
- **The UI test plays five chapters**: a card in two pages with its way back, a failed assault on the stair through preview, battle and report, the stair taken, the Ancient in the army bar, the other player's cards, and the challenge on the third day.

### Why
- The outline asks for one fight at the stair. A lair that keeps its losses is a different game: it can be worn down by throwing one cheap hero after another at it, and then the forecast before the assault means nothing. A guard that mends makes the question "is this army enough", which is the question the chapter is about.
- The Legend as a unit is the outline's own idea. He comes back at the start of every chapter because armies do not carry over, and because a Legend that one bad fight could remove for good would not last "for the rest of the campaign".
- The texts had to ask who destroyed the Chained One, and the Legends could not tell them: the Forge Writ goes to the chapter's winner when nobody lights the Forge.
- This chapter pays off a story that four chapters built up, and its cards are long. A dialog taller than the window pushed its own button off the screen, and a scroll bar inside a story card hides how much there is left. Pages keep the button in the same place and say how far the reader is.

### Found while doing it
- **Where to break a page.** With a page height of 610 pixels, 247 of the 583 different cards of five chapters were split, many of them cards that fit the window. At 700 it is 121, none takes more than two pages, and the dialog with its buttons still stands inside a window 900 high. The numbers come from two scratch tools that resolve every card for every state of the campaign and measure it with the game's own font.
- **A tool script that names `CampaignUI` does not compile.** A script run with `-s` is compiled before the autoloads exist, `CampaignUI` names the `Audio` autoload, and a SceneTree script that failed to compile never quits. Such a tool has to load the class at run time, and is best run under `timeout`.
- **The stair wants an army of three weeks and takes half to two thirds of it**, on this branch and on a trial merge with the powers and relics work alike. With two weeks a Chaos army takes it three times in four and is all but destroyed doing it; the other three need the third week. The brief has the tables.
- **The trial merge still works**: the same seven files conflict as before and are resolved the same way, except `scripts/ui/main.gd`, where the story branch now wraps the other side's dialog call. All 3,551 checks and the UI test pass on it.
- **The place's own description contradicted the story.** The sluice gate said "deserters of the garrison" while the script has cultists of the under-hive led by renegade Astartes. The data now says what the story says; the Turned of chapters 1 to 4 are a different people.
- **The Legend's text overstated him** ("the strength of a company"). It now says what was measured: about two Dreadnoughts.
- **The lore site could not be opened from the cloud session** in which the chapter was written, so its lore table rests on the project's research files and marks the rest as unchecked.
