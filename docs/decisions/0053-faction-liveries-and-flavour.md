# 0053: Faction liveries, sub-faction colours and flavour lines

## Why
Saša, after playing the evening build of 2026-12-12: the interface looks cheap, everything is far too red, the factions should differ (the Adepta Sororitas should be black above all), and the game should have flavour texts wherever they fit. Asked how far the look should change by faction, Saša picked **B**: each faction its own metals, plus the colours of the Order, Chapter, clan or legion the player picked.

## What
**Liveries.** The forge (`tools/ui/forge.py`, `make_ui.py`) makes every frame, bar, button, gauge, plaque, crest and medallion again for each faction, into `assets/ui/liveries/<faction>/`, by remapping the shared materials (`LIVERIES`):

| Faction | Body | Second metal (trim) | Cloth | Glow, gem, main button |
|---|---|---|---|---|
| Adepta Sororitas | jet (black lacquer) | ivory (bone) under gold | black velvet | warm orange, ruby, red lacquer; fleur corners and crest |
| Space Marines | blue ceramite | silver under gold | navy velvet | blue, sapphire, blue lacquer; skull corners |
| Orks | gunmetal with rust patina | brass, hazard paint | rust-brown cloth | amber, emerald, green lacquer; bolted plate corners, scrap crest |
| Chaos Space Marines | black iron | dark brass | oxblood velvet | red, garnet, black lacquer; spiked studs, eight-pointed star |

Each faction's corners, crest and the motif pressed into its velvet (fleur, eagle, star; seams and rivets for Orks) are its own.

**Sub-faction colours** (`SUBLIVERIES`, into `assets/ui/liveries/<faction>/<sub>/`): the body, trim, gem, glow or paint of the 20 sub-factions. A piece that comes out the same as the faction's is not kept (the game looks there next), which keeps the liveries at about 17 MB. White armour (Sacred Rose, White Scars) keeps the bars, buttons, gauges and plaques dark (`dark_mats`), where words stand on them. `UIKit.SUB_COLOUR` fills the gauges with the sub-faction's colour.

Where the colours come from: the Orders' armour and cloaks (Martyred Lady black with dark red cloaks; Valorous Heart black with black cloaks lined white; Bloody Rose red armour; Argent Shroud silver armour; Sacred Rose white armour, black cloaks lined red; Ebon Chalice black with white cloaks lined red) from TV Tropes' Adepta Sororitas page and the Warhammer 40k Fandom wiki (Sacred Rose); Deathskulls blue from Lexicanum. The rest (Ultramarines blue, Blood Angels red, Space Wolves grey, White Scars white, Goff black and white checks, Evil Sunz red, Bad Moons yellow, Blood Axe camouflage, the gods' colours) is the setting's common knowledge.

**In the game.** `UIKit.set_side(faction, sub)` puts a side's livery on: the map screen and the handover when a person's turn begins (`main.refresh_hud`, `show_handover`; the computer's turn keeps the watching person's), the shared gilt and iron on the title and setup screens. `UIKit.ui_tex` looks in the sub-faction's folder, then the faction's, then the shared pieces; a `ForgedBox` keeps its `piece_id` and finds its picture when it draws, so open screens redraw in the new livery. Strongholds' name plates on the map are drawn in their holder's livery (`UIKit.livery_piece`).

**Richer pieces** (shared and liveried): glass gauges for experience, march and power points (`gauge_track`, `gauge_fill`, `gauge_glass`; `UIKit.bar`), a calmer card (`frame_card`), the side's sign before each heading, a soft pool of light from the top of windows and panels (`ForgedBox.sheen`), pointed stronghold plates (`map_plate`), threat tags (`map_tag`) and the lair mark (`mark_lair`). Unit places in an army show the battle figure on a glow in the faction's colour (`UIKit.unit_card`), which reads better at 64 px than a cropped painting.

**Flavour lines** (`data/flavour.json`, `scripts/ui/flavour.gd`): a line in the setting's voice for each of the 48 troops, 9 hero classes, 19 skills, 20 sub-factions, every building of every faction, the 24 map places, the 6 lands and the 4 monster families; a thought for the day per faction (12 each, "Wot da boss sez" for Orks, "The gods whisper" for Chaos) and battle cries. All of them are our own writing for this game (lore: invented), in established Warhammer 40,000 names. A line goes in italics under what a thing does, never instead of it: troop tooltips, the hero screen (class, sub-faction, skills), the place card, the handover (thought for the day), the battle question (a battle cry), the level-up offers, the codex, the new-game window's sub-faction tooltip and the stronghold's Build cards and close-ups. Italics use EB Garamond's own italic (`assets/fonts/EBGaramond-Italic-Variable.ttf`, same family and SIL Open Font License as the upright).

## Not in this
The paintings' palettes (also too red) belong to the art prompts (V12). Battles keep their look; the battlefield's columns use the theme, so they wear the livery of the person at the screen (during the computer's turn, the person watching).

## Checks
`tests/ui_liveries.gd` (run by `ui_smoke.gd`): every faction's pieces exist and differ from the shared ones, every sub-faction changes some, a piece made earlier redraws in the new livery, the side panel wears the current player's livery and sub-faction, and every troop, class, skill, sub-faction, building, place, land and family has its line. Stills: `tools/dev/livery_shots.gd`.
