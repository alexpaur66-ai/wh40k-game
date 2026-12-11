# 0016: Painted art and animation

Date: 2026-12-04

## Decision
- **Saša's paintings replace the code-drawn art wherever one exists.** The paintings come in named by asset id (the list is `docs/art/all-art-asset-list.md`, PR #16). `tools/art/painted.json` says which painting feeds which game file and how it is fitted; `tools/art/import_painted.py` writes `assets/art/<kind>/<id>.webp`, which `Art.tex()` prefers over the code-made picture in `assets/gen/`. A missing painting falls back to the code-made one, so the game always has a picture.
  - Heroes: the whole portrait (512 × 640) and a round medallion for the map, centred on the face given in `painted.json`. A class with more than one portrait (`heroes/<class>_02` ...) gives each hero one of them for life, picked from the hero's name (`Art.hero_of`).
  - Units: a card cropped around the subject (256 × 320) and the whole painting (`<id>_full`, 512 × 640) for large views.
  - Map sites and strongholds: cut out from their grey background (rembg, isnet-general-use), standing on the bottom of the square. Where flames burn on a cut-out is found from its colours and kept in `tools/art/anchors.json`; the game reads it as a constant in `scripts/ui/art_anchors.gd`, so the export needs no extra file.
  - Terrain: one 512 × 512 tile per painting, plus two turns of it (180° and mirrored) so that no code-drawn variant is mixed in.
  - Screens: the title and the four faction battle paintings at their own size.
  - `tools/art/import_settings.py` sets lossy WebP (quality 0.92) and mipmaps on every painting, which keeps the build small and the pictures smooth when shrunk.
- **Stand-ins until their own painting arrives** (marked `stand_in` in `painted.json`): Tactical Marines use U-devastators; the Infested Hab-Block uses O-PLAGUEPIT, the same painting as the Plague Pit. The Land Raider and the Lost Wargear site still use the code-made pictures.
- **Units on the battlefield stay painted cards.** Figures that walk, strike and fall need the pose sheets (BM-*, part 4b of the list), and none exist yet. The cards are animated instead:
  - they breathe and the painting inside drifts slowly; the acting unit glows;
  - a blow is wound up, then a lunge with dust and a slash for hand to hand, or recoil with a muzzle flash, a tracer or a jet of flame for shooting; the target is knocked back and flashes; big guns end in a blast;
  - a destroyed stack chars from the edges, tips over and sinks; machines burn and smoke; routed troops run back towards their own side and fade.
- **Effects are drawn by code** (`scripts/ui/fx_layer.gd`): dust, smoke, embers, muzzle flashes, slashes, impacts, blasts, flame, auras and flickering fires, with an additive light layer. The FX sheet (SHEET-FX) can replace the shapes later.
- **The battlefield is painted with the map terrain where the battle is fought** (a siege on the road before the walls, a lair in the ruins; a skirmish picks from its seed). Rubble, craters, wrecks, ruins, bones and the siege wall are drawn as shapes filled with the terrain paintings, and the wall, wrecks, craters and ruins burn with a flickering light, until the battle obstacles (BO-*) are painted.
- **A battle opens with the two armies' paintings** (`scripts/ui/split_art.gd`): the faction battle paintings sweep in from their own sides and meet at a burning seam under each side's name and commander, then part. A side without one shows its hero's portrait, or its strongest unit. The winner's painting fades in behind the outcome. The quick battle shows the same two paintings behind its summary.
- **The map** lays one painting per terrain in map space, so it runs across hexes without seams, and blends softly where two terrains meet. Hills, crags and ruins rise from it in shapes filled with the same paintings. Fires flicker and throw embers where the paintings of sites and strongholds burn; a moving hero raises dust; cloud shadows drift over the land.
- **Screens:** the title painting drifts slowly behind the menu; the stronghold window shows its stronghold; every hero portrait (map panel, hero window, stronghold, battle) comes from `Art.hero_of`.

## Why
- Saša, 2026-12-04, with about 70 paintings uploaded: "now start working on graphics, animations and music".
- Code-made art stays as the fallback, so a painting can be added, re-rolled or removed one file at a time without breaking the game.
- Painted cards instead of figures: animating a single painting can only move, tilt, char and light it. Real poses need a sheet per unit, so that waits until two trial sheets show that the cut-out and the poses line up.
- One painting per terrain in map space: an earlier try gave every hex its own turned copy, and every hex edge showed.

## Known gaps
- No pose sheets, GUI frames, icons, battle obstacles or FX sheet yet; those parts stay code-drawn. What to paint next is proposed to Saša outside the repository: two trial pose sheets first (BM-intercessors, BM-boyz), then the battle obstacles and the FX sheet.
- The campaign's own units, sites and chapter pictures have no paintings yet.
- How the effects run on a slow Windows PC has not been measured; the effect layer keeps at most 900 pieces at once.
- Map relief (hills, crags, ruins) is a shape filled with a painting; painted relief pieces would look better.

## The rest of the art list (2026-12-11)
Saša's batches 11-34 (192 pictures, each checked against its batch's checksum list) finish the art list: with them every picture `ART_TODO.md` asked for is painted and in the game.
- Through `tools/art/painted.json` and `tools/art/import_painted.py`, as before: 15 unit cards (the 13 neutral monsters and the campaign's two other Ancients), 40 map sites (every object of the skirmish map and the campaign that had none, the 9 lairs included), all 48 town buildings, 13 more hero portraits (`<class>_02` and `_03`, picked per hero by `Art.hero_of`), the battle backdrops (`screens/battle_field`, `battle_lair`, `battle_siege`, `battle_lair_<lair type>`), the windows' paintings (`screens/victory_<faction>`, `defeat`, `level_up`, `hero`, `week`, `setup`, `spawn`, `revive`, `campaign_world`, `ch-<n>-<chapter id>`), the 20 sub-faction paintings (`screens/subfaction_<id>`), the shroud (`terrain/shroud`, one tile: `"single": true`) and the six battle obstacles (new kind `battle`, cut out onto a 512 px square).
- Sheets of small pictures are cut by a new tool, `tools/art/import_sheets.py`, from the cell table `tools/art/sheet_cells.json`: 113 icons for powers, relics, skills, boons and legends (`icons/<kind>_<id>`, the ids of the windows' drawn badges), 8 battle status and 5 power-point icons, 20 round sub-faction emblems (`emblems/<id>`) and 9 map decorations (`objects/decor_<name>`, with their fires in the anchors). Icons are painted on black: the bright shape is kept solid with its holes filled, the glow fades out with its brightness and the black is taken back out of half-clear pixels, so they sit on dark and light frames alike.
- What draws the new pictures belongs to the screens that show them: the windows (decision 0028), the battlefield's obstacles and backdrops, the map's decorations and fog, the towns' buildings (decision 0019). Each falls back to today's look while a file is missing.
