# The interface look

The interface is pitted black iron, bone and tarnished brass around Saša's paintings: nothing is bright but the words. Decision 0017 says why it is forged, decision 0083 why it is dark; this page says which piece goes where and the rules that keep the look one.

## Where it lives
- `tools/ui/make_ui.py` forges every piece into `assets/ui/`: frames, bars, buttons and ornaments, the icons in `assets/ui/icons/` and the faction emblems in `assets/ui/emblems/`. It also writes `assets/ui/slices.json` and `scripts/ui/ui_slices.gd` (how each piece is cut into nine parts, how far its bevel and shadow reach out of its box, and its padding). `tools/ui/forge.py` holds the materials and the drawing: a piece is a height field, lit once, worn on its edges, pitted and grimed; `tools/ui/ornaments.py` the rivets, the carved skull, the wings and the factions' signs; `tools/ui/glyphs.py` raises an icon's outline, kept as path data in `tools/ui/glyphs.json`.
- The icons, the signs on the frames and the mouse cursors are raised from outlines by the artists of game-icons.net (CC BY 3.0). `tools/ui/pick_glyphs.py` keeps the ones its `WANTED` list names, each with its artist, and writes `docs/credits-icons.md`; the game's Credits name the artists (`credits.gd` `ICON_ARTISTS`). To use another glyph, name it in `WANTED`, run the tool (its header says how), and add a new artist to the Credits: `test_interface_credits` in `tests/run_tests.gd` fails until it is there.
- `scripts/ui/forged_box.gd` (`ForgedBox`) draws a piece as a StyleBox. The pieces are saved at twice the layout size and drawn at half size, so they stay sharp in a window bigger than 1600 × 900. Corners stay as forged; the middle of each edge and the centre repeat a whole number of times, so the studs and the grain line up.
- `scripts/ui/ui_kit.gd` (`UIKit`) holds the theme, the fonts, the colours and one function per piece. Screens ask UIKit for these.

To change the look, change the forge and run it again, then import and look:
```
python3 tools/ui/make_ui.py            # every piece and every livery (five to six minutes); "frames buttons" for only those groups
python3 tools/ui/make_ui.py --no-liveries          # only the shared pieces (about 15 s)
python3 tools/ui/make_ui.py --liveries orks,chaos/nurgle   # only those factions' or sub-factions' liveries
godot --headless --path . --import
```
`python3 tools/ui/make_ui.py --sheet /tmp/ui.png` also writes a contact sheet of every piece. Never edit the PNGs in `assets/ui/` by hand.

## Pieces
| Piece | In UIKit | Used for |
|---|---|---|
| `frame_window` with `title_crown` | `window(title)`, `dress_window(p, title)`, `crown(panel, text)` | dialogs, the stronghold's panels, the hero window, skirmish, sound settings: heavy iron that stands a little outside its box, a boss with a carved skull (in a livery, the side's sign) on each corner, and the title on a name plate between two wings astride the top edge |
| `title_plaque` | `plaque(text)` | a name plate without wings: the building under the mouse in the town |
| `frame_panel` with `crest` | `panel()` (the theme's PanelContainer) | the map's side panel, the battlefield's columns; the crest is the side's sign between wings under an iron halo |
| `frame_card` | `card()` | a card inside a window: a skill to learn, a building, a unit to recruit, a tooltip |
| `frame_well` | `well()`, `res_well()` | sunk fields: resources (see Resources below), text entry |
| `parchment` with `purity_seal` | `parchment()` | old vellum, burnt at its edges: the turn handover, hint cards, the spellbook's pages |
| `frame_portrait`, `frame_unit` | `portrait_card()`, `overlay_frame()` | a hero's portrait (brass), a unit's picture (iron) |
| `frame_map` | `overlay_frame("frame_map")` | the edge of the adventure map |
| `bar_top`, `bar_bottom` | `piece("bar_top")` | the top and bottom bars of the map, the stronghold town and both battle screens |
| `button_*` | the theme's Button and OptionButton | every button |
| `primary_*` | `make_primary(button)` | the one main step of a screen: a pointed plaque rimmed in brass, its face oxblood (the side's own colour in a livery) |
| `menu_*` | `menu_button(button)` | the title menu |
| `round_*` | `round_button(icon, tooltip, on_press)` | small actions in the top bar |
| `medallion` | `medallion(emblem)` | a side's emblem at the end of a bar and on the handover |
| `divider_line`, `divider_knot` | `rule()`, `heading(text)` | dividers, and section headings with a brass line |
| `pip_on`, `pip_off` | `pips(today)` | the days of the week in the top bar |
| `check_*`, `knob`, `bar_track`, `bar_fill`, `scroll_*`, `arrow_*` | the theme | check boxes, sliders, scroll bars, option buttons |
| `gauge_track`, `gauge_fill`, `gauge_glass` | `bar(frac, colour, caption)` | a glass gauge with words on it: experience, march and power points; the fill is drawn darker than its colour so that the pale words read |
| `map_plate`, `map_tag`, `mark_lair` | `livery_piece("map_plate", faction, sub)`, MapView | a stronghold's name plate on the map in its holder's livery, a threat word over a lair, the mark of a lair |
| `cursors/*` | `Cursors.install`, `Cursors.on_map(kind)`, `Cursors.shape(kind)` | the mouse cursor: `pointer` everywhere, and over the map or the battlefield what a click would do (`move`, `attack`, `shoot`, `enter`, `visit`, `cast`, `blocked`, `busy`) |

## Armies and the side panel (decision 0021)
Armies are laid out as in Heroes: the hero and one slot for each place in the army.

| What | In UIKit or where | Used for |
|---|---|---|
| An army: the hero's portrait, then six places, the empty ones dark | `army_row(hero, army, slot, columns, on_unit, on_hero, hint, hero_slot)` | the map's side panel (the hero beside two rows of three), the stronghold's garrison and visiting hero, the foot of the hero screen |
| An empty place | `empty_slot(size)` | inside `army_row` |
| A picture that can be clicked, lit under the mouse | `slot_button(card, on_press, tooltip)`, `hover_glow(control)` | army places, the side panel's roster, the battlefield's turn order |
| A thin bar with no words | `mini_bar(frac, colour, size)` | march and power points under a hero in the roster, a unit's strength in the turn order |
| The whole map in small | `Minimap` (`scripts/ui/minimap.gd`) | the top of the map's side panel |
| A window fading in and settling | `ScreenFade.fade_in`, `ScreenFade.pop` | every modal layer of the map screen |

The map's side panel, top to bottom: the minimap, "Your heroes and strongholds" as a row of portraits, then the chosen hero. A second click on the chosen hero's portrait, or a click on its portrait in the army row, opens the hero screen.

## Liveries (decision 0053)
Each faction wears its own metals, and each sub-faction its colours. The forge makes the frames, buttons, gauges, plaques, crest, medallion and bars again for each faction into `assets/ui/liveries/<faction>/` (`LIVERIES` in `forge.py`: which material stands in for the iron, the brass, the inside of a window and a plate, and the light, the gem and the main button's face), and for each sub-faction into `assets/ui/liveries/<faction>/<sub>/` (`SUBLIVERIES`: the coat of paint on the fillets and fittings, the gem, the light, for some the main button or the second metal; a piece that comes out the same as the faction's is not kept). The Sisters' iron is jet and their metal gold, with a fleur-de-lys on the corners; the Space Marines' is blue-black ceramite over navy, the skull lit blue; the Orks' is scrap bolted together, a toothed skull, the clan's paint; Chaos's is hell-forged iron over dried blood, the eight-pointed star in brass and bat wings. A window stays dark in every livery, whatever the armour's colour: the words must read.

| In UIKit | Does |
|---|---|
| `set_side(faction, sub)` | puts on a side's livery (`""` for the shared iron and bone); open screens redraw |
| `side()`, `sub_side()` | the livery being worn |
| `accent()` | the sub-faction's colour (`SUB_COLOUR`), for gauge fills such as experience; `AMBER` where no side is at the screen |
| `ui_tex(id)` | a piece in the sub-faction's livery, else the faction's, else the shared one |
| `livery_piece(id, faction, sub)` | a piece in a given side's livery, whoever's turn it is (the map's stronghold plates) |
| `unit_card(unit_id, caption, tooltip, size)` | an army place: a painted token when there is one (decision 0055), else the battle figure on a glow in the faction's colour, else the painting |

`main.refresh_hud` and `show_handover` put on the livery of the person at the screen; the title and setup wear the shared one. `tools/dev/livery_shots.gd` takes stills of every screen in a livery.

## Flavour (decision 0053)
A line in the setting's voice goes in italics under what a thing does, never instead of it. `data/flavour.json` holds them (troops, hero classes, skills, sub-factions, buildings by faction, map places, lands, monster families, thoughts for the day, battle cries); `Flavour` (`scripts/ui/flavour.gd`) reads them, `Flavour.label(text, width)` shows one, `Flavour.tip(text)` adds one to a tooltip. Powers and relics keep theirs in their own data (`"flavour"`).

## Resources
Every amount of Requisition, Promethium or Relics on screen carries its forged icon: `req` (a skull coin), `prom` (a drop of burning Promethium), `relics` (a skull reliquary). Orks pay in Teef, so an Ork side sees `teef` (two bound fangs) and the word Teef instead. `UIKit.res_icon(key, faction)` picks the icon; the resources are always listed in `UIKit.RES_KEYS` order.

| Where | In UIKit |
|---|---|
| The treasury (top bar, stronghold) | `res_well(key, amount, income, tooltip, faction)` |
| A price: a building, a troop, a hero to hire, a relic | `cost_row(cost, faction)`, or `cost_line(before, cost, after, faction)` inside words |
| Found supplies, lair spoils, a captured site's income | `loot_row(loot, faction)`, large, above the message; the rules put `loot` or `income` on the message |
| An amount inside rich text (messages, the map's hover line) | `res_rich(text, faction)` puts the icon before each amount it finds ("Capture for (drop) +2 Promethium per day"); `cost_bbcode(cost, faction)` writes a price |

A tooltip cannot show a picture, so a price's tooltip names the resources in words; `cost_text(cost)` gives a price in words for other plain text.

## Type
- **New Rocker** (`gothic_font`), a black letter: the few great words only, at 20 px and more, such as a window's title on its plate, the game's name or VICTORY. `title(text, size)` takes it from 22 px, `plaque` and `crown` from 20. Its capital K stands close to its H: look at a new title that begins with one.
- **Texturina** at weight 800 (`display_font`, `display_spaced`): names and headings, such as a hero, a faction or a section. A roman letter cut like a black letter, read at a glance at 14 px.
- **EB Garamond** (`body_font`): running text. Its own italic (`italic_font`, RichTextLabel's `[i]`) for lines in the setting's voice.
- **Spaced capitals** of EB Garamond semibold with lining figures (`caps`, `caps_font`): labels and every number.
- Numbers never go in EB Garamond small caps (its 1 reads as a dotless i).
- All three are under the SIL Open Font License; each one's licence text lies beside it in `assets/fonts` and ships in the build (`export_presets.cfg`). The Credits name them.

## Colour
| Name | Value | For |
|---|---|---|
| `GOLD` | `#c9ae78` | headings, names: old brass |
| `GOLD_HI` | `#eee0b6` | the words on a plaque, a primary button, a hovered button |
| `PARCHMENT` | `#dcd4c2` | text: bone |
| `DIM` | `#8f8a7e` | hints, secondary text |
| `DISABLED` | `#55524b` | what cannot be used now |
| `GOOD` | `#8cb86a` | gains, a side doing well |
| `BAD` | `#cf4f40` | losses, the fallen |
| `AMBER` | `#c8862c` | a gauge's fill where the side has no colour of its own |
| `MARCH` | `#8d9daa` | the march gauge: worn steel |
| `INK` | `#050403` | behind pictures |
| `PARCHMENT_INK` | `#2a1a0c` | ink on parchment |

Words in rich text use the same values (`[color=#c9ae78]` for a name, `#8f8a7e` for a hint, `#cf4f40` for a loss, `#8cb86a` for a gain).

A faction's colour (`faction_text`) appears only where it names that side.

## Rules
- At most one primary button per screen: the step the screen is for (End turn, Begin turn, Attack!, Continue).
- Dark first: iron and shadow carry a screen, brass is a thin line, and colour belongs to the paintings, the side's gems and what is lit.
- The frame serves the painting: thin frames round paintings, ornament on windows and bars.
- Screen code uses UIKit's pieces and makes no StyleBoxFlat of its own.
- After a change, take screenshots with the xvfb command in CLAUDE.md and look at them at 1600 × 900.
