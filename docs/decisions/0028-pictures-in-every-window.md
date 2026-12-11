# 0028: Pictures and icons in every window

Date: 2026-12-11

## Decision
The windows that were only words now carry pictures, all made from art already in the game. No new paintings were needed, no rules changed, and every picture falls back to the look before it.

**Badges** (`tools/art/badges.py`, run by `python3 tools/art/make_art.py badges`). One engraved-gold icon for each of the 43 powers, 48 relics, 10 skills, 6 Chaos boons and 6 campaign Legends, written to `assets/gen/icons/badges/<kind>_<id>.png` (128 px). A badge is a plate in a bevelled gold rim with an enamelled field and a raised gold glyph:
- powers: round, the field in the discipline's colour (`data/powers.json`), a glyph of its own (no two powers of one discipline share one);
- relics: an octagon, the field in the colour of the one faction that may carry it (grey-brown when several may), the glyph of its `icon`;
- skills: a shield, the field in the colour of its family; boons: a spiked ring in Chaos red; Legends: round, in bronze.
Glyphs are shape lists in the same little language as `relic_icons.py`; a pale field is deepened so gold stays readable. `UIKit.badge(kind, id)` finds one (a painted `assets/art/icons/<kind>_<id>` wins); `UIKit.power_tile` and `UIKit.relic_tile` show the badge when there is one (the old tinted glyph otherwise), so the hero screen, the map's hero panel, the relic vault, messages and the battlefield's power menu all have them; new `UIKit.skill_tile`, `boon_tile`, `legend_tile` and `badge_tile` put them on the hero screen (skills, gifts of the Dark Gods) and the campaign's side panel (Legends, with their names). Every tile lights gold under the mouse.

**Windows** (`scripts/ui/window_art.gd`, WindowArt): a painting under a slow pan and zoom, graded by a small shader (drained and darkened for a defeat, violet for the warp, dimmed behind text), with a vignette, fire light that breathes up from below, a soft shaft of light from above, and embers rising or ash falling. `main.dialog()` takes a `look` ("pan", "victory", "defeat", "warp") and a `side` control (a portrait beside the text).
- **Title:** the title painting pans and zooms; fire glows from below; a band of light runs over the gilt letters every few seconds (`WindowArt.sweep_material`); the crest and title rise out of the dark, the menu slides in entry by entry and the new-crusade window fades in.
- **Level-up ceremony** (`main._level_up_ceremony`): the hero's full painting steps forward under the shaft of light with embers rising, the faction's painting faint behind, the hero's skills as badges beneath; each skill on offer is a card with its badge. The chosen badge arcs over to its place and lands with a flash. A new title is shown over the hero's painting in fire light.
- **Victory and defeat:** the winner's faction painting, warm and panning with embers; a person beaten by the computer sees it drained of colour under falling ash. The same for the skirmish result and the end of a campaign chapter and of the campaign.
- **New week:** the handover shows the faction's stronghold painting, panning (other handovers pan over the army's painting). **Chaos Spawn:** the Spawn's painting in warp light. **Gift of the Dark Gods:** the boon's badge.
- **Setup screens:** each player's row in the new crusade, the skirmish and the campaign setup lies over a faint wash of the faction's painting; the sub-faction's words stand beside its signature unit's painting (the first unit its rules favour, else one picked to look the part in `WindowArt.SIGNATURE`; only a picture, no rule reads it). The skirmish shows the two armies' paintings facing each other behind the window, and each side's hero.
- **Campaign:** a story card shows the portrait of the one who tells it beside the text (the companion hero for the Sisters, the Marines and Chaos, a Boy for Nizzit the banner-waver, with the faction's emblem); the text keeps its width, so pages split as before. The chapter card and story cards pan slowly over their paintings.

## Painted pictures, when they arrive (added after the first merge)
Each window looks for its own painting first (names as in `ART_TODO.md`) and keeps the look above when there is none:
- `screens/victory_<faction>` for a win, `screens/defeat` for a person beaten by the computer (shown only dimmed, not drained, since it is painted as a defeat), else the faction painting (`main.victory_art`); the same in the skirmish and the campaign.
- `screens/level_up` behind the ceremony, `screens/hero` behind the hero screen, `screens/week` for a new week, `screens/spawn` for the Spawn, `screens/setup` behind the whole skirmish window (instead of the two halves), `screens/campaign_world` behind the campaign setup, `screens/ch-<n>-<chapter id>` for each chapter card (`WindowArt.chapter_art`).
- `screens/subfaction_<id>` on the sub-faction card and as the row's wash (`WindowArt.fill_wash`), with the sub-faction's emblem (`emblems/<id>`) on the card's corner.
- `icons/points_<faith|warp_charge|command|waaagh_energy|favour>` beside the points bar on the hero screen and the map's hero panel.
- `icons/<power|relic|skill|boon|legend>_<id>` in `assets/art` wins over the drawn badge (`UIKit.painted_icon`).

## Not done
- A hero hired or revived in the stronghold has no picture moment yet: that window is the town's (`town_window.gd`), left to the towns' own work (`screens/revive` is listed in `ART_TODO.md` for it).

## Why
Saša asked (2026-12-11) for a fresh morning build with as much graphics and animation as possible, "overshooting" expectations. The overnight plan (piece 4) found most windows were text: no icon per power, relic or skill, and no pictures for victory, level-up, a new week or the campaign's voices.

## Cost
Tweens, one tiny shader and a few dozen particles a window; nothing redraws the map or the town. The ceremony's flight and the title's entrance are skipped headless, so the tests run as before.

## Review tool
`tools/dev/window_shots.gd` takes stills of the title, the level-up ceremony (before, during and after the flight), the hero screen, a new week, each look with the picture the game picks, two campaign story cards with their tellers and the campaign and skirmish setups.
