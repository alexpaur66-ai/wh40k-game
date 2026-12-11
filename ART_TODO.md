# ART_TODO: every picture the game still needs

Written by `tools/art/make_art_todo.py` on 2026-12-11 from the repository at 6e27a3b 2026-12-11 and the uploads in `/mnt/project-files`. Run it again after new art is uploaded or imported, and the list shrinks.

## In short

- **0 images to make**, in 0 sections below, most important first. A few are sheets of icons or badges; counted one by one that is 0 pictures.
- **0 of them work as soon as they are uploaded** (the game already looks for them; Claude only runs the importer, sometimes after adding a line to a table). **0 need a little code first**, said in each section.
- **Nothing is waiting to be imported:** every picture in the project folder is in the game.
- **Already done:** 69 battle-model pose sheets, 46 figures cut from the paintings (they fight until their unit's sheet comes), 60 unit cards, 25 hero portraits, 59 map sites, 4 strongholds, 7 terrain paintings, 56 screens (title and the four factions); the whole interface (forged in code); 90 animated effects for weapons, powers, deaths and map and town events (pixelfx); 48 rendered town buildings that work until their paintings come.
- **Animation** comes from the battle-model pose sheets: five poses per unit, moved, squashed and blended in code. Spells and effects are code (pixelfx).

| # | Section | Images | Picked up |
|---|---|---|---|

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
