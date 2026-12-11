extends RefCounted
## Part of the UI smoke test for decision 0044, the world map that breathes: that the stage
## stands everything back to front (the places, the strongholds, the heroes among them), that
## every place on known land is on it, that a held site has its workers, and that the land is
## heard where the camera looks: the sound of each kind of place, every sound file there, the
## nearest places playing, silence when the map is hidden, the one-off calls and the thunder
## after a flash. Run by tests/ui_smoke.gd after the map's clicks; `t` is that script, which
## has the helpers.

var t
var main: Node


func run(smoke) -> bool:
	t = smoke
	main = t.main
	var gs: GameState = main.gs
	t._check(gs != null and main.modal_count == 0, "a game is open for the map's breath")
	if gs == null:
		return false
	var mv: MapView = main.map_view
	var pi := gs.current_index()
	var explored: Dictionary = gs.player(pi)["explored"]

	# --- The stage ---
	mv.invalidate()
	var missing: Array = []
	for o in gs.data["objects"]:
		if explored.has(o["pos"]) and gs.object_at(o["pos"]) != null:
			if mv._depth.props_at(o["pos"]).filter(func(p): return p["kind"] == "place").is_empty():
				missing.append(o["type"])
	for town in gs.data["towns"]:
		if explored.has(town["pos"]) and mv._depth.props_at(town["pos"]).filter(func(p): return p["kind"] == "town").is_empty():
			missing.append("town")
	t._check(missing.is_empty(), "every place and stronghold on known land stands on the stage (missing: %s)" % [missing])
	var sorted := true
	for i in range(1, mv._depth.props.size()):
		if float(mv._depth.props[i]["y"]) < float(mv._depth.props[i - 1]["y"]):
			sorted = false
	t._check(sorted, "the stage's standing things are sorted by their feet")

	# A hero of ours beside a site we hold, the camera on it.
	var site: Dictionary = {}
	for o in gs.data["objects"]:
		if String(GameData.object_def(o["type"]).get("kind", "")) == "site":
			site = o
			break
	t._check(not site.is_empty(), "the map has a site")
	if site.is_empty():
		return false
	var h: Dictionary = {}
	for x in gs.heroes_of(pi):
		h = x
	t._check(not h.is_empty(), "the current player has a hero")
	if h.is_empty():
		return false
	var was_pos: Vector2i = h["pos"]
	var was_owner := int(site.get("owner", -1))
	var spot := _free_beside(gs, site["pos"])
	h["pos"] = spot
	site["owner"] = pi
	gs.update_explored(pi)
	mv.invalidate()
	main.camera.position = mv.cell_center(site["pos"])
	main.camera.reset_smoothing()
	mv._depth.record = true
	await t._frames(4)
	var labels: Array = mv._depth.drawn.map(func(d): return d[0])
	t._check(labels.has("hero:%d" % int(h["id"])), "the hero stands on the stage")
	t._check(labels.has("place:" + String(site["type"])), "the site stands on the stage")
	var back_to_front := true
	for i in range(1, mv._depth.drawn.size()):
		if float(mv._depth.drawn[i][1]) < float(mv._depth.drawn[i - 1][1]) - 0.01:
			back_to_front = false
	t._check(back_to_front, "the stage draws back to front, heroes among the places")
	var hero_at := labels.find("hero:%d" % int(h["id"]))
	var site_at := labels.find("place:" + String(site["type"]))
	var hero_y := float(mv._depth.drawn[hero_at][1]) if hero_at >= 0 else 0.0
	var site_y := float(mv._depth.drawn[site_at][1]) if site_at >= 0 else 0.0
	t._check((hero_at < site_at) == (hero_y < site_y), "a hero above a site stands behind it, below it in front")
	t._check(mv._folk.walkers() > 0, "a held site in sight has its workers")
	t._check(labels.has("folk"), "the workers stand on the stage")
	mv._depth.record = false

	# --- The sounds ---
	var sound := MapSoundscape.sound_of(site)
	t._check(sound != "" and MapSoundscape.LOUD.has(sound), "a site has a sound (%s)" % sound)
	var files: Array = MapSoundscape.LOUD.keys()
	for id in ["crow_1", "crow_2", "crow_3", "bell_1", "bell_2", "growl_1", "growl_2", "growl_3", "growl_4", "thunder_1", "thunder_2"]:
		files.append(id)
	var absent := files.filter(func(id): return not ResourceLoader.exists(MapSoundscape.DIR + id + ".ogg"))
	t._check(absent.is_empty(), "every map sound is made (missing: %s)" % [absent])
	for o in gs.data["objects"]:
		if String(GameData.object_def(o["type"]).get("kind", "")) == "lair":
			var fam := GameState.guard_family(o.get("guards", []))
			var want: String = MapSoundscape.FAMILY.get(fam, MapSoundscape.BY_TYPE.get(o["type"], "camp"))
			if o.get("guards", []).is_empty():
				want = ""
			t._check(MapSoundscape.sound_of(o) == want, "a lair of %s sounds like %s" % [o["type"], want])
	var cleared := {"type": "zombie_pit", "pos": Vector2i.ZERO, "guards": []}
	t._check(MapSoundscape.sound_of(cleared) == "", "a lair whose guards are gone is silent")
	t._check(mv._sounds.live(), "the map is heard while it shows")
	var looked: int = mv._sounds.looks
	await t._until(func(): return mv._sounds.looks >= looked + 2 and mv._sounds.playing().has(sound), 600)
	t._check(mv._sounds.heard.has(sound), "the site is heard with the camera on it")
	t._check(mv._sounds.playing().has(sound), "the site's sound plays")
	t._check(mv._sounds.playing().size() <= MapSoundscape.VOICES, "no more than %d sounds at once" % MapSoundscape.VOICES)
	if mv._sounds.heard.has(sound):
		var at: Vector2 = mv._sounds.heard[sound]["at"]
		t._check(mv._view.grow(MapView.HEX_SIZE * 4.0).has_point(at), "the site's sound comes from where the camera looks")
		var ids: Array = mv._sounds.heard.keys()
		t._check(ids.find(sound) < MapSoundscape.VOICES, "the site is among the loudest sounds heard")
	t._check(mv._sounds.call_at("crow_1", mv._view.get_center(), -6.0), "a crow calls")
	t._check(mv._sounds.calls_made.has("crow_1"), "the call is made")
	mv._ambience.flash = 1.0
	await t._frames(2)
	t._check(not mv._sounds._thunder.is_empty(), "thunder follows a flash")
	t._check(mv._sounds.call_at("bell_1", mv._view.get_center(), -6.0), "a bell tolls")
	mv.visible = false
	await t._until(func(): return mv._sounds.heard.is_empty() and mv._sounds.calls_playing() == 0, 600)
	t._check(not mv._sounds.live() and mv._sounds.heard.is_empty(), "the hidden map is not heard")
	t._check(mv._sounds.calls_playing() == 0, "a call still ringing stops when the map hides")
	t._check(mv._sounds._thunder.is_empty(), "thunder still to come is not heard over another screen")
	mv.visible = true
	await t._until(func(): return not mv._sounds.heard.is_empty(), 60)
	t._check(not mv._sounds.heard.is_empty(), "the map is heard again when it shows")

	h["pos"] = was_pos
	site["owner"] = was_owner
	gs.update_explored(pi)
	mv.invalidate()
	await t._frames(2)
	return true


## An open hex next to `c` (or two steps away) with nothing standing on it.
func _free_beside(gs: GameState, c: Vector2i) -> Vector2i:
	var near: Array = Hex.neighbors(c)
	for n in Hex.neighbors(c):
		near.append_array(Hex.neighbors(n))
	for n: Vector2i in near:
		if n != c and gs.in_bounds(n) and gs.move_cost(n) > 0 and gs.hero_at(n) == null and gs.object_at(n) == null and gs.town_at(n) == null:
			return n
	return c
