# 0056: Showcases: what each build added, ready to try

Date: 2026-12-13

## Decision

Saša plays each morning build but could not see what was new without clicking to the second
week with a large army first. Asked on 13 December: "always give me a save I can load, or
continue, or anything, so that I can try as many new features as possible in five minutes".

The title screen now has **What's new: try it** at the top of its menu. It opens a window that
lists the showcases, newest build first: ready-made games, each one built so that a feature is
in front of the player at once, with a line on what it is, what to try in it, and one button per
variant (a faction, a hero class, a chapter). Pressing a button starts it at once. While it is
played, a note at the map's lower left keeps its "what to try" lines in view; it folds to its
title, closes, and goes with the game.

The first showcases cover the builds of 11 to 14 December:

| Showcase | What it stages | Variants |
| --- | --- | --- |
| Every side in its own livery | Four people on The Four Spires, four factions and sub-factions | one |
| A battle of whole hosts | Our level 10 hero beside a computer hero, both armies of hundreds (worth 160,000 against 100,000, so the person can win), martyrs and machines with deadly demise on the field; the battle's question is asked at once | Sisters against Orks, Space Marines against Chaos |
| Roaming bands | Day 8 on The Ember Reach, every lair's band out, a Necron band falling upon our hero as the turn begins, a weak plague band beside it (joins Chaos, flees from the others) | As Chaos, as the Sisters |
| A master of powers | A level 20 hero with every power of its school and sub-faction, full points, three relics and its four honours, beside a spore crater held by six times its guards; the question is asked at once | all eight hero classes |
| A grown stronghold that lives | Every building raised (the faction's own among them), troops ready in every dwelling, a large garrison; the stronghold opens at once | the four factions, each with a sub-faction |
| The map's places | The Four Spires explored whole, resources, a hero with 80 movement among the eight kinds of place | one |
| Chapter openings | The chapter's opening film over the title | chapters 1 to 7 |
| Triumph and ruin | The foe keeps one stronghold with twelve defenders and no hero; our hero at its gate; the siege's question is asked at once | one |
| A monster lord's entrance | A level 14 Librarian before a lord's lair; the question is asked at once | the four lords |

## Why games built in code, not save files

A save file shipped with the game goes stale: `GameState.SAVE_VERSION` moves every few days, and
an old save is upgraded step by step at best, or loses what a newer build added at worst. A
showcase is built by `Showcase.build` from a few lines of data when it is picked, with the same
rules as a new game (`GameState.new_game`, `build`, `Powers.learn_all`, `Bands` and the rest),
so it always matches the build it ships with, costs no space, and the tests can build every
one of them. Once started it is an ordinary game: F5 saves it, and loading it brings its note
back.

## How it works

- `data/showcase.json`: the entries. `build` is the morning build that first carries the feature
  (the day after a merge made after 05:17 UTC), `prs` its pull requests, `title`, `summary`,
  `try`, `art` (a picture for the card), `variants` (each one's values stand in for `$keys` in
  the steps, `then` and `try`), `steps` and `then`.
- `scripts/core/showcase.gd` (Showcase): builds an entry step by step (`game`, `day`, `hero`,
  `foe_hero`, `band`, `lair`, `town`, `last_town`, `reveal`, `res`; each explained at the top of
  the file), and says what a game is (`of`, `is_showcase`, `target`). Headless, no UI.
- `scripts/ui/showcase_window.gd` (ShowcaseWindow): the window, `start` (builds, enters the game
  as a new game is entered, waits until the turn has begun, pins the note, then does the entry's
  `then`: `march` on the target, which asks the battle's question, `town`, `spellbook`, `hero`,
  or plays a `film`) and the note (`Note`, a canvas layer between the map's bars and every window).
- A showcase is never autosaved (`main._begin_turn`), so the player's own three autosaves and
  "Continue saved game" stay theirs; the autosave hint is not shown in one either.
- The game's seed is fixed per entry, so a showcase is the same game each time.
- The window heads the running build's own showcases "New in this build". CI stamps the day and
  time it built the commit (`data/build.json`), and `BuildInfo.morning_build` names the morning
  build that first carries it the way entries are tagged: that day's if built before 05:17 UTC,
  else the next day's. (Comparing with CI's day alone went wrong on 14 December: main had not
  moved overnight, so that morning's build carried a commit built the day before.) An evening
  build heads the next morning's entries as its own.

## How a feature adds its showcase

A pull request that adds something a player can see adds an entry to `data/showcase.json`
(CLAUDE.md says so), with `build` set to the morning build that will carry it. Most need only
data: the existing steps place heroes, armies, bands, lairs, towns and targets. A feature that
needs a new kind of step adds it to `Showcase._step` with a line in the file's header. Then:

- `godot --headless --path . -s res://tools/showcase_report.gd -- only=<id>` prints what the
  entry stages (heroes, armies, bands, the target and how a battle against it would go);
- `tests/showcase_tests.gd` (run_tests `test_showcase`) builds every entry and variant, checks it
  against the sanity checks, that it is the same game each time and survives a save, and runs
  the entry's own checks when the file has a function named after its id;
- `tests/ui_showcase.gd` (run by `ui_smoke.gd`) opens the window and starts the showcases as a
  player does, up to what each opens;
- `tools/dev/showcase_shots.gd -- out=DIR [only=<id>] [all=1]` takes stills of each.

The build keeper lists the showcases of each morning build (`tools/showcase_report.gd --
build=YYYY-MM-DD`) beside its pull requests, so the morning's card can say what to try.

## Not done

- The window does not remember which showcases a player has tried.
- Old entries stay listed under their build; once there are many, the oldest can be dropped
  from the file (their features stay in the game).
