# 0017: The forged interface

Date: 2026-12-04

## Decision
- **One look for every screen: gilt and blackened iron around the paintings.** Frames, bars, buttons, wells, cards, dividers, the top-bar icons and the faction emblems are forged by a script, `tools/ui/make_ui.py` (with `forge.py` and `ornaments.py`), into `assets/ui/`. Nothing there is edited by hand: the forge is changed and run again. The script also writes `scripts/ui/ui_slices.gd`, so the export needs no extra data file.
- **Pieces are made at twice the layout size** and drawn at half size by `ForgedBox` (`scripts/ui/forged_box.gd`), a StyleBox whose corners stay as forged while the middle of each edge and the centre repeat a whole number of times. They stay sharp in a window bigger than 1600 × 900. A box smaller than its corners shrinks the whole piece rather than overlapping them.
- **`UIKit` is the one place the look lives**: the theme (buttons, option buttons and their lists, text fields, check boxes, sliders, scroll bars, tooltips), the fonts, the colours and one function per piece (`window` with its title plaque, `panel`, `card`, `well`, `parchment`, `medallion`, `rule`, `heading`, `res_well`, `portrait_card`, `make_primary`, `menu_button`, `round_button`, `icon_button`). Screens ask UIKit for these instead of making their own StyleBoxFlat. `docs/ui-design.md` says which piece goes where.
- **Rules of the look:**
  - Cinzel is for names and titles. Numbers never go in Cinzel (its 1 reads as I) nor in EB Garamond small caps (its 1 reads as a dotless i); labels and numbers use spaced capitals of EB Garamond with lining figures.
  - At most one red primary button per screen, for the step the screen is for.
  - A faction's colour only where it names that side.
  - The frame serves the painting: thin frames round paintings, ornament on windows and bars.
- **Screens in the new look:** the title and the new-game window; the turn handover, now a parchment with the faction's medallion and a purity seal; the map (a top bar with the medallion, resource wells, the days of the week and round buttons; a framed map; the side panel under a crest; a bottom bar with icon buttons and End turn as the one primary); the stronghold and hero windows; dialogs and level-up; skirmish; sound settings; the battlefield (a top bar with both sides' medallions, the order queue, orders with icons, a bottom bar); the quick battle (the same top bar and forged card frames).
- **The forge's icons and emblems come first** when the game asks for `icons` or `emblems`; painted art and the code-drawn set stay the fallbacks (`Art.tex`).
- The look was first drawn as a design system and as six screens at 1600 × 900 for Saša to look at, outside the repository.

## Why
- Saša asked, 2026-12-04, for a graphic template of the game's interface.
- The paintings are the strongest part of the game. The old flat panels with a thin gold line did not belong with them.
- A script makes every piece the same way at any size, so a change to the look is one change and a re-run instead of hand edits in many screens.

## Known gaps
- A few small views are still drawn as flat shapes in code: the battlefield's order forecast by the target, the map's name plates and threat badges.
- The campaign setup screen and the campaign part of the side panel keep their own title layout.
- The forged pieces have not been seen on a real Windows PC yet, only in screenshots at 1600 × 900.
