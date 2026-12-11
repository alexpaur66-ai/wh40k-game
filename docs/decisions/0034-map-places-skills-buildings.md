# 0034: Heroes 4 map places, more skills, a building for each faction

Date: 2026-12-11

Saša said yes to ideas H1, H2 and H3 of the whole-project review ("yes to all these are high prio"): new kinds of places on the map, more skills with one special per faction, and one stronghold building of each faction's own. This records what was built and the calls made while Saša was away. Every rule below is our own; the names are the setting's words where the setting has one.

## Map places (H1)
Eight new kinds of place, all in `data/world.json` "objects", each placed twice (mirrored) on The Ember Reach by `tools/make_map.py`. The campaign maps are unchanged.

| Place | Kind | What it does |
|---|---|---|
| Proving Ground | `shrine` | +2 attack for good, once per hero (the shrine rule, now read from the object's `bonus`) |
| Ruined Scholam | `school` | one level for 2,500 Requisition, once per hero, if the hero is below the level cap |
| Wayside Shrine | `blessing` | the army has +2 defence and 10% psychic resistance until the week ends; Orks and Chaos desecrate it instead for +2 attack |
| Abandoned Motor Pool | `blessing` | +6 movement each day until the week ends (and at once on the day of the visit) |
| Muster Camp | `camp` | hire troops of the hero's own faction's first two tiers at the usual price; stock grows like a dwelling's and refills each week |
| Rogue Trader Outpost | `trade` | buy 2 Promethium for 500 Requisition or a Relic for 1,200; sell 2 Promethium for 200 or a Relic for 350, as often as the coffers allow |
| Auspex Relay | `watchtower` | uncovers the land for 11 hexes around |
| Warp Nexus | `font` | refills the hero's power points, once a day per hero |

- A blessing lasts until the end of the week it was taken in (`hero["blessings"]`, dropped for every hero when the week turns); a hero takes each kind of place's blessing once a week. Its effects go through `HeroStats.skill_effects` like any skill, so both kinds of battle see them.
- A place with choices (scholam, camp, trader) returns a `"choice"` event; `main.gd` shows it as one button per option and Leave (`GameState.place_options`, `place_action`). The trader asks again while there is more to trade.
- Pictures: eight code-drawn stand-ins in `tools/art/make_art.py` (`assets/gen/objects/`), in the style of the other map sites. No paintings yet; `ART_TODO.md` lists the eight places and the four buildings with prompts (`tools/art/art_todo_briefs.json`).
- Sounds and effects reuse what exists (`audio.gd` "shrine"/"pickup", `fx_recipes.gd` map effects).
- `SAVE_VERSION` 6: heroes carry `blessings`, and an older save gets an empty list.

## Skills (H2)
Nine new skills in `data/skills.json`, each with four ranks like the rest:
- **Shared** (any class may be offered them): Fire Discipline (shooting stacks +2/4/6/9 attack), Shock Assault (close-combat stacks the same), Warding (5-20% psychic resistance for the army and 5-20% less damage to the hero), Recruitment (strongholds muster 10-45% more each week; the best recruiter of a side counts, not the sum), Supply Lines (1-3 Promethium a day, and from Expert a Relic a day).
- **One special per faction** (`"faction"`): Martyrdom for the Sisters (every stack deals up to 60% more damage as the army falls: the bonus is the skill's percentage times the share of the army's health lost), Codex Tactics for the Space Marines (shooting stacks +10-35% damage in the first two rounds, close-combat stacks from the third), Da Big Mob for the Orks (1% more damage per two models in the stack, up to 12-45%), Veterans of the Long War for Chaos (12-45% more damage to Space Marines and Sisters of Battle, marked `"imperium"` in `data/factions.json`).
- The old six common skills are marked `"shared"` too. A class's **favoured** skills are its six (`data/heroes.json`) and its faction's special (`GameData.favoured_skills`); the rest of the shared skills are its **others**. On a level-up the new skill on offer comes from the favoured ones, but `offer_other_pct` (30) percent of the time from the others, and from the others whenever the favoured are all learned. The skill to raise can be any skill the hero knows.
- The battle rules live in `AutoResolver.special_pct` and `refresh_specials`, used by the quick battle and by the battlefield (which now tells the quick battle's dice which round it is).
- Names: the Codex Astartes is the Space Marines' book of war; Veterans of the Long War is a Chaos Space Marine rule and detachment name ([Goonhammer](https://www.goonhammer.com/detachment-focus-veterans-of-the-long-war), [40k.app](https://www.40k.app/factions/chaos-space-marines/detachments/veterans-of-the-long-war/units)); "Da Big Mob", "Martyrdom", "Codex Tactics" and every rule here are our own. The Space Marine special was first called Combat Doctrines and the Chaos one Dark Pact; both clashed with power names of the Captain and the Chaos Lord, so they were renamed.
- Badges for the nine are drawn by `tools/art/badges.py`.

### Balance
The typical builds in `docs/skirmish-report.md` take no new skill, so its class table is unchanged (every class average stays within 35-65%). To weigh the new skills, `tools/skirmish_report.gd` takes `third=<skill id or special>` (the skill takes the build's third place, which a level 12 hero holds at Master), `swap=<skill>` (it takes that skill's place instead) and `faction=<id>` (only that faction's classes change). Measured in the Apocalypse stage (level 12, n=100), each skill taking Fortitude's place in every build:

| Swap for Fortitude | canoness | hospitaller | captain | librarian | warboss | weirdboy | chaos lord | sorcerer |
|---|---|---|---|---|---|---|---|---|
| nothing that fights (Supply Lines) | 49 | 52 | 68 | 55 | 38 | 51 | 35 | 41 |
| the faction specials | 48 | 53 | 62 | 53 | 44 | 54 | 41 | 45 |
| Fire Discipline | 39 | 57 | 45 | 48 | 58 | 67 | 35 | 45 |
| Shock Assault | 40 | 38 | 63 | 49 | 58 | 64 | 40 | 42 |
| Warding | 64 | 55 | 73 | 52 | 38 | 37 | 53 | 21 |

- The specials were tuned to this: Martyrdom started at up to 100% and took the Hospitaller to 77-91; Codex Tactics and Veterans of the Long War were raised a little. Each special alone, the others' builds untouched: Sisters 40/59, Space Marines 56/50, Orks 37/54, Chaos 38/45 (the faction's two classes).
- **Warding** counters psykers: when every other class has it at Master, the Sorcerer wins 21% (41 without it). It was lowered twice (from 60% resistance to 20%); most of what remains is the Sorcerer's warp blasts and curses being resisted. Cells in this table already run from 0 to 100 (the Hospitaller's Acts of Faith beats the Sorcerer 98 to 4), so this is the same rock-paper-scissors; worth a look after a play evening.
- Decision 0041 later weighed every skill at each stage's rank (a section of `docs/skirmish-report.md`) and lowered Fire Discipline to +1/2/3/4, Warding to 3-10% and Martyrdom to 57% at Master. The numbers above are as this decision left them.
- Taking a special in place of **Command** is weak for the Canoness, the Captain and the Librarian (Command's +6 attack and defence for the whole army is worth more), so those heroes should keep Command; the computer's skill weights (`data/ai.json`) value it so.

## Stronghold buildings (H3)
One building only its own faction can raise (`"faction"` in `data/world.json` "buildings"; `GameData.building_allowed`), each needing the second dwelling:
- **Ossuary of the Martyrs** (Sisters, 2,500 Requisition and 2 Promethium): for every 2,000 Requisition's worth of the Order's troops who fall in battle, a Relic (the rest carries over).
- **Apothecarion** (Space Marines, 3,000 and 3 Promethium): after every battle, won or lost, a quarter of the Space Marines a hero lost return to this stronghold's garrison (fractions by chance; if the garrison has no room, they are lost). Lexicanum: the [Apothecary](https://wh40k.lexicanum.com/wiki/Apothecary_(Space_Marine)).
- **Waaagh! Banner** (Orks, 2,000 and 2 Promethium): each battle its side wins this week adds 10% to this stronghold's next weekly muster, up to 50%. The banner is from the [Nob with Waaagh! Banner](https://wahapedia.ru/wh40k10ed/factions/orks/Nob-With-Waaagh-Banner).
- **Altar of Sacrifice** (Chaos, 2,500 and 2 Relics): for every 2,500 experience a Chaos hero wins in battle, one more Gift of the Dark Gods, with its chance of Spawndom.
- In the stronghold these show in the Build panel with an icon; the town scene has **no plot or picture** for them yet (it draws only the buildings in `tools/town/layout.py`). A plot and a Blender model each is follow-up work.

## The computer
`ai_player.gd` knows the new kinds (`KNOWN_KINDS`) and weighs them in `_object_worth` (values in `data/ai.json`: a blessing day, a camp's share, a power point, a revealed hex); at a scholam, camp or trader it does what a person would (`_use_place`: buys the level, hires what it can afford, buys a Relic or Promethium when rich and short). It raises its faction's building like any other. `docs/ai-opponent.md` has the table.

Measured with `tools/ai_report.gd` and `tools/campaign/computer_report.gd` (normal against normal) against main before this change, same seeds:

| Run | Sisters | Marines | Orks | Chaos | First player |
|---|---|---|---|---|---|
| skirmish, seed 11, 64 games: main | 25 | 17 | 8 | 14 | 39 |
| skirmish, seed 11: this change | 16 | 23 | 10 | 15 | 37 |
| skirmish, seed 21, 64 games: main | 20 | 16 | 10 | 18 | 32 |
| skirmish, seed 21: this change | 17 | 20 | 13 | 14 | 30 |
| campaign chapters (of 42 each), seeds 1/2/3: main | 30/34/21 | 25/18/19 | 17/16/9 | 12/16/35 | |
| campaign, seeds 1/2/3: this change | 22/26/34 | 35/25/26 | 12/12/10 | 15/21/14 | |

- The new places do not add to the first move's edge, and every campaign chapter still ends. A decided skirmish game ends on day 22 or 23 on average (20 before), and the slowest computer turn takes about 0.6 s (0.4 s).
- Main alone swings a lot from seed to seed (Chaos won 12, 16 and 35 campaign chapters). Still, the Marines came out ahead in five of the six pairs. Switching off the Apothecarion changed nothing (seed 11: Marines 22; campaign seed 2: 26). Removing the faction specials or the shared offers one at a time changed nothing either (skirmish seed 11: Marines 21 and 23). With both removed, level-ups offer what they do on main, and the campaign went back to main's shape (seed 1: Sisters 34, Marines 20); the skirmish gave the Marines 18 and 22 (seeds 11 and 21), between main and this change. So in the campaign the computer's Marines gain from the wider skill offers. Which skill does it is not pinned down; the computer's skill weights (`data/ai.json` "skill_weights") are the place to look after a play evening.
- The regenerated `docs/ai-report.md` (seed 1, 2 games per pairing) shows the first player winning 24 of 32 games. The larger runs above put that down to chance.

## Not done
- Paintings for the eight places and the four buildings, and town plots for the buildings.
- Campaign maps keep their places; adding the new ones there means rebalancing each chapter's guards.
- H4 (several heroes) and H5 (morale) are separate work.
