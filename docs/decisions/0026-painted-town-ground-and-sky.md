# 0026: Painted ground and sky for the towns

Date: 2026-12-11. Status: done (overnight graphics work, piece 2). Builds on 0019 (stronghold towns) and 0024 (towns that live).

## Why

The town was the weakest screen in the game: the keep and the rendered buildings stood on a flat one-colour plane with smooth render hills, under a sky with cardboard spires. The four towns also looked alike apart from their tint. No new paintings were needed to fix it: the terrain paintings, the faction battle paintings and the town renders already hold everything.

## What

- `tools/town/make_ground.py` lays the terrain paintings (`assets/art/terrain`) on the town's ground in the town camera's perspective (the same camera as the Blender renders, so everything lines up), with mipmaps so the far ground does not shimmer. Two paintings per faction are mixed in broad patches, rubble from the hive-ruins painting gathers towards the walls and sides, the yard and roads are paved with the road painting (Orks get packed dirt and scrap), trodden earth spills along their edges, a beaten track runs to the relic vault, the plots are cleared, the ground darkens under the keep's rock, stones are scattered over the open ground, firelight pools round the gate's braziers and the keep's door, the edges of the picture sink into shadow, and the far ground and hills fade into the faction's haze. Chaos ground has fire in its cracks. The light and shade come from a render of the bare ground (`ground.png`); the keep's rock, braziers, statues and wreckage come from a render of them alone with their shadows (`props.png`). Both are new passes in `make_town.py`; the roads and yard are now in `layout.py` so both tools use the same ones.
- The sky is painted again per faction (a gradient, the sun's glow, high streaks) with a far skyline cut from the background of the faction's battle painting (`assets/art/screens/faction_<f>`: the Sororitas' burning cathedral, the Marines' fortress-monastery on its cliffs, the Orks' smoking ruins, the Chaos warp storm over a broken cathedral), laid along the horizon, blurred and drowned in haze. The far hills are cut down to a low ridge so the skyline shows over them.
- `scripts/ui/town_ground.gd` (TownGround) draws the sky in three layers that move at their own pace: high clouds drift slowly, the skyline stands still and a band of low haze rolls along its foot a little faster. It also gives the ground picture to TownScene. Every picture falls back to the older one (`<faction>_base`, `_sky`, `_clouds`) when the new one is missing, and a painting of the same name in `assets/art/town` would win over both.
- The four towns are pulled apart in colour: Sororitas warm gold and crimson at dusk, Space Marines cold blue stone under a pale sky, Orks rust and yellow under dirty green-brown smoke, Chaos black and red under violet warp light.
- The rendered stand-in buildings are relit to sit in the scene: a second sun behind the town edges roofs and towers in the faction's colour (it casts no shadow), and `finish.py` grades each building towards its town's colours and lays a thin rim of light along its top edges (`relight`).
- The light shifts a little from warm on the first day of each week to cold on the last (`TownGround.day_tint`, set by the town window from the game's day).
- The painted ground has no glow pass: its bright earth would flicker like windows.

## Cost

All of it is baked into four pictures per faction; the town draws three more quads a frame than before. Making them takes about 15 seconds a faction once the renders exist (`make_town.py --only ground,props` takes about 4 minutes a faction).

## How to look at it

`tools/dev/town_shots.gd` (every faction, empty and built) and `tools/dev/film_town.gd`. `make_ground.py --sheet /tmp/g.jpg` writes a contact sheet of the four grounds and skies without the game.

## Known gaps

- The skyline is one cut of the painting repeated along the horizon, every other copy mirrored; the haze hides most of the repetition but not all of it.
- The far hills take the painting in screen space, not on their slopes.
- A painted ground for a town, if one is made later, replaces this one by name (`assets/art/town/ground_<faction>_base`).
- Not yet seen on a Windows PC.
