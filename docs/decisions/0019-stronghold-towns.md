# 0019: Stronghold towns as places

Date: 2026-12-07

## Decision
- **The stronghold window is the town itself, the way Heroes 4 shows a town.** It fills the screen: the faction's sky with drifting clouds, the town's ground, its walls, Saša's painting of the keep (`ST-<faction>`) on a rock in the middle, and every building the stronghold has raised standing on its own plot. A building that is not built is not there. When one is built the window closes its panel, the building rises out of its own dust with a faction flourish (a pillar of holy light, a blue one for Space Marines, an Ork explosion, a burst of warp fire) and the screen shakes a little. Then its braziers burn, its chimneys smoke, warp lights pulse and Waaagh! lightning crackles, and now and then crows (burning skulls for Chaos) cross the sky.
- **Plots, as in Heroes 4.** Eight plots (`tools/town/layout.py`): the keep, the shrine of powers, the treasury, the relic vault and one per dwelling tier. The two dwellings of a tier share a plot, because a stronghold raises only one of them. The Great Shrine grows out of the Shrine on the same plot. The walls are drawn behind everything.
- **Clicking a building opens what it is for**: a dwelling opens recruiting, the keep opens the build list, the vault its relics, and the shrine, treasury and walls say what they do (the shrine also whether the hero standing there can study). Hovering shows the building's name on a plaque. The bottom bar holds the garrison and the visiting hero and the buttons Build, Recruit, Heroes, the vault and Leave, with keys B, R, H, V and Esc; the lists open as panels over the town.
- **Every building is a 3D model rendered into a picture, until Saša paints it.** `tools/town/` builds the 48 buildings (12 per faction) from simple parts in Blender's Python module, each faction with its own materials, light, fog and sky (`styles.py`), and renders the empty town and each building alone with the same camera, its shadow on the ground. `finish.py` paints the renders over (a Kuwahara filter, sharpening, a warm and cool grade, canvas grain), crops them and writes `assets/gen/town/` and `scripts/ui/town_layout.gd` (where each picture goes, its foot, its draw order, where its fires, smoke, glows and sparks are). The game draws them in order from far to near.
- **Saša's paintings replace the renders one by one.** The art list now asks for each building as a cut-out exterior on light grey, seen from the front and a little from one side from about 25 degrees above (`B-<faction>-<building>`, 44 cut-outs and 4 wide pictures of the walls). `tools/art/import_painted.py` cuts one out into `assets/art/buildings/<faction>_<building>.webp`, and `TownScene` stands it on its plot's foot instead of the render, at the plot's width. The walls' painting is only for the build card; the town keeps its rendered walls. The fires of a render are not put on a painting, which has its own firelight. The town-screen backdrops (`SS-`) are dropped from the list: the town is now built from the keep, the buildings and the rendered ground.
- **Effects come from pixelfx through the shared pipeline (decision 0018)**: `tools/fx/sets/town.json` lists the town's flames, glows, sparks, build bursts, dust, crows and skulls. Smoke and the rolling dust of a rising building are drawn in code.
- **Buildings stand 1.35 times life size** (`BUILDING_SCALE`), as town screens draw them, so they read beside the painted keep.

## Why
- Saša asked (2026-12-07): towns need their own graphics for their buildings, and buildings must be built in space as in Heroes 4.
- The keep paintings are the best pictures of a stronghold we have, so the town is built around them.
- Rendering from 3D models gives every building now, all from one camera and one light, so they sit together; and it gives the exact plots and feet that Saša's paintings later stand on.
- Blender's Python module runs in the cloud with no window (`pip install bpy==5.3.0`, Python 3.13); a town renders in about four minutes on four cores.

## Known gaps
- The rendered buildings are simple shapes next to the painted keep; they are stand-ins until the `B-` paintings arrive.
- The keep painting is seen from higher up (about 45 degrees) than the rendered town (about 12 to 25 degrees).
- Seen only in screenshots at 1600 × 900 under xvfb, not yet on a real Windows PC.

The town came alive in decision 0024: lit windows, the garrison on the roads, banners, the keep smoking, the sky.
