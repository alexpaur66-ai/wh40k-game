# ART_TODO: every picture the game still needs

Written by `tools/art/make_art_todo.py` on 2026-12-12 from the repository at ba4dabe 2026-12-12 and the uploads in `/mnt/project-files`. Run it again after new art is uploaded or imported, and the list shrinks.

## In short

- **0 images to make**, in 0 sections below, most important first. A few are sheets of icons or badges; counted one by one that is 0 pictures.
- **0 of them work as soon as they are uploaded** (the game already looks for them; Claude only runs the importer, sometimes after adding a line to a table). **0 need a little code first**, said in each section.
- **Nothing is waiting to be imported:** every picture in the project folder is in the game.
- **Already done:** 69 battle-model pose sheets, 46 figures cut from the paintings (they fight until their unit's sheet comes), 60 unit cards, 25 hero portraits, 67 map sites, 4 strongholds, 7 terrain paintings, 78 screens (title and the four factions); the whole interface (forged in code); 112 animated effects for weapons, powers, deaths and map and town events (pixelfx); 52 town buildings rendered in Blender, 52 of them standing in the town as Saša's paintings.
- **The small-size set** (decision 0055; its own prompt, `chatgpt-art-prompt-v12-small-and-clear.txt` in `design/art-audio`): 0 of 60 unit tokens, 0 of 25 hero tokens and 0 bold icon twins are in the game. A card under 120 px wide or an icon under 64 px shows its token or twin when it has one and today's painting when not, so nothing waits for them.
- **Animation** comes from the battle-model pose sheets: five poses per unit, moved, squashed and blended in code. Spells and effects are code (pixelfx).

Nothing left to paint: every picture on the list is in the game.

## How to use this with an image model

1. Start a chat with the image model and attach the style anchor, [`docs/art/H-canoness-01.png`](docs/art/H-canoness-01.png), for its brushwork only, not its colours. For pose sheets also attach one uploaded sheet (for example `BM-tactical_marines.png`) so the camera, scale and grey match.
2. Paste the style block below once.
3. Work down the sections. For each, paste the section's rules, then one line at a time: one line is one image. Save it under the exact file name at the start of the line (`BM-terminators.png`).
4. Upload the finished PNGs to the project folder, as before. Skip any file that is already there.
5. Tell Claude. Claude imports them, checks them in the game, and runs this tool again.

Shapes: Square = 1:1. Tall = portrait (4:5 or 2:3). Wide = landscape (16:9 for full screens and backdrops, 3:2 for sheets). A SHEET is one image holding a grid of separate pieces in equal cells, counted left to right, top to bottom.

### Style block (paste once)

```text
STYLE FOR EVERY PAINTED PICTURE: match the attached Canoness portrait for TECHNIQUE only. Hand-painted oil, acrylic and ink wash with visible brushwork, dry-brush on the edges of metal, glazed highlights, scratches, chips, stains, wax seals and parchment strips. The main subject sharp and finely detailed, the edges loose. Ornate, battle-worn gothic armour and architecture with gold and brass trim, skulls, chains, rivets and rosaries. Grim, epic, solemn. Do NOT take the portrait's colours, crowd, smoke, embers or background: each faction has its own colours (below). Red, orange and amber together are at most 10% of a picture and only small accents (wax seals, linings, ribbons, flames, lenses, eyes) unless the subject is red by lore. No red or orange sky, no rain of embers, no smoke haze, no firelight washed over everything: the key light is neutral to cool from the upper left, and warm light comes only from a visible flame or lamp. Shadows are cool dark neutrals.

FACTION COLOURS (used where an item names them; main / second / accent):
- Sororitas: mainly BLACK power armour; ivory and bone cloth, tabards and parchment; dull gold trim; red only as small accents (wax seals, linings, one ribbon). Orders where an item names one: Martyred Lady black and red, Valorous Heart black and white, Ebon Chalice black and white lined red, Bloody Rose red armour, Sacred Rose white armour, Argent Shroud silver.
- Space Marines: deep ultramarine blue; bone-white seals and steel; dull gold trim; red tiny.
- Orks: green skin; rust brown, soot iron and dirty bone; ONE clan accent per picture (muddy yellow, black-and-white checks, blue war paint; red only for Evil Sunz).
- Chaos: black and gunmetal; tarnished brass and bone; ONE mark per picture; red only as glowing eyes, lenses and runes.
- Tyranids and the Genestealer Cult: purple carapace, bone-white claws, small flesh pink. Necrons: black metal, worn silver, gauss green glow. Nurgle and plague: sickly grey-green, ivory-grey, rust. Ash Choir: ash-grey robes, candle gold.
Some items below were written when this block still painted everything fire-lit red: where one names red or crimson for a faction that is not red by lore, paint the faction's own colours above instead.

SMALL PICTURES (unit cards, hero portraits, icons): the game shows them 40 to 90 px wide. Paint for that size first: ONE subject, a bold silhouette, three clear values, a plain calm background, a bright edge light, and a shape and accent colour that differ from the picture's neighbours. Cards and icons of the small-size set (decision 0055) have a prompt of their own, chatgpt-art-prompt-v12-small-and-clear.txt: it wins for them.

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

## Every file, one line each

For checking off and for the importer. *Proposed* paths need the code named in their section first.

| # | File to make | Game file |
|---|---|---|
