# 0024: Towns and the world map that live, as in Heroes 4

Date: 2026-12-10

## Decision
Everything here is drawn in code over the pictures we have (Saša's paintings, the rendered buildings, the battle figures and the pixelfx sheets); no new pictures were needed. It builds on the town of decision 0019 and the map's ambience of decision 0022.

**Lit windows and fires glow and flicker, everywhere.** `scripts/ui/glow_pass.gdshader` draws a picture a second time, added on top of it, keeping only its own bright, saturated pixels (windows, stained glass, braziers, forges, warp lights) with a soft halo bled round them; each window-sized patch breathes slowly with a quick flutter over it, so no two windows flicker together. Nothing is marked by hand: whatever the painter or the renderer lit, glows. Sunlit stone and white highlights are not saturated enough to count. The same pass lights the keep paintings and the buildings in the towns, and the paintings of the sites and strongholds on the map.

**The town is a stage of pieces.** `TownScene` (`scripts/ui/town_scene.gd`) now puts each picture (the ground, the walls, the keep, each building) in its own `Piece` node on a stage, far to near, each with its glow pass as a child, so a nearer building hides a farther one's glow, and a building's flames belong to it (a passer-by in front of it hides them). Clicks, hover, rising out of the dust and the build flourish work as before.

**The life of the town** (`scripts/ui/town_life.gd`, TownLife), in the town's own world: the camera the buildings were rendered with (`tools/town/scene.py`: at 24 m, pitched 12.5 degrees down, a 30 mm lens) is used again to stand things on the ground, so each is the right size where it stands and goes behind the buildings in front of it.
- **The garrison.** Two sentries of the stronghold's first troops stand by the braziers at the gate and turn about now and then. Bands of the units the stronghold musters walk its roads (the main road and each plot's road, `tools/town/make_town.py`) between the gate, the foot of the keep and the dwellings and relic vault whose buildings stand, and go in at the doors; a building's own troops walk to and from it. A unit whose painting shows one model walks as two or three in file; a painting of a squad walks as one band. They are the battle figures cut from Saša's paintings (decision 0020), drawn and bent into a stride by `FigureRig`, in the dusk light of the faction's town. Only the near half of the town is walked, where they stand 40 to 70 pixels tall; on the far plots they would be specks. Machines and the Celestian shield wall (a block when small) do not walk. People are drawn 1.6 times life size, a little bigger than the buildings (1.35), as town screens do.
- **Banners** in the faction's colour with its emblem stream from the wall towers once the walls stand; the braziers at the gate burn (the render has their bowls but no flame).
- **The keep painting** smokes from its chimneys and pyres, glows round its fires and throws embers (fire and smoke points picked by eye on each `ST-` painting, `TownLife.KEEP`); the Space Marine keep's two lamps sweep the plain.
- **Servo-skulls** drift round the keep of an Imperial town, their eye a red light.
- **The sky.** A gunship crosses an Imperial sky now and then, a smoking Ork jet the Ork one, a winged daemon engine the Chaos one; searchlights sweep up from the Imperial walls; Ork tracer fire climbs into the sky; a warp rift pulses over the Chaos town; far guns flash beyond the hills; lightning strikes, red over Chaos. Ash drifts down on the wind, with a live ember now and then.

**The life of the world map** (`scripts/ui/map_life.gd`, MapLife), under the map's overlay so heroes and markers stay on top, spawned and drawn only inside the camera's view:
- **The guards stand outside their lair**, as the creature stacks of Heroes 4 do: the strongest stack of a lair, or of a guarded site, cache or relic find, that has a figure to draw (a battle model, else the cut-out). They breathe, turn to watch a hero who comes within a few hexes, and now and then rear up as if to strike. Remembered but out of sight, they stand faded; once the place is purged they are gone. `MapLife.guard_shown(obj)` says which stack shows.
- **Carrion birds** wheel over a lair whose guards still wait.
- **The sludge moves**: `scripts/ui/sludge_shimmer.gdshader` crawls thin veins of light over every toxic sludge hex, fading out before the hex's edge.
- **Dust devils** wander over the ash plains in sight on the wind, kicking up dust.

## Why
Saša (2026-12-10): "I want the towns and world to look alive and animated like Heroes 4." Heroes 4's towns and adventure map are never still: smoke, flags, fires, lit windows, creatures that move where they stand, birds. Graphics matter a lot to Saša, and the paintings for the towns' buildings are still to come, so the life is made in code over what exists and keeps working when the paintings arrive (the glow pass reads any picture; a painted building stands on the same plot).

## Performance
- The glow pass samples a picture 17 times a pixel where a picture is drawn; one full-screen town is a few million samples a frame, light for any GPU the game runs on. The map's glow pass and sludge shimmer cover only what is in view.
- A town has at most two sentries, three bands (up to nine walkers) and two servo-skulls; the map draws guards, birds and dust devils only inside the view.
- Not yet measured on a Windows PC.

## Review tools
`tools/dev/film_town.gd` films each faction's town fully built (`stills=1` for a few frames only); `tools/dev/film_map_life.gd` (decision 0022) films the map with the guards and the sludge.

## Known gaps
- The walkers are cut from the unit paintings, which show squads from the front: a band slides with a stride and a sway, it does not walk with its legs. A small painting of one trooper walking, per faction, seen from the town's camera, would read better; it is not on the art list yet.
- The keep's fire and smoke points are picked by eye; a new keep painting needs them picked again (`TownLife.KEEP`).
- Guards of the neutral units that have no picture yet (Plaguebearers, the Tyranid broods and others, decision 0023) do not stand outside their lairs until their art comes; a lair's escort with a picture stands instead.
- Roaming monsters (decision 0023, part 2) are not part of this: the guards stand where their lair is.
