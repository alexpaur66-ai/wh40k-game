# 0042: The map's clicks as in Heroes: a place's card, a double-click into the stronghold, the edge pan

Date: 2026-12-11

## Why
After the play-test of 11 December Saša asked for three things on the world map, all as Heroes does them:
- "na mapě klik pravým tlačítkem aby ukázal informace o konkrétním místě": a right-click shows what stands on that place;
- "když i když nemám kroky dvojitě kliknu na hrad na mapě, tak ať jsem v hradu (ale ať když kroky mám automaticky nejdu tam)": a double-click on your stronghold enters it, even with no moves left, and the hero does not march there;
- "když najedu myší do strany mapy ať se posouvá pohled": the mouse at the side of the map moves the view.

Before this a right-click only cleared the planned road, and a double-click on your stronghold was two clicks: the first planned the road, the second marched the hero home.

## Decision
- **A place's card (`scripts/ui/place_info.gd`, PlaceInfo).** A right-click on the map (a press and release without dragging, so the right drag still moves the map) shows a framed card beside the mouse, with a part for each thing on the hex: a hero (portrait, level and class, whose; for your own its moves, power points, relics and blessings), a stronghold (its painting, whose and which army, its walls, the garrison; "Double-click it to enter" on your own), a site, shrine, cache, relic find, lair or map place (its picture, what it does in the words of `data/world.json`, who holds it, which of your heroes already drew on it, a trade post's prices, a camp's troops for the chosen hero), the guards of a lair or a guarded site, and at the foot the land (its name and moves a hex) and the chosen hero's road there ("can be there today: 6 of 20 moves left"). Wherever a fight would start, it gives the threat to the chosen hero (`GameState.threat_at`, the same rating the attack preview and the map's fight marker use). Land never seen says only "Unexplored".
- **It tells no more than the map already did.** Its rules of sight are the hover line's: an enemy hero only while in sight; a player's garrison only while in sight; a neutral stronghold's garrison and a lair's guards once the place is explored. Only your own troops are counted exactly; any other army is "a pack of", "a horde of" as in the attack preview, with one word in the corner of each unit card. A muster camp is read from a copy, so looking does not muster its week.
- **Putting it away.** Any click, the wheel or any key puts the card away; Esc, Enter and Space only put it away, the other keys also do what they do on the map. Moving the mouse well away from the card (170 px from where it was clicked, and off the card) puts it away too. A right-click on another place while it is open shows that place. While it is open the map takes no orders (it counts as a window, `main.modal_count`).
- **The planned road stays** on a right-click, as in Heroes; Esc still clears it. A right-click still puts away a power being aimed, and then shows no card.
- **A double-click on your own stronghold** enters it, with moves left or none, and clears the road its first click planned; the hero stays where it is. Godot's own double-click flag (`InputEventMouseButton.double_click`, the system's double-click time on Windows) says which click is the second; `main._input` notes it before the map turns the press into a click. One case needs a wait: when the road into the stronghold is already planned, the first click of a double-click would march at once. So a click of the mouse on the end of a road into your own stronghold waits half a second (`DOUBLE_CLICK_WAIT`) for a second click before it marches. Marching anywhere else starts at once, as before; so does every click that the tests and tools make by calling `_on_hex_clicked`.
- **The edge pan.** With the mouse within 10 px of the window's edge (`EDGE_PAN_PX`) the map moves that way, at the same eased speed as the arrow keys; in a corner it moves both ways. It stops while a window is open, when the mouse leaves the window or the window is not in front, and there is none without a screen.
- The settings panel's key list says all three.

## Judgment calls (Saša was not asked)
- The card opens on a click of the right button, not while it is held as in the oldest Heroes: holding and dragging the right button already moves the map here.
- Only your own stronghold opens on a double-click. A double-click on an enemy's, an ally's or a neutral one stays two clicks (plan, then march or attack).
- There is no setting to switch the edge pan off. If it gets in the way in a window, a switch in the settings panel is the next step.

## Tests
`tests/ui_map_clicks.gd`, run by `tests/ui_smoke.gd` after its extras: what the card says for land never seen, your stronghold and its exact garrison, a lair's guards in words with the threat, an enemy hero out of sight (not shown) and in sight (shown, troops in words, with the threat), an enemy garrison out of sight; the card on the screen for a hero, the stronghold (from a right-click on the open card), a lair, unexplored and bare land; a click and Esc put it away and the road stays; a double-click with moves and without enters the stronghold and the hero does not march; a single click of the mouse on the end of the road still marches after the wait; no edge pan without a screen.
