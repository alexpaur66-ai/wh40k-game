# 0083: The interface forged again, dark

## Why
Saša, 2026-12-22, about the interface look of decisions 0017 and 0053: redo it completely and keep its structure. It must be dark and grim; the colours and the icons were ugly. (On 2026-12-12 the same look had been called cheap and far too red.)

## What
Every screen keeps its layout: the same pieces in the same places, cut into nine parts as before, so no screen was laid out again. What the pieces are made of, the icons, the lettering and the colours are new.

**The look: reliquary iron.** Nothing is bright but the words.
- Frames are heavy plates of pitted black iron with their corners cut off and their edges worn to steel. A window's frame stands 6 px outside its box (was 3) and carries a boss on each corner with a carved skull whose sockets glow faintly; in a livery the boss carries the side's own sign.
- A window's title stands on a name plate between two wings, astride the window's top edge (`title_crown`, a new piece; `UIKit.crown`): eagle wings of dark iron drawn feather by feather, bat wings for Chaos, bolted scrap plates for the Orks.
- The second metal is tarnished brass, on thin fillets only. Text is bone, headings pale brass.
- Buttons are slabs of iron; the one main step of a screen is a pointed plaque rimmed in brass with an oxblood face; what is lit has an ember's light.
- The side panel is crowned by a winged skull under a spiked iron halo (`crest`).
- Parchment (the handover, hints, the spellbook's pages) is old vellum darkened with soot and burnt at its edges, a quarter darker and less yellow than it was; the ink on it stays dark.
- Gauges fill with amber where the side has no colour of its own; the march gauge is worn steel. A gauge's fill is drawn darker than its colour so that the pale words on it read.

**The forge** (`tools/ui/forge.py`, `ornaments.py`, `make_ui.py`, rewritten). A piece is a height field: materials are laid on masks with a height (`Piece.add`, `level`, `bevel`, `dome`, `engrave`, `glyph`), then lit once, worn on its edges, pitted and grimed (`render`). Ornaments are built the same way: rivets, bolts, spikes, gems, a carved skull, wings, a halo, the eight-pointed star, the fleur-de-lys, an Ork skull, laurels. `tools/ui/glyphs.py` rasterises an outline given as SVG path data. Everything and every livery takes five to six minutes on four cores; the shared pieces alone about 15 seconds.

**Icons from game-icons.net.** The interface's icons, the signs on the frames, the emblems and the mouse cursors are raised in bone and steel from 129 outlines by six artists of [game-icons.net](https://game-icons.net) (Lorc, Delapouite, Sbed, Skoll, Lucas, DarkZaitzev), licensed CC BY 3.0. `tools/ui/pick_glyphs.py` keeps only the ones the game uses in `tools/ui/glyphs.json`, as path data with each one's artist (looked up in the artists' folders of the game-icons repository), and writes `docs/credits-icons.md`. The game's Credits name the artists and the licence in a new section, Interface; `tests/run_tests.gd` `test_interface_credits` fails when a glyph's artist is not named there.

**Carved signs for powers** (`tools/art/badges.py`, decision 0028's badges). The 72 powers nobody has painted had a token in a flat colour with a simple shape. Each now has a sign of its own (`CARVED`: a skull over a candle for Honour the Martyrs, a wolf's head for Jaws of the World Wolf, a smoke bomb for Smokescreen), raised in bone, steel, gold or brass by its discipline (`DISCIPLINE_MAT`) and lit from below and behind in the discipline's colour. The other badges (relics, skills, boons, Legends, and powers without a sign named) keep their shapes and are carved the same way. A painted icon still wins over a badge.

**Type.** Three families, all under the SIL Open Font License 1.1, their licence texts beside them in `assets/fonts` and now shipped in the Windows build (`export_presets.cfg`):
- **New Rocker**, a black letter, for the few great words at 20 px and more: a window's title plate, the game's name, VICTORY (`UIKit.gothic_font`).
- **Texturina** at weight 800 for names and headings (`display_font`): a roman letter cut like a black letter, still read at a glance at 14 px.
- **EB Garamond** for text, spaced capitals, numbers and italics, as before.

Cinzel is gone. Black letters were compared on the game's own titles: Pirata One went in first and came out again (its V reads as U and its G as C: "Uictory", "Corbag"); Grenze Gotisch's A reads as R; in UnifrakturCook and UnifrakturMaguntia V reads as B or D and k as f; Manufacturing Consent, Fruktur, Metal Mania, Germania One, Inknut Antiqua, Eagle Lake, Astloch, Almendra, Metamorphous, Uncial Antiqua, MedievalSharp and Jacquard 24 were looked at and not taken. New Rocker's weak letter is its capital K, which stands close to its H; 13 names in the data begin with K.

**Colour** (`UIKit`); the same colours written into rich text across the screens were changed with them.

| Name | Was | Is | For |
|---|---|---|---|
| `GOLD` | `#d4a64a` | `#c9ae78` | headings, names: old brass |
| `GOLD_HI` | `#f2d184` | `#eee0b6` | words on plaques and lit buttons |
| `PARCHMENT` | `#e8dcc0` | `#dcd4c2` | text: bone |
| `DIM` | `#9a917f` | `#8f8a7e` | hints, secondary text |
| `DISABLED` | `#5d564a` | `#55524b` | what cannot be used now |
| `BAD` | `#d65a4a` | `#cf4f40` | losses |
| `GOOD` | `#8fc26a` | `#8cb86a` | gains |
| `AMBER` | | `#c8862c` | a gauge's fill where the side has no colour (`accent()`) |
| `MARCH` | | `#8d9daa` | the march gauge |

**Liveries** (decision 0053's, forged again from the new pieces). Each faction's iron, second metal, field and signs are its own; the pieces and their sizes are the shared ones.

| Faction | Iron | Second metal | Inside a window | Light, gem, main button | Signs |
|---|---|---|---|---|---|
| Adepta Sororitas | jet | gold | black | warm orange, ruby, oxblood | a gold fleur-de-lys on the corners and the crest |
| Space Marines | blue-black ceramite | tarnished brass | navy | blue, sapphire, cobalt | the skull, lit blue; eagle wings |
| Orks | scrap | steel | scrap | green, venom, hazard stripes | a toothed Ork skull, bolted plates, the clan's paint on the fittings |
| Chaos Space Marines | hell-forged iron | dark brass | dried blood | red, garnet, black enamel | the eight-pointed star in brass; bat wings |

A sub-faction changes the coat of paint on the fillets and fittings, the gem, the light and, for some, the main button or the second metal (Argent Shroud steel, Bad Moons brass); `SUB_COLOUR` still fills the gauges. A piece that comes out the same as the faction's is not kept. The liveries are 549 pictures, 19 MB (were 537, 14 MB); all of `assets/ui` is 637 pictures, 21 MB (was 624, 16 MB).

**In the game.** `scripts/ui/ui_kit.gd` (colours, fonts, `crown`, the gauge's fill, the fallback boxes), `scripts/ui/main.gd` (the march gauge's colour), `scripts/ui/credits.gd` (the Interface section) and the colour tags in the screens' texts. In the slice table (`scripts/ui/ui_slices.gd`) `frame_window` reaches 12 saved px out of its box instead of 6 and `title_crown` is new; every other piece keeps its cut, so the screens needed no change. The showcase `black_iron` opens a level 12 hero's window in each faction's livery.

## Tried and dropped
- Skulls and wings taken straight from an icon's outline: flat on a corner boss, and the wings read as claws. The skull is carved in the height field (`ornaments.skull`) and the wings are drawn feather by feather (`ornaments.aquila_wings`); in steel they read as stacked blades, in dark iron as wings.
- The pale brass of the headings as a gauge's fill: the gauges turned khaki. Hence `AMBER` and `MARCH`.
- A black letter for every name and heading: at 14 to 18 px it slowed reading and changed the width of many rows. Hence Texturina there, and the black letter only from 20 px.

## Not in this
The paintings, the town's and the battlefield's art, and where anything stands on a screen. The design system and the six screens drawn outside the repository for decision 0017 still show the old look.

## Checks
`tests/run_tests.gd`: `test_core_assets_load` (the three font families load), `test_interface_credits`, `test_showcase` (`_black_iron` in `tests/showcase_tests.gd`: every faction has its variant, the hero knows powers and wears relics, every power it knows has a sign or a painting, the forge made the pieces for the side). `tests/ui_showcase.gd` (run by `ui_smoke.gd`) starts the showcase from the title and checks that the hero's window opens wearing its side's winged title plate. `tests/ui_liveries.gd` (run by `ui_smoke.gd`) still holds: every faction's pieces exist and differ from the shared ones, every sub-faction changes some, and the side panel keeps its height. Stills of every screen in the four liveries were taken with `tools/dev/livery_shots.gd`, `window_shots.gd` and `power_shots.gd` and looked at.
