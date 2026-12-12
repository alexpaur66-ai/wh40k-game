# Builds the all-art ChatGPT prompt, the asset list and its JSON from one table.
import json, sys

OUT = sys.argv[1]

SHAPES = {"Square": "1:1", "Tall": "2:3 portrait", "Wide": "3:2 landscape"}

parts = []  # (part title, intro line or "", [items])
def part(title, intro=""):
    parts.append((title, intro, []))
def item(file, shape, text, target="", size="", source="main", status="", cells=None, files=None):
    parts[-1][2].append(dict(file=file, shape=shape, text=text, target=target, size=size,
                             source=source, status=status, cells=cells, files=files))
def sheet(file, shape, rows, cols, what, names, texts, target_fmt, size, source, status, bg="plain near-black"):
    assert len(names) == len(texts) == rows * cols, (file, len(names), len(texts), rows*cols)
    body = (f"one sheet of {rows*cols} separate {what} in a grid of {rows} row{'s' if rows > 1 else ''} by {cols} column{'s' if cols > 1 else ''}, "
            f"equal cells, wide empty gaps between them, each centred in its cell on a {bg} background, "
            f"all in the same style and size. In order, left to right, top to bottom: "
            + "; ".join(f"{i+1}) {t}" for i, t in enumerate(texts)))
    cells = [dict(cell=i+1, id=n, target=target_fmt.format(n.split("-")[-1]) if target_fmt else "") for i, n in enumerate(names)]
    item(file, shape, body, size=size, source=source, status=status, cells=cells)

# ---------------------------------------------------------------- GUI
part("Part 1. Game interface (frames, bars, buttons, cursors)",
     "GUI pieces: flat straight-on front view, no perspective, perfectly symmetrical, sharp clean edges, on a plain flat mid-grey background unless said otherwise, nothing else in the picture.")
G = "new GUI art, needs code"
item("G-WINDOW-FRAME.png", "Square",
     "a large empty window frame for game menus: thick blackened-iron border with engraved gold trim, an ornate skull-and-laurel ornament on each of the four corners, the straight sides between the corners plain and even so they can be stretched, the whole inside flat empty near-black",
     size="9-slice, corners about 96 px", source="GUI", status=G)
item("G-CARD-FRAME.png", "Square",
     "a thin empty frame for cards, tooltips and list rows: narrow blackened-iron border with a fine engraved gold edge, small gold rivets at the four corners, straight even sides, inside flat empty near-black",
     size="9-slice, corners about 24 px", source="GUI", status=G)
item("G-PANEL-TEXTURE.png", "Square",
     "seamless tileable texture for the inside of panels: dark weathered iron with faint scratches, rivets and soot, very low contrast, near-black brown (#171412), no symbols, fills the whole image",
     size="512 tile", source="GUI", status=G)
item("G-PARCHMENT-TEXTURE.png", "Square",
     "seamless tileable aged parchment texture, faint stains, fibres and soot smudges, pale cream (#e8dcc0), even all over with no burnt edges, fills the whole image",
     size="512 tile", source="GUI", status=G)
item("G-SCROLL.png", "Tall",
     "a blank unrolled parchment scroll hanging straight, dark wood and brass rollers at top and bottom, burnt and torn edges, a red wax seal with ribbons at the bottom centre, the writing area completely empty, on plain flat mid-grey",
     size="about 600 x 900", source="GUI", status=G + " (event news, story text, week report)")
item("G-TOP-BAR.png", "Wide",
     "a long thin horizontal bar running across the whole width of the image, about one tenth of its height, for the resource bar at the top of the screen: blackened iron with a gold moulding along top and bottom edges, a small gold skull end-cap at each end, the long middle plain and even so it can be stretched, on plain flat mid-grey",
     size="stretched to 1600 x 56", source="GUI", status=G)
item("G-RESOURCE-PLAQUE.png", "Wide",
     "one small empty plaque for a resource counter, centred: a round gold-rimmed socket on the left for an icon joined to a recessed dark rectangular field on the right for a number, blackened iron with gold trim, on plain flat mid-grey",
     size="about 200 x 48", source="GUI", status=G)
item("G-BOTTOM-BAR.png", "Wide",
     "a long horizontal bar across the whole width of the image, about one eighth of its height, for the bottom of the map screen: heavy blackened iron with gold mouldings, a raised ornate centre piece with a small skull, the two long halves plain and even so they can be stretched, on plain flat mid-grey",
     size="stretched to 1600 x 64", source="GUI", status=G)
item("G-SIDE-PANEL.png", "Tall",
     "a tall empty side panel frame for the right side of the map screen, like a gothic altar-piece: blackened iron pillars with engraved gold on both sides, a crest at the top with a skull and spread metal wings, a heavy plinth at the bottom, the whole inside flat empty near-black",
     size="about 340 x 900, 9-slice", source="GUI", status=G)
item("G-MINIMAP-FRAME.png", "Square",
     "an empty square frame for the small overview map: heavy blackened iron with engraved gold, a gold eight-ray compass star at the top centre, small skulls in the corners, the inside flat empty black",
     size="about 260 x 260", source="GUI", status=G)
item("G-PORTRAIT-FRAME.png", "Tall",
     "an empty frame for a hero portrait in 4:5 proportion: gold and blackened iron, a skull crest at the top, a laurel wreath along the bottom, small rivets, the inside flat empty black",
     size="frame for 512 x 640 portrait", source="GUI", status=G)
item("G-MEDALLION-RING.png", "Square",
     "an empty round ring for a hero's token on the map: a thick gold laurel ring on blackened iron, a small round socket at the lower right for a level number, the centre flat empty black",
     size="128 x 128", source="GUI", status=G)
sheet("SHEET-G-SLOTS.png", "Square", 2, 2, "empty square slot frames",
      ["G-SLOT-ARMY", "G-SLOT-HERO", "G-SLOT-RELIC", "G-SLOT-LOCKED"],
      ["an army slot: square blackened-iron frame with a fine gold edge, empty dark inside",
       "a hero slot: the same square frame but richer, with a small gold crown of laurel on top",
       "an empty relic socket: a sunken square recess in dark iron with gold corner brackets",
       "a locked slot: the same square frame with two crossed iron chains and a padlock over the empty dark inside"],
      "", "about 96 x 96", "GUI", G, bg="plain flat mid-grey")
sheet("SHEET-G-RARITY.png", "Square", 2, 2, "empty square relic frames",
      ["G-RARITY-common", "G-RARITY-uncommon", "G-RARITY-rare", "G-RARITY-legendary"],
      ["plain dark iron frame", "bronze frame with a little engraving", "silver frame with fine engraving and small skulls",
       "ornate gold frame with laurels, skulls and a faint warm glow"],
      "", "about 96 x 96", "GUI", G + " (relic rarity borders)", bg="plain flat mid-grey")
sheet("SHEET-G-BUTTONS-WIDE.png", "Wide", 3, 1, "blank wide rectangular buttons with no text",
      ["G-BUTTON-normal", "G-BUTTON-lit", "G-BUTTON-pressed"],
      ["normal: dark iron plate with a gold rim and small corner rivets",
       "lit: the same button with its gold rim glowing warm amber",
       "pressed: the same button darker and sunken, rim dimmed"],
      "", "9-slice, about 240 x 48", "GUI", G, bg="plain flat mid-grey")
sheet("SHEET-G-BUTTONS-ROUND.png", "Wide", 1, 3, "blank round buttons",
      ["G-ROUND-normal", "G-ROUND-lit", "G-ROUND-pressed"],
      ["normal: round dark iron boss with a gold rim", "lit: the same with the rim glowing warm amber",
       "pressed: the same darker and sunken"],
      "", "about 64 x 64", "GUI", G, bg="plain flat mid-grey")
sheet("SHEET-G-MAP-ICONS.png", "Square", 3, 3, "engraved gold button symbols",
      ["G-ICON-end_turn", "G-ICON-next_hero", "G-ICON-stronghold", "G-ICON-hero_screen", "G-ICON-powers",
       "G-ICON-save", "G-ICON-load", "G-ICON-settings", "G-ICON-main_menu"],
      ["an hourglass (end turn)", "a helmet with an arrow pointing right (next hero)", "a fortress gate between two towers (stronghold)",
       "a crested helmet seen from the front (hero screen)", "a closed tome with a glowing star on its cover (powers)",
       "a quill over a sealed scroll (save)", "an open scroll (load)", "a cogwheel with a skull at its centre (settings)",
       "a heavy arched door (main menu)"],
      "", "48 x 48", "GUI", G)
sheet("SHEET-G-BATTLE-ICONS.png", "Square", 3, 3, "engraved gold button symbols",
      ["G-ICON-auto_battle", "G-ICON-quick_battle", "G-ICON-wait", "G-ICON-defend", "G-ICON-retreat",
       "G-ICON-cast", "G-ICON-battle_log", "G-ICON-replay", "G-ICON-close"],
      ["a cogwheel behind a sword (fight automatically)", "a skull struck by lightning (quick battle)", "a half-run hourglass (wait)",
       "a heater shield (defend)", "a torn banner falling backwards (retreat)", "an open hand with a star above it (use a power)",
       "a book with a quill (battle log)", "a circular arrow around a sword (watch again)", "two crossed swords in an X (close)"],
      "", "48 x 48", "GUI", G)
sheet("SHEET-G-CURSORS.png", "Square", 3, 3, "mouse cursors, each pointing to the upper left where it has a point",
      ["G-CURSOR-pointer", "G-CURSOR-move", "G-CURSOR-attack", "G-CURSOR-shoot", "G-CURSOR-cast",
       "G-CURSOR-enter", "G-CURSOR-interact", "G-CURSOR-forbidden", "G-CURSOR-wait"],
      ["a gothic gold arrow pointer with a black outline", "an armoured boot print", "a sword pointing to the upper left",
       "a gun-sight crosshair", "a glowing star", "an open gate", "a gauntlet hand reaching", "a red circle with a bar through it",
       "a small hourglass"],
      "", "32 x 32 and 64 x 64", "GUI", G, bg="plain flat mid-grey")
sheet("SHEET-G-CONTROLS.png", "Square", 3, 3, "small interface controls",
      ["G-CHECK-off", "G-CHECK-on", "G-RADIO-off", "G-RADIO-on", "G-ARROW-up", "G-ARROW-down",
       "G-SCROLL-thumb", "G-SLIDER-knob", "G-BADGE-count"],
      ["an empty square checkbox in iron with a gold rim", "the same checkbox holding a red wax seal", "an empty round iron socket",
       "the same socket with a glowing gold bead", "a small gold arrow pointing up on an iron plate",
       "a small gold arrow pointing down on an iron plate", "a vertical iron scrollbar handle with gold grips",
       "a round iron slider knob with a gold skull", "a small dark plaque with a gold rim for a number, empty"],
      "", "16 to 48 px", "GUI", G, bg="plain flat mid-grey")
item("G-SCROLL-TRACK.png", "Tall",
     "one long thin empty vertical groove for a scrollbar running from top to bottom of the image, dark iron with a fine gold edge, plain and even along its length, on plain flat mid-grey",
     size="stretched, 16 px wide", source="GUI", status=G)
item("G-SLIDER-TRACK.png", "Wide",
     "one long thin empty horizontal groove for a volume slider across the image, dark iron with a fine gold edge, plain and even along its length, on plain flat mid-grey",
     size="stretched, 12 px high", source="GUI", status=G + " (sound settings)")
item("G-BAR-FRAME.png", "Wide",
     "one long thin empty bar frame for a health or experience bar across the image, blackened iron with gold end-caps, the inside a flat dark groove, on plain flat mid-grey",
     size="stretched, 12 px high", source="GUI", status=G)
sheet("SHEET-G-TABS.png", "Wide", 1, 2, "empty tab shapes with no text",
      ["G-TAB-off", "G-TAB-on"],
      ["an unselected tab: dark iron with a dim gold edge, rounded top corners", "a selected tab: the same shape brighter, gold edge glowing, slightly taller"],
      "", "9-slice, about 160 x 40", "GUI", G, bg="plain flat mid-grey")
item("G-DIVIDER.png", "Wide",
     "a thin horizontal gold ornament line across the image for separating sections: fine engraved line with a small skull in a laurel at the centre, the lines tapering to points at both ends, on plain flat near-black",
     size="about 600 x 24", source="GUI", status=G)
item("G-TITLE-RIBBON.png", "Wide",
     "an empty ribbon banner for screen titles: a crimson cloth ribbon with gold fringe and forked ends, stretched straight across, the middle flat and empty, on plain flat mid-grey",
     size="about 600 x 90", source="GUI", status=G)
item("G-DAY-DIAL.png", "Square",
     "an empty round brass dial for counting the days of the week: seven wedge-shaped segments around a central skull, a pointer, engraved gold rim, no numbers, on plain flat mid-grey",
     size="about 96 x 96", source="GUI", status=G)
item("G-TURN-BAR.png", "Wide",
     "a long horizontal bar for the battle turn order across the image: blackened iron with gold trim holding a row of eight empty square sockets, the first socket larger and lit gold, on plain flat mid-grey",
     size="about 800 x 90", source="GUI", status=G + " (tactical battles, PR #12)")
item("G-POWER-BOOK.png", "Wide",
     "an ancient tome lying open, seen from directly above, two blank empty parchment pages, heavy black leather cover with gold corner guards and clasps, a red ribbon bookmark, candle wax drips at the edges, on plain flat near-black",
     size="about 1200 x 800", source="GUI", status=G + " (powers screen, like a spellbook)")
item("G-LOGO-ORNAMENT.png", "Wide",
     "an ornament for the game's title lettering: a gothic gold laurel wreath with a skull at the centre and an empty crimson banner stretched across it, no letters, on plain flat near-black",
     size="about 1200 x 400", source="GUI", status=G + " (the title words are added in the game with its font)")
sheet("SHEET-G-FLAGS.png", "Square", 2, 2, "small capture banners on short poles, each one standing upright as a map prop, three-quarter view",
      ["F-sororitas", "F-space_marines", "F-orks", "F-chaos"],
      ["a crimson banner with gold fringe and white parchment seals", "a deep blue banner with gold fringe and a cream border",
       "a ragged yellow and black checked scrap banner on a crooked pole", "a ragged black and crimson banner with brass spikes on the pole"],
      "", "48 x 64", "GUI", G + " (owner flags on captured map sites)", bg="plain flat light-grey")

# ---------------------------------------------------------------- Icons
part("Part 2. Icons",
     "Icons: fine engraved gold line on a plain near-black background, one bold symbol per cell, thick clean outlines, strong contrast, gothic ornament, flat, readable at 32 pixels.")
sheet("SHEET-I-RESOURCES-STATS.png", "Wide", 3, 4, "icons",
      ["I-RES-req", "I-RES-prom", "I-RES-relics", "I-RES-teef",
       "I-STAT-attack", "I-STAT-defense", "I-STAT-health", "I-STAT-damage",
       "I-STAT-speed", "I-STAT-move", "I-STAT-ranged", "I-STAT-xp"],
      ["a rolled parchment writ with a heavy wax seal over a small stack of coins (Requisition)",
       "a riveted fuel canister with a flame rising from its spout (Promethium)",
       "a small ornate reliquary casket with a skull on its lid (Relics)",
       "a pile of big curved fangs (Teef, the Ork money)",
       "a sword crossed with a heavy pistol (attack)", "a heater shield with rivets (defence)", "a drop of blood (health)",
       "a cracked skull (damage)", "a winged flame (speed)", "an armoured boot print (movement)",
       "a gun-sight crosshair (ranged)", "a laurel wreath around a star (experience)"],
      "icons/{}.png", "64 x 64", "main", "replaces code-drawn icons (req, prom, relics, attack, defense, health, damage, speed, move, xp); teef and ranged are new")
sheet("SHEET-I-SKILLS.png", "Wide", 2, 5, "skill icons",
      ["I-SKILL-close_combat", "I-SKILL-fortitude", "I-SKILL-command", "I-SKILL-logistics", "I-SKILL-scouting",
       "I-SKILL-requisition", "I-SKILL-acts_of_faith", "I-SKILL-psychic_mastery", "I-SKILL-waaagh", "I-SKILL-marks_of_chaos"],
      ["a chainsword (Close Combat)", "a scarred armoured shoulder plate (Fortitude)", "a war banner on a pole (Command)",
       "a road with a marching arrow over a compass rose (Logistics)", "a spyglass over an open eye (Scouting)",
       "a wax-sealed scroll over coins (Requisition)", "a candle flame inside a halo (Acts of Faith)",
       "an eye radiating lightning (Psychic Mastery)", "a roaring tusked mouth (Waaagh!)", "an eight-pointed star (Marks of Chaos)"],
      "icons/skill_{}.png", "64 x 64", "main", "new: skills show as text today")
sheet("SHEET-I-BOONS.png", "Wide", 2, 3, "icons for the gifts a Chaos hero receives",
      ["I-BOON-daemonic_strength", "I-BOON-iron_hide", "I-BOON-unholy_vigour",
       "I-BOON-daemon_weapon", "I-BOON-unnatural_swiftness", "I-BOON-dark_charisma"],
      ["a clawed fist (Daemonic Strength)", "a scaled armour plate (Iron-hard Hide)", "a beating heart wrapped in thorns (Unholy Vigour)",
       "a sword with an eye in its hilt (Daemon-forged Weapon)", "a hoofed leg in motion (Unnatural Swiftness)", "a crown of horns (Dark Charisma)"],
      "icons/boon_{}.png", "64 x 64", "main", "new")
sheet("SHEET-I-BATTLE-STATUS.png", "Wide", 2, 4, "small battle status icons",
      ["I-ST-defending", "I-ST-waiting", "I-ST-blessed", "I-ST-cursed",
       "I-TRAIT-jump", "I-TRAIT-long_range", "I-TRAIT-normal_melee", "I-ST-destroyed"],
      ["a raised shield (holding its ground)", "an hourglass (waiting)", "a small golden halo (helped by a power)",
       "a cracked eye dripping (cursed by a power)", "a jump pack with twin flames (Jump packs)",
       "a crosshair with a long arrow (Long range)", "a pistol crossed with a knife (Close quarters)", "a skull (squad destroyed)"],
      "icons/battle_{}.png", "32 to 48 px", "PR #12", "new (tactical battles)")
sheet("SHEET-I-POWER-POINTS.png", "Wide", 1, 5, "icons for the points heroes spend on powers",
      ["I-PTS-faith", "I-PTS-warp_charge", "I-PTS-command", "I-PTS-waaagh_energy", "I-PTS-favour"],
      ["a burning candle (Faith)", "a crackling blue orb (Warp Charge)", "a field officer's sword raised (Command)",
       "a fist crackling with green lightning (Waaagh! Energy)", "an eight-pointed star dripping blood (Favour)"],
      "icons/points_{}.png", "32 x 32", "PR #15", "new")

POWERS = [
 ("divine_guidance", "a beam of golden light falling on a raised sword"),
 ("hand_of_the_emperor", "a giant golden hand pushing forward behind a marching boot"),
 ("light_of_the_emperor", "a radiant sunburst over an open wound closing"),
 ("aegis_of_the_emperor", "a golden shield with an eye on it deflecting a lightning bolt"),
 ("the_passion", "a heart wreathed in holy fire"),
 ("spirit_of_the_martyr", "a fallen helmet with golden light rising from it in the shape of wings"),
 ("smite", "blue lightning bursting from an armoured fingertip"),
 ("might_of_heroes", "a gauntleted fist glowing with blue power"),
 ("veil_of_time", "an hourglass wrapped in a blue veil of light"),
 ("null_zone", "a shattered circle of runes, the pieces falling apart"),
 ("fury_of_the_ancients", "a beast made of blue flame charging"),
 ("gate_of_infinity", "a glowing blue gateway opening in the air"),
 ("vortex_of_doom", "a black and blue whirlpool tearing open"),
 ("unleash_rage", "a blood drop with wings, burning red"),
 ("living_lightning", "forked lightning striking down from a storm cloud"),
 ("oath_of_moment", "a sword laid over a sealed scroll of oath"),
 ("rites_of_battle", "a commander's raised sword with laurel"),
 ("combat_doctrines", "three crossed weapons: rifle, sword and missile"),
 ("orbital_bombardment", "streaks of fire falling from the sky onto the ground"),
 ("frazzle", "a crooked bolt of green lightning"),
 ("warpath", "a green fist punching forward with motion lines"),
 ("da_jump", "a green puff of smoke with a pair of boots vanishing in it"),
 ("eadbanger", "a cracked brute skull with green energy bursting out of its eyes"),
 ("zzap", "a green energy beam shooting out of two glowing eyes"),
 ("power_vomit", "a gush of green psychic fire from a wide-open tusked mouth"),
 ("foot_of_gork", "a giant green foot stamping down"),
 ("get_stuck_in", "a brute's pointing finger"),
 ("waaagh_call", "a huge roaring tusked head with a war cry"),
 ("mob_rule", "a crowd of raised green fists"),
 ("green_tide", "a green wave of brute heads crashing forward"),
 ("infernal_gaze", "a burning eye shooting red fire"),
 ("prescience", "a third eye open on a horned brow"),
 ("warptime", "a melting clock face in purple light"),
 ("death_hex", "a withered black skull in a ring of purple runes"),
 ("diabolic_strength", "a mutated muscular arm with claws"),
 ("gift_of_chaos", "flesh dripping like wax with tentacles sprouting"),
 ("weaver_of_fates", "threads of blue and pink light woven around a feather"),
 ("miasma_of_pestilence", "a cloud of fat flies over a green fog"),
 ("delightful_agonies", "a thorned whip curled around a purple flame"),
 ("dark_pact", "a dripping blood handprint on a scroll"),
 ("death_to_the_false_emperor", "a cracked golden crown pierced by a blade"),
 ("the_long_war", "a broken shield and a notched sword crossed over an eight-pointed star"),
 ("dark_apotheosis", "a horned armoured silhouette sprouting daemonic wings"),
]
for n, (a, b) in enumerate([(0, 9), (9, 18), (18, 27)]):
    chunk = POWERS[a:b]
    sheet(f"SHEET-I-POWERS-{n+1}.png", "Square", 3, 3, "power icons (the game's spells)",
          [f"I-POWER-{k}" for k, _ in chunk], [f"{d}" for _, d in chunk],
          "icons/power_{}.png", "96 x 96", "PR #15", "new: replaces the six tinted power-kind icons with one per power")
chunk = POWERS[27:]
sheet("SHEET-I-POWERS-4.png", "Square", 4, 4, "power icons (the game's spells)",
      [f"I-POWER-{k}" for k, _ in chunk], [d for _, d in chunk],
      "icons/power_{}.png", "96 x 96", "PR #15", "new: replaces the six tinted power-kind icons with one per power")

RELICS = [
 ("power_fist", "a massive armoured gauntlet crackling with blue energy"),
 ("blessed_blade", "a long sword with a holy wax seal on its crossguard"),
 ("eviscerator", "a huge two-handed chainsword"),
 ("thunder_hammer", "a heavy warhammer with lightning around its head"),
 ("crozius_arcanum", "a winged golden mace of office"),
 ("mace_of_the_righteous", "an ornate flanged mace wrapped in prayer ribbons"),
 ("force_staff", "a tall staff with a glowing crystal head"),
 ("power_klaw", "a crude piston-driven crushing claw"),
 ("shokk_attack_gun", "a crude oversized energy cannon with crackling coils and a wide barrel"),
 ("axe_of_khorne", "a brass axe with a skull rune and blood on its edge"),
 ("accursed_crozius", "a black spiked mace with a horned skull head"),
 ("daemon_weapon", "a sword with a living eye in its hilt and dark flame on the blade"),
 ("artificer_armour", "an ornate master-crafted breastplate with gold filigree"),
 ("terminator_armour", "a massive bulky armour suit shown from the front"),
 ("armour_indomitus", "a radiant golden breastplate with a skull and laurels"),
 ("eavy_armour", "crude riveted scrap armour plates"),
 ("mega_armour", "a hulking piston-driven scrap armour suit"),
 ("sacred_standard", "a crimson church banner with a fleur-de-lis and candles"),
 ("simulacrum_imperialis", "a tall holy icon pole topped with a skull and wings"),
 ("chapter_banner", "a blue and gold war banner on a crossbar"),
 ("standard_of_the_emperor_ascendant", "a great golden banner blazing with light"),
 ("boss_pole", "a pole with skulls and helmets stacked on it"),
 ("waaagh_banner", "a ragged scrap banner with a crude painted tusked face"),
 ("banner_of_blood", "a brass-framed banner dripping blood"),
 ("blasted_standard", "a banner of shimmering blue and pink warp-fire"),
 ("plague_banner", "a rotten green banner with flies around it"),
 ("rapturous_standard", "a purple silk banner with tassels and a curved horn"),
 ("purity_seals", "red wax seals with long parchment strips"),
 ("auspex", "a hand-held scanner with a glowing green screen"),
 ("jump_pack", "an armoured jump pack with twin thrusters"),
 ("rosarius", "an amulet on a rosary chain glowing with a faint shield"),
 ("narthecium", "a surgeon's gauntlet with saws and needles"),
 ("psychic_hood", "a crystal-lined hood that rises behind a head"),
 ("storm_shield", "a tall shield crackling with energy at its edges"),
 ("praesidium_protectiva", "an ornate golden shield with a fleur-de-lis"),
 ("iron_halo", "a gold-and-iron halo ring with a skull"),
 ("adamantine_mantle", "a heavy dark cloak with armoured plates sewn in"),
 ("shield_eternal", "an ancient golden shield with angel wings"),
 ("brazier_of_holy_fire", "a brazier on a pole burning with white-gold fire"),
 ("attack_squig", "a round toothy red critter with a huge mouth"),
 ("cybork_body", "a brute's torso half replaced by riveted metal"),
 ("kustom_force_field", "a crude machine projecting a green energy bubble"),
 ("eyez_of_mork", "a glowing red bionic eye"),
 ("butchers_nails", "a brain pierced by iron spikes and wires"),
 ("collar_of_khorne", "a brass collar with a skull rune"),
 ("eye_of_tzeentch", "an open eye in blue and pink flame"),
 ("noctilith_shard", "a jagged shard of black stone with a faint dark glow"),
 ("resurrection_orb", "a glowing green orb in a dark metal cradle"),
]
assert len(RELICS) == 48
CAMP_RELICS = [
 ("L-boots", "a pair of worn boots grey with ash (The Ash-walker's Boots)"),
 ("L-hymn", "an open hymn book with a candle on it (The Right Hymn)"),
 ("L-hand", "a mummified hand untouched by flames in a reliquary (The Unburnt Hand)"),
 ("L-writ", "a forge writ: a sealed scroll with a cogwheel seal (The Forge Writ)"),
 ("L-ancient", "an ancient carved sarcophagus front of a walking war machine (The Ancient)"),
 ("L-shard", "a splinter of the black needle of stone (The Null Shard)"),
]
for n, (a, b) in enumerate([(0, 12), (12, 24), (24, 36), (36, 48)]):
    chunk = RELICS[a:b]
    sheet(f"SHEET-I-RELICS-{n+1}.png", "Wide", 3, 4, "relic and wargear icons, each a single object",
          [f"I-RELIC-{k}" for k, _ in chunk], [d for _, d in chunk],
          "icons/relic_{}.png", "96 x 96", "PR #15", "new: one icon per relic instead of the shared tinted ones")
sheet("SHEET-I-LEGENDS.png", "Wide", 2, 3, "icons for the campaign's legendary rewards, each a single object, richer and glowing",
      [k for k, _ in CAMP_RELICS], [d for _, d in CAMP_RELICS],
      "icons/legend_{}.png", "96 x 96", "PR #14", "new (campaign Legends; the Null Shard is chapter 6, planned)")

EMB = "emblems, each a heraldic symbol painted as an enamelled metal badge"
sheet("SHEET-E-FACTIONS.png", "Square", 2, 2, EMB,
      ["E-sororitas", "E-space_marines", "E-orks", "E-chaos"],
      ["a fleur-de-lis wreathed in flame, white and crimson on black", "a double-headed eagle with spread wings, gold on deep blue",
       "a crude snarling tusked face painted as a glyph, yellow on black", "an eight-pointed star of arrows, gold on dark crimson"],
      "emblems/{}.png", "256 x 256", "main", "replaces code-drawn emblems")
sheet("SHEET-E-ORDERS.png", "Wide", 2, 3, EMB,
      ["E-martyred_lady", "E-valorous_heart", "E-bloody_rose", "E-argent_shroud", "E-sacred_rose", "E-ebon_chalice"],
      ["an ankh with a white skull, on black and red", "a white cross with a red heart at its centre, on black",
       "a single rose dripping blood, red on black", "a black skull inside an iron halo, on silver",
       "a white rose, on black", "a flaming chalice filled with skulls, on white and black"],
      "emblems/{}.png", "256 x 256", "main", "new: sub-faction badges")
sheet("SHEET-E-CHAPTERS.png", "Square", 2, 2, EMB,
      ["E-ultramarines", "E-blood_angels", "E-space_wolves", "E-white_scars"],
      ["a stylised inverted omega symbol, white on blue", "a blood drop with wings, red on gold",
       "a howling wolf's head, grey on blue-grey", "a lightning bolt, red on white"],
      "emblems/{}.png", "256 x 256", "main", "new: sub-faction badges")
sheet("SHEET-E-CLANS.png", "Wide", 1, 5, EMB,
      ["E-goffs", "E-evil_sunz", "E-bad_moons", "E-blood_axes", "E-deathskulls"],
      ["a bull's head on black and white checks", "a fierce grinning sun, red and yellow", "a snarling moon on flames, yellow and black",
       "two crossed axes on a camouflage pattern", "a horned skull, white on blue"],
      "emblems/{}.png", "256 x 256", "main", "new: sub-faction badges")
sheet("SHEET-E-GODS.png", "Wide", 1, 5, EMB,
      ["E-undivided", "E-khorne", "E-nurgle", "E-tzeentch", "E-slaanesh"],
      ["an eight-pointed star, gold on black", "a stylised skull shaped like an 8, brass on blood red",
       "a three-lobed sickly green sign like three joined circles", "an open eye in flames, blue and gold",
       "a symbol merging the male and female signs, purple and pink on black"],
      "emblems/{}.png", "256 x 256", "main", "new: sub-faction badges")

# ---------------------------------------------------------------- Heroes
part("Part 3. Hero portraits",
     "Hero portraits: waist-up, three-quarter view, looking at the viewer, finely detailed figure, same finish as the Canoness.")
H = [
 ("H-canoness-02", "sororitas", "a young fierce female war-commander of a militant church order with a flaming jump pack on her back, ornate power armour, a roaring chainsword, embers swirling around her, burning sky behind"),
 ("H-canoness-03", "sororitas", "an elderly grey-haired female war-commander of a militant church order, calm and terrifying, ornate power armour, carrying an ornate brazier of holy fire on a pole and a pistol, ranks of armoured sisters behind her in the smoke"),
 ("H-hospitaller-01", "sororitas", "a female battlefield surgeon of a militant church order, gentle but grim, power armour with white surgical robes over it, surgeon's tools on her belt and harness, bone saws and long hypodermic needles, a pistol at her hip, kneeling by a wounded sister in candlelight"),
 ("H-hospitaller-02", "sororitas", "a young female battlefield surgeon of a militant church order, blood on her white robes, holding a long hypodermic needle, tired determined eyes, field hospital tent lit by lamps behind her"),
 ("H-hospitaller-03", "sororitas", "an old female battlefield surgeon of a militant church order, spectacles, white robes over ornate armour, holding a prayer book and a bone saw, rows of cots and candles behind her"),
 ("H-captain-01", "space_marines", "a towering super-soldier commander, bareheaded, shaved head, heavy jaw, old scars, service studs on his brow, ornate master-crafted power armour, a laurel wreath on his armour, a glowing iron halo behind his head, an ornate rifle in one hand and a chainsword in the other, cloak, burning battlefield behind him"),
 ("H-captain-02", "space_marines", "a super-soldier commander in an ornate helmet with a tall crest, glowing eye lenses, holding a relic power sword upright, company banner behind him, smoke and searchlights"),
 ("H-captain-03", "space_marines", "a super-soldier commander with a jump pack, dark skin, short grey beard, holding a thunder hammer, diving out of a red sky, flames trailing from the jump pack"),
 ("H-librarian-01", "space_marines", "a battle-psyker super-soldier in power armour, an ornate psychic hood of crystal circuitry rising behind his head, eyes glowing white-blue, blue lightning crackling from his hand, a carved staff in the other hand, books and scrolls chained to his armour"),
 ("H-librarian-02", "space_marines", "an old battle-psyker super-soldier, long white beard, crystalline psychic hood, reading from a floating glowing tome, dark library behind him"),
 ("H-librarian-03", "space_marines", "a battle-psyker super-soldier in a helmet with a crystalline hood, a glowing sword wreathed in blue warp fire, a storm of psychic energy around him"),
 ("H-warboss-01", "orks", "the biggest, toughest green-skinned brute warlord, massive tusks, red eyes, metal plate bolted to his skull, enormous scrap armour with a trophy pole of skulls and glyph banners on his back, a custom heavy gun in one hand and a custom cleaver-axe in the other, roaring"),
 ("H-warboss-02", "orks", "a huge green-skinned brute warlord with a mechanical claw arm, gold teeth, a fur cloak, a horned helmet, grinning, burning scrap town behind him"),
 ("H-warboss-03", "orks", "a scarred one-eyed green-skinned brute warlord with a bionic eye and jaw, sitting on a throne of scrap and skulls, small goblins kneeling around him"),
 ("H-weirdboy-01", "orks", "a wild-eyed green-skinned brute shaman crackling with green lightning, eyes and mouth glowing green, steam coming out of his ears, his head swelling as if about to burst, holding a copper staff, a crowd of roaring green brutes behind him whose energy flows into him"),
 ("H-weirdboy-02", "orks", "a gaunt green-skinned brute shaman with copper wires and a metal brace around his head, green energy arcing between his hands, two small goblins holding him by chains"),
 ("H-weirdboy-03", "orks", "a green-skinned brute shaman vomiting a torrent of green psychic fire, eyes rolled back, tribal bone charms"),
 ("H-chaos_lord-01", "chaos", "a fallen super-soldier warlord, heavily mutated, ornate spiked power armour, horned helmet under one arm revealing a pale scarred face with black veins, a sword with a daemon's eye in the hilt, a long tattered cloak, skull trophies on chains, burning city behind him"),
 ("H-chaos_lord-02", "chaos", "a fallen super-soldier warlord in a fully enclosed horned helmet with glowing red eye slits, long lightning claws dripping blood, banners of flayed hide behind him, an eight-pointed star on his chest plate"),
 ("H-chaos_lord-03", "chaos", "a fallen super-soldier warlord with one arm mutated into a huge crab-like claw, laughing, ruined temple behind him lit by red warp-light"),
 ("H-sorcerer-01", "chaos", "a fallen super-soldier sorcerer in baroque power armour with a tall horned crest, heavy robes over the armour, a staff topped with an eight-pointed star, hurling a ball of multicoloured warp fire, glowing runes in the air around him"),
 ("H-sorcerer-02", "chaos", "a fallen super-soldier sorcerer, bareheaded, pale with glowing violet eyes and runic tattoos, a floating book of skin pages, whispering daemonic shapes in the smoke behind him"),
 ("H-sorcerer-03", "chaos", "a fallen super-soldier sorcerer in a helmet shaped like a horned skull, a third eye glowing on the helmet's brow, a sword wreathed in blue and pink flame"),
 ("H-chaos_spawn-01", "", "a mindless heaving mass of mutated flesh that was once an armoured warrior, broken fragments of dark crimson armour embedded in the flesh, tentacles, several fanged mouths, too many eyes, one horned helmet fused into the mass, howling, dark warp-lit background"),
]
FN = {"sororitas": "Sororitas colours", "space_marines": "Space Marine colours", "orks": "Ork colours", "chaos": "Chaos colours", "": ""}
for hid, f, d in H:
    cls, var = hid[2:].rsplit("-", 1)
    tgt = f"heroes/{cls}.png" if var == "01" else f"heroes/{cls}_{var}.png"
    st = f"replaces code-drawn portrait; also crop a circle of the face to assets/art/heroes/{cls}_medallion.png (128 x 128)" if var == "01" else "new: second and third face per class, needs code to pick one per hero"
    item(f"{hid}.png", "Tall", d + (f" ({FN[f]})" if f else ""), target=tgt, size="512 x 640", source="main", status=st)

# ---------------------------------------------------------------- Units
part("Part 4. Unit cards",
     "Unit cards: a small group of the unit (the stack), full figures in action, the most readable figure large in front, finely detailed.")
U = [
 ("battle_sisters", "sororitas", "a firing line of four armoured warrior nuns of a militant church order, short hair, heavy boxy rifles raised and firing, parchment scrolls with red wax seals hanging from their armour, a burning ruined cathedral behind them"),
 ("novitiates", "sororitas", "young trainee warrior nuns in lighter armour, some with whips, some with flamers, some with blades, eager and frightened"),
 ("seraphim", "sororitas", "two warrior nuns with flaming jump packs diving through smoke, each firing a pair of heavy pistols, one pistol spitting a jet of fire, crimson cloaks streaming, above a ruined hive city"),
 ("dominions", "sororitas", "assault warrior nuns leaping from an armoured transport, flamers and heat-ray guns blazing"),
 ("retributors", "sororitas", "a heavy weapons squad of armoured warrior nuns braced behind rubble, one firing a heavy flamer, one a bulky heat-ray cannon, one a belt-fed heavy machine gun, muzzle flare and flame lighting their faces"),
 ("celestian_sacresants", "sororitas", "elite warrior nuns locked in a shield wall, tall shields and heavy maces and halberds"),
 ("exorcist", "sororitas", "a gothic armoured battle tank whose turret is a huge golden pipe organ made of missile tubes, launching a volley of missiles in flame, stained glass panels and candles on its hull, venerated like a mobile shrine, incense smoke"),
 ("paragon_warsuits", "sororitas", "armoured walker suits piloted by elite warrior nuns, heavy guns and power swords, gothic ornament"),
 ("scouts", "space_marines", "three young recruit super-soldiers in light carapace armour and ragged camouflage cloaks, not yet in full power armour, long sniper rifles and combat knives, crouching in hive ruins"),
 ("intercessors", "space_marines", "a squad of newer, taller super-soldiers in sleek power armour firing long rifles"),
 ("tactical_marines", "space_marines", "a squad of towering armoured super-soldiers in massive power armour, huge rounded shoulder plates, firing heavy boxy rifles, one carrying a flamer, parchment purity seals on their armour, advancing in disciplined formation through smoke"),
 ("assault_intercessors", "space_marines", "super-soldiers charging with pistols and roaring chainswords"),
 ("terminators", "space_marines", "three huge veteran warriors in bulky ornate terminator-style armour, one with a twin-barrelled gun and a crackling power fist, one with a thunder hammer and a tall storm shield, one with long lightning claws, blue-white teleport energy crackling around them as they appear"),
 ("hellblasters", "space_marines", "super-soldiers firing glowing plasma rifles, coils venting steam"),
 ("dreadnought", "space_marines", "an ancient walking war machine, a carved sarcophagus of a fallen hero set into its armoured front, one arm a rotary heavy gun, the other a huge crackling fist, battle honours and parchment seals hanging from it, stomping through rubble"),
 ("land_raider", "space_marines", "a massive slab-sided armoured battle tank with tracks running around its whole hull, twin laser cannons in armoured side mounts, a heavy twin gun on top, a front assault ramp, battle honours and parchment seals on the hull, crashing through rubble"),
 ("gretchin", "orks", "a mob of small scrawny green goblin-like creatures with big noses and pointed ears, ragged clothes, crude oversized pistols and blunderbusses, cunning nervous grins, hiding behind scrap"),
 ("stormboyz", "orks", "green-skinned brutes flying on crude rocket packs in disciplined formation"),
 ("boyz", "orks", "a charging mob of huge muscular green-skinned brutes with tusks and red eyes, crude cleaver-like axes and chunky pistols, scrap armour plates bolted on, roaring war cries, dust and smoke"),
 ("burna_boyz", "orks", "pyromaniac green-skinned brutes with flamethrowers that double as cutting torches"),
 ("nobz", "orks", "three even bigger, meaner green-skinned brute bodyguards in heavy riveted scrap armour, gold teeth, trophy poles with skulls and glyph banners, huge crude axes and a mechanical crushing claw"),
 ("killa_kans", "orks", "two small clanking walkers each piloted by a goblin wired inside, claws and guns"),
 ("deff_dread", "orks", "a clanking walker made from scrap metal, a barrel-shaped riveted body with a green-skinned brute pilot visible through a slit, four mechanical arms with giant claws and buzz saws, exhaust stacks belching smoke, dents everywhere"),
 ("meganobz", "orks", "huge brutes in piston-driven mega armour with giant crushing claws and arm-mounted guns"),
 ("cultists", "chaos", "a mob of ragged mortal cultists in hooded robes and scraps of stolen armour, rifles and long knives, an eight-pointed star smeared in blood on their rags, chanting by torchlight"),
 ("raptors", "chaos", "fallen super-soldiers diving on jump packs, screaming vox grilles, lightning claws"),
 ("chaos_marines", "chaos", "a squad of fallen armoured super-soldiers in ancient power armour warped into baroque spiked shapes, horned helmets, heavy boxy rifles and roaring chainswords, chains and skull trophies, advancing through fire"),
 ("havocs", "chaos", "fallen super-soldiers firing heavy weapons from a ruin"),
 ("possessed", "chaos", "armoured warriors whose bodies are possessed by daemons, armour split open by mutated flesh, extra clawed limbs, tentacles, horns and fanged maws, lunging forward fast, warp-light glowing from the cracks"),
 ("chosen", "chaos", "the elite veterans of a fallen warband, ornate spiked armour, trophy-laden"),
 ("helbrute", "chaos", "a mad walking war machine entombing a broken traitor, straining against heavy chains held by cultists, a huge fist and a heavy gun arm, a screaming metal face on its hull, sparks and smoke"),
 ("defiler", "chaos", "a six-legged crab-like daemonic war machine with a big chest cannon and claws"),
 ("plague_zombies", "", "a shambling horde of diseased infected humans in rags, grey rotting skin, blank eyes, reaching hands, green-brown toxic mist, ruined hive street"),
 ("genestealers", "", "a pack of four-armed purple and blue chitinous alien predators with long scything claws, ridged elongated skulls and fanged jaws, crouched to pounce, dark tunnel behind them"),
 ("necron_warriors", "", "a phalanx of skeletal silver metal androids marching in step, carrying long rifles that glow green, green light shining from their eye sockets, black stone tomb behind them"),
]
for uid, f, d in U:
    item(f"U-{uid}.png", "Tall", d + (f" ({FN[f]})" if f else ""), target=f"units/{uid}.png", size="256 x 320 (painted 512 x 640)",
         source="main", status="replaces code-drawn card")
CU = [
 ("choir_pilgrims", "a band of ragged pilgrims in ash-grey robes with hoods, carrying staves, candles and improvised blades, singing hymns as they march, faces smeared with ash, an ash-covered road behind them"),
 ("choir_wardens", "ash-grey robed pilgrim guards with old military rifles and scraps of stolen armour, holding a line on a road and singing, candles fixed to their shoulders"),
 ("choir_cantors", "tall robed pilgrim hymn-leaders in ash-grey vestments carrying flamers, mouths open in song, fire roaring from their weapons"),
 ("repentia", "penitent warrior nuns in ragged red robes with almost no armour, swinging huge two-handed chainswords, hooded, driven on in frenzy, black and crimson"),
 ("penitent_engine", "tall gaunt walking machines, each with a condemned penitent wired into its frame, huge buzz-saw arms and flamers, ragged red cloth and purity seals, black and crimson"),
 ("chained_one", "a kneeling walking war machine of an old pattern, irregular and patched in build, bound by four huge chains anchored in the floor of a forge, awake and straining, glowing from the forge hearth before it, sparks and smoke"),
 ("sentry_guns", "automated gun turrets on squat tripods, heavy twin guns tracking, no crew, red sensor lights, in a dark stone vestibule"),
 ("lascannon_turrets", "heavier automated turrets with long laser cannons on fixed mounts, glowing red lenses, no crew, on a dark stone stair"),
 ("ancient", "an ancient walking war machine woken from three centuries of sleep, dust and ash falling off its faded armour, a carved sarcophagus front, one arm a heavy gun, the other a great fist, parchment seals and old battle honours, candles around its feet"),
 ("ancient_at_stair", "the same ancient walking war machine standing guard at the top of a deep stone stair in an underground vault, half in shadow, its gun arm raised, sentry guns around it"),
 ("ancient_ork", "an ancient walking war machine rebuilt by green-skinned brute mechanics: a big hole in its front armour, crude scrap plates bolted on, a painted tusked glyph, yellow and black hazard stripes, exhaust stacks belching smoke"),
 ("ancient_chaos", "an ancient walking war machine rebuilt by fallen warriors: plates of black iron and tarnished brass bolted over its old armour, spikes and chains, an eight-pointed star on its front, glowing red sensor eyes"),
]
for uid, d in CU:
    item(f"U-{uid}.png", "Tall", d, target=f"units/{uid}.png", size="256 x 320 (painted 512 x 640)", source="PR #14", status="replaces code-drawn card (campaign)")

# ---------------------------------------------------------------- Battle figures
part("Part 4b. Battle models with animation poses (2D sprites in a 3D-looking style)",
     "Battle models: unlike the painted cards, these look like pre-rendered 3D game models turned into 2D sprites, like the units of classic hero-and-town strategy games: solid 3D volume, crisp form lighting from the upper left, detailed hand-painted textures, the same black, red, gold and firelight palette. Each model is ONE SHEET of five poses in one row: 1) idle, standing ready; 2) moving, mid-stride; 3) attacking (firing or striking); 4) hit, recoiling; 5) destroyed, fallen on the ground. In all five poses: exactly the same unit, same size, same camera angle (three-quarter view from about 30 degrees above), facing RIGHT, full body from head to feet, feet on the same ground line, each pose centred in its own equal cell with wide empty gaps, plain flat light-grey background, soft shadow under the feet, no background scenery. Squads are 3 figures in a tight group; walkers and tanks one machine; heroes one figure, larger and more ornate.")
POSES = ["idle", "move", "attack", "hit", "death"]
def model(prefix, mid, desc, tgt, size, src, st):
    cells = [dict(cell=i+1, id=f"{prefix}-{mid}-{p}", target=f"{tgt}_{p}.png") for i, p in enumerate(POSES)]
    item(f"{prefix}-{mid}.png", "Wide", "pose sheet (idle, move, attack, hit, destroyed) of " + desc,
         size=size, source=src, status=st, cells=cells)
for uid, f, d in U:
    model("BM", uid, d + (f" ({FN[f]})" if f else ""), f"figures/{uid}", "about 160 px tall, cut out",
          "main", "new: animated battlefield model; the tactical battle shows the card picture today, needs code")
for uid, d in CU:
    model("BM", uid, d, f"figures/{uid}", "about 160 px tall, cut out", "PR #14", "new: animated battlefield model (campaign), needs code")
HF = [
 ("canoness", "sororitas", "the Canoness: a stern female war-commander of a militant church order in ornate power armour, a flame-wreathed sword raised, a heavy pistol, crimson cloak"),
 ("hospitaller", "sororitas", "the Hospitaller: a female battlefield surgeon of a militant church order in power armour with white surgical robes, surgeon's tools on her harness, a pistol"),
 ("captain", "space_marines", "the Captain: a towering super-soldier commander in master-crafted power armour, an iron halo behind his head, a rifle and a chainsword, cloak"),
 ("librarian", "space_marines", "the Librarian: a battle-psyker super-soldier with a crystal psychic hood, a carved staff, blue lightning in his hand"),
 ("warboss", "orks", "the Warboss: the biggest green-skinned brute warlord in enormous scrap armour, a trophy pole of skulls on his back, a big gun and a cleaver-axe"),
 ("weirdboy", "orks", "the Weirdboy: a wild-eyed green-skinned brute shaman with a copper staff, crackling with green lightning"),
 ("chaos_lord", "chaos", "the Chaos Lord: a fallen super-soldier warlord in ornate spiked power armour and horned helmet, a sword with a daemon's eye in the hilt, tattered cloak"),
 ("sorcerer", "chaos", "the Sorcerer: a fallen super-soldier sorcerer in baroque armour and robes with a tall horned crest, a staff topped with an eight-pointed star, warp fire in his hand"),
 ("chaos_spawn", "", "the Chaos Spawn: a heaving mass of mutated flesh with tentacles, fanged mouths and fragments of armour"),
]
for cls, f, d in HF:
    model("BM", "hero_" + cls, d + (f" ({FN[f]})" if f else ""), f"figures/hero_{cls}", "about 180 px tall, cut out",
          "main", "new: animated hero model for the battlefield and for the hero on the adventure map, needs code")

# ---------------------------------------------------------------- Strongholds and buildings
part("Part 5. Strongholds: map tokens and the buildings of the town screen",
     "Map tokens: one object centred, three-quarter top-down view from about 45 degrees, isolated on a plain flat light-grey background, soft contact shadow, bold silhouette that reads when small. Buildings: the town screen shows the stronghold as a place, like the town screens of classic hero-and-town strategy games, and each building stands on its own plot there as soon as it is built. So each building is painted alone, as an exterior: seen from the front and a little from one side, from about 25 degrees above, the whole building from its foundation to the top of its highest spire with a little ground around its base, nothing cut off at the edges, isolated on a plain flat light-grey background, soft contact shadow, no other buildings, no sky, no scenery, no people bigger than a doorway. Evening light, warm firelight in its windows and braziers, the same painterly finish as the stronghold paintings (ST-). The walls are the one exception: a wide view.")
ST = [
 ("sororitas", "a fortified gothic convent-cathedral on a rocky outcrop, tall spires, glowing stained-glass windows, braziers burning on the walls, crimson banners, bone-white stone with black and gold trim"),
 ("space_marines", "a massive fortress-monastery on a mountain crag, gothic cathedral spires behind thick bastions and gun batteries, blue and gold banners, searchlights"),
 ("orks", "a ramshackle fort built from scrap metal and junk, crooked walls of welded plates and tyres, smokestacks, a tall boss tower with a crude painted glyph banner, burning barrels, yellow and black hazard stripes"),
 ("chaos", "a dark citadel of black stone and tarnished brass, jagged spiked towers, an eight-pointed star on the great gate, red fires burning in windows, chains hanging from the walls"),
]
for f, d in ST:
    item(f"ST-{f}.png", "Square", d, target=f"strongholds/{f}_token.png", size="192 x 192", source="main", status="replaces code-drawn token; also the keep in the middle of the town screen")
B = {
 "sororitas": [
  ("dwelling_1", "Schola Progenium", "a stern gothic training hall of pale stone with a walled drill yard in front of it, practice targets and a small bell tower"),
  ("dwelling_2", "Seraphim Aerie", "a tall slender gothic tower crowned by an open stone launching platform with carved golden wings, braziers burning at its top"),
  ("dwelling_2b", "Dominion Preceptory", "a fortified gothic hall with four squat corner turrets and a wide armoured gate for transports"),
  ("dwelling_3", "Battle Sanctum", "a gothic chapel with a great glowing rose window above a heavy door, fuel tanks for flamers along its side, candles in the niches"),
  ("dwelling_3b", "Celestian Sanctum", "a gilded dome over a round colonnade of white stone, a golden statue of a winged armoured saint on top"),
  ("dwelling_4", "Exorcist Organ-Chapel", "a tall chapel whose front is a giant gilded pipe organ, its brass pipes rising above the roof, incense smoke"),
  ("dwelling_4b", "Paragon Forge", "a gothic forge-chapel with tall chimneys and a great arched door glowing with forge light, an armoured walker suit standing by the door"),
  ("treasury", "Administratum Office", "a severe columned office of grey stone with a wide stair up to its portico, sealed parchment crates stacked by the door"),
  ("power_hall_1", "Scriptorium", "a square library tower of pale stone with tall pointed windows lit by candlelight, a steep slate roof"),
  ("power_hall_2", "Convent-Shrine", "the library tower grown into a great shrine spire, gilded pinnacles, rows of glowing windows, a golden fleur-de-lys at its peak"),
  ("relic_vault", "Relic Vault", "a squat stone vault with iron-barred doors, crowned by a gilded reliquary casket under a small canopy"),
 ],
 "space_marines": [
  ("dwelling_1", "Scout Barracks", "low rockcrete bunker-barracks with a sandbagged firing range in front of it, targets and a sniper's watchtower"),
  ("dwelling_2", "Company Barracks", "a massive gothic barracks hall of grey stone with a square tower, blue and gold company banners, a two-headed eagle over the gate"),
  ("dwelling_2b", "Assault Cloister", "an arcaded stone cloister around a yard, a round raised launch pad for jump-pack warriors beside it"),
  ("dwelling_3", "Teleportarium", "a domed hall ringed by tall metal pylons crackling with blue-white energy"),
  ("dwelling_3b", "Chapter Armoury", "a fortified armoury with heavy blast doors and a gantry crane, ammunition crates, coolant glowing blue through its vents"),
  ("dwelling_4", "Sanctum of Ancients", "a dark stone mausoleum hall with carved sarcophagi by its doors and an ancient armoured walking war machine standing guard before it, candles"),
  ("dwelling_4b", "Chapter Forge", "forge halls of dark stone under tall smoking stacks, a great cog on the gable, molten light in the doors, a half-built slab-sided battle tank outside"),
  ("treasury", "Administratum Office", "a grim columned office of dark grey stone with a stair and bronze doors, blue banners"),
  ("power_hall_1", "Reclusiam", "a dark chapel of black stone with a huge carved skull above its door, black and gold banners, skull candles"),
  ("power_hall_2", "Librarius", "a tall slender tower of grey stone with a great crystal burning with blue psychic light at its top, glowing blue windows"),
  ("relic_vault", "Relic Vault", "a squat sealed vault of grey stone with a heavy round door bearing a golden two-headed eagle"),
 ],
 "orks": [
  ("dwelling_1", "Grot Pens", "fenced scrap-metal pens full of small green goblins and round toothy critters, a leaning shack with a watch post"),
  ("dwelling_2", "Da Mob Hut", "a big ramshackle hut of welded scrap plates with a rusty corrugated roof, a smoking chimney and a crude glyph banner"),
  ("dwelling_2b", "Burna Works", "a scorched scrap workshop of fuel tanks and pipes, a tall stack belching flame, fuel drums piled around it"),
  ("dwelling_3", "Fightin' Pit", "a sunken ring of welded scrap walls with spiked posts and floodlights, a crude glyph banner over its gate"),
  ("dwelling_3b", "Mek Shop", "a scrap workshop with a crane, a big cog sign on its roof and sparks flying from the open door, a small clanking walker half-built outside"),
  ("dwelling_4", "Mek's Foundry", "a huge scrap foundry with a glowing furnace mouth and smokestacks, a giant clanking walker half-built beside it under a crane"),
  ("dwelling_4b", "Da Bossbunka", "a bunker of tank hulls welded together, gun barrels sticking out, yellow and black hazard stripes, a heavy gate"),
  ("treasury", "Teef Bank", "a squat scrap strongroom with a vault door and a big painted tooth sign on its roof, sacks of fangs by the door"),
  ("power_hall_1", "Weirdboy Tower", "a tall crooked scrap tower with copper rods on top crackling with green lightning"),
  ("power_hall_2", "Idol of Gork", "the weirdboy tower grown into a giant scrap-metal idol, the head of a roaring tusked god, fires burning in its eyes, green lightning"),
  ("relic_vault", "Da Loot Pile", "a huge heap of looted weapons, helmets and trophies under a crooked tin roof on poles"),
 ],
 "chaos": [
  ("dwelling_1", "Cult Shrine", "a desecrated stone altar under a brass eight-pointed star on a pole, the ragged tents of cultists, candles and bones"),
  ("dwelling_2", "Legion Barracks", "a brutal black stone hall with spiked buttresses and brass trim, a horned helm carved above its heavy gate"),
  ("dwelling_2b", "Havoc Redoubt", "a spiked black redoubt bristling with heavy gun barrels on its battlements, ammunition crates"),
  ("dwelling_3", "Chapel of the Dark Gods", "a spiked black chapel, its round window shaped as an eight-pointed star burning red, chains on the walls"),
  ("dwelling_3b", "Chosen Hall", "a pillared hall of black stone and brass, skull trophies and tattered banners between the pillars"),
  ("dwelling_4", "Helbrute Pit", "a deep pit walled in black stone, glowing red from below, great chains running down into it from iron posts"),
  ("dwelling_4b", "Soul Forge", "an infernal forge of brass and black stone, horned chimneys spewing warp fire, a six-legged daemonic war machine half-built beside it"),
  ("treasury", "Slave Pens", "iron cages and pens of captives beside a counting house of black stone, braziers"),
  ("power_hall_1", "Dark Fane", "a slender black stone spire lit by red candles, a burning eight-pointed star at its tip"),
  ("power_hall_2", "Sorcerer's Spire", "a tall twisted spire of black stone with rings of warp fire floating around its peak"),
  ("relic_vault", "Trophy Vault", "a brass-doored vault of black stone heaped with skulls, stolen relics glowing in iron cages beside it"),
 ],
}
WALLS = {
 "sororitas": ("Void-Shielded Walls", "high convent walls with gun turrets, seen from inside the stronghold, a shimmering golden energy dome rising over them, crimson banners"),
 "space_marines": ("Void-Shielded Walls", "massive bastion walls with gun batteries, seen from inside the fortress, a shimmering blue energy shield over them"),
 "orks": ("Scrap Ramparts", "crooked walls of welded scrap and tyres, seen from inside the town, a crackling green force-field dome over them projected by a crude machine"),
 "chaos": ("Noctilith Crown", "jagged black walls crowned with tall black stone spires that hum with dark energy, seen from inside the citadel"),
}
FCOL = {"sororitas": "Sororitas colours", "space_marines": "Space Marine colours", "orks": "Ork colours", "chaos": "Chaos colours"}
for f, rows in B.items():
    for bid, name, d in rows:
        item(f"B-{f}-{bid}.png", "Square", f"{name}: {d} ({FCOL[f]})", target=f"buildings/{f}_{bid}.png", size="about 512 x 512, cut out",
             source="main", status="replaces the rendered building on its plot in the town screen and on its build card")
    name, d = WALLS[f]
    item(f"B-{f}-walls.png", "Wide", f"{name}: {d} ({FCOL[f]}); a wide view, not cut out", target=f"buildings/{f}_walls.png", size="build card, 3:2",
         source="main", status="the walls' build card (the town screen keeps its rendered walls)")

# ---------------------------------------------------------------- Map
part("Part 6. Adventure map: terrain and sites",
     "Terrain tiles: seamless and tileable, viewed straight down, flat, no horizon, no shadows of tall objects, even soft light, small detail spread evenly, nothing in the centre stands out. Map sites: one object centred, three-quarter top-down view from about 45 degrees, isolated on a plain flat light-grey background, soft contact shadow, bold silhouette that reads when small.")
T = [
 ("T-ASH", "ash_plains", "grey-brown ash plain, cracked dry earth, fine drifts of ash, scattered pebbles, a few charred bone fragments and spent brass shell casings, overall tone dusty olive-brown (#5f5947)"),
 ("T-ROAD", "imperial_road", "ancient paved military road of huge worn stone slabs and cracked rockcrete, ash filling the cracks, faint worn gold inlay lines, overall tone pale tan-brown (#8d7f63)"),
 ("T-RUIN", "hive_ruins", "rubble of a collapsed gothic hive city seen from directly above, broken carved masonry, twisted iron girders, shattered statue fragments, dark gaps, overall tone dark grey-brown (#45413a)"),
 ("T-HILL", "hills", "rough rocky upland ground, scree, cracked boulders, dry dead scrub, ridged earth, overall tone warm brown (#6f6047)"),
 ("T-CRAG", "crags", "jagged black rock crags, sharp ridges and deep shadowed crevices, impassable broken stone, overall tone near-black (#26231f)"),
 ("T-SLUDGE", "toxic_sludge", "toxic sludge pool, thick oily green chemical swamp with bubbles and a rainbow slick, half-sunk rusted drums, overall tone dark murky green (#3a5530)"),
]
for tid, name, d in T:
    for v in ("01", "02", "03"):
        item(f"{tid}_{v}.png", "Square", d + (", a different arrangement from the other versions" if v != "01" else ""),
             target=f"terrain/{name}_{v}.png", size="256 x 256", source="main", status="replaces code-drawn tile")
item("T-SHROUD.png", "Square", "seamless drifting dark smoke and ash cloud for unexplored land, soft and even, no shapes, dark charcoal grey with faint ember specks",
     target="terrain/shroud.png", size="512 x 512", source="main", status="replaces code-drawn tile")
O = [
 ("O-MANU", "manufactorum", "main", "a grim gothic factory complex, a manufactorum with tall smokestacks belching black smoke, riveted walls, glowing furnace windows, cog-shaped ornaments"),
 ("O-REFINE", "refinery", "main", "a promethium fuel refinery, round storage tanks and pipes, a tall flare stack burning with orange flame, pumps and valves, puddles of fuel"),
 ("O-RELIQ", "reliquary", "main", "a small sealed reliquary shrine, a heavy armoured vault door set into a gothic chapel, skull carvings, candles and parchment seals on the door, faint golden glow from inside"),
 ("O-MEMORIAL", "memorial", "main", "a battlefield memorial, a tall stone monument covered in carved rows of tiny marks, a statue of an armoured soldier on top, tattered banners and helmets left at its base, candles"),
 ("O-WAYSTONE", "waystone", "main", "an ancient alien standing stone, a tall smooth monolith of dark stone, faint glowing curved runes, older than humanity, cracked ground around it"),
 ("O-CACHE", "cache", "main", "a pile of military supply crates and ammunition boxes under a torn tarpaulin, a fuel canister"),
 ("O-HABBLOCK", "hab_outbreak", "main", "a ruined hab-block tower, windows boarded up, grey rotting hands pushing through the gaps, green-brown mist creeping out of the doors"),
 ("O-PLAGUEPIT", "zombie_pit", "main", "a diseased pit in the ground, green-brown toxic mist rising, rotting timbers and bones around the rim, buzzing flies, a few clawing grey hands reaching out"),
 ("O-GSLAIR", "genestealer_lair", "main", "a dark tunnel mouth breaking through the floor of a ruined hive, organic resin and chitin growing over broken pipes, purple glow deep inside, gnawed bones"),
 ("O-TOMB", "necron_tomb", "main", "the entrance to an ancient alien tomb, a black stone step pyramid with sharp angles, green light pulsing from carved channels, metallic doors, half buried in rock"),
 ("O-WARGEAR", "lost_wargear", "PR #15", "a single ornate weapon and helmet lying on an old battlefield among bones and spent shell casings, a faint golden glow on them"),
]
CO = [
 ("pilgrims_gate", "a road-shrine gate: a stone arch over a pilgrim road, hung with prayer strips and candles, a small statue of a saint in a niche"),
 ("candle_mile", "a road-shrine: a stretch of road lined with hundreds of melted candles on stone posts, a small shrine at its head"),
 ("kneeling_stone", "a road-shrine: a great worn stone where pilgrims kneel, its top polished by hands, offerings and candles around it"),
 ("choir_band", "a camp of ash-grey robed pilgrims around a fire on the road, staves and banners, candles on poles"),
 ("feral_camp", "a crude camp of green-skinned brutes: scrap huts, a fire pit, trophy poles with skulls, a crooked glyph banner"),
 ("turned_den", "a fortified ruin taken by deserters, an eight-pointed star daubed on the wall, stolen rifles stacked, torches"),
 ("choir_watch", "a watch post of ash-grey robed pilgrims blocking a narrow mountain pass with barricades and candles"),
 ("great_congregation", "a huge crowd of ash-grey robed pilgrims gathered in a hollow between ridges, banners and thousands of candles, singing"),
 ("hymnal_wall", "a long stone wall covered in carved and painted hymns (shown only as patterns, no letters), offerings piled at its foot"),
 ("lantern_stair", "a long stone stair climbing a hillside, lined with hanging lanterns and offerings"),
 ("sanctorum", "a great gothic shrine-cathedral with a golden reliquary glow at its heart, spires, buttresses and candles"),
 ("penitent_gate", "a massive fortified gate of a shrine fortress, chains, spikes and red penitent cloth hanging from it, braziers"),
 ("penitent_postern", "a small fortified side door in a high shrine wall, red penitent cloth and chains over it"),
 ("field_of_staves", "a field of pilgrim staves driven into the ash, hundreds of them, prayer strips fluttering"),
 ("last_well", "an old stone well with a little shrine roof, pilgrims' cups and candles around it"),
 ("great_forge", "the heart of a dead forge-hive: a colossal forge with a glowing hearth, chimneys, chains and cranes"),
 ("forge_door", "a huge riveted iron door into a forge hall, red light under it, guarded by barricades"),
 ("works_gate", "a heavy industrial gate in a compound wall of a manufactorum, barricaded with crates"),
 ("scrap_gate", "a side gate walled up with wrecked vehicles and scrap, a crude glyph painted on it"),
 ("muster_square", "a ruined parade square with fallen statues and abandoned supply crates"),
 ("iron_graves", "a field of wrecked and rusted war machines half sunk in ash"),
 ("sanctum_stair", "the top of a deep stone stair leading down into the dark, gun turrets on either side, faint candlelight below"),
 ("gun_gallery", "a vaulted stone doorway lined with automated gun turrets on brackets, red sensor lights"),
 ("sergeants_post", "an old guard post with a helmet, a rifle and a faded banner left on a stand, dust over everything"),
 ("hall_of_slabs", "a low hall of stone slabs with carved armoured figures on each slab, candles burning"),
 ("sluice_gate", "a rusted sluice gate on a stair down to an underground cistern, dark water, cultist rags and an eight-pointed star scratched on it"),
 ("sump_tribe", "a crude camp of green-skinned brutes in a dripping underground tunnel, scrap huts and a fire"),
 ("ring_wardens", "a gap in a ring of tall standing stones, ash-grey robed pilgrims standing guard with candles and rifles"),
 ("standing_choir", "a ring of pilgrims standing still in the ash, cased in grey ash like statues, candles at their feet"),
 ("null_spire", "a tall needle of seamless black stone with no door or joint, rising from black ground, a ring of standing stones around it, a faint dark shimmer in the air"),
]
for oid, name, src, d in O:
    item(f"{oid}.png", "Square", d, target=f"objects/{name}.png", size="128 x 128", source=src,
         status="replaces code-drawn site" if src == "main" or name == "lost_wargear" else "new")
CH6 = {"ring_wardens", "standing_choir", "null_spire"}
for oid, d in CO:
    src = "chapter 6 (planned)" if oid in CH6 else "PR #14"
    item(f"O-{oid}.png", "Square", d, target=f"objects/{oid}.png", size="128 x 128", source=src,
         status="new (campaign chapter 6, not built yet)" if oid in CH6 else "replaces code-drawn site (campaign)")
sheet("SHEET-M-DECOR.png", "Square", 3, 3, "small decorative map props, three-quarter top-down view",
      ["M-dead_tree", "M-tank_wreck", "M-fallen_statue", "M-skull_pile", "M-bonfire", "M-broken_pipes",
       "M-burning_crater", "M-roadside_shrine", "M-gun_emplacement"],
      ["a dead blackened tree", "a burned-out tank wreck", "a fallen statue of an armoured saint", "a pile of skulls and helmets",
       "a burning promethium bonfire", "broken industrial pipes sticking out of the ground", "a crater with burning fuel in it",
       "a small roadside shrine with candles", "an abandoned gun emplacement behind sandbags"],
      "objects/decor_{}.png", "64 to 128 px", "GUI", "new: decoration for empty map hexes, needs code", bg="plain flat light-grey")

# ---------------------------------------------------------------- Battles
part("Part 7. Battles",
     "Battlefield backdrops: ground seen from a high three-quarter angle, an open empty middle with no figures in it so troops can stand on it, scenery and smoke only around the edges and far back. Battlefield obstacles: one object centred, three-quarter view from about 45 degrees, isolated on a plain flat light-grey background, soft contact shadow.")
item("S-BATTLE-field.png", "Wide", "an open battlefield on the ash plains, scorched craters, a distant ruined hive skyline under a red sky, smoke along the horizon",
     target="screens/battle_field.jpg", size="1600 x 900", source="main", status="replaces code-drawn backdrop")
item("S-BATTLE-lair.png", "Wide", "the floor of a dark ruined cavern or hive basement, broken pillars and bones around the edges, a sickly glow from the shadows",
     target="screens/battle_lair.jpg", size="1600 x 900", source="main", status="replaces code-drawn backdrop")
item("S-BATTLE-siege.png", "Wide", "ground before the walls of a fortress, the walls along the right side, fires on the battlements, shell craters in the open ground",
     target="screens/battle_siege.jpg", size="1600 x 900", source="main", status="replaces code-drawn backdrop")
OB = [
 ("rubble", "a heap of broken gothic masonry and twisted girders"),
 ("crater", "a shell crater in scorched earth, smoke rising"),
 ("wreck", "a burned-out armoured vehicle wreck"),
 ("ruin", "a broken section of gothic wall with an empty window arch"),
 ("bones", "a mound of bones and skulls"),
 ("siege_wall", "a straight section of thick fortress wall with battlements, seen side-on from the front"),
 ("siege_breach", "the same fortress wall with a broken breach blasted through it, rubble spilling out"),
 ("siege_tower", "a squat fortress gate tower with a gun on top, fires burning"),
]
for oid, d in OB:
    item(f"BO-{oid}.png", "Square", d, target=f"battle/{oid}.png", size="128 x 128", source="PR #12", status="new: obstacles on the tactical hex field (drawn as shapes today)")
sheet("SHEET-FX.png", "Square", 3, 3, "battle effect bursts, bright on pure black, with soft glowing edges that fade into the black",
      ["FX-muzzle_flash", "FX-explosion", "FX-flame", "FX-blood", "FX-holy_light", "FX-psychic_blue",
       "FX-waaagh_green", "FX-warp_purple", "FX-heal"],
      ["a gun muzzle flash", "an explosion of fire and debris", "a jet of flame", "a dark red blood splash",
       "a burst of golden holy light", "crackling blue psychic lightning", "crackling green energy",
       "swirling purple and pink warp fire", "a soft rising glow of golden sparks"],
      "fx/{}.png", "128 to 256 px", "PR #12", "new: battle effects (added with additive blending, so the black disappears)", bg="pure black")

# ---------------------------------------------------------------- Screens
part("Part 8. Full screens",
     "Full screens: wide establishing paintings with the richest finish, keep the middle third calmer where text or panels sit.")
SC = [
 ("S-TITLE", "screens/title.jpg", "main", "replaces code-drawn screen", "a shattered hive world at dusk split by black crags, burning ruins and rivers of embers, two vast armies facing each other across a ravine, gothic spires and a blood-red sky, plenty of dark empty space in the upper middle for a title"),
 ("S-HANDOVER", "screens/handover.jpg", "main", "replaces code-drawn screen", "a heavy gothic door sealed with a large wax seal and chains, candles on either side, darkness around it"),
 ("S-SETUP", "screens/setup.jpg", "main", "new", "a war council table in a dark gothic hall, an old map spread on it lit by candles, model banners and markers on the map, empty chairs"),
 ("S-WEEK", "screens/week.jpg", "main", "new", "ranks of fresh recruits mustering at dawn before a gothic gate, banners raised, smoke and light"),
 ("S-LEVEL", "screens/level_up.jpg", "main", "new", "a lone armoured hero standing on a ruined height, a shaft of light from the clouds falling on them, wind and embers"),
 ("S-SPAWN", "screens/spawn.jpg", "main", "new", "an armoured warrior screaming as their body erupts into tentacles and mutated flesh, armour cracking apart, red and purple warp-light, cultists fleeing"),
 ("S-REVIVE", "screens/revive.jpg", "main", "new", "a fallen armoured hero lying on a stone altar in a candlelit chapel, golden light rising from their body as they wake"),
 ("S-HERO", "screens/hero.jpg", "main", "new: hero screen backdrop", "a dark armoury alcove with an empty armour stand in the centre, weapon racks and banners in shadow at the sides, candles, calm and dim so panels can sit over it"),
 ("S-BATTLE-sororitas", "screens/faction_sororitas.jpg", "main", "replaces code-drawn screen", "armoured warrior nuns charging through fire behind a winged saint statue, flamers and rifles blazing (Sororitas colours)"),
 ("S-BATTLE-space_marines", "screens/faction_space_marines.jpg", "main", "replaces code-drawn screen", "armoured super-soldiers holding a ruined bridge under heavy fire, a walking war machine behind them (Space Marine colours)"),
 ("S-BATTLE-orks", "screens/faction_orks.jpg", "main", "replaces code-drawn screen", "a green tide of roaring brutes and clanking walkers crashing over a ruined wall (Ork colours)"),
 ("S-BATTLE-chaos", "screens/faction_chaos.jpg", "main", "replaces code-drawn screen", "fallen armoured warriors and daemon-possessed monsters storming a burning city under a warp-storm (Chaos colours)"),
 ("S-VICTORY-sororitas", "screens/victory_sororitas.jpg", "main", "new", "armoured warrior nuns raising a crimson banner over a captured fortress, a choir of light (Sororitas colours)"),
 ("S-VICTORY-space_marines", "screens/victory_space_marines.jpg", "main", "new", "armoured super-soldiers standing over the ruins of an enemy fortress, a company banner planted (Space Marine colours)"),
 ("S-VICTORY-orks", "screens/victory_orks.jpg", "main", "new", "green-skinned brutes cheering on top of a smashed fortress, painting glyphs on the walls (Ork colours)"),
 ("S-VICTORY-chaos", "screens/victory_chaos.jpg", "main", "new", "fallen armoured warriors raising an eight-pointed star over a burning fortress, a sorcerer laughing (Chaos colours)"),
 ("S-DEFEAT", "screens/defeat.jpg", "main", "new", "a broken banner lying in the ash before a burning fortress, a cracked helmet beside it, smoke and falling embers, no figures standing"),
]
for sid, tgt, src, st, d in SC:
    item(f"{sid}.png", "Wide", d, target=tgt, size="1600 x 900", source=src, status=st)

# ---------------------------------------------------------------- Campaign
part("Part 9. Campaign: Crusade of Embers on Cindrael",
     "Campaign art: Cindrael is a shrine world cut off from the light, where burning promethium fields have smouldered for years, ash falls like snow and the night sky glows red.")
CH = [
 ("CH-1-landfall", "Landfall", "two landing zones on a grey ash plain, smoke trails of descending craft, a pilgrim road with small shrines running between them, ash falling like snow"),
 ("CH-2-ash_choirs", "The Ash Choirs", "ridge roads and narrow passes at night, long lines of ash-grey robed pilgrims with candles singing on the heights, red sky"),
 ("CH-3-sanctorum", "The Sanctorum of Saint Ilsabet", "a great shrine-cathedral in a northern valley ringed by a grim fortress wall, red penitent cloth on the walls, pipe-organ missile tanks on the ramparts"),
 ("CH-4-cinder_forges", "The Cinder Forges", "a dead forge-hive at the equator, colossal chimneys and furnaces, rivers of burning promethium, a chained war machine kneeling before a hearth in the far distance"),
 ("CH-5-sleeping_ancient", "The Sleeping Ancient", "deep under-hive corridors leading down a stone stair to a vault, gun turrets in the dark, the silhouette of an ancient walking war machine at the bottom in candlelight"),
 ("CH-6-black_hour", "The Black Hour", "the south pole under a standing storm of ash, a black needle of stone rising from blackstone fields ringed by standing stones and dead pilgrims cased in ash"),
 ("CH-7-crusade_of_embers", "Crusade of Embers", "the whole northern half of the burning world seen from a height: strongholds, the shrine-cathedral, the forges and the pilgrim road, armies marching to the final battle"),
]
for cid, name, d in CH:
    item(f"{cid}.png", "Wide", f"chapter picture for '{name}': {d}", target=f"screens/{cid.lower()}.jpg", size="1600 x 900",
         source="PR #14" if not cid.startswith(("CH-6", "CH-7")) else "chapters 6-7 (planned)", status="new: chapter card art")
item("CMP-WORLD.png", "Wide", "the world Cindrael seen from orbit: a dim planet streaked with burning promethium fields and ash storms, a red glow on the night side, a storm-covered south pole, no labels",
     target="screens/campaign_world.jpg", size="1600 x 900", source="PR #14", status="new: campaign menu backdrop")

# ---------------------------------------------------------------- write prompt
HEADER = """ART FOR "CRUSADE OF EMBERS", A GRIMDARK GOTHIC SCI-FI STRATEGY GAME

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

SHAPES: Square = 1:1. Tall = 2:3 portrait. Wide = 3:2 landscape. A SHEET is one image holding a grid of separate pieces in equal cells with wide empty gaps, listed left to right, top to bottom.

Each item below: file name | shape | what to make.
"""

lines = [HEADER]
count = 0
for title, intro, items in parts:
    lines.append(f"\n=== {title.upper()} ===")
    if intro:
        lines.append(intro)
    lines.append("")
    for it in items:
        lines.append(f"{it['file']} | {it['shape']} | {it['text']}")
        count += 1
prompt = "\n".join(lines).rstrip() + "\n"
open(f"{OUT}/all-art-prompt.txt", "w").write(prompt)

# ---------------------------------------------------------------- asset list
def esc(s): return s.replace("|", "\\|")
md = ["# All game art: asset list for wiring",
      "",
      "Written 3 Dec 2026. Companion to [all-art-prompt.txt](all-art-prompt.txt), which is the text Saša pastes into ChatGPT. Same items, same order, same file names. Machine-readable copy: [all-art-assets.json](all-art-assets.json).",
      "",
      "## How the game loads art",
      "- `scripts/ui/art.gd` looks for `res://assets/art/<kind>/<id>.png` first and falls back to the code-drawn `res://assets/gen/<kind>/<id>.png` (list of those in `assets/art-manifest.json`). So anything marked *replaces code-drawn* only needs cropping, resizing and copying to the **Game file** path below.",
      "- Items marked *new* have no slot in the game yet. They need code (a later thread): GUI frames and buttons (the UI is drawn by `scripts/ui/ui_kit.gd` today), one icon per power and per relic (PR #15 tints six power-kind and 27 relic-kind icons), battle obstacles and effects, campaign chapter art.",
      "- Sheets: cut each cell into its own file named by the cell id, then treat it like a single item. Cells are counted left to right, top to bottom.",
      "- Building pictures (`B-`) are cut out like map sites and stand on their plots in the town screen: `tools/art/import_painted.py` (kind `buildings`) makes them.",
      "- `H-canoness-01` is already done (uploads/art/H-canoness-01.png) and is the style anchor, so it is not in the prompt.",
      "- Sources: *main* = on main (d25fa16); *PR #12* tactical battles; *PR #14* campaign chapters 1 to 5; *PR #15* powers, relics, sub-factions, dwelling choice; *GUI* = interface art the game does not use yet; *planned* = campaign chapters 6 and 7 (not built yet; chapter 6 sites from design/campaign/chapter-6-black-hour.md).",
      "- Text-free: every button, banner and frame is blank. The game writes the words with its own fonts (Cinzel, EB Garamond).",
      ""]
data = []
n = 0
for title, intro, items in parts:
    md.append(f"## {title}")
    md.append("")
    md.append("| # | File from ChatGPT | Shape | Game file | Size in game | Source | Status |")
    md.append("|---|---|---|---|---|---|---|")
    for it in items:
        n += 1
        if it["cells"]:
            tgt = "sheet, see cells below"
        else:
            tgt = f"`assets/art/{it['target']}`" if it["target"] and not it["target"].startswith("new") else (it["target"] or "new")
        md.append(f"| {n} | `{it['file']}` | {it['shape']} | {esc(tgt)} | {it['size']} | {it['source']} | {esc(it['status'])} |")
        rec = dict(n=n, part=title, file=it["file"], shape=it["shape"], game_file=("assets/art/" + it["target"]) if it["target"] else None,
                   size=it["size"], source=it["source"], status=it["status"], prompt=it["text"])
        if it["cells"]:
            rec["cells"] = [dict(cell=c["cell"], id=c["id"], game_file=("assets/art/" + c["target"]) if c["target"] else None) for c in it["cells"]]
        data.append(rec)
    sheets = [it for it in items if it["cells"]]
    if sheets:
        md.append("")
        md.append("**Sheet cells**")
        md.append("")
        for it in sheets:
            cells = ", ".join(f"{c['cell']} `{c['id']}`" + (f" → `assets/art/{c['target']}`" if c["target"] else "") for c in it["cells"])
            md.append(f"- `{it['file']}`: {cells}")
    md.append("")
cells_total = sum(len(it["cells"]) for _, _, items in parts for it in items if it["cells"])
md.insert(2, f"{count} images to make ({sum(1 for _,_,i in parts for it in i if it['cells'])} of them sheets holding {cells_total} pieces), {count - sum(1 for _,_,i in parts for it in i if it['cells']) + cells_total} game pictures in all.")
md.insert(3, "")
open(f"{OUT}/all-art-asset-list.md", "w").write("\n".join(md) + "\n")
json.dump(dict(written="2026-12-03", style_anchor="uploads/art/H-canoness-01.png", items=data), open(f"{OUT}/all-art-assets.json", "w"), indent=1)
print(count, "images,", cells_total, "sheet cells,", len(prompt), "chars")
