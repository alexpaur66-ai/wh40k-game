# 0054: A stronghold that holds together and lives: paving, camps, every building in view, more walkers

Date: 2026-12-12

## What was asked
Saša, 12 December, after the evening build: the strongholds should join their built buildings better; the troops walking in the towns (decisions 0024 and 0043) are a wonderful idea and can be taken further; more units in fights by their numbers (decision 0035) is wonderful too. Later the same night, from the coordinator: in a fully built town the big dwelling paintings hide most of the relic vault and the treasury.

## What was wrong
- Each building stood on its own patch of ground. The painted ground (decision 0026) had a road to most plots and a worn ring round each, but nothing joined one building to the next, and a building that rose came up out of bare earth.
- An empty stronghold was a bare plain with the keep at the back.
- Walkers came and went between the gate and the dwellings in front only, a few squads at a time; the troops ready to muster, the machines and the jump troops a town raises were nowhere.
- A garrison of 60 stood as one squad picture, the same as a garrison of 3.
- In a fully built town, with Saša's paintings, only 19 to 33% of the relic vault, 31 to 45% of the treasury and 29 to 68% of the shrine of powers showed between the dwellings in front (measured over the four factions' paintings at the size `TownScene.place` draws them).

## Decision
**The town's fabric** (`scripts/ui/town_fabric.gd`, `town_fabric.gdshader`; one ground-wide pass that traces each pixel back to the ground with the town camera). Every standing building has a paved court at its foot and a street to the main road; neighbouring plots are joined by a lane once both stand (`TownFabric.LANES`); the main road and the yard before the keep are always paved. All of it is one shape, its joins melted together, edged by a kerb and a trodden ring, in the faction's own paving: flagstones in courses for the Sisters, bolted ceramite plates for the Space Marines, riveted deck plates with rust, mud and hazard-striped kerbs for the Orks, black slabs split by glowing cracks for Chaos. The paving takes its light and shade from the painted ground under it, so it sits in the same picture. Each building's foot is shaded. Lamps stand along the streets (candle stands, lumen posts, fire barrels, spiked braziers) with their light pooled on the stones, and pennants (chains of skulls and rags for Chaos) hang across the main road. When a building rises its court spreads from its foot and its street is laid from the main road to it in under three seconds, and the lamps along it light once it reaches them.

**Camps on empty plots.** Until a building rises, one of Saša's painted map objects (`assets/art/objects`) stands on its plot: supply caches, roadside shrines, memorials, wells and hymnal walls for the Sisters; caches, a sergeants' post, a gun emplacement, a redoubt for the Space Marines; feral camps, a bonfire, a tank wreck, broken pipes and a skull pile for the Orks; fields of staves, a waystone, a burning crater, iron graves and a dead tree for Chaos (`TownFabric.CAMPS`). A young stronghold is a camp waiting to become a town. When a building rises, its camp fades into the dust.

**Every building in view.** The plots moved (`tools/town/layout.py`): the treasury to the right of the keep (x 35.5, y 128), the relic vault behind the fourth dwelling (31, 83), the fourth dwelling further out (39.5, 80), the first dwelling and the shrine of powers a little out to the left ((-36, 73) and (-37, 110)); the dwellings of tiers 2 and 3, the keep and the faction building of decision 0050 stay. With Saša's paintings of a fully built town every building now shows at least 79% (relic vault 85 to 93%, treasury 82 to 95%, shrine 84 to 98%, the fourth dwelling 79 to 83%, the faction building unchanged at 82 to 87%), and all of them stand inside the 1600 pixel width. The places were found by a search over plot positions that scored the paintings' own masks, drawn far to near, kept the dwellings in front, kept 6.5 m clear of the places where the garrison and the visiting army stand (decision 0043) and stayed near the old town. The roads in `layout.py` follow (a road to the relic vault, which had only a beaten track), and `make_town.py --only base,ground,props` and the moved buildings, `finish.py` and `make_ground.py` were run again, so the painted ground and the rendered stand-ins match. The walkers' doors (`TownLife.DOORS`) moved with their plots.

**More life** (`scripts/ui/town_life.gd`).
- Walkers go between every standing building and the gate or the keep, along the lanes between neighbours, in more squads as the town grows (one, and one more for every two buildings, up to five).
- Troops ready to muster (`town["available"]`, which `TownWindow.refresh` hands to `TownMuster.set_troops`) wait in bands before their dwelling's door, drilling: one band, and one more for every 8, up to four. When they are taken the extra bands march off down the road to the gate.
- A patrol of four of the garrison's first troops marches in step from the gate round the yard and back out, every 32 to 55 seconds.
- A machine the town musters (an Exorcist, Paragon Warsuits, a Dreadnought, a Land Raider, a Deff Dread, Killa Kans, a Helbrute, a Defiler) rolls out of its dwelling and down the main road to the gate every 40 to 70 seconds, raising dust.
- Jump troops (Seraphim, Assault Intercessors, Stormboyz, Raptors) leap from door to door or to the keep every 14 to 26 seconds, jets burning, with a shadow on the ground under them and dust where they land.

**Hosts in the town** (`scripts/ui/town_muster.gd`). The garrison's and the visiting army's stacks stand as hosts of up to 12 pictures by their numbers (`FigureRig.host`, decision 0035: three to a picture, one for the big ones), and a stack that grows or shrinks redraws.

Nothing is saved and no rule changes; `SAVE_VERSION` stays.

## Checks
- `tests/ui_town_fabric.gd` (run by `ui_smoke.gd` while the stronghold is open): for each faction, the young stronghold camps on its empty plots and lights its main road; a dwelling that rises takes its camp's place and lays its court; the grown town paves every building, its streets and lanes, and lights them; every building of the grown town takes the hover at 45 or more of 144 points spread over its picture (59 to 101 on the new plots; on the old ones the relic vault took 6 to 19, the treasury 34 to 44, the shrine of powers 22 to 49) and stands on the screen; troops waiting make bands and march off when taken; 60 of the first troop stand as a host; a patrol marches out whole, a machine rolls out, and the walkers keep walking.
- `tools/dev/fabric_shots.gd` takes stills of each town young, grown, rising and alive.
