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
