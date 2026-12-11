# Crusade of Embers

Private hotseat turn-based strategy game in the Warhammer 40,000 setting, inspired by the hero-and-town genre (adventure map, strongholds, heroes who grow powerful). Godot 4.5, GDScript, Windows build made by GitHub Actions. Non-commercial fan project.

## Read first
- `docs/game-design.md`: what the game is and what is in or out of the alpha.
- `docs/battle-interface.md`: the contract between the map game and battles. Read this before touching battles.
- `docs/decisions/`: short records of decisions and why (one file per decision).

## Layout
- `data/*.json`: all game content (factions, units, hero classes, skills, powers, artifacts, sub-factions, buildings, map objects). Balance changes go here, not in code.
- `data/maps/*.json`: maps. `tools/make_map.py` generates the symmetric starter map.
- The campaign: `scripts/core/campaign.gd` (rules: chapters, hero carry-over, story objectives, Legends, story texts), `data/campaign.json` (its rules data, units and map objects), `data/campaign_script.json` (every story text), `scripts/ui/campaign_ui.gd` and `campaign_screen.gd` (its screens), `tools/campaign/` (map generator, script renderer, guard report, the campaign played by two computers). Its rules tests are `tests/campaign_tests.gd`, run by `run_tests.gd` as `test_campaign`; its part of the UI smoke test is `tests/ui_campaign.gd`. `docs/campaign/` holds the briefs and the readable script; start with its README.
- `scripts/core/`: rules. `GameState` owns all state as plain Dictionaries; no UI code here. `Powers` holds the rules of hero powers for every kind of battle; `HeroStats.EFFECT_KEYS` is the one list of effects that skills, titles, boons, sub-factions and artifacts may use.
- Neutral monsters (decision 0023): `data/neutrals.json` lists the four families (units by tier, boss), how guards grow each week and how a beaten boss rises again; their units are in `data/units.json` (`"faction": "neutral"`, `"family"`), their bosses' rules are traits in `data/tactics.json`, played by `scripts/core/monsters.gd` (Monsters) in both kinds of battle. Guards on a site, cache or relic find work like a lair's (`GameState.is_guarded`). A map object says what relic a lair holds (`"artifact"`) and, in the campaign, how strong its boss is (`"boss_pct"`, set per chapter in `tools/campaign/make_maps.py`); `guard_report.gd -- chapter=N only=<type>` measures one kind of lair quickly.
- `scripts/core/ai_player.gd`: the computer player. Its settings are `data/ai.json`; `docs/ai-opponent.md` explains both. `scripts/ui/ai_turn.gd` shows its turn.
- `scripts/ui/`: screens built in code (`main.gd` flow, `map_view.gd` drawing, `town_window.gd`, `hero_window.gd`, `ui_kit.gd` theme).
- Battles: `scripts/core/tactical_battle.gd` (rules of the played battle on the hex battlefield), `battle_ai.gd` (commands guards, computer players and automated sides), `tactical_resolver.gd` (plays one with nothing on screen), `auto_resolver.gd` (quick battle, forecasts). `scripts/ui/tactical_scene.gd` is the battlefield screen, `battle_scene.gd` the quick battle's summary. Battlefield numbers: `data/tactics.json`.
- `tests/run_tests.gd`: rules tests. `tests/tactical_tests.gd`: rules tests for played battles. `tests/ui_tactical.gd`: plays battles through the battlefield screen. `tests/ui_smoke.gd`: drives the real UI through a short game. `tests/ui_fuzz.gd`: plays whole games through the UI with random clicks, saves and loads; fails on any script error.
- `tests/ai_tests.gd` and `tests/ai_smoke.gd`: the computer player, headless and through the UI.
- The interface look (decision 0017, `docs/ui-design.md`): `tools/ui/make_ui.py` forges every frame, bar, button, ornament, top-bar icon and faction emblem into `assets/ui/` and writes `scripts/ui/ui_slices.gd`; `scripts/ui/forged_box.gd` draws a piece; `scripts/ui/ui_kit.gd` (UIKit) holds the theme, fonts, colours and one function per piece. Screens use UIKit's pieces, not their own StyleBoxFlat. Never edit `assets/ui/` by hand: change the forge and run it again.
- Effects from pixelfx (decision 0018): `tools/fx/sets/*.json` lists which pixelfx effect, palette and timing each named effect uses (one file per area: battle, map, town); `tools/fx/import_pixelfx.py` bakes them into `assets/fx/<name>.png`, `<name>_light.png` (additive) and `<name>.json`; `scripts/ui/fx_sheet.gd` (FxSheet) plays or draws them, `FxLayer.sheet` plays one on a screen, and `scripts/ui/fx_recipes.gd` (FxRecipes) says which weapon, power, death and map event plays which. Never edit `assets/fx/` by hand.
- How battles and the map feel (decision 0022): `scripts/ui/stage_cam.gd` (StageCam) shakes and zooms the battlefield, `scripts/ui/fx_numbers.gd` (FxNumbers) pops damage numbers, stamps, the round banner and the turn marker, `scripts/ui/map_ambience.gd` (MapAmbience) spawns the map's ash, smoke, glows, bubbles and lightning; the effects themselves are FxLayer's.
- The stronghold town (decision 0019): `scripts/ui/town_scene.gd` (TownScene) draws the town like Heroes 4: sky, ground, walls, the keep painting and each built building on its plot (`tools/town/layout.py`), rising out of dust when built; `scripts/ui/town_window.gd` puts the bars and the Build, Recruit, Heroes and vault panels over it. `tools/town/` renders the 48 buildings with Blender's Python module (`make_town.py`; models in `models_<faction>.py` from `kit.py` and `parts.py`; light, fog and materials in `styles.py`), and `finish.py` paints the renders into `assets/gen/town/` and writes `scripts/ui/town_layout.gd`. A painting of a building (`assets/art/buildings/<faction>_<id>`, cut out by `tools/art/import_painted.py`) replaces its render on the plot. Never edit `assets/gen/town/` or `town_layout.gd` by hand.
- Towns and the map that live (decision 0024): `scripts/ui/glow_pass.gdshader` lights the windows and fires of any picture drawn twice (town pieces, map sites and strongholds); `scripts/ui/town_life.gd` (TownLife) walks the garrison along the town's roads, flies the wall banners, smokes the keep and fills the sky, placing everything with the town renders' camera (`TownLife.project`); `scripts/ui/map_life.gd` (MapLife) stands each lair's guards outside it, wheels birds over lairs, moves the sludge (`sludge_shimmer.gdshader`) and sends dust devils over the plains. `tools/dev/film_town.gd` films the towns.
- Art and animation (decision 0016): `scripts/ui/art.gd` finds a picture by kind and id (painted `assets/art/` first, code-drawn `assets/gen/` as the fallback; for icons and emblems the forged `assets/ui/` comes first). `tools/art/painted.json` says which painting feeds which file; `tools/art/import_painted.py` makes them. `scripts/ui/fx_layer.gd` draws dust, smoke, embers, flashes and fire on the battlefield and the map; `split_art.gd` shows the two armies' paintings when a battle opens. Battle models (decision 0018): `tools/art/import_figures.py` turns a pose sheet `BM-<id>.png` into `assets/art/figures/<id>_<pose>.webp` (idle, move, attack, hit, death); `Art.figure(id)` finds them, and the battlefield (and the map, for `hero_<class>`) draws the figure instead of the card or medallion. Until a unit's sheet is painted, the battlefield uses the figure cut out of its painting (decision 0020): `tools/art/cut_figures.py` writes `assets/art/cutouts/<id>.webp` and `<id>_mask.webp` and `scripts/ui/cutout_table.gd` (facing and squad size from `tools/art/cutouts.json`); `Art.cutout(id)` finds them; `scripts/ui/figure_rig.gd` (FigureRig) draws either kind of figure, bends it into every pose in code and stands up to three to a squad. Never edit `assets/art/cutouts/` or `cutout_table.gd` by hand.

## Commands
```
godot --headless --path . --import                          # after adding a class_name script
godot --headless --path . -s res://tests/run_tests.gd       # rules tests
godot --headless --path . -s res://tests/tactical_tests.gd  # rules tests for played battles
godot --headless --path . -s res://tests/ui_smoke.gd        # UI smoke test
godot --headless --path . -s res://tests/ui_tactical.gd     # plays battles through the battlefield screen (add -- shots=DIR under xvfb for screenshots)
godot --headless --path . -s res://tests/ai_tests.gd        # computer player: rules tests and whole games
godot --headless --path . -s res://tests/ai_smoke.gd        # computer player through the UI (takes shots=/dir like ui_smoke)
godot --headless --path . -s res://tests/ui_fuzz.gd -- games=2   # random full games through the UI with save/load; slow (minutes per game), not in CI
xvfb-run -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tests/ui_smoke.gd -- shots=/tmp/shots   # screenshots
godot --headless --path . --export-release "Windows Desktop" build/windows/CrusadeOfEmbers.exe
python3 tools/audio/import_music.py --src DIR     # cut licensed music (tools/audio/music_sources.json) into loops + credits
python3 tools/campaign/make_maps.py                         # rebuilds the campaign maps in data/maps/cindrael_*.json
python3 tools/campaign/render_script.py --out /mnt/project-files/design/campaign   # checks the story texts and writes docs/campaign/chapter-*.md
godot --headless --path . -s res://tools/campaign/guard_report.gd | grep -v "^Godot Engine" > docs/campaign/guard-report.md   # how hard each campaign map's guards are
godot --headless --path . -s res://tools/campaign/computer_report.gd | grep -v "^Godot Engine" > docs/campaign/computer-report.md   # two computers play the whole campaign, every pairing (about five minutes); after changing a campaign map, data/ai.json or ai_player.gd; "-- pairs=sororitas:orks days=40" for a quick look, "relics=0" for the same campaigns without the guards' relics, "seed=2" for other dice
godot --headless --path . -s res://tools/balance_report.gd > docs/balance-report.md   # after any balance change
godot --headless --path . -s res://tools/tune_costs.gd     # suggests fair unit prices
godot --headless --path . -s res://tools/tune_costs.gd -- alt   # fair prices for the alternate dwelling units
godot --headless --path . -s res://tools/ai_report.gd | grep -v "^Godot Engine" > docs/ai-report.md   # computer against computer, every faction pairing; after changing data/ai.json or ai_player.gd (then the campaign's computer report too)
godot --headless --path . -s res://tools/skirmish_report.gd | grep -v "^Godot Engine" > docs/skirmish-report.md   # hero class match-ups in the Skirmish stages; "-- brief n=100 stage=2" prints one stage's class averages quickly
godot --headless --path . -s res://tools/tactical_report.gd | grep -v "^Godot Engine" > docs/tactical-report.md   # the same match-ups played on the battlefield by the battle AI, beside the quick battle; add -- range_full=5 (any rule in data/tactics.json) to try a value
godot --headless --path . -s res://tools/neutral_report.gd -- late | grep -v "^Godot Engine" > docs/neutral-report.md   # how hard each skirmish guard and boss is at moments of a game; after changing neutral units, data/neutrals.json or the skirmish map; "-- only=plague_rift n=20" for a quick look, "played" adds battlefield runs
godot --headless --path . -s res://tools/power_report.gd | grep -v "^Godot Engine" > docs/power-report.md   # what each class's powers are worth; add "-- base" for the class table with powers held back
python3 tools/art/make_art.py relics    # relic and power icons after adding an "icon" in data/artifacts.json (then --import)
python3 tools/art/import_painted.py     # Saša's paintings (named by asset id, in /mnt/project-files) to assets/art, per tools/art/painted.json; then --import
python3 tools/art/import_settings.py    # lossy WebP and mipmaps for assets/art, then --import again (keeps the build small)
python3 tools/fx/import_pixelfx.py      # bakes the pixelfx effects listed in tools/fx/sets/*.json into assets/fx (needs git and node); then --import
python3 tools/art/import_figures.py     # pose sheets BM-<id>.png (in /mnt/project-files or --src) to assets/art/figures; then --import
python3 tools/art/cut_figures.py --sheet /tmp/cuts.jpg   # battle figures cut from the unit and hero paintings (BiRefNet, 8 GB, ~20 s a painting); then --import, import_settings.py, --import
xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 -s res://tools/dev/film_figures.gd -- out=/tmp/figs ids=boyz,seraphim,hero_captain   # figures up close through every animation
xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 -s res://tools/dev/film_battle.gd -- out=/tmp/film a=librarian b=weirdboy   # films a battle frame by frame (tools/dev/film_map.gd films the map's events, tools/dev/film_map_life.gd its life and camera); join with ffmpeg
python3 tools/ui/make_ui.py             # forges the interface pieces into assets/ui and writes scripts/ui/ui_slices.gd (needs numpy and Pillow); then --import
uv venv -p 3.13 /tmp/bpyenv && uv pip install --python /tmp/bpyenv/bin/python bpy==5.3.0 scipy Pillow   # Blender as a Python module, for tools/town
/tmp/bpyenv/bin/python tools/town/make_town.py --faction orks   # renders one town (about 4 min on 4 cores); --preview for a quick look, --only base,dwelling_1 for a part
python3 tools/town/finish.py [--faction orks]   # paints the renders into assets/gen/town and writes scripts/ui/town_layout.gd; then --import
xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/town_shots.gd -- out=/tmp/tshots factions=orks   # a town empty, built, hovered, with the build panel and a building rising
xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 -s res://tools/dev/film_town.gd -- out=/tmp/townfilm factions=chaos secs=10   # a built town's life frame by frame (stills=1 for a few frames); join with ffmpeg
```

## Rules for working here
- Keep game rules in `scripts/core` and keep them headless-testable. UI only calls GameState methods.
- Add or update a test in `tests/run_tests.gd` for every rules change (`tests/tactical_tests.gd` for the battlefield). All four test scripts in CI must pass before pushing.
- After changing `data/tactics.json`, the battle AI or battlefield rules, regenerate `docs/tactical-report.md` and read it (decision 0012).
- After UI changes, take screenshots with the xvfb command and look at them.
- After changing units, skills or battle math, regenerate `docs/balance-report.md` and keep faction pairs within 90-110% (see `docs/decisions/0002-balancing-pass.md`).
- After changing `data/campaign.json`, `data/campaign_script.json`, a brief in `docs/campaign/briefs/` or the map tool, run the first three campaign commands above (maps, script, guard report) and read what they print (see `docs/decisions/0013-campaign.md`). When a map has changed, run the fourth as well: it shows whether the computer still gets through every chapter. Story texts keep each faction's voice; `docs/campaign/README.md` says how.
- Save files are `var_to_str(GameState.data)`. Bump `GameState.SAVE_VERSION` when the data shape changes.
- GDScript gotchas we hit: functions that can return null need `-> Variant`; values read from Dictionaries need explicit types (`var x: float = d["k"]`), because warnings are errors for `:=` on Variants.
- Music by other composers must be listed in `tools/audio/music_sources.json` with its licence; never use NoDerivatives (ND) licences or ones that forbid shipping the files inside the game (the repo is public). The cloud can download from GitHub but not from most music sites.
- After changing powers, hero classes or their skills, regenerate `docs/skirmish-report.md` and keep every class average within 35-65% (decisions 0007 and 0008).
- Lore: use established Warhammer 40,000 names for factions, units and places; invented hero names are fine. Keep the tone grim and epic. Powers and artifacts carry a `lore` field (`canon`, `unverified`, `invented`): set it honestly, and list the source in decision 0008 or 0009.
- Work in small PRs. Record notable decisions in `docs/decisions/NNNN-title.md`.
