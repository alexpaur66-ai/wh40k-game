# ART_TODO: every picture the game still needs

Written by `tools/art/make_art_todo.py` on 2026-12-10 from the repository at b456078 2026-12-10 and the uploads in `/mnt/project-files`. Run it again after new art is uploaded or imported, and the list shrinks.

## In short

- **232 images to make**, in 15 sections below, most important first. A few are sheets of icons or badges; counted one by one that is 369 pictures.
- **168 of them work as soon as they are uploaded** (the game already looks for them; Claude only runs the importer, sometimes after adding a line to a table). **64 need a little code first**, said in each section.
- **Nothing is waiting to be imported:** every picture in the project folder is in the game.
- **Already done:** 40 battle-model pose sheets, 46 figures cut from the paintings (they fight until their unit's sheet comes), 34 unit cards, 12 hero portraits, 10 map sites, 4 strongholds, 6 terrain paintings, 5 screens (title and the four factions); the whole interface (forged in code); 81 animated effects for weapons, powers, deaths and map and town events (pixelfx); 48 rendered town buildings that work until their paintings come.
- **Animation** comes from the battle-model pose sheets (section 1): five poses per unit, moved, squashed and blended in code. Spells and effects are code (pixelfx), so the only spell pictures still missing are the power icons (section 6).

| # | Section | Images | Picked up |
|---|---|---|---|
| 1 | [Battle models: pose sheets (the animation)](#1-battle-models-pose-sheets-the-animation) | 29 | ready |
| 2 | [Unit cards still missing](#2-unit-cards-still-missing) | 26 | ready |
| 3 | [Map sites still missing](#3-map-sites-still-missing) | 40 | ready |
| 4 | [Battle backdrops](#4-battle-backdrops) | 3 | ready |
| 5 | [Fog over unexplored land](#5-fog-over-unexplored-land) | 1 | needs code first |
| 6 | [Power icons, one per power (the spells)](#6-power-icons-one-per-power-the-spells) | 4 (43 pieces) | needs code first |
| 7 | [Relic icons, one per relic](#7-relic-icons-one-per-relic) | 4 (48 pieces) | needs code first |
| 8 | [Town buildings](#8-town-buildings) | 48 | ready |
| 9 | [More hero faces](#9-more-hero-faces) | 13 | ready |
| 10 | [Sub-faction paintings and badges](#10-sub-faction-paintings-and-badges) | 24 (40 pieces) | needs code first |
| 11 | [Full screens and campaign pictures](#11-full-screens-and-campaign-pictures) | 19 | needs code first |
| 12 | [Battlefield obstacles](#12-battlefield-obstacles) | 6 | needs code first |
| 13 | [Other icons](#13-other-icons) | 5 (35 pieces) | needs code first |
| 14 | [Map decoration](#14-map-decoration) | 1 (9 pieces) | needs code first |
| 15 | [Optional: a battle backdrop per lair](#15-optional-a-battle-backdrop-per-lair) | 9 | ready |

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

## 1. Battle models: pose sheets (the animation)

- **Count:** 29 images.
- **Where it shows:** Every played battle: the unit stands, marches, strikes, flinches and falls as these five poses instead of a sliding card. A hero's sheet also walks the adventure map. Heroes first (they lead the armies and walk the map), then each faction's main four units, the guards of the lairs on the map, the alternate dwelling units, and the campaign's own units last. Until its sheet exists, a unit with a card painting fights as the figure cut from that painting and bent into the poses in code (decision 0020); a unit with no painting fights as its card.
- **Make:** One Wide 3:2 PNG per line, like the sheets already uploaded (1536 × 1024).
- **In the game as:** `tools/art/import_figures.py` cuts the five poses out: `assets/art/figures/<id>_idle.webp`, `_move`, `_attack`, `_hit`, `_death`, transparent, the idle pose 320 px tall (heroes 360).
- **Picked up:** **Ready.** Drop the file in the project folder; Claude runs the importer. No code needed. `Art.figure()` finds the poses; the battlefield and the map draw them.

```text
RULES: Battle models: unlike the painted cards, these look like pre-rendered 3D game models turned into 2D sprites, like the units of classic hero-and-town strategy games: solid 3D volume, crisp form lighting from the upper left, detailed hand-painted textures, the same black, red, gold and firelight palette. Each model is ONE SHEET of five poses in one row: 1) idle, standing ready; 2) moving, mid-stride; 3) attacking (firing or striking); 4) hit, recoiling; 5) destroyed, fallen on the ground. In all five poses: exactly the same unit, same size, same camera angle (three-quarter view from about 30 degrees above), facing RIGHT, full body from head to feet, feet on the same ground line, each pose centred in its own equal cell with wide empty gaps, plain flat light-grey background, soft shadow under the feet, no background scenery. Squads are 3 figures in a tight group; walkers and tanks one machine; heroes one figure, larger and more ornate. Also: exactly five equal cells with broad empty gaps, every body and weapon inside its own cell. No scenery, even where a line below seems to name some. Attach BM-tactical_marines.png (or another uploaded sheet) as a reference so the camera, scale and grey match.

BM-plaguebearers.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of one-eyed single-horned plague daemons with rotting green skin and rusted blades, flies around them
BM-beasts_of_nurgle.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a huge slug-like plague daemon with a grinning maw, tentacles and stubby claws, slimy boil-covered hide
BM-great_unclean_one.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a towering bloated horned greater daemon of plague with a rusted cleaver and a cracked bell, flies and green mist
BM-neophyte_hybrids.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of part-alien hive miners with pale purplish skin and ridged skulls, in worn overalls, firing autoguns
BM-aberrants.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of hulking deformed hybrid brutes with ridged skulls, swinging heavy power picks and hammers
BM-patriarch.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of an enormous ancient four-armed alien predator, purple and blue chitin, a huge ridged skull, long scything claws
BM-canoptek_scarabs.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a swarm of small beetle-like silver metal constructs with glowing green eyes
BM-lychguard.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of tall elite skeletal silver metal androids in ornate armour with scythe-bladed staves, green light in their eyes
BM-necron_overlord.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a regal skeletal silver metal android lord with a high crest, a tattered dark cloak and a staff of green light
BM-termagants.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of small six-limbed alien hunters with pale bone carapace and dark purple flesh, firing living guns
BM-tyranid_warriors.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of tall six-limbed alien warrior-beasts with bone blades and living guns, pale bone carapace and dark purple flesh
BM-carnifex.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a huge armoured alien beast with scything talons and crushing claws, pale bone carapace and dark purple flesh
BM-hive_tyrant.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a towering winged alien monster lord with bone swords and a lash whip, pale bone carapace and dark purple flesh
BM-raptors.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of fallen super-soldiers diving on jump packs, screaming vox grilles, lightning claws (Chaos colours)
BM-havocs.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of fallen super-soldiers firing heavy weapons (Chaos colours)
BM-chosen.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of the elite veterans of a fallen warband, ornate spiked armour, trophy-laden (Chaos colours)
BM-defiler.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a six-legged crab-like daemonic war machine with a big chest cannon and claws (Chaos colours)
BM-choir_pilgrims.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a band of ragged pilgrims in ash-grey robes with hoods, carrying staves, candles and improvised blades, singing hymns as they march, faces smeared with ash
BM-choir_wardens.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of ash-grey robed pilgrim guards with old military rifles and scraps of stolen armour, holding a line and singing, candles fixed to their shoulders
BM-choir_cantors.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of tall robed pilgrim hymn-leaders in ash-grey vestments carrying flamers, mouths open in song, fire roaring from their weapons
BM-repentia.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of penitent warrior nuns in ragged red robes with almost no armour, swinging huge two-handed chainswords, hooded, driven on in frenzy, black and crimson
BM-penitent_engine.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of tall gaunt walking machines, each with a condemned penitent wired into its frame, huge buzz-saw arms and flamers, ragged red cloth and purity seals, black and crimson
BM-chained_one.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of a kneeling walking war machine of an old pattern, irregular and patched in build, bound by four huge chains anchored in the ground, awake and straining, lit by a forge glow, sparks and smoke
BM-sentry_guns.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of automated gun turrets on squat tripods, heavy twin guns tracking, no crew, red sensor lights
BM-lascannon_turrets.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of heavier automated turrets with long laser cannons on fixed mounts, glowing red lenses, no crew
BM-ancient.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of an ancient walking war machine woken from three centuries of sleep, dust and ash falling off its faded armour, a carved sarcophagus front, one arm a heavy gun, the other a great fist, parchment seals and old battle honours, candles around its feet
BM-ancient_at_stair.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of the same ancient walking war machine as BM-ancient.png, standing guard half in shadow, its gun arm raised
BM-ancient_ork.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of an ancient walking war machine rebuilt by green-skinned brute mechanics: a big hole in its front armour, crude scrap plates bolted on, a painted tusked glyph, yellow and black hazard stripes, exhaust stacks belching smoke
BM-ancient_chaos.png | Wide | pose sheet (idle, move, attack, hit, destroyed) of an ancient walking war machine rebuilt by fallen warriors: plates of black iron and tarnished brass bolted over its old armour, spikes and chains, an eight-pointed star on its front, glowing red sensor eyes
```

## 2. Unit cards still missing

- **Count:** 26 images.
- **Where it shows:** Wherever the unit appears: the army row, the battle order list, recruiting and the quick battle. The main game's units come first: the alternate dwelling units, then the neutral monster families that guard the lairs and the boss lairs (decision 0023), on the skirmish map and in the campaign. The campaign's own units come last. Today they show a code-drawn card, on the battlefield too. A painted card also gives the unit a cut-out battle figure until its pose sheet exists, so each of these pictures helps twice.
- **Make:** One Tall PNG per line (4:5 like the uploaded cards, about 1120 × 1400, or 2:3).
- **In the game as:** `assets/art/units/<id>.webp` (256 × 320 card, cropped round the subject) and `<id>_full.webp` (512 × 640).
- **Picked up:** **Ready.** Drop the file in the project folder; Claude adds one line per picture to `tools/art/painted.json` and runs the importer. No game code needed. `Art.unit()` finds them everywhere a unit is shown.

```text
RULES: Unit cards: a small group of the unit (the stack), full figures in action, the most readable figure large in front, finely detailed.

U-land_raider.png | Tall | a massive slab-sided armoured battle tank with tracks running around its whole hull, twin laser cannons in armoured side mounts, a heavy twin gun on top, a front assault ramp, battle honours and parchment seals on the hull, crashing through rubble (Space Marine colours)
U-plaguebearers.png | Tall | a mob of one-eyed plague daemons with a single horn, rotting green skin split open, swollen bellies, rusted blades, swarms of flies and a sickly green mist, in a ruined hive street
U-beasts_of_nurgle.png | Tall | huge slug-like plague daemons with wide grinning maws, waving tentacles and stubby claws, slimy green-grey hide covered in boils, a trail of slime, flies around them
U-great_unclean_one.png | Tall | a towering bloated greater daemon of plague, a horned head, a split belly spilling tiny daemons, a rusted cleaver and a cracked bell, rotting green flesh, a cloud of flies and green mist, ruins dwarfed at its feet
U-neophyte_hybrids.png | Tall | hive-world miners who are part alien: pale purplish skin, ridged bald skulls, some with a third arm, in worn industrial overalls with autoguns and mining tools, a ragged cult banner behind them in the dark
U-aberrants.png | Tall | hulking, deformed hybrid brutes with ridged skulls and hunched shoulders, swinging heavy power picks and hammers, tattered mining gear, purple-grey skin
U-patriarch.png | Tall | an enormous ancient four-armed alien predator, bloated, purple and blue chitin, a huge ridged skull, long scything claws, crouched on a mound of bones in a dark cavern under a hive, its hybrid brood kneeling in the shadows
U-canoptek_scarabs.png | Tall | a swarm of small beetle-like silver metal constructs with glowing green eyes, scuttling over black stone, sparks of green energy
U-lychguard.png | Tall | tall elite skeletal silver metal androids in ornate armour, carrying great scythe-bladed staves or glowing green blades with shields, green light in their eye sockets, a black stone tomb behind them
U-necron_overlord.png | Tall | a regal skeletal silver metal android lord with a high ornate crest and a tattered dark cloak, holding a staff crackling with green light, green eyes burning, standing in a vast black tomb
U-termagants.png | Tall | a pack of small six-limbed alien hunters with pale bone carapace and dark purple flesh, living guns in their claws, swarming over rubble
U-tyranid_warriors.png | Tall | tall six-limbed alien warrior-beasts with pale bone carapace and dark purple flesh, bone blades and living guns, a spore-filled sky behind them
U-carnifex.png | Tall | a huge armoured alien living battering ram with pale bone carapace and dark purple flesh, two pairs of scything talons and crushing claws, charging through ruins
U-hive_tyrant.png | Tall | a towering winged alien monster lord with pale bone carapace and dark purple flesh, bone swords and a lash whip, a swarm of smaller creatures at its feet, a dark spore-filled sky
U-choir_pilgrims.png | Tall | a band of ragged pilgrims in ash-grey robes with hoods, carrying staves, candles and improvised blades, singing hymns as they march, faces smeared with ash, an ash-covered road behind them
U-choir_wardens.png | Tall | ash-grey robed pilgrim guards with old military rifles and scraps of stolen armour, holding a line on a road and singing, candles fixed to their shoulders
U-choir_cantors.png | Tall | tall robed pilgrim hymn-leaders in ash-grey vestments carrying flamers, mouths open in song, fire roaring from their weapons
U-repentia.png | Tall | penitent warrior nuns in ragged red robes with almost no armour, swinging huge two-handed chainswords, hooded, driven on in frenzy, black and crimson
U-penitent_engine.png | Tall | tall gaunt walking machines, each with a condemned penitent wired into its frame, huge buzz-saw arms and flamers, ragged red cloth and purity seals, black and crimson
U-chained_one.png | Tall | a kneeling walking war machine of an old pattern, irregular and patched in build, bound by four huge chains anchored in the floor of a forge, awake and straining, glowing from the forge hearth before it, sparks and smoke
U-sentry_guns.png | Tall | automated gun turrets on squat tripods, heavy twin guns tracking, no crew, red sensor lights, in a dark stone vestibule
U-lascannon_turrets.png | Tall | heavier automated turrets with long laser cannons on fixed mounts, glowing red lenses, no crew, on a dark stone stair
U-ancient.png | Tall | an ancient walking war machine woken from three centuries of sleep, dust and ash falling off its faded armour, a carved sarcophagus front, one arm a heavy gun, the other a great fist, parchment seals and old battle honours, candles around its feet
U-ancient_at_stair.png | Tall | the same ancient walking war machine standing guard at the top of a deep stone stair in an underground vault, half in shadow, its gun arm raised, sentry guns around it
U-ancient_ork.png | Tall | an ancient walking war machine rebuilt by green-skinned brute mechanics: a big hole in its front armour, crude scrap plates bolted on, a painted tusked glyph, yellow and black hazard stripes, exhaust stacks belching smoke
U-ancient_chaos.png | Tall | an ancient walking war machine rebuilt by fallen warriors: plates of black iron and tarnished brass bolted over its old armour, spikes and chains, an eight-pointed star on its front, glowing red sensor eyes
```

## 3. Map sites still missing

- **Count:** 40 images.
- **Where it shows:** The adventure map. First the main game's sites: Lost Wargear and the monster lairs of decision 0023 (the Spore Crater and the four boss lairs), which stand on the skirmish map and in every campaign chapter. Then the campaign's named places, camps and gates, in chapter order. Today they are code-drawn symbols.
- **Make:** One Square PNG per line (about 1254 × 1254, like the uploaded O- sites).
- **In the game as:** `assets/art/objects/<id>.webp`, 256 × 256, cut out of the grey background and standing on the bottom edge; fires on it flicker by themselves.
- **Picked up:** **Ready.** Drop the file in the project folder; Claude adds one line per picture to `tools/art/painted.json` and runs the importer. No game code needed. The map asks `Art.tex("objects", <type>)` for every site.

```text
RULES: Map sites: one object centred, three-quarter top-down view from about 45 degrees, isolated on a plain flat light-grey background, soft contact shadow, bold silhouette that reads when small.

O-WARGEAR.png | Square | a single ornate weapon and helmet lying on an old battlefield among bones and spent shell casings, a faint golden glow on them
O-spore_crater.png | Square | a fresh blast crater in an ash waste where alien spore pods have fallen, pale bone-like growths and dark purple flesh spreading over the rim, purple spore mist, small six-limbed creatures moving in the haze
O-plague_rift.png | Square | a torn rift in the air over a ruined hive square, green light and flies pouring out, rotting ground and bubbling pools, a vast bloated shape in the glow
O-brood_temple.png | Square | a hidden cult shrine under a ruined hab-block, a dark pit entrance lit purple from below, ragged banners and bones, hybrid sentries in the shadows
O-overlord_vault.png | Square | the great sealed door of a black stone tomb half buried in ash, glowing green lines across it, metal skeletons standing guard
O-capillary_towers.png | Square | tall ribbed organic towers of alien flesh rising from a stripped, dead landscape, feeding tubes reaching into the sky, purple mist
O-pilgrims_gate.png | Square | a road-shrine gate: a stone arch over a pilgrim road, hung with prayer strips and candles, a small statue of a saint in a niche
O-candle_mile.png | Square | a road-shrine: a stretch of road lined with hundreds of melted candles on stone posts, a small shrine at its head
O-kneeling_stone.png | Square | a road-shrine: a great worn stone where pilgrims kneel, its top polished by hands, offerings and candles around it
O-choir_band.png | Square | a camp of ash-grey robed pilgrims around a fire on the road, staves and banners, candles on poles
O-feral_camp.png | Square | a crude camp of green-skinned brutes: scrap huts, a fire pit, trophy poles with skulls, a crooked glyph banner
O-turned_den.png | Square | a fortified ruin taken by deserters, an eight-pointed star daubed on the wall, stolen rifles stacked, torches
O-choir_watch.png | Square | a watch post of ash-grey robed pilgrims blocking a narrow mountain pass with barricades and candles
O-great_congregation.png | Square | a huge crowd of ash-grey robed pilgrims gathered in a hollow between ridges, banners and thousands of candles, singing
O-hymnal_wall.png | Square | a long stone wall covered in carved and painted hymns (shown only as patterns, no letters), offerings piled at its foot
O-lantern_stair.png | Square | a long stone stair climbing a hillside, lined with hanging lanterns and offerings
O-sanctorum.png | Square | a great gothic shrine-cathedral with a golden reliquary glow at its heart, spires, buttresses and candles
O-penitent_gate.png | Square | a massive fortified gate of a shrine fortress, chains, spikes and red penitent cloth hanging from it, braziers
O-penitent_postern.png | Square | a small fortified side door in a high shrine wall, red penitent cloth and chains over it
O-field_of_staves.png | Square | a field of pilgrim staves driven into the ash, hundreds of them, prayer strips fluttering
O-last_well.png | Square | an old stone well with a little shrine roof, pilgrims' cups and candles around it
O-great_forge.png | Square | the heart of a dead forge-hive: a colossal forge with a glowing hearth, chimneys, chains and cranes
O-forge_door.png | Square | a huge riveted iron door into a forge hall, red light under it, guarded by barricades
O-works_gate.png | Square | a heavy industrial gate in a compound wall of a manufactorum, barricaded with crates
O-scrap_gate.png | Square | a side gate walled up with wrecked vehicles and scrap, a crude glyph painted on it
O-muster_square.png | Square | a ruined parade square with fallen statues and abandoned supply crates
O-iron_graves.png | Square | a field of wrecked and rusted war machines half sunk in ash
O-sanctum_stair.png | Square | the top of a deep stone stair leading down into the dark, gun turrets on either side, faint candlelight below
O-gun_gallery.png | Square | a vaulted stone doorway lined with automated gun turrets on brackets, red sensor lights
O-sergeants_post.png | Square | an old guard post with a helmet, a rifle and a faded banner left on a stand, dust over everything
O-hall_of_slabs.png | Square | a low hall of stone slabs with carved armoured figures on each slab, candles burning
O-sluice_gate.png | Square | a rusted sluice gate on a stair down to an underground cistern, dark water, cultist rags and an eight-pointed star scratched on it
O-sump_tribe.png | Square | a crude camp of green-skinned brutes in a dripping underground tunnel, scrap huts and a fire
O-null_spire.png | Square | a tall needle of seamless black stone with no door or joint, rising from black ground, a ring of standing stones around it, a faint dark shimmer in the air
O-ring_wardens.png | Square | a gap in a ring of tall standing stones, ash-grey robed pilgrims standing guard with candles and rifles
O-standing_choir.png | Square | a ring of pilgrims standing still in the ash, cased in grey ash like statues, candles at their feet
O-long_trace.png | Square | the survey station of a dead forge-hive: a squat blockhouse with a tall mast of weather vanes on its roof, and under a raised shutter a drum of parchment where a quill draws one long line broken by gaps, ash drifting around it
O-stair_head.png | Square | the head of a deep shaft: a low blockhouse of forge-steel plate with one firing slit, its blast door standing open, steps going down into a cold light, a round seal over the lintel, one lamp alight on a mast
O-garrison_redoubt.png | Square | a redoubt dug across a mountain pass: a rampart of gabions and sandbags behind a row of sharpened stakes, two heavy guns, a watch fire, a ragged regimental colour with its central emblem cut out, leaving a hole
O-feral_stockade.png | Square | a stockade of wrecks across a mountain pass: a palisade of girders and hull plates with a crude gate, two skulls on poles, a fire burning behind it (Ork colours)
```

## 4. Battle backdrops

- **Count:** 3 images.
- **Where it shows:** Behind the quick battle, the battle report and the edges of the played battlefield (the middle of the field is painted with the terrain). Today code-drawn pictures.
- **Make:** One Wide PNG per line, 16:9 like the uploaded screens (1672 × 941); 3:2 also works but loses its top and bottom edges.
- **In the game as:** `assets/art/screens/battle_field.webp`, `battle_lair.webp`, `battle_siege.webp` at the painting's own size.
- **Picked up:** **Ready.** Drop the file in the project folder; Claude adds one line per picture to `tools/art/painted.json` and runs the importer. No game code needed. The battle screens already ask for these three names.

```text
RULES: Battlefield backdrops: ground seen from a high three-quarter angle, an open empty middle with no figures in it so troops can stand on it, scenery and smoke only around the edges and far back.

S-BATTLE-field.png | Wide | an open battlefield on the ash plains, scorched craters, a distant ruined hive skyline under a red sky, smoke along the horizon
S-BATTLE-lair.png | Wide | the floor of a dark ruined cavern or hive basement, broken pillars and bones around the edges, a sickly glow from the shadows
S-BATTLE-siege.png | Wide | ground before the walls of a fortress, the walls along the right side, fires on the battlements, shell craters in the open ground
```

## 5. Fog over unexplored land

- **Count:** 1 image.
- **Where it shows:** The adventure map: everything not yet explored, so most of the map at the start of a game. Today a code-drawn smoke tile.
- **Make:** One Square PNG, seamless (it repeats).
- **In the game as:** `assets/art/terrain/shroud.webp`, 512 × 512.
- **Picked up:** **Needs a small importer change** (Claude): the importer turns a terrain painting into three turned tiles named `_01` to `_03`, while the map asks for `terrain/shroud`. No game code.

```text
RULES: Terrain tiles: seamless and tileable, viewed straight down, flat, no horizon, no shadows of tall objects, even soft light, small detail spread evenly, nothing in the centre stands out.

T-SHROUD.png | Square | seamless drifting dark smoke and ash cloud for unexplored land, soft and even, no shapes, dark charcoal grey with faint ember specks
```

## 6. Power icons, one per power (the spells)

- **Count:** 4 images (43 pieces).
- **Where it shows:** The hero screen, the map's side panel, the battlefield's list of powers to cast and the message when a hero learns one. Today six code-drawn glyphs, one per kind of power (blast, buff, curse, heal, march, teleport), tinted with the discipline's colour.
- **Make:** Four sheets (9, 9, 9 and 16 icons), shapes as listed.
- **In the game as:** One 96 × 96 PNG per power: `assets/art/icons/power_<power id>.png`.
- **Picked up:** **Needs code first** (Claude, small): a tool that cuts a sheet into its cells; `UIKit.power_tile` asks for `power_<kind>` and tints it, so it must ask for `power_<power id>` first and not tint a painted icon.

```text
RULES: Icons: fine engraved gold line on a plain near-black background, one bold symbol per cell, thick clean outlines, strong contrast, gothic ornament, flat, readable at 32 pixels.

SHEET-I-POWERS-1.png | Square | one sheet of 9 separate power icons (the game's spells) in a grid of 3 rows by 3 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a beam of golden light falling on a raised sword; 2) a giant golden hand pushing forward behind a marching boot; 3) a radiant sunburst over an open wound closing; 4) a golden shield with an eye on it deflecting a lightning bolt; 5) a heart wreathed in holy fire; 6) a fallen helmet with golden light rising from it in the shape of wings; 7) blue lightning bursting from an armoured fingertip; 8) a gauntleted fist glowing with blue power; 9) an hourglass wrapped in a blue veil of light
SHEET-I-POWERS-2.png | Square | one sheet of 9 separate power icons (the game's spells) in a grid of 3 rows by 3 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a shattered circle of runes, the pieces falling apart; 2) a beast made of blue flame charging; 3) a glowing blue gateway opening in the air; 4) a black and blue whirlpool tearing open; 5) a blood drop with wings, burning red; 6) forked lightning striking down from a storm cloud; 7) a sword laid over a sealed scroll of oath; 8) a commander's raised sword with laurel; 9) three crossed weapons: rifle, sword and missile
SHEET-I-POWERS-3.png | Square | one sheet of 9 separate power icons (the game's spells) in a grid of 3 rows by 3 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) streaks of fire falling from the sky onto the ground; 2) a crooked bolt of green lightning; 3) a green fist punching forward with motion lines; 4) a green puff of smoke with a pair of boots vanishing in it; 5) a cracked brute skull with green energy bursting out of its eyes; 6) a green energy beam shooting out of two glowing eyes; 7) a gush of green psychic fire from a wide-open tusked mouth; 8) a giant green foot stamping down; 9) a brute's pointing finger
SHEET-I-POWERS-4.png | Square | one sheet of 16 separate power icons (the game's spells) in a grid of 4 rows by 4 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a huge roaring tusked head with a war cry; 2) a crowd of raised green fists; 3) a green wave of brute heads crashing forward; 4) a burning eye shooting red fire; 5) a third eye open on a horned brow; 6) a melting clock face in purple light; 7) a withered black skull in a ring of purple runes; 8) a mutated muscular arm with claws; 9) flesh dripping like wax with tentacles sprouting; 10) threads of blue and pink light woven around a feather; 11) a cloud of fat flies over a green fog; 12) a thorned whip curled around a purple flame; 13) a dripping blood handprint on a scroll; 14) a cracked golden crown pierced by a blade; 15) a broken shield and a notched sword crossed over an eight-pointed star; 16) a horned armoured silhouette sprouting daemonic wings
```

## 7. Relic icons, one per relic

- **Count:** 4 images (48 pieces).
- **Where it shows:** Relic slots on the hero screen and the side panel, the relic vault and the message when a relic is found. Today 26 code-drawn icons shared between the 48 relics (9 banners share one).
- **Make:** Four sheets of 12 icons each.
- **In the game as:** One 96 × 96 PNG per relic: `assets/art/icons/relic_<relic id>.png`.
- **Picked up:** **Needs a sheet cutter** (Claude, small) and each relic's `icon` in `data/artifacts.json` set to its own id. No game code: `UIKit.relic_tile` already shows `relic_<icon>`.

```text
RULES: Icons: fine engraved gold line on a plain near-black background, one bold symbol per cell, thick clean outlines, strong contrast, gothic ornament, flat, readable at 32 pixels.

SHEET-I-RELICS-1.png | Wide | one sheet of 12 separate relic and wargear icons, each a single object in a grid of 3 rows by 4 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a massive armoured gauntlet crackling with blue energy; 2) a long sword with a holy wax seal on its crossguard; 3) a huge two-handed chainsword; 4) a heavy warhammer with lightning around its head; 5) a winged golden mace of office; 6) an ornate flanged mace wrapped in prayer ribbons; 7) a tall staff with a glowing crystal head; 8) a crude piston-driven crushing claw; 9) a crude oversized energy cannon with crackling coils and a wide barrel; 10) a brass axe with a skull rune and blood on its edge; 11) a black spiked mace with a horned skull head; 12) a sword with a living eye in its hilt and dark flame on the blade
SHEET-I-RELICS-2.png | Wide | one sheet of 12 separate relic and wargear icons, each a single object in a grid of 3 rows by 4 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) an ornate master-crafted breastplate with gold filigree; 2) a massive bulky armour suit shown from the front; 3) a radiant golden breastplate with a skull and laurels; 4) crude riveted scrap armour plates; 5) a hulking piston-driven scrap armour suit; 6) a crimson church banner with a fleur-de-lis and candles; 7) a tall holy icon pole topped with a skull and wings; 8) a blue and gold war banner on a crossbar; 9) a great golden banner blazing with light; 10) a pole with skulls and helmets stacked on it; 11) a ragged scrap banner with a crude painted tusked face; 12) a brass-framed banner dripping blood
SHEET-I-RELICS-3.png | Wide | one sheet of 12 separate relic and wargear icons, each a single object in a grid of 3 rows by 4 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a banner of shimmering blue and pink warp-fire; 2) a rotten green banner with flies around it; 3) a purple silk banner with tassels and a curved horn; 4) red wax seals with long parchment strips; 5) a hand-held scanner with a glowing green screen; 6) an armoured jump pack with twin thrusters; 7) an amulet on a rosary chain glowing with a faint shield; 8) a surgeon's gauntlet with saws and needles; 9) a crystal-lined hood that rises behind a head; 10) a tall shield crackling with energy at its edges; 11) an ornate golden shield with a fleur-de-lis; 12) a gold-and-iron halo ring with a skull
SHEET-I-RELICS-4.png | Wide | one sheet of 12 separate relic and wargear icons, each a single object in a grid of 3 rows by 4 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a heavy dark cloak with armoured plates sewn in; 2) an ancient golden shield with angel wings; 3) a brazier on a pole burning with white-gold fire; 4) a round toothy red critter with a huge mouth; 5) a brute's torso half replaced by riveted metal; 6) a crude machine projecting a green energy bubble; 7) a glowing red bionic eye; 8) a brain pierced by iron spikes and wires; 9) a brass collar with a skull rune; 10) an open eye in blue and pink flame; 11) a jagged shard of black stone with a faint dark glow; 12) a glowing green orb in a dark metal cradle
```

## 8. Town buildings

- **Count:** 48 images.
- **Where it shows:** The stronghold screen: each building stands on its plot once built, and its build card. Today 48 Blender renders (decision 0019), which work.
- **Make:** One Square PNG per line, the building alone on light grey (the walls: a Wide picture).
- **In the game as:** `assets/art/buildings/<faction>_<id>.webp`: a cut-out trimmed to at most 512 px, standing on its plot; the walls are a 600 × 400 build card only.
- **Picked up:** **Ready.** Drop the file in the project folder; Claude runs the importer. No code needed. `tools/art/painted.json` already lists all 48; a painting replaces the render.

```text
RULES: Buildings: the town screen shows the stronghold as a place, like the town screens of classic hero-and-town strategy games, and each building stands on its own plot there as soon as it is built. So each building is painted alone, as an exterior: seen from the front and a little from one side, from about 25 degrees above, the whole building from its foundation to the top of its highest spire with a little ground around its base, nothing cut off at the edges, isolated on a plain flat light-grey background, soft contact shadow, no other buildings, no sky, no scenery, no people bigger than a doorway. Evening light, warm firelight in its windows and braziers, the same painterly finish as the stronghold paintings (ST-). The walls are the one exception: a wide view.

B-sororitas-dwelling_1.png | Square | Schola Progenium: a stern gothic training hall of pale stone with a walled drill yard in front of it, practice targets and a small bell tower (Sororitas colours)
B-sororitas-dwelling_2.png | Square | Seraphim Aerie: a tall slender gothic tower crowned by an open stone launching platform with carved golden wings, braziers burning at its top (Sororitas colours)
B-sororitas-dwelling_2b.png | Square | Dominion Preceptory: a fortified gothic hall with four squat corner turrets and a wide armoured gate for transports (Sororitas colours)
B-sororitas-dwelling_3.png | Square | Battle Sanctum: a gothic chapel with a great glowing rose window above a heavy door, fuel tanks for flamers along its side, candles in the niches (Sororitas colours)
B-sororitas-dwelling_3b.png | Square | Celestian Sanctum: a gilded dome over a round colonnade of white stone, a golden statue of a winged armoured saint on top (Sororitas colours)
B-sororitas-dwelling_4.png | Square | Exorcist Organ-Chapel: a tall chapel whose front is a giant gilded pipe organ, its brass pipes rising above the roof, incense smoke (Sororitas colours)
B-sororitas-dwelling_4b.png | Square | Paragon Forge: a gothic forge-chapel with tall chimneys and a great arched door glowing with forge light, an armoured walker suit standing by the door (Sororitas colours)
B-sororitas-treasury.png | Square | Administratum Office: a severe columned office of grey stone with a wide stair up to its portico, sealed parchment crates stacked by the door (Sororitas colours)
B-sororitas-walls.png | Wide | Void-Shielded Walls: high convent walls with gun turrets, seen from inside the stronghold, a shimmering golden energy dome rising over them, crimson banners (Sororitas colours); a wide view, not cut out
B-sororitas-power_hall_1.png | Square | Scriptorium: a square library tower of pale stone with tall pointed windows lit by candlelight, a steep slate roof (Sororitas colours)
B-sororitas-power_hall_2.png | Square | Convent-Shrine: the library tower grown into a great shrine spire, gilded pinnacles, rows of glowing windows, a golden fleur-de-lys at its peak (Sororitas colours)
B-sororitas-relic_vault.png | Square | Relic Vault: a squat stone vault with iron-barred doors, crowned by a gilded reliquary casket under a small canopy (Sororitas colours)
B-space_marines-dwelling_1.png | Square | Scout Barracks: low rockcrete bunker-barracks with a sandbagged firing range in front of it, targets and a sniper's watchtower (Space Marine colours)
B-space_marines-dwelling_2.png | Square | Company Barracks: a massive gothic barracks hall of grey stone with a square tower, blue and gold company banners, a two-headed eagle over the gate (Space Marine colours)
B-space_marines-dwelling_2b.png | Square | Assault Cloister: an arcaded stone cloister around a yard, a round raised launch pad for jump-pack warriors beside it (Space Marine colours)
B-space_marines-dwelling_3.png | Square | Teleportarium: a domed hall ringed by tall metal pylons crackling with blue-white energy (Space Marine colours)
B-space_marines-dwelling_3b.png | Square | Chapter Armoury: a fortified armoury with heavy blast doors and a gantry crane, ammunition crates, coolant glowing blue through its vents (Space Marine colours)
B-space_marines-dwelling_4.png | Square | Sanctum of Ancients: a dark stone mausoleum hall with carved sarcophagi by its doors and an ancient armoured walking war machine standing guard before it, candles (Space Marine colours)
B-space_marines-dwelling_4b.png | Square | Chapter Forge: forge halls of dark stone under tall smoking stacks, a great cog on the gable, molten light in the doors, a half-built slab-sided battle tank outside (Space Marine colours)
B-space_marines-treasury.png | Square | Administratum Office: a grim columned office of dark grey stone with a stair and bronze doors, blue banners (Space Marine colours)
B-space_marines-walls.png | Wide | Void-Shielded Walls: massive bastion walls with gun batteries, seen from inside the fortress, a shimmering blue energy shield over them (Space Marine colours); a wide view, not cut out
B-space_marines-power_hall_1.png | Square | Reclusiam: a dark chapel of black stone with a huge carved skull above its door, black and gold banners, skull candles (Space Marine colours)
B-space_marines-power_hall_2.png | Square | Librarius: a tall slender tower of grey stone with a great crystal burning with blue psychic light at its top, glowing blue windows (Space Marine colours)
B-space_marines-relic_vault.png | Square | Relic Vault: a squat sealed vault of grey stone with a heavy round door bearing a golden two-headed eagle (Space Marine colours)
B-orks-dwelling_1.png | Square | Grot Pens: fenced scrap-metal pens full of small green goblins and round toothy critters, a leaning shack with a watch post (Ork colours)
B-orks-dwelling_2.png | Square | Da Mob Hut: a big ramshackle hut of welded scrap plates with a rusty corrugated roof, a smoking chimney and a crude glyph banner (Ork colours)
B-orks-dwelling_2b.png | Square | Burna Works: a scorched scrap workshop of fuel tanks and pipes, a tall stack belching flame, fuel drums piled around it (Ork colours)
B-orks-dwelling_3.png | Square | Fightin' Pit: a sunken ring of welded scrap walls with spiked posts and floodlights, a crude glyph banner over its gate (Ork colours)
B-orks-dwelling_3b.png | Square | Mek Shop: a scrap workshop with a crane, a big cog sign on its roof and sparks flying from the open door, a small clanking walker half-built outside (Ork colours)
B-orks-dwelling_4.png | Square | Mek's Foundry: a huge scrap foundry with a glowing furnace mouth and smokestacks, a giant clanking walker half-built beside it under a crane (Ork colours)
B-orks-dwelling_4b.png | Square | Da Bossbunka: a bunker of tank hulls welded together, gun barrels sticking out, yellow and black hazard stripes, a heavy gate (Ork colours)
B-orks-treasury.png | Square | Teef Bank: a squat scrap strongroom with a vault door and a big painted tooth sign on its roof, sacks of fangs by the door (Ork colours)
B-orks-walls.png | Wide | Scrap Ramparts: crooked walls of welded scrap and tyres, seen from inside the town, a crackling green force-field dome over them projected by a crude machine (Ork colours); a wide view, not cut out
B-orks-power_hall_1.png | Square | Weirdboy Tower: a tall crooked scrap tower with copper rods on top crackling with green lightning (Ork colours)
B-orks-power_hall_2.png | Square | Idol of Gork: the weirdboy tower grown into a giant scrap-metal idol, the head of a roaring tusked god, fires burning in its eyes, green lightning (Ork colours)
B-orks-relic_vault.png | Square | Da Loot Pile: a huge heap of looted weapons, helmets and trophies under a crooked tin roof on poles (Ork colours)
B-chaos-dwelling_1.png | Square | Cult Shrine: a desecrated stone altar under a brass eight-pointed star on a pole, the ragged tents of cultists, candles and bones (Chaos colours)
B-chaos-dwelling_2.png | Square | Legion Barracks: a brutal black stone hall with spiked buttresses and brass trim, a horned helm carved above its heavy gate (Chaos colours)
B-chaos-dwelling_2b.png | Square | Havoc Redoubt: a spiked black redoubt bristling with heavy gun barrels on its battlements, ammunition crates (Chaos colours)
B-chaos-dwelling_3.png | Square | Chapel of the Dark Gods: a spiked black chapel, its round window shaped as an eight-pointed star burning red, chains on the walls (Chaos colours)
B-chaos-dwelling_3b.png | Square | Chosen Hall: a pillared hall of black stone and brass, skull trophies and tattered banners between the pillars (Chaos colours)
B-chaos-dwelling_4.png | Square | Helbrute Pit: a deep pit walled in black stone, glowing red from below, great chains running down into it from iron posts (Chaos colours)
B-chaos-dwelling_4b.png | Square | Soul Forge: an infernal forge of brass and black stone, horned chimneys spewing warp fire, a six-legged daemonic war machine half-built beside it (Chaos colours)
B-chaos-treasury.png | Square | Slave Pens: iron cages and pens of captives beside a counting house of black stone, braziers (Chaos colours)
B-chaos-walls.png | Wide | Noctilith Crown: jagged black walls crowned with tall black stone spires that hum with dark energy, seen from inside the citadel (Chaos colours); a wide view, not cut out
B-chaos-power_hall_1.png | Square | Dark Fane: a slender black stone spire lit by red candles, a burning eight-pointed star at its tip (Chaos colours)
B-chaos-power_hall_2.png | Square | Sorcerer's Spire: a tall twisted spire of black stone with rings of warp fire floating around its peak (Chaos colours)
B-chaos-relic_vault.png | Square | Trophy Vault: a brass-doored vault of black stone heaped with skulls, stolen relics glowing in iron cages beside it (Chaos colours)
```

## 9. More hero faces

- **Count:** 13 images.
- **Where it shows:** Every hero portrait and map medallion. Each hero keeps one face for life, picked by name, so two heroes of a class can look different. Every class already has one painted face; Hospitaller, Librarian and Sorcerer have two.
- **Make:** One Tall PNG per line (4:5 like H-canoness-01.png).
- **In the game as:** `assets/art/heroes/<class>_02.webp` / `_03.webp` (512 × 640) and a 192 × 192 round `_medallion` of the face.
- **Picked up:** **Ready.** Drop the file in the project folder; Claude adds one line per picture to `tools/art/painted.json` (with where the face is, for the medallion) and runs the importer. No game code needed: `Art.hero_of()` already picks `_02` and `_03`.

```text
RULES: Hero portraits: waist-up, three-quarter view, looking at the viewer, finely detailed figure, same finish as the Canoness.

H-canoness-02.png | Tall | a young fierce female war-commander of a militant church order with a flaming jump pack on her back, ornate power armour, a roaring chainsword, embers swirling around her, burning sky behind (Sororitas colours)
H-canoness-03.png | Tall | an elderly grey-haired female war-commander of a militant church order, calm and terrifying, ornate power armour, carrying an ornate brazier of holy fire on a pole and a pistol, ranks of armoured sisters behind her in the smoke (Sororitas colours)
H-hospitaller-03.png | Tall | an old female battlefield surgeon of a militant church order, spectacles, white robes over ornate armour, holding a prayer book and a bone saw, rows of cots and candles behind her (Sororitas colours)
H-captain-02.png | Tall | a super-soldier commander in an ornate helmet with a tall crest, glowing eye lenses, holding a relic power sword upright, company banner behind him, smoke and searchlights (Space Marine colours)
H-captain-03.png | Tall | a super-soldier commander with a jump pack, dark skin, short grey beard, holding a thunder hammer, diving out of a red sky, flames trailing from the jump pack (Space Marine colours)
H-librarian-03.png | Tall | a battle-psyker super-soldier in a helmet with a crystalline hood, a glowing sword wreathed in blue warp fire, a storm of psychic energy around him (Space Marine colours)
H-warboss-02.png | Tall | a huge green-skinned brute warlord with a mechanical claw arm, gold teeth, a fur cloak, a horned helmet, grinning, burning scrap town behind him (Ork colours)
H-warboss-03.png | Tall | a scarred one-eyed green-skinned brute warlord with a bionic eye and jaw, sitting on a throne of scrap and skulls, small goblins kneeling around him (Ork colours)
H-weirdboy-02.png | Tall | a gaunt green-skinned brute shaman with copper wires and a metal brace around his head, green energy arcing between his hands, two small goblins holding him by chains (Ork colours)
H-weirdboy-03.png | Tall | a green-skinned brute shaman vomiting a torrent of green psychic fire, eyes rolled back, tribal bone charms (Ork colours)
H-chaos_lord-02.png | Tall | a fallen super-soldier warlord in a fully enclosed horned helmet with glowing red eye slits, long lightning claws dripping blood, banners of flayed hide behind him, an eight-pointed star on his chest plate (Chaos colours)
H-chaos_lord-03.png | Tall | a fallen super-soldier warlord with one arm mutated into a huge crab-like claw, laughing, ruined temple behind him lit by red warp-light (Chaos colours)
H-sorcerer-03.png | Tall | a fallen super-soldier sorcerer in a helmet shaped like a horned skull, a third eye glowing on the helmet's brow, a sword wreathed in blue and pink flame (Chaos colours)
```

## 10. Sub-faction paintings and badges

- **Count:** 24 images (40 pieces).
- **Where it shows:** Nowhere yet. The game has 20 sub-factions (6 Orders, 4 Chapters, 5 Clans, 5 allegiances) chosen at the start, shown only as text. A painting per sub-faction could open its side's turn, and a badge could stand beside its name.
- **Make:** 20 Wide paintings (16:9 or 3:2), then 4 badge sheets.
- **In the game as:** Proposed: `assets/art/screens/subfaction_<id>.webp` (falls back to the faction's painting) and `assets/art/emblems/<id>.png`, 256 × 256.
- **Picked up:** **Needs code first:** nothing asks for these yet, and a sheet cutter for the badges.

```text
RULES: Paintings: one feature illustration per sub-faction, not a contact sheet. The sub-faction's palette below overrides the faction colours; the Canoness anchor sets the technique. Put the main figure at about 60 to 70% of the width and keep the left third quieter and darker for text. Use the game's own heroes and troop types; approved heraldry as a symbol only. No frames, captions or writing. Badges: enamelled metal heraldry on near-black, one bold symbol per cell, all the same size, wide gaps, readable at 32 pixels.

SF-martyred_lady.png | Wide | Order of Our Martyred Lady. Palette: Black armour, deep crimson cloth, white devotional details and weathered gold. Scene: A battle-scarred Sister raises a recovered devotional standard beside a damaged shrine while Battle Sisters hold the steps behind her. The foreground figure is resolute, the supporting formation close and protective. A fallen helmet and candle-lit memorial suggest sacrifice without becoming the focal subject. Use the Order's skull-and-ankh badge as a small heraldic detail and keep parchment blank.
SF-valorous_heart.png | Wide | Order of the Valorous Heart. Palette: Black armour and black outer cloth; white lining and gloves, with restrained red accents. Scene: A scarred Sororitas leader stands immovable at a ruined gate, backed by Celestian Sacresants with shields and a Retributor firing position. The main composition is vertical and defensive, with sparks and incoming impacts around the group. Make black-on-black shapes readable through brushwork, edge light and white cloth details. Add the cross-and-heart badge once, clearly.
SF-bloody_rose.png | Wide | Order of the Bloody Rose. Palette: Blood-red armour, black outer cloth and pale lining. Scene: A fierce Sister leads a close-combat rush down broken chapel steps with her blade extended, while Seraphim cross the smoke behind her. Build a sharp forward diagonal and keep the red armour distinct from surrounding orange fire. A blood-red rose on a dark armour field identifies the Order. The face is determined and the anatomy and weapon grip remain precise.
SF-argent_shroud.png | Wide | Order of the Argent Shroud. Palette: Silver armour, pale cloth with red inner lining or accents. Scene: A silver-armoured heroine strides through a shell-torn arch to shield another Sister and rally the advancing line. The foreground action is a decisive protective movement, with a bright silver silhouette against dark smoke. Use modest red cloth accents and a black skull within an iron halo as heraldry. The silver reads as battered painted metal, with no glossy render finish.
SF-sacred_rose.png | Wide | Order of the Sacred Rose. Palette: White armour, black cloth, restrained red lining and weapon accents. Scene: A calm Sister directs a measured bolter firing line across a ruined nave. A Retributor and the existing Exorcist silhouette support the ranged theme at lower contrast. Build a composed horizontal rhythm with controlled faces and stable stances. A white rose on a dark field is visible on the leader. Keep white armour distinct from the pale smoke by using warm edges and deep shadow.
SF-ebon_chalice.png | Wide | Order of the Ebon Chalice. Palette: Black armour, white outer cloth, red lining and worn gold fittings. Scene: A solemn Canoness holds a ceremonial flame before an ancient shrine while disciplined Sisters stand behind her. White outer cloth and a flaming chalice motif distinguish the Order from the Valorous Heart. Emphasise ritual, inherited faith and the strength of the leader's presence. The brazier light joins the upper-left warm key without washing out the white cloth or producing readable writing.
SF-ultramarines.png | Wide | Ultramarines. Palette: Deep blue armour, gold trim, cream seals and restrained white heraldry. Scene: A Captain at a shattered command parapet directs Tactical Marines and Intercessors in a coordinated advance. Build the image around a steady, upright command silhouette and disciplined ranks; the white inverted-omega badge sits clearly on one shoulder. Show bolters and the current infantry silhouettes. Warm fire from the upper left catches the blue armour; ember-dark smoke leaves a quiet left panel.
SF-blood_angels.png | Wide | Blood Angels. Palette: Deep red armour, gold ornament and black accents. Scene: An assault leader drives forward with Assault Intercessors through an ember-filled breach. Use a descending blade and sharply advancing bodies to create a powerful diagonal composition. Place a winged blood-drop motif on a shoulder or small banner, with the cloth streaming behind the leader. Preserve current Captain and infantry silhouettes while making the red armour and aggressive tempo unmistakable.
SF-space_wolves.png | Wide | Space Wolves. Palette: Pale blue-grey armour, fur, bone trophies and weathered gold. Scene: A weathered Captain-like warrior surveys a broken ash ridge with Scouts moving through cover below. Fur, wolf trophies and a wolf-head shoulder badge establish the Chapter. Arrange the group as hunters rather than a parade formation. A restrained cold rim from the ruined landscape contrasts with the project's warm upper-left firelight. Keep the hero's face and main weapon clear of the crop edges.
SF-white_scars.png | Wide | White Scars. Palette: White armour, red markings and restrained bronze-gold ornament. Scene: A Captain and current-roster infantry sweep rapidly across a windswept ash causeway. Use streaming cloth, low drifting dust and a long diagonal movement line to convey speed. A red lightning-bolt badge provides a strong local accent on the white armour. Stage a flanking advance using infantry already in the game; background silhouettes continue the same troop vocabulary.
SF-goffs.png | Wide | Goffs. Palette: Black armour plates, bold white checks, green skin and battered iron. Scene: A massive Warboss with a brutal close-combat weapon pushes through a broken barricade, with compact ranks of Boyz behind him. Give him a broad, heavy, forward-driving silhouette; use black plates and white checks to make the clan readable. Add a bull-head emblem to one armour panel. Keep the scene weighty and aggressive rather than vehicle-led.
SF-evil_sunz.png | Wide | Evil Sunz. Palette: Red-painted plates and equipment, scorched metal, yellow flame accents and green skin. Scene: Stormboyz launch through a torn industrial gantry while a red-armoured Ork leader urges the mob onward. Use a strong rising-forward diagonal, trailing smoke and clearly separated rocket silhouettes. A grinning red-and-yellow sun badge sits on a visible panel. Let motion and red paint carry the clan identity while preserving recognisable current-roster Orks.
SF-bad_moons.png | Wide | Bad Moons. Palette: Yellow and black plates, polished gunmetal, brass details and green skin. Scene: A richly equipped Warboss or Nob fires a conspicuously oversized gun from a fortified rubble mound, with heavily armed Boyz and ammunition piles behind him. The composition is broad and ostentatious, with bright yellow plates and expensive-looking scavenged weapon fittings. Place a snarling crescent-moon motif on a large armour panel. Keep the guns mechanically readable and the silhouette distinct from the Goff melee leader.
SF-blood_axes.png | Wide | Blood Axes. Palette: Muted olive-brown camouflage, military cloth, worn metal and green skin. Scene: A cunning Ork leader studies a flank from behind broken masonry while Boyz move low through adjacent cover. Use interrupted silhouettes, irregular camouflage patches and a restrained, watchful posture. A crossed-axes badge marks one shoulder or satchel. The scene communicates scouting and practical tactics through staging and existing Ork equipment, with the left panel remaining quiet for interface text.
SF-deathskulls.png | Wide | Deathskulls. Palette: Blue warpaint and armour plates, white skull marks and mismatched salvaged metal. Scene: A blue-painted Ork looter brandishes a captured mechanical component beside a patched Killa Kan, with a Deff Dread silhouette in the haze. Show mismatched riveted panels, repurposed weapons and a horned white skull emblem on blue. Build a cluttered but legible salvage-yard story around one clear foreground figure; keep loose scrap away from the interface text area.
SF-undivided.png | Wide | Chaos Undivided. Palette: Black and gunmetal armour, tarnished gold, crimson cloth and warm ember light. Scene: A Chaos Lord stands on a broken command dais, directing Chaos Marines and Chosen through a ruined gate. A single eight-pointed star anchors the heraldry. Use varied battle-worn armour and a coherent dark host, with a stern, controlled command posture. This is the game's Chaos Undivided allegiance; the picture should not identify it as a specific additional playable Legion.
SF-khorne.png | Wide | Khorne. Palette: Crimson armour, brass trim and deep black shadow. Scene: A heavily armoured Chaos champion strides over a shattered threshold with a brutal axe or chain weapon raised for close combat. Chaos Marines press behind him in a compact assault. Use hard angular forms, hot sparks and a brass skull-shaped emblem to establish allegiance. The focal action is physical attack, with no spellcasting. Retain the game's Chaos Lord and marine anatomy.
SF-nurgle.png | Wide | Nurgle. Palette: Corroded green armour, bone, rusted bronze and low sickly-green mist. Scene: An implacable armoured Chaos leader advances through a collapsed industrial nave with Chaos Marines in close formation. Pitted metal, corroded seams and heavy hanging cloth convey endurance. A restrained three-lobed emblem appears on a shoulder. Use low mist and unhealthy reflected light around the ground while retaining warm upper-left firelight and a clear, solid foreground silhouette.
SF-tzeentch.png | Wide | Tzeentch. Palette: Deep blue armour, gold trim and restrained violet-cyan magical light. Scene: A Sorcerer turns beside a fractured arch, weaving a controlled loop of warpflame while Chaos Marines hold the space behind him. Build the composition around curved gestures and layered depth, with the face and staff readable. An eye-in-flames badge identifies the allegiance. Keep the magical accent local and painterly, with warm firelight still unifying the scene; any floating forms are abstract symbols, never writing.
SF-slaanesh.png | Wide | Slaanesh. Palette: Deep purple and black, pale highlights and polished but weathered metal. Scene: An elegant, fully armoured Chaos champion moves with unsettling precision through a broken colonnade, with Raptors descending behind. Use elongated movement lines, trailing cloth and sharp controlled weapon gestures to convey exceptional speed. A small approved Slaanesh heraldic sign is integrated into the armour. The image remains grim and martial, with restrained colour and a strong readable central figure.
SHEET-E-ORDERS.png | Wide | one sheet of 6 separate emblems, each a heraldic symbol painted as an enamelled metal badge in a grid of 2 rows by 3 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) an ankh with a white skull, on black and red; 2) a white cross with a red heart at its centre, on black; 3) a single rose dripping blood, red on black; 4) a black skull inside an iron halo, on silver; 5) a white rose, on black; 6) a flaming chalice filled with skulls, on white and black
SHEET-E-CHAPTERS.png | Square | one sheet of 4 separate emblems, each a heraldic symbol painted as an enamelled metal badge in a grid of 2 rows by 2 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a stylised inverted omega symbol, white on blue; 2) a blood drop with wings, red on gold; 3) a howling wolf's head, grey on blue-grey; 4) a lightning bolt, red on white
SHEET-E-CLANS.png | Wide | one sheet of 5 separate emblems, each a heraldic symbol painted as an enamelled metal badge in a grid of 1 row by 5 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a bull's head on black and white checks; 2) a fierce grinning sun, red and yellow; 3) a snarling moon on flames, yellow and black; 4) two crossed axes on a camouflage pattern; 5) a horned skull, white on blue
SHEET-E-GODS.png | Wide | one sheet of 5 separate emblems, each a heraldic symbol painted as an enamelled metal badge in a grid of 1 row by 5 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) an eight-pointed star, gold on black; 2) a stylised skull shaped like an 8, brass on blood red; 3) a three-lobed sickly green sign like three joined circles; 4) an open eye in flames, blue and gold; 5) a symbol merging the male and female signs, purple and pink on black
```

## 11. Full screens and campaign pictures

- **Count:** 19 images.
- **Where it shows:** Nowhere yet. Victory and defeat, level-up, the hero screen, the new week, game setup, a Chaos hero turning into a Spawn, a hero raised again, the campaign menu and one picture per campaign chapter. None of these windows has a picture of its own yet.
- **Make:** One Wide PNG per line, 16:9 like the uploaded screens (1672 × 941).
- **In the game as:** Proposed: `assets/art/screens/<name>.webp` at the painting's own size.
- **Picked up:** **Needs code first** (Claude, small each): each window must ask for its picture, falling back to what it shows today.

```text
RULES: Full screens: wide establishing paintings with the richest finish, keep the middle third calmer where text or panels sit. Campaign art: Cindrael is a shrine world cut off from the light, where burning promethium fields have smouldered for years, ash falls like snow and the night sky glows red.

S-VICTORY-sororitas.png | Wide | armoured warrior nuns raising a crimson banner over a captured fortress, a choir of light (Sororitas colours)
S-VICTORY-space_marines.png | Wide | armoured super-soldiers standing over the ruins of an enemy fortress, a company banner planted (Space Marine colours)
S-VICTORY-orks.png | Wide | green-skinned brutes cheering on top of a smashed fortress, painting glyphs on the walls (Ork colours)
S-VICTORY-chaos.png | Wide | fallen armoured warriors raising an eight-pointed star over a burning fortress, a sorcerer laughing (Chaos colours)
S-DEFEAT.png | Wide | a broken banner lying in the ash before a burning fortress, a cracked helmet beside it, smoke and falling embers, no figures standing
S-LEVEL.png | Wide | a lone armoured hero standing on a ruined height, a shaft of light from the clouds falling on them, wind and embers
S-HERO.png | Wide | a dark armoury alcove with an empty armour stand in the centre, weapon racks and banners in shadow at the sides, candles, calm and dim so panels can sit over it
S-WEEK.png | Wide | ranks of fresh recruits mustering at dawn before a gothic gate, banners raised, smoke and light
S-SETUP.png | Wide | a war council table in a dark gothic hall, an old map spread on it lit by candles, model banners and markers on the map, empty chairs
S-SPAWN.png | Wide | an armoured warrior screaming as their body erupts into tentacles and mutated flesh, armour cracking apart, red and purple warp-light, cultists fleeing
S-REVIVE.png | Wide | a fallen armoured hero lying on a stone altar in a candlelit chapel, golden light rising from their body as they wake
CMP-WORLD.png | Wide | the world Cindrael seen from orbit: a dim planet streaked with burning promethium fields and ash storms, a red glow on the night side, a storm-covered south pole, no labels
CH-1-landfall.png | Wide | chapter picture for 'Landfall': two landing zones on a grey ash plain, smoke trails of descending craft, a pilgrim road with small shrines running between them, ash falling like snow
CH-2-ash_choirs.png | Wide | chapter picture for 'The Ash Choirs': ridge roads and narrow passes at night, long lines of ash-grey robed pilgrims with candles singing on the heights, red sky
CH-3-sanctorum.png | Wide | chapter picture for 'The Sanctorum of Saint Ilsabet': a great shrine-cathedral in a northern valley ringed by a grim fortress wall, red penitent cloth on the walls, pipe-organ missile tanks on the ramparts
CH-4-cinder_forges.png | Wide | chapter picture for 'The Cinder Forges': a dead forge-hive at the equator, colossal chimneys and furnaces, rivers of burning promethium, a chained war machine kneeling before a hearth in the far distance
CH-5-sleeping_ancient.png | Wide | chapter picture for 'The Sleeping Ancient': deep under-hive corridors leading down a stone stair to a vault, gun turrets in the dark, the silhouette of an ancient walking war machine at the bottom in candlelight
CH-6-black_hour.png | Wide | chapter picture for 'The Black Hour': the south pole under a standing storm of ash, a black needle of stone rising from blackstone fields ringed by standing stones and dead pilgrims cased in ash
CH-7-crusade_of_embers.png | Wide | chapter picture for 'Crusade of Embers': the whole northern half of the burning world seen from a height: strongholds, the shrine-cathedral, the forges and the pilgrim road, armies marching to the final battle
```

## 12. Battlefield obstacles

- **Count:** 6 images.
- **Where it shows:** The hexes that block the way on the battlefield (rubble, craters, wrecks on the field; ruins and bones in lairs; the wall in a siege). Today drawn as shapes in code.
- **Make:** One Square PNG per line.
- **In the game as:** Proposed: `assets/art/battle/<kind>.webp`, a cut-out about 128 px.
- **Picked up:** **Needs code first:** `_paint_obstacle` in `scripts/ui/tactical_scene.gd` draws them; it would draw a picture when there is one.

```text
RULES: Battlefield obstacles: one object centred, three-quarter view from about 45 degrees, isolated on a plain flat light-grey background, soft contact shadow.

BO-rubble.png | Square | a heap of broken gothic masonry and twisted girders
BO-crater.png | Square | a shell crater in scorched earth, smoke rising
BO-wreck.png | Square | a burned-out armoured vehicle wreck
BO-ruin.png | Square | a broken section of gothic wall with an empty window arch
BO-bones.png | Square | a mound of bones and skulls
BO-siege_wall.png | Square | a straight section of thick fortress wall with battlements, seen side-on from the front
```

## 13. Other icons

- **Count:** 5 images (35 pieces).
- **Where it shows:** Nowhere yet: nothing asks for these icons. Skills, power points, Chaos boons and the campaign's Legends are shown as words; a defending unit shows the forged shield.
- **Make:** Five sheets, shapes as listed.
- **In the game as:** Proposed: one PNG per icon in `assets/art/icons/` (names in the list at the end).
- **Picked up:** **Needs code first:** nothing asks for these yet, and a sheet cutter.

```text
RULES: Icons: fine engraved gold line on a plain near-black background, one bold symbol per cell, thick clean outlines, strong contrast, gothic ornament, flat, readable at 32 pixels.

SHEET-I-SKILLS.png | Wide | one sheet of 10 separate skill icons in a grid of 2 rows by 5 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a chainsword (Close Combat); 2) a scarred armoured shoulder plate (Fortitude); 3) a war banner on a pole (Command); 4) a road with a marching arrow over a compass rose (Logistics); 5) a spyglass over an open eye (Scouting); 6) a wax-sealed scroll over coins (Requisition); 7) a candle flame inside a halo (Acts of Faith); 8) an eye radiating lightning (Psychic Mastery); 9) a roaring tusked mouth (Waaagh!); 10) an eight-pointed star (Marks of Chaos)
SHEET-I-BATTLE-STATUS.png | Wide | one sheet of 8 separate small battle status icons in a grid of 2 rows by 4 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a raised shield (holding its ground); 2) an hourglass (waiting); 3) a small golden halo (helped by a power); 4) a cracked eye dripping (cursed by a power); 5) a jump pack with twin flames (Jump packs); 6) a crosshair with a long arrow (Long range); 7) a pistol crossed with a knife (Close quarters); 8) a skull (squad destroyed)
SHEET-I-POWER-POINTS.png | Wide | one sheet of 5 separate icons for the points heroes spend on powers in a grid of 1 row by 5 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a burning candle (Faith); 2) a crackling blue orb (Warp Charge); 3) a field officer's sword raised (Command); 4) a fist crackling with green lightning (Waaagh! Energy); 5) an eight-pointed star dripping blood (Favour)
SHEET-I-BOONS.png | Wide | one sheet of 6 separate icons for the gifts a Chaos hero receives in a grid of 2 rows by 3 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a clawed fist (Daemonic Strength); 2) a scaled armour plate (Iron-hard Hide); 3) a beating heart wrapped in thorns (Unholy Vigour); 4) a sword with an eye in its hilt (Daemon-forged Weapon); 5) a hoofed leg in motion (Unnatural Swiftness); 6) a crown of horns (Dark Charisma)
SHEET-I-LEGENDS.png | Wide | one sheet of 6 separate icons for the campaign's legendary rewards, each a single object, richer and glowing in a grid of 2 rows by 3 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain near-black background, all in the same style and size. In order, left to right, top to bottom: 1) a pair of worn boots grey with ash (The Ash-walker's Boots); 2) an open hymn book with a candle on it (The Right Hymn); 3) a mummified hand untouched by flames in a reliquary (The Unburnt Hand); 4) a forge writ: a sealed scroll with a cogwheel seal (The Forge Writ); 5) an ancient carved sarcophagus front of a walking war machine (The Ancient); 6) a splinter of the black needle of stone (The Null Shard)
```

## 14. Map decoration

- **Count:** 1 image (9 pieces).
- **Where it shows:** Nowhere yet: small props for empty map hexes.
- **Make:** One Square sheet of 9.
- **In the game as:** Proposed: `assets/art/objects/decor_<name>.png`.
- **Picked up:** **Needs code first:** the map has no decoration layer, and a sheet cutter.

```text
RULES: Map sites: one object centred, three-quarter top-down view from about 45 degrees, isolated on a plain flat light-grey background, soft contact shadow, bold silhouette that reads when small.

SHEET-M-DECOR.png | Square | one sheet of 9 separate small decorative map props, three-quarter top-down view in a grid of 3 rows by 3 columns, equal cells, wide empty gaps between them, each centred in its cell on a plain flat light-grey background, all in the same style and size. In order, left to right, top to bottom: 1) a dead blackened tree; 2) a burned-out tank wreck; 3) a fallen statue of an armoured saint; 4) a pile of skulls and helmets; 5) a burning promethium bonfire; 6) broken industrial pipes sticking out of the ground; 7) a crater with burning fuel in it; 8) a small roadside shrine with candles; 9) an abandoned gun emplacement behind sandbags
```

## 15. Optional: a battle backdrop per lair

- **Count:** 9 images.
- **Where it shows:** Fights at a lair, one line per kind of lair (the four boss lairs and the Spore Crater included). The game already asks for `battle_lair_<type>` first and falls back to the general lair backdrop, so these are extras after section 4.
- **Make:** One Wide PNG per line, 16:9.
- **In the game as:** `assets/art/screens/battle_lair_<type>.webp`.
- **Picked up:** **Ready.** Drop the file in the project folder; Claude adds one line per picture to `tools/art/painted.json` and runs the importer. No game code needed.

```text
RULES: Battlefield backdrops: ground seen from a high three-quarter angle, an open empty middle with no figures in it so troops can stand on it, scenery and smoke only around the edges and far back.

S-BATTLE-lair_hab_outbreak.png | Wide | the rubble-strewn ground floor of an infested hab-block, boarded windows and broken stairwells around the edges, a sickly mist creeping from the doorways
S-BATTLE-lair_zombie_pit.png | Wide | the rim of a plague pit in a ruined hive street, bones and rags around the edges, green-brown toxic mist rising from the pit at the far back
S-BATTLE-lair_genestealer_lair.png | Wide | the floor of a dark tunnel cavern under the hive, broken pipes and bones around the edges, a cold purple-blue gloom in the shadows
S-BATTLE-lair_necron_tomb.png | Wide | the floor of a black stone tomb, carved walls and sealed sarcophagi around the edges, green light glowing from the carvings
S-BATTLE-lair_spore_crater.png | Wide | the floor of a blast crater in an ash waste, burst spore pods and pale bone-like alien growths around the edges, purple spore mist drifting at the far back
S-BATTLE-lair_plague_rift.png | Wide | a rotting hive square under a torn rift in the air, broken walls and bubbling green pools around the edges, green light and flies pouring from the rift at the far back
S-BATTLE-lair_brood_temple.png | Wide | the floor of a hidden cult shrine under a hab-block, ragged banners and bones around the edges, a dark pit lit purple from below at the far back
S-BATTLE-lair_overlord_vault.png | Wide | the floor before the great sealed door of a black stone tomb, carved pillars around the edges, green lines glowing across the door at the far back
S-BATTLE-lair_capillary_towers.png | Wide | stripped, dead ground among tall ribbed towers of alien flesh, feeding tubes rising around the edges, a purple mist at the far back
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
| 1 | `BM-plaguebearers.png` | assets/art/figures/plaguebearers_{idle,move,attack,hit,death}.webp |
| 1 | `BM-beasts_of_nurgle.png` | assets/art/figures/beasts_of_nurgle_{idle,move,attack,hit,death}.webp |
| 1 | `BM-great_unclean_one.png` | assets/art/figures/great_unclean_one_{idle,move,attack,hit,death}.webp |
| 1 | `BM-neophyte_hybrids.png` | assets/art/figures/neophyte_hybrids_{idle,move,attack,hit,death}.webp |
| 1 | `BM-aberrants.png` | assets/art/figures/aberrants_{idle,move,attack,hit,death}.webp |
| 1 | `BM-patriarch.png` | assets/art/figures/patriarch_{idle,move,attack,hit,death}.webp |
| 1 | `BM-canoptek_scarabs.png` | assets/art/figures/canoptek_scarabs_{idle,move,attack,hit,death}.webp |
| 1 | `BM-lychguard.png` | assets/art/figures/lychguard_{idle,move,attack,hit,death}.webp |
| 1 | `BM-necron_overlord.png` | assets/art/figures/necron_overlord_{idle,move,attack,hit,death}.webp |
| 1 | `BM-termagants.png` | assets/art/figures/termagants_{idle,move,attack,hit,death}.webp |
| 1 | `BM-tyranid_warriors.png` | assets/art/figures/tyranid_warriors_{idle,move,attack,hit,death}.webp |
| 1 | `BM-carnifex.png` | assets/art/figures/carnifex_{idle,move,attack,hit,death}.webp |
| 1 | `BM-hive_tyrant.png` | assets/art/figures/hive_tyrant_{idle,move,attack,hit,death}.webp |
| 1 | `BM-raptors.png` | assets/art/figures/raptors_{idle,move,attack,hit,death}.webp |
| 1 | `BM-havocs.png` | assets/art/figures/havocs_{idle,move,attack,hit,death}.webp |
| 1 | `BM-chosen.png` | assets/art/figures/chosen_{idle,move,attack,hit,death}.webp |
| 1 | `BM-defiler.png` | assets/art/figures/defiler_{idle,move,attack,hit,death}.webp |
| 1 | `BM-choir_pilgrims.png` | assets/art/figures/choir_pilgrims_{idle,move,attack,hit,death}.webp |
| 1 | `BM-choir_wardens.png` | assets/art/figures/choir_wardens_{idle,move,attack,hit,death}.webp |
| 1 | `BM-choir_cantors.png` | assets/art/figures/choir_cantors_{idle,move,attack,hit,death}.webp |
| 1 | `BM-repentia.png` | assets/art/figures/repentia_{idle,move,attack,hit,death}.webp |
| 1 | `BM-penitent_engine.png` | assets/art/figures/penitent_engine_{idle,move,attack,hit,death}.webp |
| 1 | `BM-chained_one.png` | assets/art/figures/chained_one_{idle,move,attack,hit,death}.webp |
| 1 | `BM-sentry_guns.png` | assets/art/figures/sentry_guns_{idle,move,attack,hit,death}.webp |
| 1 | `BM-lascannon_turrets.png` | assets/art/figures/lascannon_turrets_{idle,move,attack,hit,death}.webp |
| 1 | `BM-ancient.png` | assets/art/figures/ancient_{idle,move,attack,hit,death}.webp |
| 1 | `BM-ancient_at_stair.png` | assets/art/figures/ancient_at_stair_{idle,move,attack,hit,death}.webp |
| 1 | `BM-ancient_ork.png` | assets/art/figures/ancient_ork_{idle,move,attack,hit,death}.webp |
| 1 | `BM-ancient_chaos.png` | assets/art/figures/ancient_chaos_{idle,move,attack,hit,death}.webp |
| 2 | `U-land_raider.png` | assets/art/units/land_raider.webp + land_raider_full.webp |
| 2 | `U-plaguebearers.png` | assets/art/units/plaguebearers.webp + plaguebearers_full.webp |
| 2 | `U-beasts_of_nurgle.png` | assets/art/units/beasts_of_nurgle.webp + beasts_of_nurgle_full.webp |
| 2 | `U-great_unclean_one.png` | assets/art/units/great_unclean_one.webp + great_unclean_one_full.webp |
| 2 | `U-neophyte_hybrids.png` | assets/art/units/neophyte_hybrids.webp + neophyte_hybrids_full.webp |
| 2 | `U-aberrants.png` | assets/art/units/aberrants.webp + aberrants_full.webp |
| 2 | `U-patriarch.png` | assets/art/units/patriarch.webp + patriarch_full.webp |
| 2 | `U-canoptek_scarabs.png` | assets/art/units/canoptek_scarabs.webp + canoptek_scarabs_full.webp |
| 2 | `U-lychguard.png` | assets/art/units/lychguard.webp + lychguard_full.webp |
| 2 | `U-necron_overlord.png` | assets/art/units/necron_overlord.webp + necron_overlord_full.webp |
| 2 | `U-termagants.png` | assets/art/units/termagants.webp + termagants_full.webp |
| 2 | `U-tyranid_warriors.png` | assets/art/units/tyranid_warriors.webp + tyranid_warriors_full.webp |
| 2 | `U-carnifex.png` | assets/art/units/carnifex.webp + carnifex_full.webp |
| 2 | `U-hive_tyrant.png` | assets/art/units/hive_tyrant.webp + hive_tyrant_full.webp |
| 2 | `U-choir_pilgrims.png` | assets/art/units/choir_pilgrims.webp + choir_pilgrims_full.webp |
| 2 | `U-choir_wardens.png` | assets/art/units/choir_wardens.webp + choir_wardens_full.webp |
| 2 | `U-choir_cantors.png` | assets/art/units/choir_cantors.webp + choir_cantors_full.webp |
| 2 | `U-repentia.png` | assets/art/units/repentia.webp + repentia_full.webp |
| 2 | `U-penitent_engine.png` | assets/art/units/penitent_engine.webp + penitent_engine_full.webp |
| 2 | `U-chained_one.png` | assets/art/units/chained_one.webp + chained_one_full.webp |
| 2 | `U-sentry_guns.png` | assets/art/units/sentry_guns.webp + sentry_guns_full.webp |
| 2 | `U-lascannon_turrets.png` | assets/art/units/lascannon_turrets.webp + lascannon_turrets_full.webp |
| 2 | `U-ancient.png` | assets/art/units/ancient.webp + ancient_full.webp |
| 2 | `U-ancient_at_stair.png` | assets/art/units/ancient_at_stair.webp + ancient_at_stair_full.webp |
| 2 | `U-ancient_ork.png` | assets/art/units/ancient_ork.webp + ancient_ork_full.webp |
| 2 | `U-ancient_chaos.png` | assets/art/units/ancient_chaos.webp + ancient_chaos_full.webp |
| 3 | `O-WARGEAR.png` | assets/art/objects/lost_wargear.webp |
| 3 | `O-spore_crater.png` | assets/art/objects/spore_crater.webp |
| 3 | `O-plague_rift.png` | assets/art/objects/plague_rift.webp |
| 3 | `O-brood_temple.png` | assets/art/objects/brood_temple.webp |
| 3 | `O-overlord_vault.png` | assets/art/objects/overlord_vault.webp |
| 3 | `O-capillary_towers.png` | assets/art/objects/capillary_towers.webp |
| 3 | `O-pilgrims_gate.png` | assets/art/objects/pilgrims_gate.webp |
| 3 | `O-candle_mile.png` | assets/art/objects/candle_mile.webp |
| 3 | `O-kneeling_stone.png` | assets/art/objects/kneeling_stone.webp |
| 3 | `O-choir_band.png` | assets/art/objects/choir_band.webp |
| 3 | `O-feral_camp.png` | assets/art/objects/feral_camp.webp |
| 3 | `O-turned_den.png` | assets/art/objects/turned_den.webp |
| 3 | `O-choir_watch.png` | assets/art/objects/choir_watch.webp |
| 3 | `O-great_congregation.png` | assets/art/objects/great_congregation.webp |
| 3 | `O-hymnal_wall.png` | assets/art/objects/hymnal_wall.webp |
| 3 | `O-lantern_stair.png` | assets/art/objects/lantern_stair.webp |
| 3 | `O-sanctorum.png` | assets/art/objects/sanctorum.webp |
| 3 | `O-penitent_gate.png` | assets/art/objects/penitent_gate.webp |
| 3 | `O-penitent_postern.png` | assets/art/objects/penitent_postern.webp |
| 3 | `O-field_of_staves.png` | assets/art/objects/field_of_staves.webp |
| 3 | `O-last_well.png` | assets/art/objects/last_well.webp |
| 3 | `O-great_forge.png` | assets/art/objects/great_forge.webp |
| 3 | `O-forge_door.png` | assets/art/objects/forge_door.webp |
| 3 | `O-works_gate.png` | assets/art/objects/works_gate.webp |
| 3 | `O-scrap_gate.png` | assets/art/objects/scrap_gate.webp |
| 3 | `O-muster_square.png` | assets/art/objects/muster_square.webp |
| 3 | `O-iron_graves.png` | assets/art/objects/iron_graves.webp |
| 3 | `O-sanctum_stair.png` | assets/art/objects/sanctum_stair.webp |
| 3 | `O-gun_gallery.png` | assets/art/objects/gun_gallery.webp |
| 3 | `O-sergeants_post.png` | assets/art/objects/sergeants_post.webp |
| 3 | `O-hall_of_slabs.png` | assets/art/objects/hall_of_slabs.webp |
| 3 | `O-sluice_gate.png` | assets/art/objects/sluice_gate.webp |
| 3 | `O-sump_tribe.png` | assets/art/objects/sump_tribe.webp |
| 3 | `O-null_spire.png` | assets/art/objects/null_spire.webp |
| 3 | `O-ring_wardens.png` | assets/art/objects/ring_wardens.webp |
| 3 | `O-standing_choir.png` | assets/art/objects/standing_choir.webp |
| 3 | `O-long_trace.png` | assets/art/objects/long_trace.webp |
| 3 | `O-stair_head.png` | assets/art/objects/stair_head.webp |
| 3 | `O-garrison_redoubt.png` | assets/art/objects/garrison_redoubt.webp |
| 3 | `O-feral_stockade.png` | assets/art/objects/feral_stockade.webp |
| 4 | `S-BATTLE-field.png` | assets/art/screens/battle_field.webp |
| 4 | `S-BATTLE-lair.png` | assets/art/screens/battle_lair.webp |
| 4 | `S-BATTLE-siege.png` | assets/art/screens/battle_siege.webp |
| 5 | `T-SHROUD.png` | assets/art/terrain/shroud.webp |
| 6 | `SHEET-I-POWERS-1.png` | 9 pieces: power_divine_guidance.png ... power_veil_of_time.png |
| | cell 1: I-POWER-divine_guidance | `assets/art/icons/power_divine_guidance.png` |
| | cell 2: I-POWER-hand_of_the_emperor | `assets/art/icons/power_hand_of_the_emperor.png` |
| | cell 3: I-POWER-light_of_the_emperor | `assets/art/icons/power_light_of_the_emperor.png` |
| | cell 4: I-POWER-aegis_of_the_emperor | `assets/art/icons/power_aegis_of_the_emperor.png` |
| | cell 5: I-POWER-the_passion | `assets/art/icons/power_the_passion.png` |
| | cell 6: I-POWER-spirit_of_the_martyr | `assets/art/icons/power_spirit_of_the_martyr.png` |
| | cell 7: I-POWER-smite | `assets/art/icons/power_smite.png` |
| | cell 8: I-POWER-might_of_heroes | `assets/art/icons/power_might_of_heroes.png` |
| | cell 9: I-POWER-veil_of_time | `assets/art/icons/power_veil_of_time.png` |
| 6 | `SHEET-I-POWERS-2.png` | 9 pieces: power_null_zone.png ... power_combat_doctrines.png |
| | cell 1: I-POWER-null_zone | `assets/art/icons/power_null_zone.png` |
| | cell 2: I-POWER-fury_of_the_ancients | `assets/art/icons/power_fury_of_the_ancients.png` |
| | cell 3: I-POWER-gate_of_infinity | `assets/art/icons/power_gate_of_infinity.png` |
| | cell 4: I-POWER-vortex_of_doom | `assets/art/icons/power_vortex_of_doom.png` |
| | cell 5: I-POWER-unleash_rage | `assets/art/icons/power_unleash_rage.png` |
| | cell 6: I-POWER-living_lightning | `assets/art/icons/power_living_lightning.png` |
| | cell 7: I-POWER-oath_of_moment | `assets/art/icons/power_oath_of_moment.png` |
| | cell 8: I-POWER-rites_of_battle | `assets/art/icons/power_rites_of_battle.png` |
| | cell 9: I-POWER-combat_doctrines | `assets/art/icons/power_combat_doctrines.png` |
| 6 | `SHEET-I-POWERS-3.png` | 9 pieces: power_orbital_bombardment.png ... power_get_stuck_in.png |
| | cell 1: I-POWER-orbital_bombardment | `assets/art/icons/power_orbital_bombardment.png` |
| | cell 2: I-POWER-frazzle | `assets/art/icons/power_frazzle.png` |
| | cell 3: I-POWER-warpath | `assets/art/icons/power_warpath.png` |
| | cell 4: I-POWER-da_jump | `assets/art/icons/power_da_jump.png` |
| | cell 5: I-POWER-eadbanger | `assets/art/icons/power_eadbanger.png` |
| | cell 6: I-POWER-zzap | `assets/art/icons/power_zzap.png` |
| | cell 7: I-POWER-power_vomit | `assets/art/icons/power_power_vomit.png` |
| | cell 8: I-POWER-foot_of_gork | `assets/art/icons/power_foot_of_gork.png` |
| | cell 9: I-POWER-get_stuck_in | `assets/art/icons/power_get_stuck_in.png` |
| 6 | `SHEET-I-POWERS-4.png` | 16 pieces: power_waaagh_call.png ... power_dark_apotheosis.png |
| | cell 1: I-POWER-waaagh_call | `assets/art/icons/power_waaagh_call.png` |
| | cell 2: I-POWER-mob_rule | `assets/art/icons/power_mob_rule.png` |
| | cell 3: I-POWER-green_tide | `assets/art/icons/power_green_tide.png` |
| | cell 4: I-POWER-infernal_gaze | `assets/art/icons/power_infernal_gaze.png` |
| | cell 5: I-POWER-prescience | `assets/art/icons/power_prescience.png` |
| | cell 6: I-POWER-warptime | `assets/art/icons/power_warptime.png` |
| | cell 7: I-POWER-death_hex | `assets/art/icons/power_death_hex.png` |
| | cell 8: I-POWER-diabolic_strength | `assets/art/icons/power_diabolic_strength.png` |
| | cell 9: I-POWER-gift_of_chaos | `assets/art/icons/power_gift_of_chaos.png` |
| | cell 10: I-POWER-weaver_of_fates | `assets/art/icons/power_weaver_of_fates.png` |
| | cell 11: I-POWER-miasma_of_pestilence | `assets/art/icons/power_miasma_of_pestilence.png` |
| | cell 12: I-POWER-delightful_agonies | `assets/art/icons/power_delightful_agonies.png` |
| | cell 13: I-POWER-dark_pact | `assets/art/icons/power_dark_pact.png` |
| | cell 14: I-POWER-death_to_the_false_emperor | `assets/art/icons/power_death_to_the_false_emperor.png` |
| | cell 15: I-POWER-the_long_war | `assets/art/icons/power_the_long_war.png` |
| | cell 16: I-POWER-dark_apotheosis | `assets/art/icons/power_dark_apotheosis.png` |
| 7 | `SHEET-I-RELICS-1.png` | 12 pieces: relic_power_fist.png ... relic_daemon_weapon.png |
| | cell 1: I-RELIC-power_fist | `assets/art/icons/relic_power_fist.png` |
| | cell 2: I-RELIC-blessed_blade | `assets/art/icons/relic_blessed_blade.png` |
| | cell 3: I-RELIC-eviscerator | `assets/art/icons/relic_eviscerator.png` |
| | cell 4: I-RELIC-thunder_hammer | `assets/art/icons/relic_thunder_hammer.png` |
| | cell 5: I-RELIC-crozius_arcanum | `assets/art/icons/relic_crozius_arcanum.png` |
| | cell 6: I-RELIC-mace_of_the_righteous | `assets/art/icons/relic_mace_of_the_righteous.png` |
| | cell 7: I-RELIC-force_staff | `assets/art/icons/relic_force_staff.png` |
| | cell 8: I-RELIC-power_klaw | `assets/art/icons/relic_power_klaw.png` |
| | cell 9: I-RELIC-shokk_attack_gun | `assets/art/icons/relic_shokk_attack_gun.png` |
| | cell 10: I-RELIC-axe_of_khorne | `assets/art/icons/relic_axe_of_khorne.png` |
| | cell 11: I-RELIC-accursed_crozius | `assets/art/icons/relic_accursed_crozius.png` |
| | cell 12: I-RELIC-daemon_weapon | `assets/art/icons/relic_daemon_weapon.png` |
| 7 | `SHEET-I-RELICS-2.png` | 12 pieces: relic_artificer_armour.png ... relic_banner_of_blood.png |
| | cell 1: I-RELIC-artificer_armour | `assets/art/icons/relic_artificer_armour.png` |
| | cell 2: I-RELIC-terminator_armour | `assets/art/icons/relic_terminator_armour.png` |
| | cell 3: I-RELIC-armour_indomitus | `assets/art/icons/relic_armour_indomitus.png` |
| | cell 4: I-RELIC-eavy_armour | `assets/art/icons/relic_eavy_armour.png` |
| | cell 5: I-RELIC-mega_armour | `assets/art/icons/relic_mega_armour.png` |
| | cell 6: I-RELIC-sacred_standard | `assets/art/icons/relic_sacred_standard.png` |
| | cell 7: I-RELIC-simulacrum_imperialis | `assets/art/icons/relic_simulacrum_imperialis.png` |
| | cell 8: I-RELIC-chapter_banner | `assets/art/icons/relic_chapter_banner.png` |
| | cell 9: I-RELIC-standard_of_the_emperor_ascendant | `assets/art/icons/relic_standard_of_the_emperor_ascendant.png` |
| | cell 10: I-RELIC-boss_pole | `assets/art/icons/relic_boss_pole.png` |
| | cell 11: I-RELIC-waaagh_banner | `assets/art/icons/relic_waaagh_banner.png` |
| | cell 12: I-RELIC-banner_of_blood | `assets/art/icons/relic_banner_of_blood.png` |
| 7 | `SHEET-I-RELICS-3.png` | 12 pieces: relic_blasted_standard.png ... relic_iron_halo.png |
| | cell 1: I-RELIC-blasted_standard | `assets/art/icons/relic_blasted_standard.png` |
| | cell 2: I-RELIC-plague_banner | `assets/art/icons/relic_plague_banner.png` |
| | cell 3: I-RELIC-rapturous_standard | `assets/art/icons/relic_rapturous_standard.png` |
| | cell 4: I-RELIC-purity_seals | `assets/art/icons/relic_purity_seals.png` |
| | cell 5: I-RELIC-auspex | `assets/art/icons/relic_auspex.png` |
| | cell 6: I-RELIC-jump_pack | `assets/art/icons/relic_jump_pack.png` |
| | cell 7: I-RELIC-rosarius | `assets/art/icons/relic_rosarius.png` |
| | cell 8: I-RELIC-narthecium | `assets/art/icons/relic_narthecium.png` |
| | cell 9: I-RELIC-psychic_hood | `assets/art/icons/relic_psychic_hood.png` |
| | cell 10: I-RELIC-storm_shield | `assets/art/icons/relic_storm_shield.png` |
| | cell 11: I-RELIC-praesidium_protectiva | `assets/art/icons/relic_praesidium_protectiva.png` |
| | cell 12: I-RELIC-iron_halo | `assets/art/icons/relic_iron_halo.png` |
| 7 | `SHEET-I-RELICS-4.png` | 12 pieces: relic_adamantine_mantle.png ... relic_resurrection_orb.png |
| | cell 1: I-RELIC-adamantine_mantle | `assets/art/icons/relic_adamantine_mantle.png` |
| | cell 2: I-RELIC-shield_eternal | `assets/art/icons/relic_shield_eternal.png` |
| | cell 3: I-RELIC-brazier_of_holy_fire | `assets/art/icons/relic_brazier_of_holy_fire.png` |
| | cell 4: I-RELIC-attack_squig | `assets/art/icons/relic_attack_squig.png` |
| | cell 5: I-RELIC-cybork_body | `assets/art/icons/relic_cybork_body.png` |
| | cell 6: I-RELIC-kustom_force_field | `assets/art/icons/relic_kustom_force_field.png` |
| | cell 7: I-RELIC-eyez_of_mork | `assets/art/icons/relic_eyez_of_mork.png` |
| | cell 8: I-RELIC-butchers_nails | `assets/art/icons/relic_butchers_nails.png` |
| | cell 9: I-RELIC-collar_of_khorne | `assets/art/icons/relic_collar_of_khorne.png` |
| | cell 10: I-RELIC-eye_of_tzeentch | `assets/art/icons/relic_eye_of_tzeentch.png` |
| | cell 11: I-RELIC-noctilith_shard | `assets/art/icons/relic_noctilith_shard.png` |
| | cell 12: I-RELIC-resurrection_orb | `assets/art/icons/relic_resurrection_orb.png` |
| 8 | `B-sororitas-dwelling_1.png` | assets/art/buildings/sororitas_dwelling_1.webp |
| 8 | `B-sororitas-dwelling_2.png` | assets/art/buildings/sororitas_dwelling_2.webp |
| 8 | `B-sororitas-dwelling_2b.png` | assets/art/buildings/sororitas_dwelling_2b.webp |
| 8 | `B-sororitas-dwelling_3.png` | assets/art/buildings/sororitas_dwelling_3.webp |
| 8 | `B-sororitas-dwelling_3b.png` | assets/art/buildings/sororitas_dwelling_3b.webp |
| 8 | `B-sororitas-dwelling_4.png` | assets/art/buildings/sororitas_dwelling_4.webp |
| 8 | `B-sororitas-dwelling_4b.png` | assets/art/buildings/sororitas_dwelling_4b.webp |
| 8 | `B-sororitas-treasury.png` | assets/art/buildings/sororitas_treasury.webp |
| 8 | `B-sororitas-walls.png` | assets/art/buildings/sororitas_walls.webp |
| 8 | `B-sororitas-power_hall_1.png` | assets/art/buildings/sororitas_power_hall_1.webp |
| 8 | `B-sororitas-power_hall_2.png` | assets/art/buildings/sororitas_power_hall_2.webp |
| 8 | `B-sororitas-relic_vault.png` | assets/art/buildings/sororitas_relic_vault.webp |
| 8 | `B-space_marines-dwelling_1.png` | assets/art/buildings/space_marines_dwelling_1.webp |
| 8 | `B-space_marines-dwelling_2.png` | assets/art/buildings/space_marines_dwelling_2.webp |
| 8 | `B-space_marines-dwelling_2b.png` | assets/art/buildings/space_marines_dwelling_2b.webp |
| 8 | `B-space_marines-dwelling_3.png` | assets/art/buildings/space_marines_dwelling_3.webp |
| 8 | `B-space_marines-dwelling_3b.png` | assets/art/buildings/space_marines_dwelling_3b.webp |
| 8 | `B-space_marines-dwelling_4.png` | assets/art/buildings/space_marines_dwelling_4.webp |
| 8 | `B-space_marines-dwelling_4b.png` | assets/art/buildings/space_marines_dwelling_4b.webp |
| 8 | `B-space_marines-treasury.png` | assets/art/buildings/space_marines_treasury.webp |
| 8 | `B-space_marines-walls.png` | assets/art/buildings/space_marines_walls.webp |
| 8 | `B-space_marines-power_hall_1.png` | assets/art/buildings/space_marines_power_hall_1.webp |
| 8 | `B-space_marines-power_hall_2.png` | assets/art/buildings/space_marines_power_hall_2.webp |
| 8 | `B-space_marines-relic_vault.png` | assets/art/buildings/space_marines_relic_vault.webp |
| 8 | `B-orks-dwelling_1.png` | assets/art/buildings/orks_dwelling_1.webp |
| 8 | `B-orks-dwelling_2.png` | assets/art/buildings/orks_dwelling_2.webp |
| 8 | `B-orks-dwelling_2b.png` | assets/art/buildings/orks_dwelling_2b.webp |
| 8 | `B-orks-dwelling_3.png` | assets/art/buildings/orks_dwelling_3.webp |
| 8 | `B-orks-dwelling_3b.png` | assets/art/buildings/orks_dwelling_3b.webp |
| 8 | `B-orks-dwelling_4.png` | assets/art/buildings/orks_dwelling_4.webp |
| 8 | `B-orks-dwelling_4b.png` | assets/art/buildings/orks_dwelling_4b.webp |
| 8 | `B-orks-treasury.png` | assets/art/buildings/orks_treasury.webp |
| 8 | `B-orks-walls.png` | assets/art/buildings/orks_walls.webp |
| 8 | `B-orks-power_hall_1.png` | assets/art/buildings/orks_power_hall_1.webp |
| 8 | `B-orks-power_hall_2.png` | assets/art/buildings/orks_power_hall_2.webp |
| 8 | `B-orks-relic_vault.png` | assets/art/buildings/orks_relic_vault.webp |
| 8 | `B-chaos-dwelling_1.png` | assets/art/buildings/chaos_dwelling_1.webp |
| 8 | `B-chaos-dwelling_2.png` | assets/art/buildings/chaos_dwelling_2.webp |
| 8 | `B-chaos-dwelling_2b.png` | assets/art/buildings/chaos_dwelling_2b.webp |
| 8 | `B-chaos-dwelling_3.png` | assets/art/buildings/chaos_dwelling_3.webp |
| 8 | `B-chaos-dwelling_3b.png` | assets/art/buildings/chaos_dwelling_3b.webp |
| 8 | `B-chaos-dwelling_4.png` | assets/art/buildings/chaos_dwelling_4.webp |
| 8 | `B-chaos-dwelling_4b.png` | assets/art/buildings/chaos_dwelling_4b.webp |
| 8 | `B-chaos-treasury.png` | assets/art/buildings/chaos_treasury.webp |
| 8 | `B-chaos-walls.png` | assets/art/buildings/chaos_walls.webp |
| 8 | `B-chaos-power_hall_1.png` | assets/art/buildings/chaos_power_hall_1.webp |
| 8 | `B-chaos-power_hall_2.png` | assets/art/buildings/chaos_power_hall_2.webp |
| 8 | `B-chaos-relic_vault.png` | assets/art/buildings/chaos_relic_vault.webp |
| 9 | `H-canoness-02.png` | assets/art/heroes/canoness_02.webp + _medallion |
| 9 | `H-canoness-03.png` | assets/art/heroes/canoness_03.webp + _medallion |
| 9 | `H-hospitaller-03.png` | assets/art/heroes/hospitaller_03.webp + _medallion |
| 9 | `H-captain-02.png` | assets/art/heroes/captain_02.webp + _medallion |
| 9 | `H-captain-03.png` | assets/art/heroes/captain_03.webp + _medallion |
| 9 | `H-librarian-03.png` | assets/art/heroes/librarian_03.webp + _medallion |
| 9 | `H-warboss-02.png` | assets/art/heroes/warboss_02.webp + _medallion |
| 9 | `H-warboss-03.png` | assets/art/heroes/warboss_03.webp + _medallion |
| 9 | `H-weirdboy-02.png` | assets/art/heroes/weirdboy_02.webp + _medallion |
| 9 | `H-weirdboy-03.png` | assets/art/heroes/weirdboy_03.webp + _medallion |
| 9 | `H-chaos_lord-02.png` | assets/art/heroes/chaos_lord_02.webp + _medallion |
| 9 | `H-chaos_lord-03.png` | assets/art/heroes/chaos_lord_03.webp + _medallion |
| 9 | `H-sorcerer-03.png` | assets/art/heroes/sorcerer_03.webp + _medallion |
| 10 | `SF-martyred_lady.png` | (proposed) assets/art/screens/subfaction_martyred_lady.webp |
| 10 | `SF-valorous_heart.png` | (proposed) assets/art/screens/subfaction_valorous_heart.webp |
| 10 | `SF-bloody_rose.png` | (proposed) assets/art/screens/subfaction_bloody_rose.webp |
| 10 | `SF-argent_shroud.png` | (proposed) assets/art/screens/subfaction_argent_shroud.webp |
| 10 | `SF-sacred_rose.png` | (proposed) assets/art/screens/subfaction_sacred_rose.webp |
| 10 | `SF-ebon_chalice.png` | (proposed) assets/art/screens/subfaction_ebon_chalice.webp |
| 10 | `SF-ultramarines.png` | (proposed) assets/art/screens/subfaction_ultramarines.webp |
| 10 | `SF-blood_angels.png` | (proposed) assets/art/screens/subfaction_blood_angels.webp |
| 10 | `SF-space_wolves.png` | (proposed) assets/art/screens/subfaction_space_wolves.webp |
| 10 | `SF-white_scars.png` | (proposed) assets/art/screens/subfaction_white_scars.webp |
| 10 | `SF-goffs.png` | (proposed) assets/art/screens/subfaction_goffs.webp |
| 10 | `SF-evil_sunz.png` | (proposed) assets/art/screens/subfaction_evil_sunz.webp |
| 10 | `SF-bad_moons.png` | (proposed) assets/art/screens/subfaction_bad_moons.webp |
| 10 | `SF-blood_axes.png` | (proposed) assets/art/screens/subfaction_blood_axes.webp |
| 10 | `SF-deathskulls.png` | (proposed) assets/art/screens/subfaction_deathskulls.webp |
| 10 | `SF-undivided.png` | (proposed) assets/art/screens/subfaction_undivided.webp |
| 10 | `SF-khorne.png` | (proposed) assets/art/screens/subfaction_khorne.webp |
| 10 | `SF-nurgle.png` | (proposed) assets/art/screens/subfaction_nurgle.webp |
| 10 | `SF-tzeentch.png` | (proposed) assets/art/screens/subfaction_tzeentch.webp |
| 10 | `SF-slaanesh.png` | (proposed) assets/art/screens/subfaction_slaanesh.webp |
| 10 | `SHEET-E-ORDERS.png` | (proposed) 6 pieces: martyred_lady.png ... ebon_chalice.png |
| | cell 1: E-martyred_lady | `assets/art/emblems/martyred_lady.png` |
| | cell 2: E-valorous_heart | `assets/art/emblems/valorous_heart.png` |
| | cell 3: E-bloody_rose | `assets/art/emblems/bloody_rose.png` |
| | cell 4: E-argent_shroud | `assets/art/emblems/argent_shroud.png` |
| | cell 5: E-sacred_rose | `assets/art/emblems/sacred_rose.png` |
| | cell 6: E-ebon_chalice | `assets/art/emblems/ebon_chalice.png` |
| 10 | `SHEET-E-CHAPTERS.png` | (proposed) 4 pieces: ultramarines.png ... white_scars.png |
| | cell 1: E-ultramarines | `assets/art/emblems/ultramarines.png` |
| | cell 2: E-blood_angels | `assets/art/emblems/blood_angels.png` |
| | cell 3: E-space_wolves | `assets/art/emblems/space_wolves.png` |
| | cell 4: E-white_scars | `assets/art/emblems/white_scars.png` |
| 10 | `SHEET-E-CLANS.png` | (proposed) 5 pieces: goffs.png ... deathskulls.png |
| | cell 1: E-goffs | `assets/art/emblems/goffs.png` |
| | cell 2: E-evil_sunz | `assets/art/emblems/evil_sunz.png` |
| | cell 3: E-bad_moons | `assets/art/emblems/bad_moons.png` |
| | cell 4: E-blood_axes | `assets/art/emblems/blood_axes.png` |
| | cell 5: E-deathskulls | `assets/art/emblems/deathskulls.png` |
| 10 | `SHEET-E-GODS.png` | (proposed) 5 pieces: undivided.png ... slaanesh.png |
| | cell 1: E-undivided | `assets/art/emblems/undivided.png` |
| | cell 2: E-khorne | `assets/art/emblems/khorne.png` |
| | cell 3: E-nurgle | `assets/art/emblems/nurgle.png` |
| | cell 4: E-tzeentch | `assets/art/emblems/tzeentch.png` |
| | cell 5: E-slaanesh | `assets/art/emblems/slaanesh.png` |
| 11 | `S-VICTORY-sororitas.png` | (proposed) assets/art/screens/victory_sororitas.webp |
| 11 | `S-VICTORY-space_marines.png` | (proposed) assets/art/screens/victory_space_marines.webp |
| 11 | `S-VICTORY-orks.png` | (proposed) assets/art/screens/victory_orks.webp |
| 11 | `S-VICTORY-chaos.png` | (proposed) assets/art/screens/victory_chaos.webp |
| 11 | `S-DEFEAT.png` | (proposed) assets/art/screens/defeat.webp |
| 11 | `S-LEVEL.png` | (proposed) assets/art/screens/level_up.webp |
| 11 | `S-HERO.png` | (proposed) assets/art/screens/hero.webp |
| 11 | `S-WEEK.png` | (proposed) assets/art/screens/week.webp |
| 11 | `S-SETUP.png` | (proposed) assets/art/screens/setup.webp |
| 11 | `S-SPAWN.png` | (proposed) assets/art/screens/spawn.webp |
| 11 | `S-REVIVE.png` | (proposed) assets/art/screens/revive.webp |
| 11 | `CMP-WORLD.png` | (proposed) assets/art/screens/campaign_world.webp |
| 11 | `CH-1-landfall.png` | (proposed) assets/art/screens/ch-1-landfall.webp |
| 11 | `CH-2-ash_choirs.png` | (proposed) assets/art/screens/ch-2-ash_choirs.webp |
| 11 | `CH-3-sanctorum.png` | (proposed) assets/art/screens/ch-3-sanctorum.webp |
| 11 | `CH-4-cinder_forges.png` | (proposed) assets/art/screens/ch-4-cinder_forges.webp |
| 11 | `CH-5-sleeping_ancient.png` | (proposed) assets/art/screens/ch-5-sleeping_ancient.webp |
| 11 | `CH-6-black_hour.png` | (proposed) assets/art/screens/ch-6-black_hour.webp |
| 11 | `CH-7-crusade_of_embers.png` | (proposed) assets/art/screens/ch-7-crusade_of_embers.webp |
| 12 | `BO-rubble.png` | (proposed) assets/art/battle/rubble.webp |
| 12 | `BO-crater.png` | (proposed) assets/art/battle/crater.webp |
| 12 | `BO-wreck.png` | (proposed) assets/art/battle/wreck.webp |
| 12 | `BO-ruin.png` | (proposed) assets/art/battle/ruin.webp |
| 12 | `BO-bones.png` | (proposed) assets/art/battle/bones.webp |
| 12 | `BO-siege_wall.png` | (proposed) assets/art/battle/siege_wall.webp |
| 13 | `SHEET-I-SKILLS.png` | (proposed) 10 pieces: skill_close_combat.png ... skill_marks_of_chaos.png |
| | cell 1: I-SKILL-close_combat | `assets/art/icons/skill_close_combat.png` |
| | cell 2: I-SKILL-fortitude | `assets/art/icons/skill_fortitude.png` |
| | cell 3: I-SKILL-command | `assets/art/icons/skill_command.png` |
| | cell 4: I-SKILL-logistics | `assets/art/icons/skill_logistics.png` |
| | cell 5: I-SKILL-scouting | `assets/art/icons/skill_scouting.png` |
| | cell 6: I-SKILL-requisition | `assets/art/icons/skill_requisition.png` |
| | cell 7: I-SKILL-acts_of_faith | `assets/art/icons/skill_acts_of_faith.png` |
| | cell 8: I-SKILL-psychic_mastery | `assets/art/icons/skill_psychic_mastery.png` |
| | cell 9: I-SKILL-waaagh | `assets/art/icons/skill_waaagh.png` |
| | cell 10: I-SKILL-marks_of_chaos | `assets/art/icons/skill_marks_of_chaos.png` |
| 13 | `SHEET-I-BATTLE-STATUS.png` | (proposed) 8 pieces: battle_defending.png ... battle_destroyed.png |
| | cell 1: I-ST-defending | `assets/art/icons/battle_defending.png` |
| | cell 2: I-ST-waiting | `assets/art/icons/battle_waiting.png` |
| | cell 3: I-ST-blessed | `assets/art/icons/battle_blessed.png` |
| | cell 4: I-ST-cursed | `assets/art/icons/battle_cursed.png` |
| | cell 5: I-TRAIT-jump | `assets/art/icons/battle_jump.png` |
| | cell 6: I-TRAIT-long_range | `assets/art/icons/battle_long_range.png` |
| | cell 7: I-TRAIT-normal_melee | `assets/art/icons/battle_normal_melee.png` |
| | cell 8: I-ST-destroyed | `assets/art/icons/battle_destroyed.png` |
| 13 | `SHEET-I-POWER-POINTS.png` | (proposed) 5 pieces: points_faith.png ... points_favour.png |
| | cell 1: I-PTS-faith | `assets/art/icons/points_faith.png` |
| | cell 2: I-PTS-warp_charge | `assets/art/icons/points_warp_charge.png` |
| | cell 3: I-PTS-command | `assets/art/icons/points_command.png` |
| | cell 4: I-PTS-waaagh_energy | `assets/art/icons/points_waaagh_energy.png` |
| | cell 5: I-PTS-favour | `assets/art/icons/points_favour.png` |
| 13 | `SHEET-I-BOONS.png` | (proposed) 6 pieces: boon_daemonic_strength.png ... boon_dark_charisma.png |
| | cell 1: I-BOON-daemonic_strength | `assets/art/icons/boon_daemonic_strength.png` |
| | cell 2: I-BOON-iron_hide | `assets/art/icons/boon_iron_hide.png` |
| | cell 3: I-BOON-unholy_vigour | `assets/art/icons/boon_unholy_vigour.png` |
| | cell 4: I-BOON-daemon_weapon | `assets/art/icons/boon_daemon_weapon.png` |
| | cell 5: I-BOON-unnatural_swiftness | `assets/art/icons/boon_unnatural_swiftness.png` |
| | cell 6: I-BOON-dark_charisma | `assets/art/icons/boon_dark_charisma.png` |
| 13 | `SHEET-I-LEGENDS.png` | (proposed) 6 pieces: legend_boots.png ... legend_shard.png |
| | cell 1: L-boots | `assets/art/icons/legend_boots.png` |
| | cell 2: L-hymn | `assets/art/icons/legend_hymn.png` |
| | cell 3: L-hand | `assets/art/icons/legend_hand.png` |
| | cell 4: L-writ | `assets/art/icons/legend_writ.png` |
| | cell 5: L-ancient | `assets/art/icons/legend_ancient.png` |
| | cell 6: L-shard | `assets/art/icons/legend_shard.png` |
| 14 | `SHEET-M-DECOR.png` | (proposed) 9 pieces: decor_dead_tree.png ... decor_gun_emplacement.png |
| | cell 1: M-dead_tree | `assets/art/objects/decor_dead_tree.png` |
| | cell 2: M-tank_wreck | `assets/art/objects/decor_tank_wreck.png` |
| | cell 3: M-fallen_statue | `assets/art/objects/decor_fallen_statue.png` |
| | cell 4: M-skull_pile | `assets/art/objects/decor_skull_pile.png` |
| | cell 5: M-bonfire | `assets/art/objects/decor_bonfire.png` |
| | cell 6: M-broken_pipes | `assets/art/objects/decor_broken_pipes.png` |
| | cell 7: M-burning_crater | `assets/art/objects/decor_burning_crater.png` |
| | cell 8: M-roadside_shrine | `assets/art/objects/decor_roadside_shrine.png` |
| | cell 9: M-gun_emplacement | `assets/art/objects/decor_gun_emplacement.png` |
| 15 | `S-BATTLE-lair_hab_outbreak.png` | assets/art/screens/battle_lair_hab_outbreak.webp |
| 15 | `S-BATTLE-lair_zombie_pit.png` | assets/art/screens/battle_lair_zombie_pit.webp |
| 15 | `S-BATTLE-lair_genestealer_lair.png` | assets/art/screens/battle_lair_genestealer_lair.webp |
| 15 | `S-BATTLE-lair_necron_tomb.png` | assets/art/screens/battle_lair_necron_tomb.webp |
| 15 | `S-BATTLE-lair_spore_crater.png` | assets/art/screens/battle_lair_spore_crater.webp |
| 15 | `S-BATTLE-lair_plague_rift.png` | assets/art/screens/battle_lair_plague_rift.webp |
| 15 | `S-BATTLE-lair_brood_temple.png` | assets/art/screens/battle_lair_brood_temple.webp |
| 15 | `S-BATTLE-lair_overlord_vault.png` | assets/art/screens/battle_lair_overlord_vault.webp |
| 15 | `S-BATTLE-lair_capillary_towers.png` | assets/art/screens/battle_lair_capillary_towers.webp |
