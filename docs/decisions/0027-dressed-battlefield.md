# 0027: The battlefield dressed from the paintings

Date: 2026-12-11 (overnight graphics work, piece 3 "Dress the battlefield")

## Problem

The played battle stood on one terrain painting tiled under a dark vignette, with a hex outline on every hex,
obstacles drawn as code shapes and nothing behind the field. The backdrop paintings for field, lair and siege
battles are not painted yet.

## Decision

Compose the battlefield from paintings already in the game, with a tool, until real backdrops are painted:

- `tools/art/make_battlefields.py` writes `assets/gen/battle/`: a far layer per faction (`sky_<faction>`: a sky
  and skyline cut from the faction's S-BATTLE painting) and `sky_wild` (the title painting's hive horizon, for
  lairs and battles with no faction), a ground per terrain (`ground_<terrain>`: the three variants of the terrain
  painting and a second terrain in patches, laid in a gentle perspective, lit in the middle, fading into haze at
  the horizon), a tiling smoke band, and obstacle cut-outs (`obstacle_<kind>_<n>`) from the site and stronghold
  paintings: craters, wrecks, ruins, rubble, bones, and for sieges a ragged stretch of the defender's own
  stronghold wall. `scripts/ui/battle_dress_table.gd` (written by the tool) says where each obstacle stands and
  where its fires burn. It also makes the import settings of these pictures lossy with mipmaps (about 3 MB in all).
- `scripts/ui/battle_backdrop.gd` (BattleBackdrop) puts them on the battlefield: the defender's sky (a field
  battle against neutrals uses the attacker's), the stronghold under siege or the lair standing on the horizon,
  smoke drifting along it and embers rising from it, and the ground under the hexes. The far layer follows only
  a third of StageCam's shake, roll and zoom, so the field stands out in depth. The quick battle uses the same
  land, darkened under its cards.
- On the composed land hex lines are faint; the move range draws its own gilt outline.
- The battle's end: the stage slowly zooms toward the winners while the winner's painting rises behind the banner
  and embers climb over the screen (ash falls on a defeat).
- Effects from PVFX Foundry (CC0 1.0, Saša's download; decision 0018's pipeline): `tools/fx/import_pvfx.py` takes
  the sheets listed in `tools/fx/pvfx.json` straight from the pack's zip into `assets/fx/pv_*`, with the lit
  tier's glow as the additive light sheet. Only looks the pixelfx bake has nothing for: laser and gauss hits,
  shrapnel from heavy weapons, the rokkit's fireball, Dark Apotheosis's implosion, Divine Guidance's feathers,
  the orbital bombardment's crater, Foot of Gork's shockwave and the Gift of Chaos's blood nova. Where the pack
  holds the same pixelfx program we already bake (explosions, curses, resurrection), our bake has more frames
  and stays.

## Painted backdrops and obstacles

When Saša's backdrop for a battle is in the game (`assets/art/screens/battle_<context>` or
`battle_lair_<type>`), it wins over the composed land. BattleBackdrop.make_painted lays it whole and splits it at
its horizon (`PAINTED_HORIZON`, a share of its height per context): the part above goes on the far layer with
the smoke and embers and follows a third of the camera like the composed sky, the part below stays with the
field and fades into it. A field painting is lifted a little (`PAINTED_LIFT`) so its skyline clears the top bar.
A painted obstacle (`assets/art/battle/<rubble|crater|wreck|ruin|bones|siege_wall>`, standing on its bottom
edge) wins over the cut-outs: it is scaled by the part of it that is not clear, so its width on the field
matches the cut-out's. Any other painting at `assets/art/battle/<same name>` wins over one generated picture.
Without the generated pictures the battlefield draws as before.

## Not done

Per-region colour on the field; obstacles that block sight; fires on painted obstacles (they have no fire
spots yet).
The look on Windows and the frame rate of the drifting layers there are not measured yet.
