# ART_TODO: every picture the game still needs

Written by `tools/art/make_art_todo.py` on 2026-12-11 from the repository at 5c792e8 2026-12-11 and the uploads in `/mnt/project-files`. Run it again after new art is uploaded or imported, and the list shrinks.

## In short

- **12 images to make**, in 2 sections below, most important first. A few are sheets of icons or badges; counted one by one that is 12 pictures.
- **8 of them work as soon as they are uploaded** (the game already looks for them; Claude only runs the importer, sometimes after adding a line to a table). **4 need a little code first**, said in each section.
- **Nothing is waiting to be imported:** every picture in the project folder is in the game.
- **Already done:** 69 battle-model pose sheets, 46 figures cut from the paintings (they fight until their unit's sheet comes), 60 unit cards, 25 hero portraits, 59 map sites, 4 strongholds, 7 terrain paintings, 56 screens (title and the four factions); the whole interface (forged in code); 90 animated effects for weapons, powers, deaths and map and town events (pixelfx); 48 rendered town buildings that work until their paintings come.
- **Animation** comes from the battle-model pose sheets: five poses per unit, moved, squashed and blended in code. Spells and effects are code (pixelfx), so the only spell pictures still missing are the power icons.

| # | Section | Images | Picked up |
|---|---|---|---|
| 3 | [Map sites still missing](#3-map-sites-still-missing) | 8 | ready |
| 8 | [Town buildings](#8-town-buildings) | 4 | needs code first |

## How to use this with an image model

1. Start a chat with the image model and attach the style anchor, [`docs/art/H-canoness-01.png`](docs/art/H-canoness-01.png). For pose sheets also attach one uploaded sheet (for example `BM-tactical_marines.png`) so the camera, scale and grey match.
2. Paste the style block below once.
3. Work down the sections. For each, paste the section's rules, then one line at a time: one line is one image. Save it under the exact file name at the start of the line (`BM-terminators.png`).
4. Upload the finished PNGs to the project folder, as before. Skip any file that is already there.
5. Tell Claude. Claude imports them, checks them in the game, and runs this tool again.

Shapes: Square = 1:1. Tall = portrait (4:5 or 2:3). Wide = landscape (16:9 for full screens and backdrops, 3:2 for sheets). A SHEET is one image holding a grid of separate pieces in equal cells, counted left to right, top to bottom.

### Style block (paste once)

```text
STYLE FOR EVERY PAINTED PICTURE: match the attached Canoness portrait. Hand-painted oil, acrylic and ink wash. The main subject sharp and finely detailed, the edges and background dissolving into loose brushwork, splatter and smoke. Fire-lit black, red and gold: burning orange, red and amber light from the upper left against deep black shadow, embers, ash and smoke haze. Ornate, battle-worn gothic armour and architecture with gold and brass trim, skulls, chains, wax seals, parchment strips and tattered crimson cloth, dirt, scratches and blood. Grim, epic, solemn.

FACTION COLOURS (used where an item names them):
- Sororitas colours: glossy black power armour with gold trim, deep crimson robes and cloaks, white parchment seals and rosary chains, pale white bobbed hair, candlelight.
- Space Marine colours: battle-worn deep blue power armour with gold trim, cream parchment seals, red cloth, firelight glinting on the blue.
- Ork colours: green skin, rusted scrap metal, yellow and black hazard stripes, crude red paint.
- Chaos colours: dull black and gunmetal armour with tarnished bronze and gold trim, spikes, horns and chains, glowing red eyes, ragged crimson cloth, red-orange firelight.

EVERY IMAGE: no text, letters, numbers, runes that look like writing, signatures, watermarks or logos. No cartoon, anime, cute, flat cel shading, glossy 3D render, neon, pastel or photo look. No extra limbs or fingers, no cropped heads.
```

## 3. Map sites still missing

- **Count:** 8 images.
- **Where it shows:** The adventure map. First the main game's sites: Lost Wargear and the monster lairs of decision 0023 (the Spore Crater and the four boss lairs), which stand on the skirmish map and in every campaign chapter. Then the campaign's named places, camps and gates, in chapter order. Today they are code-drawn symbols.
- **Make:** One Square PNG per line (about 1254 × 1254, like the uploaded O- sites).
- **In the game as:** `assets/art/objects/<id>.webp`, 256 × 256, cut out of the grey background and standing on the bottom edge; fires on it flicker by themselves.
- **Picked up:** **Ready.** Drop the file in the project folder; Claude adds one line per picture to `tools/art/painted.json` and runs the importer. No game code needed. The map asks `Art.tex("objects", <type>)` for every site.

```text
RULES: Map sites: one object centred, three-quarter top-down view from about 45 degrees, isolated on a plain flat light-grey background, soft contact shadow, bold silhouette that reads when small.

O-proving_ground.png | Square | an old Imperial training ground in an ash waste: a ring of sandbags and scorched target posts, a rusted duelling servitor slumped on a plinth with a blade arm, spent shell casings and a tattered training banner on a pole
O-scholam.png | Square | a ruined Imperial scholam: a gothic schoolhouse with a broken spire and fallen roof, one wing still standing where a green cogitator screen glows through a doorway, rows of rotten lecterns in the rubble, a cracked aquila over the door
O-wayside_shrine.png | Square | a small wayside shrine of the Imperial Creed beside a road: a stone niche with a hooded saint statue, rows of melted votive candles, purity seals and prayer ribbons fluttering, a little iron aquila on top, warm candlelight in the grey ash
O-motor_pool.png | Square | an abandoned Imperial motor pool: a rusted corrugated hangar with its door half open, two dusty Chimera-style transports and a cargo truck parked outside, fuel drums and a crane, one headlight still burning
O-muster_camp.png | Square | a muster camp of stragglers and sell-swords: a cluster of patched tents and lean-tos around a fire barrel, mismatched banners on poles, crates of ammunition, a rough recruiting table under an awning
O-trade_post.png | Square | a Rogue Trader's outpost: a fortified trading post built from a landed cargo container stack, a lit merchant's sign with a heraldic warrant seal, crates and barrels under a tarpaulin, a small lander on a pad behind
O-auspex_relay.png | Square | a hilltop auspex relay: a tall rusted lattice mast with a rotating sensor dish and a red beacon light on top, a small armoured control hut at its foot, cables running down the slope
O-warp_nexus.png | Square | a place where the warp is thin: a circle of black standing stones on cracked ground, a slow violet light welling up between them, floating rock shards and faint ghostly faces in the glow
```

## 8. Town buildings

- **Count:** 4 images.
- **Where it shows:** The stronghold screen: each building stands on its plot once built, and its build card. Today 48 Blender renders (decision 0019), which work; the four faction buildings of decision 0034 (one per faction, only its own) show an icon on their build card and stand nowhere in the town yet.
- **Make:** One Square PNG per line, the building alone on light grey (the walls: a Wide picture).
- **In the game as:** `assets/art/buildings/<faction>_<id>.webp`: a cut-out trimmed to at most 512 px, standing on its plot; the walls are a 600 × 400 build card only.
- **Picked up:** **Needs code first** (Claude, small) for the four faction buildings: a line each in `tools/art/painted.json` puts the painting on the build card, and a plot in `tools/town/layout.py` stands it in the town. The other 48 were ready: `painted.json` lists them and a painting replaces the render.

```text
RULES: Buildings: the town screen shows the stronghold as a place, like the town screens of classic hero-and-town strategy games, and each building stands on its own plot there as soon as it is built. So each building is painted alone, as an exterior: seen from the front and a little from one side, from about 25 degrees above, the whole building from its foundation to the top of its highest spire with a little ground around its base, nothing cut off at the edges, isolated on a plain flat light-grey background, soft contact shadow, no other buildings, no sky, no scenery, no people bigger than a doorway. Evening light, warm firelight in its windows and braziers, the same painterly finish as the stronghold paintings (ST-). The walls are the one exception: a wide view.

B-sororitas-martyrs_ossuary.png | Square | Ossuary of the Martyrs: a pale stone mortuary chapel with a bone-lined arched doorway, skulls set in niches along its walls, a small bell tower and candlelight inside (Sororitas colours)
B-space_marines-apothecarion.png | Square | Apothecarion: a white armoured medical bastion with a red helix emblem over its gate, sterile lamps in narrow windows, gene-seed vault doors at its side (Space Marine colours)
B-orks-waaagh_banner.png | Square | Waaagh! Banner: a huge scrap pole with a ragged glyph banner and trophy skulls, a wooden platform at its foot with a drum and a gong (Ork colours)
B-chaos-altar_of_sacrifice.png | Square | Altar of Sacrifice: a black stone altar on stepped dais under a spiked arch, blood channels running down the steps, braziers of red fire and chained skulls (Chaos colours)
```

## Not needed (already made another way)

| In the art list | Why it is not needed |
|---|---|
| All 31 `G-` and `SHEET-G-` interface pieces (Part 1) | The forge makes them in code (decision 0017, `tools/ui/make_ui.py` into `assets/ui/`): window, card, panel, well, parchment, portrait and unit frames, top and bottom bars, the crest, title plaque, dividers, wide, primary, menu and round buttons, check boxes, scroll bar, slider knob, the days pips and the forged icons for resources, stats and buttons. Relic rarity is a coloured ring drawn in code. PR #29 forges the 9 cursors and the minimap; PR #28 draws the flags on captured sites. The game has no tab strip and no powers book screen. A painted piece would need code and would go against decision 0017. |
| `SHEET-I-RESOURCES-STATS.png` | The forge makes Requisition, Promethium, Relics, Teef, attack, defence, health, damage, speed and move, and `Art.tex` takes the forged icon first, so a painting would not show. Ranged and experience icons are not shown anywhere. |
| `SHEET-E-FACTIONS.png` | The four faction emblems are forged and come first in `Art.tex`. |
| `SHEET-FX.png` | Battle and map effects come from pixelfx (decision 0018), baked into `assets/fx/`: weapons, powers, deaths, map events and building in towns. PR #28 adds more drawn in code; it needs no pictures. |
| `T-*_02.png`, `T-*_03.png` (12 terrain variants) | The map and the battlefield draw variant 1 of each terrain only, broken up with shading. |
| `S-HANDOVER.png` | The turn handover shows the side's faction painting, which is done. |
| `BO-siege_breach.png`, `BO-siege_tower.png` | A siege has one kind of wall hex; no breach or tower is drawn. |
| `H-hospitaller-02.png`, `H-librarian-02.png`, `H-sorcerer-02.png` | Done: the `-varianta` paintings are those classes' second faces. |

## Open pull requests

- **PR #28 Battle and map feel.** Needs no new pictures (decision 0022): camera shake, numbers, volleys, scorches, smoke, flags on sites and map ambience are drawn in code over the existing art.
- **PR #29 Screens like Heroes 4.** Forges 9 mouse cursors (`assets/ui/cursors/`), so `SHEET-G-CURSORS.png` is not needed. The minimap, army rows and order list are drawn in code with the forged pieces; no painting needed.

## Every file, one line each

For checking off and for the importer. *Proposed* paths need the code named in their section first.

| # | File to make | Game file |
|---|---|---|
| 3 | `O-proving_ground.png` | assets/art/objects/proving_ground.webp |
| 3 | `O-scholam.png` | assets/art/objects/scholam.webp |
| 3 | `O-wayside_shrine.png` | assets/art/objects/wayside_shrine.webp |
| 3 | `O-motor_pool.png` | assets/art/objects/motor_pool.webp |
| 3 | `O-muster_camp.png` | assets/art/objects/muster_camp.webp |
| 3 | `O-trade_post.png` | assets/art/objects/trade_post.webp |
| 3 | `O-auspex_relay.png` | assets/art/objects/auspex_relay.webp |
| 3 | `O-warp_nexus.png` | assets/art/objects/warp_nexus.webp |
| 8 | `B-sororitas-martyrs_ossuary.png` | assets/art/buildings/sororitas_martyrs_ossuary.webp |
| 8 | `B-space_marines-apothecarion.png` | assets/art/buildings/space_marines_apothecarion.webp |
| 8 | `B-orks-waaagh_banner.png` | assets/art/buildings/orks_waaagh_banner.webp |
| 8 | `B-chaos-altar_of_sacrifice.png` | assets/art/buildings/chaos_altar_of_sacrifice.webp |
