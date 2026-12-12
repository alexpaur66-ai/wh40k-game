# The interface look

The interface is gilt and blackened iron around Saša's paintings. Decision 0017 says why; this page says which piece goes where and the rules that keep the look one.

## Where it lives
- `tools/ui/make_ui.py` forges every piece into `assets/ui/`: frames, bars, buttons and ornaments, the icons in `assets/ui/icons/` and the faction emblems in `assets/ui/emblems/`. It also writes `assets/ui/slices.json` and `scripts/ui/ui_slices.gd` (how each piece is cut into nine parts, how far its bevel and shadow reach out of its box, and its padding). `tools/ui/forge.py` holds the metals, the grain and the drawing; `tools/ui/ornaments.py` the engraved ornaments, icons and emblems.
- `scripts/ui/forged_box.gd` (`ForgedBox`) draws a piece as a StyleBox. The pieces are saved at twice the layout size and drawn at half size, so they stay sharp in a window bigger than 1600 × 900. Corners stay as forged; the middle of each edge and the centre repeat a whole number of times, so the studs and the grain line up.
- `scripts/ui/ui_kit.gd` (`UIKit`) holds the theme, the fonts, the colours and one function per piece. Screens ask UIKit for these.

To change the look, change the forge and run it again, then import and look:
```
python3 tools/ui/make_ui.py            # every piece and every livery (about 5 min); "frames buttons" for only those groups
python3 tools/ui/make_ui.py --no-liveries          # only the shared pieces (about 15 s)
python3 tools/ui/make_ui.py --liveries orks,chaos/nurgle   # only those factions' or sub-factions' liveries
godot --headless --path . --import
```
`python3 tools/ui/make_ui.py --sheet /tmp/ui.png` also writes a contact sheet of every piece. Never edit the PNGs in `assets/ui/` by hand.

## Pieces
| Piece | In UIKit | Used for |
|---|---|---|
| `frame_window` with `title_plaque` | `window(title)`, `dress_window(p, title)`, `plaque(text)` | dialogs, the stronghold's panels, the hero window, skirmish, sound settings; a plaque names the building under the mouse in the town |
| `frame_panel` with `crest` | `panel()` (the theme's PanelContainer) | the map's side panel, the battlefield's columns |
| `frame_card` | `card()` | a card inside a window: a skill to learn, a building, a unit to recruit, a tooltip |
| `frame_well` | `well()`, `res_well()` | sunk fields: resources (see Resources below), text entry |
| `parchment` with `purity_seal` | `parchment()` | the turn handover |
| `frame_portrait`, `frame_unit` | `portrait_card()`, `overlay_frame()` | a hero's portrait (gilt), a unit's picture (iron) |
| `frame_map` | `overlay_frame("frame_map")` | the edge of the adventure map |
| `bar_top`, `bar_bottom` | `piece("bar_top")` | the top and bottom bars of the map, the stronghold town and both battle screens |
| `button_*` | the theme's Button and OptionButton | every button |
| `primary_*` | `make_primary(button)` | the one main step of a screen |
| `menu_*` | `menu_button(button)` | the title menu |
| `round_*` | `round_button(icon, tooltip, on_press)` | small actions in the top bar |
| `medallion` | `medallion(emblem)` | a side's emblem at the end of a bar and on the handover |
| `divider_line`, `divider_knot` | `rule()`, `heading(text)` | dividers, and section headings with a gilt line |
| `pip_on`, `pip_off` | `pips(today)` | the days of the week in the top bar |
| `check_*`, `knob`, `bar_track`, `bar_fill`, `scroll_*`, `arrow_*` | the theme | check boxes, sliders, scroll bars, option buttons |
| `gauge_track`, `gauge_fill`, `gauge_glass` | `bar(frac, colour, caption)` | a glass gauge with words on it: experience, march and power points |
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
Each faction wears its own metals, and each sub-faction its colours. The forge makes the frames, buttons, gauges, plaques, crest, medallion and bars again for each faction into `assets/ui/liveries/<faction>/` (`LIVERIES` in `forge.py`: which material stands in for iron, gold, bronze and velvet, the glow, gem, main button and trim), and for each sub-faction into `assets/ui/liveries/<faction>/<sub>/` (`SUBLIVERIES`; a piece that comes out the same as the faction's is not kept). Pieces with words on them stay dark in a white livery (`dark_mats`).

| In UIKit | Does |
|---|---|
| `set_side(faction, sub)` | puts on a side's livery (`""` for the shared gilt and iron); open screens redraw |
| `side()`, `sub_side()` | the livery being worn |
| `accent()` | the sub-faction's colour (`SUB_COLOUR`), for gauge fills such as experience |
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
- **Cinzel** (`display_font`, `display_spaced`): names and titles only, such as a hero, a faction, a window's title or VICTORY.
- **EB Garamond** (`body_font`): running text. Its own italic (`italic_font`, RichTextLabel's `[i]`) for lines in the setting's voice.
- **Spaced capitals** of EB Garamond semibold with lining figures (`caps`, `caps_font`): headings, labels and every number.
- Numbers never go in Cinzel (its 1 reads as I) nor in EB Garamond small caps (its 1 reads as a dotless i).

## Colour
| Name | Value | For |
|---|---|---|
| `GOLD` | `#d4a64a` | headings, names, the gilt |
| `GOLD_HI` | `#f2d184` | the text of a primary button, a hovered button |
| `PARCHMENT` | `#e8dcc0` | text |
| `DIM` | `#9a917f` | hints, secondary text |
| `DISABLED` | `#5d564a` | what cannot be used now |
| `GOOD` | `#8fc26a` | gains, a side doing well |
| `BAD` | `#d65a4a` | losses, the fallen |
| `INK` | `#050403` | behind pictures |

A faction's colour (`faction_text`) appears only where it names that side.

## Rules
- At most one red primary button per screen: the step the screen is for (End turn, Begin turn, Attack!, Continue).
- The frame serves the painting: thin frames round paintings, ornament on windows and bars.
- Screen code uses UIKit's pieces and makes no StyleBoxFlat of its own.
- After a change, take screenshots with the xvfb command in CLAUDE.md and look at them at 1600 × 900.
