# 0025: The world map's ground: baked, blended, coloured by land, standing relief, smoky fog

Date: 2026-12-11

## Decision
The world map's ground is no longer drawn hex by hex every frame. It is painted once per map on the GPU from the terrain paintings we already have, and a fog shader lies over it. Nothing new had to be painted.

- **Baked ground** (`scripts/ui/map_ground.gd`, MapGround; `scripts/ui/map_ground.gdshader`). When a game starts (or a campaign chapter opens a new map), the ground is rendered in SubViewports into chunks of 512 world pixels at two texels a pixel, read back once with mipmaps and drawn by one layer behind the map. A map of 28 by 20 hexes is 12 chunks; the largest campaign map (40 by 26) is 15. A loaded save or the next seat on the same map does not bake again. Headless, or if the shader draws nothing real on a machine, the map draws its ground the old way, hex by hex.
- **No grid.** The hexes have no outlines. They show only under the mouse, along the planned path (a faint outline per step) and round the reachable area (a seamless wash and one outline round its edge; the wash used to leave a dark gap round every hex, which read as a grid).
- **All three variants.** Each hex wears one of its terrain's three paintings (`_variant`, a steady hash per hex); before, only the first was drawn.
- **Soft, ragged borders.** For every pixel the shader finds its hex and the six around it and mixes their paintings by distance, with the point warped by noise first, so lands meet along a wandering seam about a third of a hex wide. Across the seam the brighter grains of a painting win (height blend), so ash crumbles into road rather than smearing.
- **Roads that read as roads.** A road hex is ash plain underneath, and the road is laid on it as a paved strip (the road painting) from its centre to the centre of every road hex beside it, with worn edges and a dark shoulder; a lone road hex gets a small paved square. The road hex still costs what it did; only its look changed.
- **Colour by land.** A colour grade per hex, smoothed over the hexes round it: warm orange round refineries, manufactoria, forges and strongholds; sick green round sludge and plague lairs; pale gold round shrines, relic houses and roads; cold violet toward the map's rim and round tombs and the Null Spire; and a slow drift of warmer and cooler earth seeded by the map's id. The Black Hour (campaign chapter 6) lies under violet dusk. Big soft patches of light and shade break up repeats, and the mid-tones are lifted (gamma 0.84) with a touch more colour.
- **Standing relief.** Crags, hills and ruins stand on their hexes as cut-outs (`tools/map/make_map_art.py` writes `assets/gen/map/crag_*`, `hill_*`, `ruin_*`): rock spires cut out of the crag painting and lit from the upper left with an ember glow on their shadowed edges; mounds cut out of the hills painting that melt into the ground; broken gothic walls cut out of the road and ruin paintings with arched windows, some still lit, and rubble at their feet. They stand on a contact shadow, take the colour of their land, overlap row by row, and keep clear of any hex with a place on it. A painting in `assets/art/map/` with the same name wins.
- **Fog** (`scripts/ui/map_fog.gdshader`): one quad over the map and far past it. Land never explored lies under ash smoke that drifts in two layers (`assets/gen/map/smoke.png`, tileable, made by the same tool); its edge is soft, ragged and slowly breathing, paler where it billows over the known land. The smoke is fully opaque up to the border and feathers inward over the known land; as it wanders it may uncover a little of the bare ground of the next hexes, but never what stands there (relief, places, guards and heroes are drawn only on explored hexes). Land explored but out of sight lies under a thin cold veil. MapGround writes a texture of one texel per hex (explored, in sight) only when what the viewer knows changes. The fog covers the ground, the places and their guards (decision 0024's layers), and lies under the heroes, markers, flags and effects.

## Why
Saša asked (2026-12-11, overnight) for a fresh build that looks as good as possible in the morning. The graphics plan (the doc "Plan rich, animated graphics", piece 1) found the world map the second weakest screen: one brown land, the first variant only, a gold line on every hex, bare hexes with code symbols, flat black fog. The picks used tonight are Claude's (1B own colour per land, 5A hex grid hidden), not yet Saša's.

## Performance
- The ground is a handful of textured quads a frame instead of several hundred textured polygons and blend strips. The bake takes about 0.4 to 1 second under software rendering in the cloud, once per map; a real graphics card is faster.
- The fog is one full-screen shader (seven texel reads, two texture reads and a few noise octaves a pixel).
- Video memory: about 4 MB a chunk with mipmaps, so 50 to 80 MB for the biggest maps.
- Not yet measured on a Windows PC.

## Review
`tools/dev/map_shots.gd` and `tools/dev/film_map.gd`; `tests/ui_smoke.gd` under xvfb takes the campaign's maps.
