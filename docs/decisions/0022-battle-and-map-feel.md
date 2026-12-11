# 0022: How battles and the world map feel: camera, numbers, the life of the land

Date: 2026-12-09

## Decision
All of this is drawn in code over the existing art and the pixelfx sheets of decision 0018; no new pictures were needed.

**On the battlefield**
- **A camera on the stage.** `scripts/ui/stage_cam.gd` (StageCam) moves the battlefield's stage, never the panels around it. A blow adds "trauma"; the shake is its square, wanders smoothly (noise, not random jumps), leans along the blow and rolls a little, and dies away in about half a second. Heavy hits, kills, the last blow and powers going off add a quick zoom toward the spot that eases back. It runs through the hit-stop, so the freeze on contact still shakes.
- **Numbers that pop.** `scripts/ui/fx_numbers.gd` (FxNumbers) draws the damage over a struck unit: it swells past its size in a blink, settles, and falls away toward the side the blow pushed it; the heavier the blow (its share of the unit's health), the bigger and longer. A heavy blow's first instant is white-hot. "N slain" is a smaller second line. A destroyed stack gets DESTROYED slammed over it, a fallen hero FALLEN. A new round opens with its banner across the field. A gold chevron bobs over the unit whose turn it is, and a ring of light runs out from its feet.
- **New effects in FxLayer** (`scripts/ui/fx_layer.gd`), used by both screens: a ring running over the ground, a rune circle under a caster, motes spiralling in as a power gathers, forked lightning, spent shell cases that bounce, scorches and blood on the ground that stay, a burning wreck that keeps smoking, columns of smoke leaning on the wind, ash flakes, low banks of smoke, bubbles on sludge, and a light trail behind any round in flight.
- **Fire as a squad fires.** Besides the shot that lands, a squad sends more rounds from across its ranks (one more for every six models, up to four), some hitting and some kicking up dirt around the target, each with its muzzle flash and trail. Bolters, shootas and heavy guns throw out cases.
- **The field remembers.** Blasts leave scorches; a machine or big unit destroyed leaves a burning, smoking wreck. Smoke rolls low over the ground under the fighting, and ash drifts down with the embers.
- **Powers.** The caster rises, runes burn open on the ground under them, light spirals in (a psyker crackles with the warp), a ring of force runs out as the power is released, and each target gets a ring on the ground, a scorch for a blast, its number, and the field lurches toward the first one struck.
- A second FxLayer lies under the tokens (rings, rune circles, scorches, smoke banks), so a ring on the ground never covers a figure. The figure drawing (`_paint_token`, `_paint_figure`) is untouched; it reads the same token state (flash, pose, lean) as before.

**On the world map**
- **Marching.** A hero's token walks the hexes it is given at a steady pace (about seven hexes a second), one after another, and eases round corners instead of catching up hex by hex. It hurries when it falls behind (the computer's quick turns). The march waits for the token, at most 0.3 seconds a step and never without a screen, so the headless tests run as fast as before. A teleport and other far jumps land at once.
- **Camera.** It glides after a marching hero, keeping it inside the middle of the open field, instead of jumping to centre it; a hero far outside the view (another hero's turn) is still brought back at once. The mouse wheel's zoom eases and keeps the point under the mouse in place; the keyboard pan gathers speed and coasts to a stop.
- **The life of the land** (`scripts/ui/map_ambience.gd`, MapAmbience): ash drifts down on a slowly turning wind with now and then a live ember; smoke climbs and leans from every fire painted on the sites and strongholds in sight; shrines, tombs, relic houses, plague pits and lairs breathe a soft glow in their own colour with motes rising (gold, pale blue, green, violet); forges throw sparks; plague pits and the toxic sludge bubble; sites fly a rippling flag in their holder's colour, held strongholds a bigger banner with the emblem; and every half a minute or so lightning flickers far off over the whole sky, striking down out on the shroud when some is in view. All of it is spawned only inside the camera's view.

## Why
Saša asked (2026-12-09) for as many animation and graphics changes as possible before the next play-test, while the paintings are still being made. The coordinator's brief: camera shake on big hits, hit flashes, damage numbers, richer power and death effects, projectile travel, turn and selection feedback in battle; ambient life (smoke, fires, flags, weather, sludge) and smoother hero marching and camera on the map; keep performance sane.

## Performance
- Every effect is plain data drawn with a few soft-texture rectangles; FxLayer keeps at most 900 live particles. The map spawns only inside the view and only for places in sight. Scorches are capped at 60 per battle.
- Not yet measured on a Windows PC.

## Review tools
`tools/dev/film_map_life.gd` films a long march, the camera gliding after it, then the camera over the sludge and the lairs with zooms; `tools/dev/film_battle.gd` (decision 0018) films a battle. Neither is part of the game or the tests.

## Known gaps
- Not seen on Windows yet; how smooth a big battle with many effects is there is not measured.
- No sound for the far lightning (there is no thunder in the sound set).
