# 0018: Effects from pixelfx, battle models and an animated world map

Date: 2026-12-07

## Decision
- **Effects come from pixelfx, baked into sprite sheets.** pixelfx (https://github.com/patch-gg/pixelfx, MIT, pinned at commit 5294518) draws pixel-art effects in JavaScript. The game cannot run JavaScript, so `tools/fx/import_pixelfx.py` fetches pixelfx and runs `tools/fx/export_sheets.mjs` (node, no npm packages), which renders every effect listed in `tools/fx/sets/*.json` into `assets/fx/`:
  - `<name>.png`, the colour frames in a grid, drawn crisp (nearest filter, normal blend);
  - `<name>_light.png`, the effect's light, drawn smooth and added onto the picture; at half size by default, each pixel the brightest of the four it covers (light is soft, and this is a quarter of the video memory);
  - `<name>.json`, frames, columns, frame size, fps, loop, the pivot, how big the game draws it and, for effects that strike, pixelfx's act timing (wind-up, the moment of each hit with its freeze, shake and push).
  - Each set entry names the pixelfx effect, a palette (dark to bright), options, fps, how much of a one-shot to keep, a crop, and a body. pixelfx paints some effects on its own grey dummy; `"body": "none"` keeps only the light, sparks and smoke, and `"card:W:H:#colour"` gives a card-shaped body that burns away.
  - Nothing in `assets/fx/` is edited by hand: change a set and run the importer again. `assets/fx/NOTICE.md` carries the MIT text, and the Credits panel names pixelfx.
  - One set per area: `battle.json` (59 effects), `map.json` (8), and the stronghold thread's `town.json`. All 67 sheets of battle and map together are 55 million pixels, about 220 MB of video memory if every one were loaded at once; a battle loads only the sheets its armies and heroes can use, and frees them when it closes (`FxSheet.forget`).
- **Playing them.** `scripts/ui/fx_sheet.gd` (FxSheet) reads a sheet and draws one frame of it; it can also play one as a node. `FxLayer.sheet(name, at, options)` plays one among the drawn effects of a screen, following a moving figure if asked, and `FxLayer.freeze` holds every effect for a hit-stop. `scripts/ui/fx_recipes.gd` (FxRecipes) is the one table of which effect plays when:
  - a melee blow by the unit's weapon sound (blade, chainsword, choppa, power fist, claw), a shot by its gun (muzzle flash, bolt or plasma or gauss or rocket in flight, the hit; flamers stretch a flame from muzzle to target);
  - a power by the colour family of its discipline (holy gold for Acts of Faith, blue for the Librarius, gold command for Rites of Battle, green for the Waaagh!, warp violet for Chaos), with its own look for powers that should look like themselves (an orbital lance, a falling star, a vortex);
  - deaths: machines and the biggest units explode, a stack slain by gauss weapons disintegrates, a hero's soul rises; everything else chars and fades.
- **On the battlefield** a blow has a wind-up, then a lunge timed so that the effect's hit lands as the attacker reaches its target, a hit-stop of the length pixelfx gives that hit (every tween and effect stops for a moment), a shake and a push. Shots and orbs fly from shooter to target; jump-pack units rise on two jets and land in dust; heavy units kick up dust at every step.
- **Battle models.** A unit or hero with a pose sheet stands on the battlefield as its figure instead of its card. Pose sheets are the `BM-*` images of `docs/art` part 4b: five poses in one row (idle, move, attack, hit, destroyed), facing right, feet on one line, plain light-grey background. `tools/art/import_figures.py` cuts them out (rembg, or `--plain` for a flat background), splits the poses at the widest gaps, gives all five one scale and one ground line, and writes `assets/art/figures/<id>_<pose>.webp`. `Art.figure(id)` finds them (`id` is a unit id or `hero_<class>`); a missing pose falls back to idle. The battlefield switches poses as the figure marches, strikes, is hit and falls, turns it to face where it goes, and lets it breathe while it waits. Until a sheet exists, the card is drawn as before.
- **The world map moves.** A marching hero bobs in step and rocks a little under a swallow-tailed pennant in its faction's colour with its emblem; the pennant streams back on the march and stirs slowly at rest. A hero class with a pose sheet stands on the map as that figure on a small base instead of its medallion. Taking a cache throws gold sparks, a relic stands in a beam of light, a shrine raises a pillar of light, a captured site shines, a level gained flashes over the hero once its new skill is chosen, a teleport (Gate of Infinity, Da Jump) leaves in a warp flash and arrives in another, and a march power wraps the hero in its family's glow. A visit's effect shows for a moment before its message covers the map (not without a screen, as in the headless tests); the march is still under way then, so the turn cannot be ended. A level-up does not wait: a pause there let the turn move on before its window opened. Now and then a few crows cross the map.
- **Review tools**, not part of the game or the tests: `tools/dev/film_battle.gd` films a battle between two computer sides, `tools/dev/film_map.gd` films the map's animation; both save frames for ffmpeg.

## Why
- Saša asked, 2026-12-07, for models and graphics of the world and of battles, with animations of movement, combat and spellcasting, using pixelfx.
- pixelfx's MIT licence allows shipping its output in a public repository and in the game. Baking keeps the game free of a JavaScript runtime, and the sheets load like any other picture.
- Recolouring one shared library by palette gives every faction its own look of the same quality, and a set file keeps each effect's choices in one readable place.
- Real figures need paintings made for it: cut-outs of the existing card paintings are scenes, not figures, and do not read as models. The importer, the poses and the drawing are built and tested now, so a painted sheet only has to be dropped in and imported.

## Fixes found on the way
- The map's effect layer had no size, and Godot culls a Control by its own rectangle: marching dust, embers and effects vanished whenever the map's top-left corner was off-screen. The layer now spans the map.
- A cache or relic is gone from the map once taken, so the sound and effect of a visit now read the object before the hero steps on it (the cache's pickup sound never played before).

## Known gaps
- No battle model is painted yet: the figures were tried with stand-in sheets cut from existing paintings, which were not committed.
- Not yet seen on a real Windows PC; how smoothly a big battle runs there with many effects is not measured.
- The stronghold's effects belong to the stronghold thread (`tools/fx/sets/town.json`).
