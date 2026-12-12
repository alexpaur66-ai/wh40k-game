extends RefCounted
## Roaming bands through the screens (decision 0049): a band that falls upon a hero as the
## turn begins, a weak band that flees from the hero's army, the hover line, the band's figure
## on the map, and the codex's page. Run by tests/ui_smoke.gd on an idle map; it leaves the
## game as it found it.

var t
var main: Node


func run(smoke) -> bool:
	t = smoke
	main = t.main
	var gs: GameState = main.gs
	t._check(gs != null and main.modal_count == 0 and not main.busy, "the band checks start on an idle map")
	if gs == null:
		return false
	var pi := gs.current_index()
	var h: Dictionary = gs.heroes_of(pi)[0]
	var kept := {"army": h["army"].duplicate(true), "pos": h["pos"], "move": int(h["move_left"]), "roam": gs.data.get("monsters_roam", false),
		"bands": gs.data.get("bands", []).duplicate(true), "pp": h.get("pp", 0)}
	gs.data["monsters_roam"] = true
	gs.data["bands"] = []
	# Out on open ground, away from its stronghold, so that it can be fallen upon.
	var spot := _open_cell(gs, h["pos"], 3)
	t._check(spot != GameState.NOWHERE, "an open hex for the hero")
	if spot == GameState.NOWHERE:
		return false
	h["pos"] = spot
	gs.update_explored(pi)
	main.map_view.invalidate()
	await _ambush(gs, h)
	t._check(main.modal_count == 0, "the ambush leaves nothing open")
	await _flee(gs, h)
	_codex()
	# As it was.
	h["army"] = kept["army"]
	h["pos"] = kept["pos"]
	h["move_left"] = kept["move"]
	h["alive"] = true
	h["pp"] = kept["pp"]
	gs.data["bands"] = kept["bands"]
	gs.data["monsters_roam"] = kept["roam"]
	gs.update_explored(pi)
	main.map_view.invalidate()
	main.refresh_hud()
	await t._frames(3)
	t._check(main.modal_count == 0 and not main.busy, "the band checks leave nothing open")
	return true


## An open hex `d` or more from `from`, with open hexes around it.
func _open_cell(gs: GameState, from: Vector2i, d: int) -> Vector2i:
	for r in range(d, d + 6):
		for c: Vector2i in Hex.within(from, r):
			if Hex.distance(c, from) != r or gs.move_cost(c) <= 0 or gs._is_stop(c) or gs.object_at(c) != null:
				continue
			var free := 0
			for n: Vector2i in Hex.neighbors(c):
				if gs.move_cost(n) > 0 and not gs._is_stop(n) and gs.object_at(n) == null and gs.town_at(n) == null:
					free += 1
			if free >= 4:
				return c
	return GameState.NOWHERE


func _beside(gs: GameState, c: Vector2i) -> Vector2i:
	for n: Vector2i in Hex.neighbors(c):
		if gs.move_cost(n) > 0 and not gs._is_stop(n) and gs.object_at(n) == null and gs.town_at(n) == null:
			return n
	return GameState.NOWHERE


func _band(gs: GameState, at: Vector2i, guards: Array, family: String) -> Dictionary:
	var lair: Dictionary = gs.data["objects"].filter(func(o): return Bands.breeds(o))[0]
	var b := {"id": gs._new_id(), "type": "band", "family": family, "home": lair["id"], "home_pos": at, "pos": at,
		"guards": guards, "born": int(gs.data["day"]), "strike": -1}
	gs.data["bands"].append(b)
	main.map_view.invalidate()
	return b


## A Tyranid brood marched up in the night: the turn opens with the question, here answered
## with Retreat, which ends with the hero home and its army lost.
func _ambush(gs: GameState, h: Dictionary) -> void:
	h["army"] = [{"unit": h["army"][0]["unit"], "count": 1}] if not h["army"].is_empty() else []
	var at := _beside(gs, h["pos"])
	var band := _band(gs, at, [{"unit": "tyranid_warriors", "count": 30}], "tyranids")
	band["strike"] = int(h["id"])
	main._ambushes()
	await t._until(func(): return t._has_button("Quick battle"), 120)
	await t._shot_as("band_ambush")
	t._check(t._find_label(main, "falls upon") or t._has_button("Take command"), "the turn opens with the brood falling upon the hero")
	t._check(t._has_button("Take command") and t._has_button("Quick battle"), "take command, or a quick battle")
	var can_run := GameState.can_retreat(Bands.battle(gs, h, band, false), "attacker")
	if can_run:
		t._check(t._press("Retreat"), "or retreat")
		await t._frames(4)
		await t._until(func(): return t._has_button("Continue"), 120)
		for _i in 6:
			t._press("Continue")
			await t._frames(6)
			if main.modal_count == 0:
				break
		await t._until(func(): return main.modal_count == 0, 300)
		var home = gs.town_at(h["pos"])
		t._check(home != null and h["army"].is_empty() and Bands.by_id(gs, int(band["id"])) != null, "the hero escaped home without its army; the brood stays")
	else:
		t._check(t._press("Quick battle"), "quick battle")
		await t._until(func(): return t._has_button("Continue  [Space]") or main.modal_count == 0, 3000)
		t._press("Continue  [Space]")
		for _i in 6:
			await t._frames(4)
			if main.modal_count == 0:
				break
			t._press_first_dialog_option()
		await t._until(func(): return main.modal_count == 0 and not main.busy, 600)
	t._check(gs.next_ambush(gs.current_index()).is_empty(), "the ambush is over")
	gs.data["bands"] = []
	h["alive"] = true


## A plague band far weaker than the army: the hover line says it would flee, walking into it
## asks, and "Let them flee" sends it off while the hero keeps its march.
func _flee(gs: GameState, h: Dictionary) -> void:
	var town_side: Dictionary = gs.towns_of(gs.current_index())[0]
	h["pos"] = _open_cell(gs, town_side["pos"], 3)
	h["army"] = [{"unit": GameData.factions[gs.player(gs.current_index())["faction"]]["units"][1], "count": 40}]
	h["move_left"] = 12
	gs.update_explored(gs.current_index())
	var at := _beside(gs, h["pos"])
	var band := _band(gs, at, [{"unit": "plague_zombies", "count": 3}], "plague")
	band["home_pos"] = h["pos"]
	main._select_hero(int(h["id"]), true)
	main.map_view.invalidate()
	await t._frames(3)
	var said: String = main._describe(at)
	t._check(said.contains("roams within") and said.contains("Plague Zombies"), "the hover line names the band and where it roams: %s" % said)
	t._check(said.contains("would flee") or said.contains("would offer to join"), "and what it would do before this army: %s" % said)
	if main.map_view._life != null:
		var items: Array = main.map_view._life.guard_items(Rect2(main.map_view.cell_center(at) - Vector2(400, 400), Vector2(800, 800)))
		t._check(items.any(func(i): return i.get("band", false)), "the band stands on the map as its figure")
	await t._frames(20)
	await t._shot_as("band_on_map")
	t._check(main.map_cursor(at) == "attack", "the cursor over the band is the sword (%s)" % main.map_cursor(at))
	var pos: Vector2i = h["pos"]
	main._move_selected([at])
	await t._until(func(): return t._has_button("Let them flee") or t._has_button("Take them"), 120)
	await t._shot_as("band_offer")
	var joins: bool = t._has_button("Take them")
	t._check(t._press("Let them flee") or t._press("Send them away"), "the band's offer: let it go")
	await t._until(func(): return main.modal_count == 0 and not main.busy, 300)
	if main.modal_count > 0:
		t._press("Continue")
		await t._until(func(): return main.modal_count == 0 and not main.busy, 300)
	t._check(h["pos"] == pos and int(h["move_left"]) == 12, "the hero keeps its place and its march")
	var still = Bands.by_id(gs, int(band["id"]))
	t._check(still == null or Hex.distance(still["pos"], pos) >= 2, "the band has fled%s" % (" (it would have joined)" if joins else ""))
	gs.data["bands"] = []


func _codex() -> void:
	var page: Dictionary = CodexWindow.lore().get("rules", {}).get("bands", {})
	t._check(not page.is_empty(), "the codex has a page on roaming bands")
	for p in page.get("paras", []):
		var text := CodexWindow.rules_text(String(p))
		t._check(not text.contains("{"), "its numbers are filled in from the data: %s" % text.left(60))

