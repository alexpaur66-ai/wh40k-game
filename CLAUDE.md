# Crusade of Embers

Private hotseat turn-based strategy game in the Warhammer 40,000 setting, inspired by the hero-and-town genre (adventure map, strongholds, heroes who grow powerful). Godot 4.5, GDScript, Windows build made by GitHub Actions. Non-commercial fan project.

## Read first
- `docs/game-design.md`: what the game is and what is in or out of the alpha.
- `docs/battle-interface.md`: the contract between the map game and battles. Read this before touching battles.
- `docs/decisions/`: short records of decisions and why (one file per decision).

## Layout
- `data/*.json`: all game content (factions, units, hero classes, skills, buildings, map objects). Balance changes go here, not in code.
- `data/maps/*.json`: maps. `tools/make_map.py` generates the symmetric starter map.
- The campaign: `scripts/core/campaign.gd` (rules: chapters, hero carry-over, story objectives, Legends, story texts), `data/campaign.json` (its rules data, units and map objects), `data/campaign_script.json` (every story text), `scripts/ui/campaign_ui.gd` and `campaign_screen.gd` (its screens), `tools/campaign/` (map generator, script renderer, guard report). Its rules tests are `tests/campaign_tests.gd`, run by `run_tests.gd` as `test_campaign`; its part of the UI smoke test is `tests/ui_campaign.gd`. `docs/campaign/` holds the briefs and the readable script; start with its README.
- `scripts/core/`: rules. `GameState` owns all state as plain Dictionaries; no UI code here.
- `scripts/ui/`: screens built in code (`main.gd` flow, `map_view.gd` drawing, `town_window.gd`, `ui_kit.gd` theme).
- `tests/run_tests.gd`: rules tests. `tests/ui_smoke.gd`: drives the real UI through a short game. `tests/ui_fuzz.gd`: plays whole games through the UI with random clicks, saves and loads; fails on any script error.

## Commands
```
godot --headless --path . --import                          # after adding a class_name script
godot --headless --path . -s res://tests/run_tests.gd       # rules tests
godot --headless --path . -s res://tests/ui_smoke.gd        # UI smoke test
godot --headless --path . -s res://tests/ui_fuzz.gd -- games=2   # random full games through the UI with save/load; slow (minutes per game), not in CI
xvfb-run -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tests/ui_smoke.gd -- shots=/tmp/shots   # screenshots
godot --headless --path . --export-release "Windows Desktop" build/windows/CrusadeOfEmbers.exe
python3 tools/campaign/make_maps.py                         # rebuilds the campaign maps in data/maps/cindrael_*.json
python3 tools/campaign/render_script.py --out /mnt/project-files/design/campaign   # checks the story texts and writes docs/campaign/chapter-*.md
godot --headless --path . -s res://tools/campaign/guard_report.gd | grep -v "^Godot Engine" > docs/campaign/guard-report.md   # how hard each campaign map's guards are
godot --headless --path . -s res://tools/balance_report.gd > docs/balance-report.md   # after any balance change
godot --headless --path . -s res://tools/tune_costs.gd     # suggests fair unit prices
godot --headless --path . -s res://tools/tune_costs.gd -- alt   # fair prices for the alternate dwelling units
godot --headless --path . -s res://tools/skirmish_report.gd | grep -v "^Godot Engine" > docs/skirmish-report.md   # hero class match-ups in the Skirmish stages
```

## Rules for working here
- Keep game rules in `scripts/core` and keep them headless-testable. UI only calls GameState methods.
- Add or update a test in `tests/run_tests.gd` for every rules change. Both test scripts must pass before pushing.
- After UI changes, take screenshots with the xvfb command and look at them.
- After changing units, skills or battle math, regenerate `docs/balance-report.md` and keep faction pairs within 90-110% (see `docs/decisions/0002-balancing-pass.md`).
- After changing `data/campaign.json`, `data/campaign_script.json`, a brief in `docs/campaign/briefs/` or the map tool, run the three campaign commands above and read what they print (see `docs/decisions/0013-campaign.md`). Story texts keep each faction's voice; `docs/campaign/README.md` says how.
- Save files are `var_to_str(GameState.data)`. Bump `GameState.SAVE_VERSION` when the data shape changes.
- GDScript gotchas we hit: functions that can return null need `-> Variant`; values read from Dictionaries need explicit types (`var x: float = d["k"]`), because warnings are errors for `:=` on Variants.
- Lore: use established Warhammer 40,000 names for factions, units and places; invented hero names are fine. Keep the tone grim and epic.
- Work in small PRs. Record notable decisions in `docs/decisions/NNNN-title.md`.
