# Crusade of Embers

Private hotseat turn-based strategy game in the Warhammer 40,000 setting, inspired by the hero-and-town genre (adventure map, strongholds, heroes who grow powerful). Godot 4.5, GDScript, Windows build made by GitHub Actions. Non-commercial fan project.

## Read first
- `docs/game-design.md`: what the game is and what is in or out of the alpha.
- `docs/battle-interface.md`: the contract between the map game and battles. Read this before touching battles.
- `docs/decisions/`: short records of decisions and why (one file per decision).

## Layout
- `data/*.json`: all game content (factions, units, hero classes, skills, powers, artifacts, sub-factions, buildings, map objects). Balance changes go here, not in code.
- `data/maps/*.json`: maps. `tools/make_map.py` generates the symmetric starter map.
- `scripts/core/`: rules. `GameState` owns all state as plain Dictionaries; no UI code here. `Powers` holds the rules of hero powers for every kind of battle; `HeroStats.EFFECT_KEYS` is the one list of effects that skills, titles, boons, sub-factions and artifacts may use.
- `scripts/ui/`: screens built in code (`main.gd` flow, `map_view.gd` drawing, `town_window.gd`, `hero_window.gd`, `ui_kit.gd` theme).
- `tests/run_tests.gd`: rules tests. `tests/ui_smoke.gd`: drives the real UI through a short game. `tests/ui_fuzz.gd`: plays whole games through the UI with random clicks, saves and loads; fails on any script error.

## Commands
```
godot --headless --path . --import                          # after adding a class_name script
godot --headless --path . -s res://tests/run_tests.gd       # rules tests
godot --headless --path . -s res://tests/ui_smoke.gd        # UI smoke test
godot --headless --path . -s res://tests/ui_fuzz.gd -- games=2   # random full games through the UI with save/load; slow (minutes per game), not in CI
xvfb-run -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tests/ui_smoke.gd -- shots=/tmp/shots   # screenshots
godot --headless --path . --export-release "Windows Desktop" build/windows/CrusadeOfEmbers.exe
godot --headless --path . -s res://tools/balance_report.gd > docs/balance-report.md   # after any balance change
godot --headless --path . -s res://tools/tune_costs.gd     # suggests fair unit prices
godot --headless --path . -s res://tools/tune_costs.gd -- alt   # fair prices for the alternate dwelling units
godot --headless --path . -s res://tools/skirmish_report.gd | grep -v "^Godot Engine" > docs/skirmish-report.md   # hero class match-ups in the Skirmish stages; "-- brief n=100 stage=2" prints one stage's class averages quickly
godot --headless --path . -s res://tools/power_report.gd | grep -v "^Godot Engine" > docs/power-report.md   # what each class's powers are worth; add "-- base" for the class table with powers held back
python3 tools/art/make_art.py relics    # relic and power icons after adding an "icon" in data/artifacts.json (then --import)
```

## Rules for working here
- Keep game rules in `scripts/core` and keep them headless-testable. UI only calls GameState methods.
- Add or update a test in `tests/run_tests.gd` for every rules change. Both test scripts must pass before pushing.
- After UI changes, take screenshots with the xvfb command and look at them.
- After changing units, skills or battle math, regenerate `docs/balance-report.md` and keep faction pairs within 90-110% (see `docs/decisions/0002-balancing-pass.md`).
- Save files are `var_to_str(GameState.data)`. Bump `GameState.SAVE_VERSION` when the data shape changes.
- GDScript gotchas we hit: functions that can return null need `-> Variant`; values read from Dictionaries need explicit types (`var x: float = d["k"]`), because warnings are errors for `:=` on Variants.
- After changing powers, hero classes or their skills, regenerate `docs/skirmish-report.md` and keep every class average within 35-65% (decisions 0007 and 0008).
- Lore: use established Warhammer 40,000 names for factions, units and places; invented hero names are fine. Keep the tone grim and epic. Powers and artifacts carry a `lore` field (`canon`, `unverified`, `invented`): set it honestly, and list the source in decision 0008 or 0009.
- Work in small PRs. Record notable decisions in `docs/decisions/NNNN-title.md`.
