# 0038: Tests that can be trusted

Date: 2026-12-11

## Why
On 11 December twenty pull requests merged in one night and a test failed in CI for the first time: `tests/ai_smoke.gd` failed about one run in four on the same three checks (PR 50 made that check certain). Nothing had looked for the next check of that kind. The UI tests read whatever settings the PC held and wrote autosaves among the player's saves. The random tests played two players on one map and never reached the features of that night (maps, seats, teams, handicaps, retreat, map places, save slots). The only old saves the tests knew were new saves edited by hand. And nobody knew whether the tests would notice if one of those features broke. From the night of 11 December a pull request merges by itself once its checks pass, so the checks have to be worth that.

## Decision
**Every test run has a folder of its own.** `tests/test_env.gd` (preloaded, no `class_name`, so the game never sees it) points the save slots, the old hotseat save, the campaign save and the settings at `user://test_runs/<test>_<process id>`, empty when the run begins and removed when it ends, and counts script errors. `ui_smoke`, `ai_smoke`, `ui_tactical`, `ui_fuzz` and `rules_fuzz` use it. A test whose checks all pass now fails when a script broke on the way: before, `ui_smoke` and `ai_smoke` said so in their header but did not count them. The Audio autoload keeps its sound settings in `user://settings.cfg` under a name of its own; no test changes them, so it is left as it is. `tests/ai_tests.gd` (the computer's thread owns it tonight) still writes one save under a fixed name.

**The checks every game state must pass live in one place**, `tests/sanity.gd`, used by the random test after each order and by the old-save test. Beside the old checks they now hold: the game is over exactly when one team is left, and then that whole team wins (the fallen too) and nobody else; the player whose turn it is has on its map everything it and its allies see; the income handicap stays in its range; a blessing ends with its week.

**The random tests play every setup.** `tests/rules_fuzz.gd` picks one of the four skirmish maps for each game (`map=` still picks one), who sits in each seat (on The Four Spires a seat may stay empty, its stronghold held by a neutral garrison), teams as the map suggests, at random or everyone alone, an income handicap (now and then out of range, which the game clamps) and a larger starting army. Heroes walk to the eight map places and take their choices, now and then one that is not offered. A side that may retreat sometimes does: the attacker, a person who defends, and the computer as the game asks it. Games go through named slots, autosaves found again as the newest slot, and plain files. New checks: the setup is what was chosen; allies never fight; a stronghold's defenders cannot retreat; a hero with a stronghold to run to may; a hero who retreats is in its own stronghold without its army; a retreat costs the side that stood nothing; income is paid at the handicap's share; a place never pays twice (a shrine, the Scholam, a cache, the nexus on one day, a blessing in one week); a level bought is one level; a trade pays what it says. Each game now repeats exactly from its seed (`first=N games=1`): the computer's cached forecasts are forgotten between games, so a game no longer depends on the ones before it. A run of eight or more games on The Ember Reach fails if it never entered one of the eight places. `tests/ui_fuzz.gd` sets up each game in the new-game window (the maps in turn; a person, the computer at any level or nobody in each seat, teams, faction, hero, handicaps), sounds the retreat on the battlefield (pressed twice, as a person must), answers the Stand or Retreat question at random, enters places, saves into slots, quick-saves and loads, and a side with no hero left hires one. Both print what their games did.

**Old saves are real.** `tests/fixtures/` holds three saves written by main 4df76d2 (version 5) with `tests/fixtures/make_fixtures.gd`: the old hotseat save of two people, a game against the Hard computer at day 20, and a campaign in chapter 4. `tests/seam_tests.gd` (run by `run_tests.gd` as `test_seams`) lists them through the save slots, loads each, checks it has every key a new game has, plays three more days with the sanity checks after every turn, and saves and loads it again unchanged. Saves of each later version can join them; they must be written by that version, never by today's build.

**A part of a test in its own file fails the test when it does not compile or stops at a script error.** `run_tests.gd` checks that `tests/seam_tests.gd` compiles, as it did for `campaign_tests.gd`; `ui_smoke.gd` loads `ui_extras`, `ui_map_clicks` and `ui_campaign` through `TestEnv.part()`, which reports a file that does not compile. Before, a broken `ui_extras` made `ui_smoke` hang until CI killed it, and a script error inside `ui_campaign` still printed UI SMOKE PASSED. A part nested deeper (`ui_explain`, `ui_hint_cards`) is caught by the script error count. `TestEnv.watchdog()` ends a UI test that is still running after 900 seconds (`ui_smoke`) or 600 (`ai_smoke`, `ui_tactical`) as a failure.

## Measured
On main 385867a, 4 cores, fresh user data for each run:

| Test | 30 runs, 4 at a time | 30 runs, 8 at a time | 1000 and 8 frames a second |
| --- | --- | --- | --- |
| `ui_smoke` | 30 passed (45 s on average, 60 at most) | 30 passed | both passed |
| `ui_tactical` | 30 passed (21 s, 27) | 30 passed | both passed |
| `ai_smoke` | 30 passed (5 s, 7) | 30 passed | both passed |
| `ai_tests` | 30 passed (138 s, 160) | | |

No check failed even once, so none needed a staged setup beyond PR 50's. With this change the same three UI tests passed 30 runs of 30 each again (three at a time beside the long runs). The waits in the UI tests count frames; `--fixed-fps 1000` plays them as on a machine far faster than ours (each frame a millisecond of game time) and `--fixed-fps 8` as on a very slow one, and every wait still held.

The random tests with this change: `rules_fuzz` 300 games (200 by random orders, 100 with computers in the seats) on all four maps, 232 of two players, 30 of three, 38 of four, 174 strongholds left to nobody, 1189 retreats (750 by the attacker, 435 by a defender at the Stand or Retreat question, 4 by a computer defender), every one of the eight places entered (261 to 616 times each), 1189 named saves, 1152 autosaves, 14347 turns with a handicap: no broken rule, no script error. `ui_fuzz` 8 games on all four maps (four of them won, the rest stopped at 6000 steps), 15 retreats chosen at the Stand or Retreat question, 92 sounded on the battlefield, every place entered, 53 save windows, 45 quick saves, 18 slots loaded: no script error. None of those eight left a seat empty, so `ui_fuzz` now takes the maps in turn and leaves the last seat of The Four Spires to nobody every other time; such a game (seed 7003: a computer, two people on two teams, an empty seat) was played to its victory with no script error.

## Testing the tests
Each rule of the night's features was broken on a scratch copy, one at a time, and the six CI scripts and both random tests run against it (logs in the project folder, `testing/2026-12-11-harden/piece-1-tests/`):

| Rule broken | Caught before this change | Caught now as well |
| --- | --- | --- |
| Allies can fight (a hero may walk into an ally's hero) | `run_tests` test_teams | `rules_fuzz`: allies fight each other |
| A stronghold's defender may retreat | `run_tests` test_retreat_on_the_map | `rules_fuzz`: the defenders of a stronghold may retreat |
| The income handicap is ignored | `run_tests` test_handicap | `rules_fuzz` (both): income does not follow the handicap |
| The autosave at the start of a person's turn is skipped | `ui_smoke` (ui_extras) | |
| The Scholam sells a hero a second level | `run_tests` test_map_places | `rules_fuzz` (both): a scholam offers a second level |
| The Warp Nexus refills a hero twice a day | `run_tests` test_map_places | not by the random test: a hero rarely spends power and walks back the same day |
| The save upgrade to version 8 (heroes' blessings) is skipped | nothing | `run_tests` test_seams: the old saves' heroes lack `blessings` |
| The save upgrade to version 7 (seats, teams, income, war record) is skipped | `run_tests` test_war_record | `run_tests` test_seams: the old saves lack `seat`, `team`, `income_pct` and `record` |

The old random test caught none of the eight. The one that nothing caught is now held by the old saves.

## A fault the random test found
A hero hired or revived in a stronghold did not reveal the land it sees until its first step, and a hero who learned Scouting saw no further until it moved. A stronghold sees five hexes and a hero four, so it shows only where a hero sees further than the walls: a Blood Axes hero, Scouting, the auspex relic. `hire_hero`, `revive_hero` and `choose_skill` now call `update_explored`. Found with a computer's new hero (seed 91008, `ai=1`) and a revived hero (seed 91012); `test_seams` holds it.
