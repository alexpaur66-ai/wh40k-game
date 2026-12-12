class_name Campaign
## The campaign "Crusade of Embers": linked two-player chapters (data/campaign.json) and
## their story texts (data/campaign_script.json). See docs/campaign/README.md.
##
## A chapter is an ordinary GameState on its own map. Everything the campaign has to
## remember lives in gs.data["campaign"], so the normal save file carries it. GameState
## calls in here at four moments (a turn begins, a site is captured, a battle is
## finished, a hero is hired) and caps experience through data["level_cap"]. A game that
## is not part of a campaign has no "campaign" key and none of this does anything.
##
## A chapter can have one standing rule that darkens some of its days ("gloom": the
## Vigil of chapter 2, the storm of chapter 6), a warden bound to a site that attacks
## whoever takes it (the Chained One of chapter 4) and timed story events; see gloom(),
## warden() and _run_events(). A lair whose definition says "mends" is whole again after
## every failed assault (the stair of chapter 5), and a Legend can be a unit that joins
## the army (the Ancient); see battle_finished() and _grant_legend_unit().
##
## Players are counted in two ways. A "campaign player" (cp) is 0 or 1 for the whole
## campaign. A "seat" is the player index inside the current chapter's GameState. The
## player who moves first alternates from chapter to chapter, so seats swap; seat_of()
## and cp_of() translate.
##
## Story texts reach the players in two ways. Things that happen on the player's own
## turn (a site captured, a camp beaten) come back as ordinary "message" events. Things
## decided when a turn begins, and news for the other player, wait as cards in
## campaign["cards"][seat] until the UI takes them with take_cards() at the handover.
##
## One of the two campaign players can be the computer (is_computer()). It plays its
## chapters by the game's rules, through AIPlayer, and wins what it wins. Nothing is told
## to it: no card waits for it, its side has no chronicle and no ending, and a place's
## inscription stays for the person. The screen shows the person's side throughout
## (reader_seat()).

## Carried from chapter to chapter (outline: level, skills, Chaos boons; not armies or map bonuses),
## and the deeds and epithets a hero has earned (decision 0035).
const HERO_KEYS := ["level", "xp", "skills", "boons", "class_id", "name", "pending_levels", "offer", "deeds", "epithets"]
## What "carry" in data/campaign.json adds to them (see carried_keys): the powers a hero
## has learned, with the best hall it studied in and the powers it holds back.
const POWER_KEYS := ["powers", "powers_off", "studied"]

static var data: Dictionary = {}
static var texts: Dictionary = {}
## The campaign's own save, written by the UI whenever a turn begins. Tests point it elsewhere.
static var save_path := "user://campaign_save.tres"
static var _loaded := false
## Forecasts of the warden's fight, see warden_forecast().
static var _forecasts: Dictionary = {}
## Settles the warden's fight when it is set: a Callable(battle) that returns a battle
## result. Left empty, the quick-battle rules settle it. Tests decide a fight with it.
static var warden_resolver: Callable = Callable()


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	data = _read("res://data/campaign.json")
	texts = _read("res://data/campaign_script.json")


## Adds the campaign's own units and map objects to the game's tables. Called by GameData.
static func register(units: Dictionary, objects: Dictionary) -> void:
	ensure_loaded()
	for id in data.get("units", {}):
		units[id] = data["units"][id]
	for id in data.get("objects", {}):
		objects[id] = data["objects"][id]


# --- Starting and moving between chapters ------------------------------------------

## Starts a campaign and returns the GameState of its first chapter.
## players: two Dictionaries {"name", "faction", "subfaction" (optional), "hero_name" (optional),
## "ai" (optional: "" for a person, or a level of data/ai.json for the computer)}.
## The two factions must differ: the story is told by two different narrators. One of the
## two can be the computer; see setup_problem() and is_computer().
static func start(players: Array, seed: int = 0) -> GameState:
	return _start_chapter(_new_campaign(players), seed)


## A campaign's record before its first chapter: the two players and nothing done yet.
static func _new_campaign(players: Array) -> Dictionary:
	GameData.ensure_loaded()
	ensure_loaded()
	var c := {"version": 1, "chapter": 0, "players": [], "results": [], "counters": {}}
	for p in players:
		var f: Dictionary = data["factions"][p["faction"]]
		var given: String = String(p.get("hero_name", "")).strip_edges()
		var is_default: bool = given == "" or given == String(f["hero_name"])
		c["players"].append({
			"name": String(p.get("name", "Commander")),
			"faction": String(p["faction"]),
			"subfaction": String(p.get("subfaction", GameData.subfaction_ids(p["faction"])[0])),
			"hero_name": String(f["hero_name"]) if is_default else given,
			"hero_short": String(f["hero_short"]) if is_default else given,
			"ai": String(p.get("ai", "")),  # "" for a person, or the computer's level (data/ai.json)
			"hero": {},
			"legends": [],
			"deaths": 0,
			"wins": 0,
			"spawn": false,  # true once this player's Chaos Lord has become a Chaos Spawn
			"journal": [],
		})
	return c


## "" if a campaign can start with these two factions, otherwise the reason. `ai_a` and
## `ai_b` say who plays them: "" for a person, or a computer's level.
static func setup_problem(faction_a: String, faction_b: String, ai_a := "", ai_b := "") -> String:
	if faction_a == faction_b:
		return "The campaign needs two different factions: each one tells its own side of the story."
	if ai_a != "" and ai_b != "":
		return "One of the two players has to be a person: the story is told to somebody."
	return ""


static func active(gs: GameState) -> bool:
	return gs != null and gs.data.has("campaign")


static func chapter_count() -> int:
	ensure_loaded()
	return data["chapters"].size()


static func chapter_def(c: Dictionary) -> Dictionary:
	ensure_loaded()
	return data["chapters"][int(c["chapter"])]


static func chapter_texts(c: Dictionary) -> Dictionary:
	return texts.get("chapters", {}).get(String(chapter_def(c)["id"]), {})


static func chapter_heading(c: Dictionary) -> String:
	return heading_of(int(c["chapter"]))


## "Chapter One: Landfall" for the chapter with this index.
static func heading_of(index: int) -> String:
	ensure_loaded()
	var words := ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]
	return "Chapter %s: %s" % [words[index % words.size()], data["chapters"][index]["title"]]


static func seat_of(c: Dictionary, cp: int) -> int:
	return int(c["seats"][cp])


static func cp_of(c: Dictionary, seat: int) -> int:
	return 0 if int(c["seats"][0]) == seat else 1


## True if the computer plays this campaign player. A campaign begun before the computer
## could take a seat has no "ai" on record, and both its players are people.
static func is_computer(c: Dictionary, cp: int) -> bool:
	return String(c["players"][cp].get("ai", "")) != ""


## The seat whose side of the story the screen shows: the player whose turn it is, or,
## while the computer moves, the person who plays against it.
static func reader_seat(gs: GameState) -> int:
	var c: Dictionary = gs.data["campaign"]
	var seat := gs.current_index()
	if is_computer(c, cp_of(c, seat)) and not is_computer(c, cp_of(c, 1 - seat)):
		return 1 - seat
	return seat


static func _start_chapter(c: Dictionary, seed: int = 0) -> GameState:
	var ch := chapter_def(c)
	# The player who moves first alternates, so neither side keeps that edge all campaign.
	c["seats"] = [0, 1] if int(c["chapter"]) % 2 == 0 else [1, 0]
	var setups: Array = [null, null]
	for cp in 2:
		var p: Dictionary = c["players"][cp]
		setups[seat_of(c, cp)] = {
			"name": p["name"], "faction": p["faction"], "subfaction": p["subfaction"],
			"hero_class": data["factions"][p["faction"]]["hero_class"],
			"ai": String(p.get("ai", "")),
		}
	var gs := GameState.new_game(String(ch["map"]), setups, seed)
	# new_game has begun the first turn already, for a game that was not yet a campaign's
	# and for heroes as it made them. What that turn paid and showed is taken back here,
	# and the turn is begun again below for the chapter as it then stands.
	var first := gs.current_player()
	var paid := gs.daily_income(gs.current_index())
	for k in paid:
		first["res"][k] = int(first["res"].get(k, 0)) - int(paid[k])
	first["explored"] = {}
	c["hero_ids"] = [-1, -1]
	c["objective"] = {"done": false, "by": -1, "hold": [0, 0]}
	c["cards"] = [[], []]
	c["seen"] = {}
	c["owed"] = []
	c.erase("warden")
	if not warden(c).is_empty():
		c["warden"] = {"alive": true, "fights": 0, "fell": -1}
	gs.data["campaign"] = c
	gs.data["level_cap"] = int(ch.get("level_cap", 0))
	# A guard that mends is put back as the map has it after every failed assault.
	for o in gs.data["objects"]:
		if o.has("guards") and bool(GameData.object_def(o["type"]).get("mends", false)):
			o["guards_full"] = o["guards"].duplicate(true)
	for cp in 2:
		var seat := seat_of(c, cp)
		var hero: Dictionary = gs.heroes_of(seat)[0]
		c["hero_ids"][seat] = hero["id"]
		_restore_hero(c, cp, hero)
		_note_spawn(gs, false)  # before the opening is written: it has a twin for a Lord who is a Spawn
		var escort := escort_of(String(c["players"][cp]["faction"]), ch)
		if not escort.is_empty():
			hero["army"] = escort
		for legend_id in c["players"][cp]["legends"]:
			_grant_legend_unit(gs, cp, String(legend_id))
		_queue_story(c, seat, _opening_key(c, cp), chapter_heading(c))
		# Both sides know where the places of the story objective are: they are on every chart.
		for o in gs.data["objects"]:
			if objective_places(ch).has(o["type"]):
				gs._reveal(gs.player(seat)["explored"], o["pos"], 1)
	# The first turn begins here, with the campaign attached and the heroes as they were
	# carried over: the day's income counts a Legend that pays and what the hero itself
	# brings in, and whatever else a day's start does for a hero at home is done for this
	# hero and not for the new one that new_game made.
	gs.begin_turn()
	for h in gs.data["heroes"]:
		h["move_left"] = HeroStats.compute(h)["move"]
	return gs


## The campaign hero's escort at the start of a chapter. Every faction gets the same worth,
## as in an ordinary game (GameState.starting_army, decision 0045), but a chapter sets its
## own worth and shares: "escort": {"value": Requisition, "shares": [tier 1, tier 2, ...]}
## in the chapter or, failing that, for the whole campaign. The higher tiers get their shares to
## the nearest whole warrior and the first tier takes what is left, so the total is within
## one tier 1 warrior of the value. [] leaves the game's own escort.
static func escort_of(faction: String, ch: Dictionary) -> Array:
	var e: Dictionary = ch.get("escort", data.get("escort", {}))
	var out: Array = []
	if e.is_empty():
		return out
	var units: Array = GameData.factions[faction]["units"]
	var shares: Array = e.get("shares", [0.6, 0.4])
	var left := float(e["value"])
	for i in range(mini(shares.size(), units.size()) - 1, -1, -1):
		var cost := float(GameData.unit(units[i])["cost"].get("req", 0))
		if cost <= 0.0:
			continue
		var n := roundi((left if i == 0 else float(e["value"]) * float(shares[i])) / cost)
		left -= n * cost
		if n > 0:
			out.push_front({"unit": units[i], "count": n})
	return out


static func _opening_key(c: Dictionary, cp: int) -> String:
	var sc := chapter_texts(c)
	if c["results"].is_empty() or not sc.has("opening_won"):
		return "opening"
	return "opening_won" if int(c["results"][-1]["winner"]) == cp else "opening_lost"


## The keys of a hero that go from one chapter to the next. "carry" in data/campaign.json
## decides about powers and relics: "powers": true keeps what the hero has learned;
## "relics" is "worn" (what the hero wears comes along and the pack stays behind), "all"
## (the pack as well) or "none".
static func carried_keys() -> Array:
	var keys: Array = HERO_KEYS.duplicate()
	var carry: Dictionary = data.get("carry", {})
	if bool(carry.get("powers", false)):
		keys.append_array(POWER_KEYS)
	var relics := String(carry.get("relics", "none"))
	if relics == "worn" or relics == "all":
		keys.append("artifacts")
	if relics == "all":
		keys.append("pack")
	return keys


static func _restore_hero(c: Dictionary, cp: int, hero: Dictionary) -> void:
	var p: Dictionary = c["players"][cp]
	hero["name"] = "%s %s" % [GameData.hero_classes[hero["class_id"]]["name"], p["hero_name"]]
	var snap: Dictionary = p["hero"]
	for k in carried_keys():
		if snap.has(k):
			hero[k] = snap[k].duplicate(true) if snap[k] is Dictionary or snap[k] is Array else snap[k]
	# The game made this hero new, with its class's first power. A Lord who comes back as
	# a Spawn has no mind for powers, whatever "carry" says.
	if Powers.discipline_id(hero) == "":
		hero["powers"] = []
		hero["powers_off"] = []
	else:
		Powers.sync(hero)  # the sub-faction's own powers its rank now allows (decision 0047)
	# The pool the game gave the new hero was its class's at level 1: start full instead,
	# by the class and level it has now (a Spawn has none).
	hero["pp"] = Powers.max_points(hero)


## Records the end of the chapter: who won, who holds its Legend, and both campaign
## heroes as they now stand. Call once, when the chapter's GameState has a winner.
## Returns {"winner": cp, "legend": id or "", "legend_by": cp or -1, "by_default": bool, "last": bool}.
static func chapter_finished(gs: GameState, winner_seat: int) -> Dictionary:
	var c: Dictionary = gs.data["campaign"]
	var ch := chapter_def(c)
	var winner := cp_of(c, winner_seat)
	var ob: Dictionary = ch.get("objective", {})
	var legend_id: String = ob.get("legend", "")
	var legend_by := -1
	var by_default := false
	if c["objective"]["done"]:
		legend_by = cp_of(c, int(c["objective"]["by"]))
	elif legend_id != "":
		# Nobody completed the story objective: the Legend goes to the chapter's winner,
		# so every Legend always has a holder for the later chapters and the endings.
		_give_legend(c, winner, legend_id)
		legend_by = winner
		by_default = true
	c["players"][winner]["wins"] += 1
	c["results"].append({"chapter": ch["id"], "winner": winner, "legend_by": legend_by, "by_default": by_default, "days": int(gs.data["day"])})
	for cp in 2:
		var hero = gs.hero_by_id(int(c["hero_ids"][seat_of(c, cp)]))
		if hero != null:
			var snap := {}
			for k in carried_keys():
				if hero.has(k):
					snap[k] = hero[k].duplicate(true) if hero[k] is Dictionary or hero[k] is Array else hero[k]
			c["players"][cp]["hero"] = snap
	return {"winner": winner, "legend": legend_id, "legend_by": legend_by, "by_default": by_default, "last": is_last_chapter(c)}


## True once chapter_finished() has recorded the chapter this campaign is in.
static func chapter_recorded(c: Dictionary) -> bool:
	return c["results"].size() > int(c["chapter"])


static func is_last_chapter(c: Dictionary) -> bool:
	return int(c["chapter"]) >= int(data.get("chapters_total", chapter_count())) - 1


## True when the chapter after this one exists in the game's data.
static func has_next_chapter(c: Dictionary) -> bool:
	return int(c["chapter"]) + 1 < chapter_count()


## The GameState of the next chapter. Call after chapter_finished().
static func next_chapter(c: Dictionary, seed: int = 0) -> GameState:
	var nc: Dictionary = c.duplicate(true)
	nc["chapter"] = int(c["chapter"]) + 1
	return _start_chapter(nc, seed)


# --- Starting at a later chapter ----------------------------------------------------

## How many hauls of relics a ready-made hero is given to choose from (ready_hero): the
## one of middling worth is worn.
const READY_HAULS := 9

## Starts a campaign at the chapter with this index (0 is the first), with a ready-made
## hero for each side, and returns that chapter's GameState. `players` is as for start().
## `history` says how each earlier chapter went, one entry per chapter:
## {"winner": cp, "legend_by": cp, "by_default": bool} (see default_history()). Its
## Legend goes to `legend_by`; "by_default" says that nobody completed the story objective,
## and then the Legend goes to the winner, as it does in play. The story texts ask about
## all of it ("won_last", "holds", "did", "nobody_did", "min_wins" and so on), so a later
## chapter reads as it would after those chapters had been played.
static func start_at(players: Array, chapter: int, history: Array = [], seed: int = 0) -> GameState:
	if chapter <= 0:
		return start(players, seed)
	if history.size() != chapter:
		history = default_history(chapter)
	var c := _new_campaign(players)
	c["chapter"] = chapter
	c["started_at"] = chapter
	for k in chapter:
		var ch: Dictionary = data["chapters"][k]
		var h: Dictionary = history[k]
		var winner := int(h["winner"])
		var by_default := bool(h.get("by_default", false))
		var legend_by := winner if by_default else int(h.get("legend_by", winner))
		var legend_id := String(ch.get("objective", {}).get("legend", ""))
		if legend_id == "":
			legend_by = -1
		else:
			_give_legend(c, legend_by, legend_id)
		c["players"][winner]["wins"] += 1
		c["results"].append({"chapter": ch["id"], "winner": winner, "legend_by": legend_by, "by_default": by_default, "days": 0})
	var level := ready_level(chapter)
	for cp in 2:
		var p: Dictionary = c["players"][cp]
		p["hero"] = ready_hero(String(p["faction"]), level, chapter, hash([seed, cp, p["faction"]]))
	return _start_chapter(c, seed)


## How the earlier chapters go when the players say nothing: each is won by the side that
## moved first in it (the first campaign player in the first, the other in the second, and
## so on), and its winner completed the story objective and holds the Legend. The two
## sides take turns, so neither holds every Legend, and the side that moves second in the
## chosen chapter won the chapter before it.
static func default_history(chapter: int) -> Array:
	var out: Array = []
	for k in chapter:
		out.append({"winner": k % 2, "legend_by": k % 2, "by_default": false})
	return out


## The level of a ready-made hero for the chapter with this index: the level cap of the
## chapter before it, the most a hero can carry in (1 for the first chapter).
static func ready_level(chapter: int) -> int:
	ensure_loaded()
	if chapter <= 0:
		return 1
	return maxi(1, int(data["chapters"][chapter - 1].get("level_cap", 1)))


## A ready-made campaign hero of this faction, as carried into a chapter (the keys of
## carried_keys()): `level`, the typical skills of its class (Balance.typical_hero, the
## build the balance reports measure), every power those skills allow, a Chaos Lord's
## boons as the game rolls them (but never Spawndom), and the relics it would have found
## on its side of the `chapters` chapters before (dress_hero): of READY_HAULS possible
## hauls, the one of middling worth. The same for both sides, so neither starts ahead.
## Which places count is the campaign's "ready_made" "relics": "all" (the guards and the
## boss lairs), "guards" (the guards alone) or "none".
static func ready_hero(faction: String, level: int, chapters: int, seed: int) -> Dictionary:
	GameData.ensure_loaded()
	ensure_loaded()
	var class_id := String(data["factions"][faction]["hero_class"])
	var hero := Balance.typical_hero(class_id, level)
	hero["owner"] = -1   # nobody's yet: equipping a relic then reveals no map
	if GameData.hero_classes[class_id].get("chaos_boons", false):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var ids: Array = GameData.chaos_boons["boons"].keys()
		for _i in level - 1:
			hero["boons"].append(ids[rng.randi_range(0, ids.size() - 1)])
	var relics := String(data.get("ready_made", {}).get("relics", "all"))
	var chosen: Dictionary = hero
	if relics != "none":
		var scratch := GameState.new()
		var hauls: Array = []
		for kit in READY_HAULS:
			var h: Dictionary = hero.duplicate(true)
			dress_hero(scratch, h, chapters, hash([seed, kit]), relics != "guards")
			hauls.append(h)
		hauls.sort_custom(func(a, b): return relics_worth(a) < relics_worth(b))
		chosen = hauls[hauls.size() / 2]
	var snap := {}
	for k in carried_keys():
		if chosen.has(k) and k != "name":   # the chapter names the hero after its player's choice
			snap[k] = chosen[k]
	return snap


## The relic pools on one side of each campaign map, chapter by chapter: the guards that
## hold a relic and, with `bosses`, the boss lairs. Every place that holds a relic has a
## twin that holds the same (tools/campaign/make_maps.py), so a side's share is every
## second one of the map's.
static func relic_pools(bosses: bool = true) -> Array:
	ensure_loaded()
	var out: Array = []
	for ch in data["chapters"]:
		var held: Array = []
		for o in GameData.load_map(String(ch["map"]))["objects"]:
			if o.has("artifact") and (bosses or not bool(GameData.object_def(String(o["type"])).get("boss", false))):
				held.append(String(o["artifact"]))
		held.sort()
		var side: Array = []
		for i in range(0, held.size(), 2):
			side.append(held[i])
		out.append(side)
	return out


## Gives `hero` what it would have found at the places on its side that hold a relic in
## chapters 1 to `chapters` (a count: 0 gives nothing), drawn as the game draws a relic for its finder
## (GameState._pick_artifact) with this `kit` as the seed, and has it wear the most
## valuable relic that fits each slot. As between chapters, the pack is left behind at the
## end of each one.
## Without `bosses`, the boss lairs' relics are left out.
static func dress_hero(gs: GameState, hero: Dictionary, chapters: int, kit: int, bosses: bool = true) -> void:
	var faction: String = GameData.hero_classes[hero["class_id"]].get("faction", "")
	var pools := relic_pools(bosses)
	var weights: Dictionary = GameData.artifact_rules["pools"]
	for ci in mini(chapters, pools.size()):
		var side: Array = pools[ci]
		for i in side.size():
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([kit, ci, i])
			gs.give_artifact(hero, gs._pick_artifact(rng, weights[side[i]], faction, GameState.artifacts_of(hero), hero))
			wear_best(gs, hero)
		hero["pack"] = []   # the pack stays behind at the end of each chapter


## Puts on whatever in the pack is worth more than what is worn in a slot it fits.
static func wear_best(gs: GameState, hero: Dictionary) -> void:
	var swapped := true
	while swapped:
		swapped = false
		for id in hero["pack"].duplicate():
			if GameState.artifact_problem(hero, id) != "" or hero["artifacts"].values().has(id):
				continue
			var into := ""
			var least := GameState.artifact_price(id)
			for slot in GameState.artifact_slots(id):
				if not hero["artifacts"].has(slot):
					into = slot
					break
				var worn := GameState.artifact_price(String(hero["artifacts"][slot]))
				if worn < least:
					least = worn
					into = slot
			if into != "" and gs.equip_artifact(hero, id, into) == "":
				swapped = true
				break


## What the relics a hero wears are worth, in Requisition.
static func relics_worth(hero: Dictionary) -> int:
	var total := 0
	for id in hero.get("artifacts", {}).values():
		total += GameState.artifact_price(String(id))
	return total


## What a campaign begun at a later chapter took as told, for the chapter card: one line
## per earlier chapter, "The Ash Choirs: Blue won, and holds The Right Hymn." Empty for a
## campaign begun at the first chapter, and once its first chapter is over.
static func history_lines(c: Dictionary) -> Array:
	var out: Array = []
	var at := int(c.get("started_at", 0))
	if at == 0 or at != int(c["chapter"]):
		return out
	for k in at:
		var r: Dictionary = c["results"][k]
		var winner := String(c["players"][int(r["winner"])]["name"])
		var line := "%s: %s won" % [data["chapters"][k]["title"], winner]
		var legend_id := String(data["chapters"][k].get("objective", {}).get("legend", ""))
		var by := int(r["legend_by"])
		if legend_id != "" and by >= 0:
			var holder: Dictionary = c["players"][by]
			var legend := legend_name(legend_id, String(holder["faction"]))
			if bool(r.get("by_default", false)):
				line += ", and holds %s; nobody completed the story objective" % legend
			elif by == int(r["winner"]):
				line += ", and holds %s" % legend
			else:
				line += "; %s completed the story objective and holds %s" % [holder["name"], legend]
		out.append(line + ".")
	return out


# --- Hooks called by GameState ------------------------------------------------------

static func turn_beginning(gs: GameState) -> void:
	if not gs.data.has("campaign"):
		return
	var seat := gs.current_index()
	_note_spawn(gs, false)
	_pay_owed(gs, seat)
	_refresh_effects(gs)
	_warden_strikes(gs, seat)
	_check_hold(gs, seat)
	_gloom_deepens(gs, seat)
	_run_events(gs, seat)


## A hero has just captured a site. Returns events for the UI.
static func site_captured(gs: GameState, hero: Dictionary, obj: Dictionary) -> Array:
	if not gs.data.has("campaign"):
		return []
	var c: Dictionary = gs.data["campaign"]
	var events := _note_spawn(gs, true)
	_refresh_effects(gs)  # a chapter's rule may spare whoever holds the objective's sites
	var seat := gs.current_index()
	var cp := cp_of(c, seat)
	var def := GameData.object_def(obj["type"])
	var title := String(def.get("title", def["name"]))
	# What is written on the place itself: read once, by whoever comes first. The computer
	# reads nothing, so the line is still there for the person who comes after it.
	var line = chapter_texts(c).get("sites", {}).get(obj["type"])
	var key := "site:" + String(obj["type"])
	if line != null and not c["seen"].has(key) and not is_computer(c, cp):
		c["seen"][key] = true
		var card := {"title": title, "by": "", "text": resolve(c, cp, line), "footer": ""}
		_journal(c, cp, card)
		events.append(_event(card))
	# What this player's own narrator makes of it, the first time they take it.
	var first = chapter_texts(c).get("first_capture", {}).get(obj["type"], {}).get(c["players"][cp]["faction"])
	var first_key := "capture:%d:%s" % [seat, obj["type"]]
	if first != null and not c["seen"].has(first_key):
		c["seen"][first_key] = true
		events.append(_story_event(c, cp, title, first))
	# Taking the warden's site wakes it: say what follows, every time.
	if warden_alive(c) and String(warden(c)["site"]) == String(obj["type"]):
		var w := warden(c)
		events.append({"type": "message", "title": String(w["name"]),
			"text": "%s wakes. When your next turn begins it attacks %s at the %s. As the army stands, your officers call that fight: [b]%s[/b].\n\nIf no hero of yours stands at the %s then, it is nobody's again." % [
				w["name"], hero["name"], def["name"], warden_forecast(gs, hero)["word"], def["name"]]})
	return events


## What a player's narrator says the first time a place comes into their sight: texts
## "sighted" of the chapter, by the kind of place (each chapter's boss lair). Told once per
## player and kind, whichever of the twins is seen first. GameState calls this after a hero
## has moved (`now`: the text comes back as an event, marked "sighted" so that a march goes
## on after it) and when a turn begins (the text waits as a card). The computer reads nothing.
static func sighted(gs: GameState, seat: int, now := true) -> Array:
	if not gs.data.has("campaign"):
		return []
	var c: Dictionary = gs.data["campaign"]
	var told: Dictionary = chapter_texts(c).get("sighted", {})
	var cp := cp_of(c, seat)
	if told.is_empty() or is_computer(c, cp):
		return []
	var faction := String(c["players"][cp]["faction"])
	var explored: Dictionary = gs.player(seat)["explored"]
	var events: Array = []
	for o in gs.data["objects"]:
		var type := String(o["type"])
		var key := "sighted:%d:%s" % [seat, type]
		if not told.has(type) or c["seen"].has(key) or not explored.has(o["pos"]):
			continue
		var value = told[type].get(faction)
		if value == null:
			continue
		c["seen"][key] = true
		var def := GameData.object_def(type)
		var card := _story_card(c, cp, String(def.get("title", def["name"])), value)
		if now:
			var e := _event(card)
			e["sighted"] = true
			events.append(e)
		else:
			_queue(c, seat, card)
	return events


## A battle has just been applied to the map. Returns events for the UI.
static func battle_finished(gs: GameState, battle: Dictionary, result: Dictionary) -> Array:
	if not gs.data.has("campaign"):
		return []
	var c: Dictionary = gs.data["campaign"]
	# The battle's experience may just have turned a Chaos Lord into a Spawn.
	var events := _note_spawn(gs, true)
	# How often the campaign hero has fallen decides one of the endings.
	for side in ["attacker", "defender"]:
		var hero_id: int = battle.get(side + "_hero_id", -1)
		if hero_id >= 0 and not result[side]["hero_alive"]:
			var owner: int = c["hero_ids"].find(hero_id)
			if owner >= 0:
				c["players"][cp_of(c, owner)]["deaths"] += 1
	# The banner over a place of the story objective falls with the hero who is beaten on
	# it. The base game leaves a site with its owner until another hero walks in, which
	# the victor cannot do on the day of the battle; a place whose defender lies dead on
	# it would still count as held.
	if battle["context"] == "field" and result["winner"] == "attacker":
		var place = gs.object_at(battle["target_pos"])
		var loser: int = battle["defender"]["player"]
		if place != null and int(place["owner"]) == loser and chapter_def(c).get("objective", {}).get("sites", []).has(place["type"]):
			place["owner"] = -1
			_refresh_effects(gs)  # a chapter's rule may spare whoever holds the objective's sites
			var place_def := GameData.object_def(place["type"])
			var beaten := "%s was beaten at the %s" % [battle["defender"]["hero"]["name"], place_def["name"]]
			events.append({"type": "message", "title": String(place_def.get("title", place_def["name"])),
				"text": "%s, and the banner of %s has come down. The place is nobody's until a hero walks in." % [beaten, gs.player(loser)["name"]]})
			gs._news(loser, "%s. Your banner there has come down, and the place is nobody's until a hero walks in." % beaten)
	# A guard that mends is whole again after an assault that failed. The base game leaves
	# a lair with its losses, so that it can be worn down; this one must be taken in one fight.
	if battle["context"] == "lair" and result["winner"] != "attacker":
		var lair = gs.object_by_id(battle["object_id"])
		var mended: bool = lair != null and lair.has("guards_full")
		if mended:
			lair["guards"] = lair["guards_full"].duplicate(true)
		events.append_array(_repulsed(gs, battle, result, mended))
	if battle["context"] != "lair" or result["winner"] != "attacker":
		return events
	var seat: int = battle["attacker"]["player"]
	var cp := cp_of(c, seat)
	var faction: String = c["players"][cp]["faction"]
	var type: String = battle["lair_type"]
	var def := GameData.object_def(type)
	var hero = gs.hero_by_id(int(battle["attacker_hero_id"]))
	# Two kinds of place can tell one story: "story_as" names the kind whose texts this one uses.
	var story_type := String(def.get("story_as", type))

	var first = chapter_texts(c).get("first_clear", {}).get(story_type, {}).get(faction)
	var first_key := "clear:%d:%s" % [seat, story_type]
	if first != null and not c["seen"].has(first_key):
		c["seen"][first_key] = true
		events.append(_story_event(c, cp, String(def["name"]), first))

	var ob: Dictionary = chapter_def(c).get("objective", {})
	if ob.get("type", "") == "defeat" and String(ob.get("lair", "")) == type and not c["objective"]["done"]:
		# The story is told about the campaign hero: only that hero's fall is told ("fell").
		var leads: bool = int(battle["attacker_hero_id"]) == int(c["hero_ids"][seat])
		c["objective"]["fell"] = cp if leads and not result["attacker"]["hero_alive"] else -1
		events.append(_event(_complete_objective(gs, seat, hero)))

	# Survivors join last: in the story they follow what was decided on the field, and a
	# Legend that is a unit has first claim on a place in the army.
	if joins(def, faction) and hero != null and hero["alive"]:
		var joined: Array = []
		for st in battle["defender"]["stacks"]:
			var n := int(st["count"]) * int(def["join"]["pct"]) / 100
			if n > 0 and gs.add_stack(hero["army"], st["unit"], n):
				joined.append(_count_name(n, String(st["unit"])))
		if not joined.is_empty():
			var lines: Array = texts.get("joins", {}).get(story_type, {}).get(faction, [])
			var footer := "Joined %s: %s." % [hero["name"], ", ".join(joined)]
			if lines.is_empty():
				events.append({"type": "message", "title": def["name"], "text": footer})
			else:
				var count_key := "join:" + story_type
				var n_seen: int = c["counters"].get(count_key, 0)
				c["counters"][count_key] = n_seen + 1
				events.append(_story_event(c, cp, String(def["name"]), lines[n_seen % lines.size()], footer))
	return events


## An assault on a guarded place has failed. The first time a player's campaign hero falls
## in one, their narrator tells it (texts "repulsed", by the kind of place); a guard that
## mends is said to be whole again every time, on that card or in a line of its own.
static func _repulsed(gs: GameState, battle: Dictionary, result: Dictionary, mended: bool) -> Array:
	var c: Dictionary = gs.data["campaign"]
	var seat: int = battle["attacker"]["player"]
	var cp := cp_of(c, seat)
	var type: String = battle["lair_type"]
	var def := GameData.object_def(type)
	var footer := "The guard of the %s is whole again." % def["name"] if mended else ""
	var told = chapter_texts(c).get("repulsed", {}).get(type, {}).get(c["players"][cp]["faction"])
	var key := "repulsed:%d:%s" % [seat, type]
	var led: bool = int(battle["attacker_hero_id"]) == int(c["hero_ids"][seat])
	if told != null and led and not result["attacker"]["hero_alive"] and not c["seen"].has(key):
		c["seen"][key] = true
		return [_story_event(c, cp, String(def.get("title", def["name"])), told, footer)]
	if mended:
		return [{"type": "message", "title": String(def["name"]), "text": footer}]
	return []


## True if the survivors of a beaten camp of this kind join a hero of `faction`. The
## definition's "join" names one faction ("faction") or several ("factions").
static func joins(def: Dictionary, faction: String) -> bool:
	var j: Dictionary = def.get("join", {})
	return not j.is_empty() and (String(j.get("faction", "")) == faction or j.get("factions", []).has(faction))


## A hero has just been hired. The first hero of the companion's class is the companion
## the story speaks of (Hospitaller Amalthea, Librarian Ezekar, ...).
static func hero_hired(gs: GameState, hero: Dictionary) -> void:
	if not gs.data.has("campaign"):
		return
	var c: Dictionary = gs.data["campaign"]
	_refresh_effects(gs)  # today's chapter rules count for the newcomer too
	var f: Dictionary = data["factions"][c["players"][cp_of(c, int(hero["owner"]))]["faction"]]
	if String(hero["class_id"]) != String(f["companion_class"]):
		return
	var full := "%s %s" % [GameData.hero_classes[hero["class_id"]]["name"], f["companion"]]
	for h in gs.data["heroes"]:
		if h["name"] == full:
			return
	hero["name"] = full


## The story tells a Chaos Lord's deeds differently once the gods have made a Chaos Spawn
## of him (the "spawn" and "enemy_spawn" text conditions). There is no way back, so the
## note is kept for the rest of the campaign. The moment itself has a text of its own
## (texts["spawndom"]), told to that player once: returned as an event if it is their turn
## and `now` is set, otherwise left as a card for the start of their turn.
static func _note_spawn(gs: GameState, now: bool) -> Array:
	var c: Dictionary = gs.data["campaign"]
	var events: Array = []
	for seat in 2:
		var hero = gs.hero_by_id(int(c["hero_ids"][seat]))
		var cp := cp_of(c, seat)
		if hero == null or String(hero["class_id"]) != "chaos_spawn" or bool(c["players"][cp].get("spawn", false)):
			continue
		c["players"][cp]["spawn"] = true
		var block: Dictionary = texts.get("spawndom", {})
		if not block.has("text"):
			continue
		var card := _story_card(c, cp, String(block.get("title", "Spawndom")), block["text"])
		if now and seat == gs.current_index():
			events.append(_event(card))
		else:
			_queue(c, seat, card)
	return events


# --- Story objectives and Legends ---------------------------------------------------

## Sites of a "hold" objective are counted when the holder's own turn begins, so the
## other player always has one turn to take a site back.
static func _check_hold(gs: GameState, seat: int) -> void:
	var c: Dictionary = gs.data["campaign"]
	var ob: Dictionary = chapter_def(c).get("objective", {})
	var st: Dictionary = c["objective"]
	if ob.get("type", "") != "hold" or st["done"]:
		return
	var held := sites_held(gs, seat)
	if held[1] > 0 and held[0] == held[1] and int(gs.data["day"]) >= int(ob.get("from_day", 1)):
		st["hold"][seat] += 1
	else:
		st["hold"][seat] = 0
	if int(st["hold"][seat]) >= int(ob.get("turns", 1)):
		_queue(c, seat, _complete_objective(gs, seat))


## Object types the chapter's story objective is about: its sites, or the lair to defeat.
static func objective_places(ch: Dictionary) -> Array:
	var ob: Dictionary = ch.get("objective", {})
	var out: Array = ob.get("sites", []).duplicate()
	if ob.has("lair"):
		out.append(ob["lair"])
	return out


## [sites of the objective this seat owns, sites there are].
static func sites_held(gs: GameState, seat: int) -> Array:
	var ob: Dictionary = chapter_def(gs.data["campaign"]).get("objective", {})
	var mine := 0
	var total := 0
	for o in gs.data["objects"]:
		if ob.get("sites", []).has(o["type"]):
			total += 1
			if int(o["owner"]) == seat:
				mine += 1
	return [mine, total]


## Marks the objective done for `seat`, hands over the Legend and queues the other
## player's card. Returns the winner's card. `hero` is the hero who completed it, if one
## did: a Legend that is a unit joins that hero.
static func _complete_objective(gs: GameState, seat: int, hero = null) -> Dictionary:
	var c: Dictionary = gs.data["campaign"]
	var ob: Dictionary = chapter_def(c)["objective"]
	c["objective"]["done"] = true
	c["objective"]["by"] = seat
	var cp := cp_of(c, seat)
	var footer := ""
	var legend_id: String = ob.get("legend", "")
	if legend_id != "":
		_give_legend(c, cp, legend_id)
		footer = "Legend gained: %s. %s" % [legend_name(legend_id, c["players"][cp]["faction"]), legend_text(legend_id, c["players"][cp]["faction"])]
		var where := _grant_legend_unit(gs, cp, legend_id, hero)
		if where != "":
			footer += " " + where
	_refresh_effects(gs)  # the new Legend, and a chapter rule that spares the winner
	# A special rule that ends with the objective: both cards say so.
	var lifted := "%s has lifted." % String(gloom(c).get("name", "The dark")) if gloom_lifted(c) else ""
	var sc := chapter_texts(c)
	var other := 1 - cp
	if sc.get("objective_lost", {}).has(c["players"][other]["faction"]):
		_queue(c, seat_of(c, other), _story_card(c, other, String(ob["title"]), sc["objective_lost"][c["players"][other]["faction"]],
			("%s has completed the story objective. %s" % [c["players"][cp]["name"], lifted]).strip_edges()))
	var won = sc.get("objective_won", {}).get(c["players"][cp]["faction"], "")
	return _story_card(c, cp, String(ob["title"]), won, ("%s %s" % [footer, lifted]).strip_edges())


## What the objective asks and how far `seat` has got, for the HUD:
## {"title", "text", "progress", "done", "by": seat or -1, "places": [{"name", "owner": seat or -1, "pos"}]}.
## "places" lists the sites to hold or the camp to defeat. Empty if the chapter has no objective.
static func objective_status(gs: GameState, seat: int) -> Dictionary:
	var c: Dictionary = gs.data["campaign"]
	var ob: Dictionary = chapter_def(c).get("objective", {})
	if ob.is_empty():
		return {}
	var st: Dictionary = c["objective"]
	var progress := ""
	var places: Array = []
	for type in objective_places(chapter_def(c)):
		for o in gs.data["objects"]:
			if o["type"] == type:
				places.append({"name": String(GameData.object_def(type)["name"]), "owner": int(o["owner"]), "pos": o["pos"]})
	if st["done"]:
		progress = "Completed by %s." % gs.player(int(st["by"]))["name"]
	elif ob["type"] == "defeat":
		progress = "Not yet beaten."
	elif ob["type"] == "hold":
		var held := sites_held(gs, seat)
		progress = "You hold %d of %d." % [held[0], held[1]] if held[1] > 1 else ("You hold it." if held[0] == 1 else "You do not hold it.")
		if int(gs.data["day"]) < int(ob.get("from_day", 1)):
			progress += " The count begins on day %d." % int(ob["from_day"])
		elif int(ob.get("turns", 1)) > 1:
			progress += " Turns held: %d of %d." % [st["hold"][seat], ob["turns"]]
		var theirs := hold_turns_left(gs, 1 - seat)
		if theirs > 0 and warden_alive(c):
			progress += " %s holds it." % gs.player(1 - seat)["name"]  # warden_notice() says what follows
		elif theirs > 0:
			progress += " %s holds %s and completes the objective %s." % [gs.player(1 - seat)["name"], "it" if held[1] == 1 else "them all", _in_turns(theirs)]
	return {"title": ob["title"], "text": ob["text"], "progress": progress, "done": st["done"], "by": int(st["by"]), "places": places}


static func _give_legend(c: Dictionary, cp: int, legend_id: String) -> void:
	if not c["players"][cp]["legends"].has(legend_id):
		c["players"][cp]["legends"].append(legend_id)


static func legend_name(legend_id: String, faction: String) -> String:
	var l: Dictionary = data["legends"][legend_id]
	return l.get("names", {}).get(faction, l["name"])


static func legend_text(legend_id: String, faction: String) -> String:
	var l: Dictionary = data["legends"][legend_id]
	return l.get("texts", {}).get(faction, l["text"])


## Effects of a Legend on the campaign hero who carries it (same keys as skills).
static func legend_effects(legend_id: String, faction: String) -> Dictionary:
	var l: Dictionary = data["legends"][legend_id]
	return l.get("faction_effects", {}).get(faction, l.get("effects", {}))


## The unit that a Legend is for `faction` ("unit" in its definition: one id for every
## faction under "default", or one of its own for some), or "" if the Legend is no unit.
static func legend_unit(legend_id: String, faction: String) -> String:
	var units: Dictionary = data["legends"][legend_id].get("unit", {})
	return String(units.get(faction, units.get("default", "")))


## Some Legends are a unit (the Ancient of chapter 5). It joins when the Legend is won and
## again at the start of every later chapter: a fallen war machine is rebuilt between
## chapters. It goes to `hero` (the hero who won it) or else to the campaign hero; if
## neither is alive with room for another kind of troops, to the garrison of a stronghold.
## If there is no room anywhere it is owed, and every later turn of that player tries again.
## Returns one sentence that says where it went, or "" if the Legend is no unit.
static func _grant_legend_unit(gs: GameState, cp: int, legend_id: String, hero = null) -> String:
	var c: Dictionary = gs.data["campaign"]
	var unit_id := legend_unit(legend_id, String(c["players"][cp]["faction"]))
	if unit_id == "":
		return ""
	var where := _place_legend_unit(gs, cp, legend_id, hero)
	if where == "":
		if not c.has("owed"):
			c["owed"] = []
		c["owed"].append([cp, legend_id])
		where = "Neither an army nor a garrison of yours has room for another kind of troops. %s joins as soon as there is a place." % GameData.unit(unit_id)["name"]
	return where


## Puts a Legend's unit with the first of these that has room: `hero`, the campaign hero,
## a stronghold's garrison. Returns what it did in one sentence, or "" if nothing had room.
static func _place_legend_unit(gs: GameState, cp: int, legend_id: String, hero = null) -> String:
	var c: Dictionary = gs.data["campaign"]
	var seat := seat_of(c, cp)
	var unit_id := legend_unit(legend_id, String(c["players"][cp]["faction"]))
	var count := int(data["legends"][legend_id].get("unit_count", 1))
	var unit_name := String(GameData.unit(unit_id)["name"])
	var leaders: Array = []
	for h in [hero, gs.hero_by_id(int(c["hero_ids"][seat]))]:
		if h != null and h["alive"] and int(h["owner"]) == seat and not leaders.has(h):
			leaders.append(h)
	for h in leaders:
		if gs.add_stack(h["army"], unit_id, count):
			return "%s has joined the army of %s." % [unit_name, h["name"]]
	for town in gs.towns_of(seat):
		if gs.add_stack(town["garrison"], unit_id, count):
			var why := "there is no hero to lead it" if leaders.is_empty() else "the army has no room for another kind of troops"
			return "%s waits in the garrison of the %s: %s." % [unit_name, town["name"], why]
	return ""


## Hands over the Legend units that found no place when they were won.
static func _pay_owed(gs: GameState, seat: int) -> void:
	var c: Dictionary = gs.data["campaign"]
	var cp := cp_of(c, seat)
	var still: Array = []
	for entry in c.get("owed", []):
		var where := _place_legend_unit(gs, cp, String(entry[1])) if int(entry[0]) == cp else ""
		if where == "":
			still.append(entry)
		else:
			gs._news(seat, where)
	c["owed"] = still


## Writes each hero's "campaign_fx": the Legends of a campaign hero plus whatever the
## chapter's special rules do today. HeroStats adds it to the hero's other effects.
static func _refresh_effects(gs: GameState) -> void:
	var c: Dictionary = gs.data["campaign"]
	for h in gs.data["heroes"]:
		var fx := {}
		var seat: int = h["owner"]
		if seat < 0 or seat > 1:
			continue
		var p: Dictionary = c["players"][cp_of(c, seat)]
		if int(h["id"]) == int(c["hero_ids"][seat]):
			for legend_id in p["legends"]:
				_add(fx, legend_effects(legend_id, p["faction"]))
		_add(fx, chapter_modifiers(gs, seat))
		h["campaign_fx"] = fx


## What the chapter's special rules do to every hero of `seat` today (same keys as skills).
static func chapter_modifiers(gs: GameState, seat: int) -> Dictionary:
	if gloom_today(gs) and not gloom_spares(gs, seat):
		return gloom_effects(gs)
	return {}


## The chapter's rule that darkens some of its days, or {} if it has none:
## {"name", "every": N (days N, 2N, ... are dark; left out, every day is), "effects"
## (same keys as skills, for every hero), "deepens": [days] (from each of these days on
## the effects count once more: twice from the first, three times from the second),
## "until": "objective" (it lifts for everybody when the story objective is completed),
## "spares": "winner" (whoever completed the story objective) or "holder" (whoever owns
## all its sites right now), "text"}.
static func gloom(c: Dictionary) -> Dictionary:
	return chapter_def(c).get("rules", {}).get("gloom", {})


## True if the chapter's gloom lies over `day` (today if left out).
static func gloom_today(gs: GameState, day := -1) -> bool:
	var c: Dictionary = gs.data["campaign"]
	var g := gloom(c)
	if g.is_empty() or gloom_lifted(c):
		return false
	var d: int = int(gs.data["day"]) if day < 0 else day
	return d % maxi(int(g.get("every", 1)), 1) == 0


## True if the chapter has a gloom that ends with the story objective, and it has ended.
static func gloom_lifted(c: Dictionary) -> bool:
	return String(gloom(c).get("until", "")) == "objective" and bool(c["objective"]["done"])


## How deep the gloom is on `day` (today if left out): 1, and one more for each day of
## its "deepens" that has come.
static func gloom_depth(gs: GameState, day := -1) -> int:
	var d: int = int(gs.data["day"]) if day < 0 else day
	var depth := 1
	for from in gloom(gs.data["campaign"]).get("deepens", []):
		if d >= int(from):
			depth += 1
	return depth


## What the gloom does on `day` (today if left out): its "effects", times its depth.
static func gloom_effects(gs: GameState, day := -1) -> Dictionary:
	var base: Dictionary = gloom(gs.data["campaign"]).get("effects", {})
	var depth := gloom_depth(gs, day)
	var out := {}
	for key in base:
		out[key] = int(base[key]) * depth
	return out


## True if the gloom does not touch this seat's heroes.
static func gloom_spares(gs: GameState, seat: int) -> bool:
	var c: Dictionary = gs.data["campaign"]
	match String(gloom(c).get("spares", "")):
		"winner":
			return c["objective"]["done"] and int(c["objective"]["by"]) == seat
		"holder":
			var held := sites_held(gs, seat)
			return held[1] > 0 and held[0] == held[1]
	return false


## One line for the HUD about the chapter's gloom, or {} if it has none:
## {"text", "dark": true while it lies over this seat's heroes today, "shade": how dark,
## from 0 to 1 (a gloom that deepens is at 1 only at its deepest)}.
static func gloom_notice(gs: GameState, seat: int) -> Dictionary:
	var c: Dictionary = gs.data["campaign"]
	var g := gloom(c)
	if g.is_empty():
		return {}
	var gname := String(g.get("name", "The dark"))
	if gloom_lifted(c):
		return {"text": "%s has lifted." % gname, "dark": false, "shade": 0.0}
	var day := int(gs.data["day"])
	# A gloom that deepens says when: the spared player is told as well, because the
	# place that spares them can be lost.
	var deeper := ""
	for from in g.get("deepens", []):
		if int(from) > day:
			deeper = " It deepens %s." % _in_days(int(from) - day)
			break
	if gloom_spares(gs, seat):
		var why := ""
		if String(g.get("spares", "")) == "holder":
			var names: Array = []
			for type in chapter_def(c).get("objective", {}).get("sites", []):
				names.append("the " + String(GameData.object_def(type)["name"]))
			why = " while you hold %s" % " and ".join(names)
		return {"text": "%s does not hinder you%s.%s" % [gname, why, deeper], "dark": false, "shade": 0.0}
	if gloom_today(gs):
		var shade := float(gloom_depth(gs)) / float(g.get("deepens", []).size() + 1)
		if int(g.get("every", 1)) <= 1:  # it lies over every day
			return {"text": "%s: %s.%s" % [gname, effects_text(gloom_effects(gs)), deeper], "dark": true, "shade": shade}
		return {"text": "%s is today: %s." % [gname, effects_text(gloom_effects(gs))], "dark": true, "shade": shade}
	var wait := 1
	while not gloom_today(gs, day + wait):
		wait += 1
	return {"text": "%s comes %s." % [gname, _in_days(wait)], "dark": false, "shade": 0.0}


static func _in_days(n: int) -> String:
	return "tomorrow" if n <= 1 else "in %d days" % n


## Tells a player, once for each step, that the chapter's gloom has deepened.
static func _gloom_deepens(gs: GameState, seat: int) -> void:
	var c: Dictionary = gs.data["campaign"]
	var depth := gloom_depth(gs)
	if depth <= 1 or not gloom_today(gs):
		return
	var key := "gloom_depth:%d:%d" % [seat, depth]
	if c["seen"].has(key):
		return
	c["seen"][key] = true
	var gname := String(gloom(c).get("name", "The dark"))
	if gloom_spares(gs, seat):
		gs._news(seat, "%s has deepened. It does not hinder you. Everybody else: %s." % [gname, effects_text(gloom_effects(gs))])
	else:
		gs._news(seat, "%s has deepened: %s." % [gname, effects_text(gloom_effects(gs))])


## "heroes move 6 less and see 2 less" for a rule's effects.
static func effects_text(effects: Dictionary) -> String:
	var parts: Array = []
	if int(effects.get("move", 0)) != 0:
		parts.append("move %d %s" % [absi(int(effects["move"])), "less" if int(effects["move"]) < 0 else "more"])
	if int(effects.get("sight", 0)) != 0:
		parts.append("see %d %s" % [absi(int(effects["sight"])), "less" if int(effects["sight"]) < 0 else "more"])
	return "heroes " + " and ".join(parts) if not parts.is_empty() else "no effect"


## Story events of the chapter (its "events" in data/campaign.json), each shown once to
## each player as a card when their turn begins:
## {"id", "on": "gloom" (the first darkened day), "day" (from day "day" on) or
## "enemy_holds" (the other player owns every site of a "hold" objective that is still open
## and is being counted; the card then also says how many turns are left to take one back,
## or that the chapter's warden is about to attack them), "footer" (a line of rules under
## the text, for the other kinds)}.
## Their texts are chapter_texts()["events"][id] = {"title", "texts": {faction: text}}.
static func _run_events(gs: GameState, seat: int) -> void:
	var c: Dictionary = gs.data["campaign"]
	for ev in chapter_def(c).get("events", []):
		var key := "event:%s:%d" % [ev["id"], seat]
		if c["seen"].has(key):
			continue
		var due := false
		var footer := String(ev.get("footer", ""))
		match String(ev.get("on", "")):
			"gloom":
				due = gloom_today(gs)
			"day":
				due = int(gs.data["day"]) >= int(ev.get("day", 1))
			"enemy_holds":
				var left := hold_turns_left(gs, 1 - seat)
				due = left > 0
				if warden_alive(c):
					footer = "%s attacks %s when their next turn begins. If they beat it, they complete the story objective, unless you take the place from them first." % [warden(c)["name"], gs.player(1 - seat)["name"]]
				else:
					footer = "%s completes the story objective %s, unless you take it back." % [gs.player(1 - seat)["name"], _in_turns(left)]
		if not due:
			continue
		c["seen"][key] = true
		var block: Dictionary = chapter_texts(c).get("events", {}).get(String(ev["id"]), {})
		var cp := cp_of(c, seat)
		var value = block.get("texts", {}).get(c["players"][cp]["faction"])
		if value != null:
			_queue(c, seat, _story_card(c, cp, String(block.get("title", ev["id"])), value, footer))


## How many more of its own turns `seat` has to begin as the owner of every site of the
## chapter's "hold" objective to complete it; 0 if it does not own them all, the objective
## is of another kind or already done, or its count has not begun (the objective's
## "from_day"). The other player has that many turns, the one being played included, to
## take a site back.
static func hold_turns_left(gs: GameState, seat: int) -> int:
	var c: Dictionary = gs.data["campaign"]
	var ob: Dictionary = chapter_def(c).get("objective", {})
	if ob.get("type", "") != "hold" or c["objective"]["done"]:
		return 0
	var held := sites_held(gs, seat)
	if held[1] == 0 or held[0] < held[1]:
		return 0
	if int(gs.data["day"]) < int(ob.get("from_day", 1)):
		return 0  # nothing is counted yet
	return maxi(int(ob.get("turns", 1)) - int(c["objective"]["hold"][seat]), 1)


static func _in_turns(n: int) -> String:
	return "when their next turn begins" if n <= 1 else "in %d turns" % n


## What the Legends of the campaign player in `seat` pay every day ("daily" in a Legend's
## definition: the Forge Writ), as {"req", "prom", "relics"}; all 0 in a game that is no
## campaign. GameState.daily_income() starts from it, so it is paid with the day's income,
## from the morning the Legend is won, and the top bar counts it.
static func daily_gifts(gs: GameState, seat: int) -> Dictionary:
	var out := {"req": 0, "prom": 0, "relics": 0}
	if not gs.data.has("campaign"):
		return out
	var c: Dictionary = gs.data["campaign"]
	for legend_id in c["players"][cp_of(c, seat)]["legends"]:
		var daily: Dictionary = data["legends"][legend_id].get("daily", {})
		for k in daily:
			out[k] = int(out.get(k, 0)) + int(daily[k])
	return out


## Legends held by the campaign player in this seat, as [{"id", "name", "text"}].
static func legends_of(gs: GameState, seat: int) -> Array:
	var c: Dictionary = gs.data["campaign"]
	var p: Dictionary = c["players"][cp_of(c, seat)]
	var out: Array = []
	for legend_id in p["legends"]:
		out.append({"id": legend_id, "name": legend_name(legend_id, p["faction"]), "text": legend_text(legend_id, p["faction"])})
	return out


# --- The warden ---------------------------------------------------------------------

## The chapter's warden, or {} if it has none: a guardian bound to one site, which wakes
## when the site is taken and attacks its owner when their turn begins (the Chained One of
## chapter 4): {"name", "site": object type, "guards": [[unit, count], ...], "text"}.
## The fight is settled by the quick-battle rules at that moment, with the warden as the
## attacker and the hero who stands on the site as the defender. A hero who wins has
## destroyed the warden for good. A beaten hero, or a site with no hero on it, loses the
## site, and the warden waits for the next comer as strong as before.
## Its state is c["warden"] = {"alive", "fights": how often it has fought, "fell": the
## campaign player whose campaign hero fell in its last fight, or -1}. Texts can ask about
## it with the conditions "warden" (true while it is not destroyed) and "fell" (true if
## the reader's own campaign hero fell in that last fight; in a chapter without a warden,
## in the fight that completed a "defeat" objective).
static func warden(c: Dictionary) -> Dictionary:
	return chapter_def(c).get("rules", {}).get("warden", {})


## True while the chapter has a warden that nobody has destroyed.
static func warden_alive(c: Dictionary) -> bool:
	return not warden(c).is_empty() and bool(c.get("warden", {}).get("alive", false))


static func _warden_site(gs: GameState) -> Variant:
	var type := String(warden(gs.data["campaign"]).get("site", ""))
	for o in gs.data["objects"]:
		if o["type"] == type:
			return o
	return null


## The battle the warden fights against `hero` (docs/battle-interface.md): the warden
## attacks without a hero of its own, `hero` defends with the army it leads.
static func warden_battle(gs: GameState, hero: Dictionary, preview := false) -> Dictionary:
	var w := warden(gs.data["campaign"])
	if not preview:
		gs.data["battles"] += 1
	var stacks: Array = []
	for g in w["guards"]:
		stacks.append({"unit": String(g[0]), "count": int(g[1])})
	return {
		"context": "field",
		"seed": hash([gs.data["seed"], int(gs.data["battles"]) + (1 if preview else 0)]),
		"title": "%s against %s" % [w["name"], hero["name"]],
		"target_pos": hero["pos"],
		"attacker_hero_id": -1,
		"defender_hero_id": hero["id"],
		"attacker": {"player": -1, "name": String(w["name"]), "hero": null, "stacks": stacks, "defense_bonus": 0},
		"defender": {"player": hero["owner"], "hero": hero.duplicate(true), "stacks": hero["army"].duplicate(true), "defense_bonus": 0},
	}


## How `hero` would fare if the warden attacked now, from a few quick battles that change
## nothing: {"odds": share of them in which the warden is destroyed and the hero lives,
## "word": the same as a threat word, "losses": average share of the hero's troops lost}.
## Kept until the army or the hero's numbers change, because the side panel asks often.
static func warden_forecast(gs: GameState, hero: Dictionary, sims := 9) -> Dictionary:
	var battle := warden_battle(gs, hero, true)
	var key := hash([battle["attacker"]["stacks"], battle["defender"]["stacks"], HeroStats.compute(hero), sims])
	if _forecasts.has(key):
		return _forecasts[key]
	var resolver := AutoResolver.new()
	var safe := 0
	var lost := 0.0
	var start := 0
	for st in battle["defender"]["stacks"]:
		start += int(st["count"])
	for i in sims:
		var b := battle.duplicate(true)
		b["seed"] = hash([key, i])
		var r := resolver.resolve_now(b)
		if r["winner"] == "defender" and r["defender"]["hero_alive"]:
			safe += 1
		var left := 0
		for st in r["defender"]["stacks"]:
			left += int(st["count"])
		lost += 1.0 - float(left) / float(start) if start > 0 else 0.0
	var odds := float(safe) / float(maxi(sims, 1))
	if _forecasts.size() > 256:
		_forecasts.clear()
	var losses := lost / float(maxi(sims, 1))
	_forecasts[key] = {"odds": odds, "word": GameState.threat_word(odds, losses), "losses": losses}
	return _forecasts[key]


## Called when a turn begins, before the story objective is counted.
static func _warden_strikes(gs: GameState, seat: int) -> void:
	var c: Dictionary = gs.data["campaign"]
	if not warden_alive(c):
		return
	var site = _warden_site(gs)
	if site == null or int(site["owner"]) != seat:
		return
	var w := warden(c)
	var place := String(GameData.object_def(site["type"])["name"])
	var hero = gs.hero_at(site["pos"])
	if hero == null or int(hero["owner"]) != seat:
		site["owner"] = -1
		_refresh_effects(gs)
		gs._news(seat, "No hero stood at the %s when %s came. Your banner there is down, and the place is nobody's again." % [place, _within(String(w["name"]))])
		gs._news(1 - seat, "%s has taken the %s back from %s. It is nobody's again." % [w["name"], place, gs.player(seat)["name"]])
		return
	var battle := warden_battle(gs, hero)
	var result: Dictionary = warden_resolver.call(battle) if warden_resolver.is_valid() else AutoResolver.new().resolve_now(battle)
	c["warden"]["fights"] = int(c["warden"].get("fights", 0)) + 1
	var cp := cp_of(c, seat)
	var who := String(hero["name"])
	hero["army"] = gs._survivors(result["defender"]["stacks"])
	var fell: bool = not result["defender"]["hero_alive"]
	# The story is told about the campaign hero: only that hero's fall is counted and told.
	var leads: bool = int(hero["id"]) == int(c["hero_ids"][seat])
	c["warden"]["fell"] = cp if fell and leads else -1
	if fell:
		if leads:
			c["players"][cp]["deaths"] += 1
		gs._kill_hero(hero)
	# The fight itself comes first on the player's screen, then what their side makes of it.
	# Their news holds only what the fight and the cards after it do not show.
	_queue(c, seat, {"title": String(w["name"]), "by": "", "footer": "", "battle": battle, "result": result,
		"text": "%s has come for the %s. It attacks %s." % [w["name"], place, who]})
	if result["winner"] == "defender":
		c["warden"]["alive"] = false
		if fell:
			gs._news(seat, "%s fell in the fight with %s, and without a commander the survivors scatter. %s can be revived for free in a stronghold." % [who, _within(String(w["name"])), who])
		else:
			for e in gs.grant_xp(hero, int(result["defender"]["kills_xp"])):
				if e["type"] == "message":
					gs._news(seat, e["text"])
			_note_spawn(gs, false)  # that experience may have made a Spawn of a Chaos Lord
		gs._news(1 - seat, "%s attacked %s of %s at the %s and was destroyed." % [w["name"], who, gs.player(seat)["name"], place])
	else:
		site["owner"] = -1
		var footer := "%s has fallen and can be revived for free in a stronghold. The %s is nobody's again, and %s waits there as before." % [who, place, _within(String(w["name"]))]
		var value = chapter_texts(c).get("warden_won", {}).get(c["players"][cp]["faction"])
		if value != null and leads:
			_queue(c, seat, _story_card(c, cp, String(w["name"]), value, footer))
		else:
			gs._news(seat, footer)
		gs._news(1 - seat, "%s has beaten %s of %s at the %s. The place is nobody's again." % [w["name"], who, gs.player(seat)["name"], place])
	_refresh_effects(gs)


## One line for the HUD about the chapter's warden, or {} if there is none or it is
## destroyed: {"text", "bad": true when it warns this seat: its hero is likely to lose the
## fight, no hero of its own stands on the site, or the other player holds it}. `hero_id`
## is the hero the player has selected: while nobody holds the site, its chances are rated.
static func warden_notice(gs: GameState, seat: int, hero_id := -1) -> Dictionary:
	var c: Dictionary = gs.data["campaign"]
	var site = _warden_site(gs) if warden_alive(c) else null
	if site == null:
		return {}
	var w := warden(c)
	var place := String(GameData.object_def(site["type"])["name"])
	var owner := int(site["owner"])
	if owner == seat:
		var holder = gs.hero_at(site["pos"])
		if holder == null or int(holder["owner"]) != seat:
			return {"text": "No hero stands at the %s: %s takes it back when your next turn begins." % [place, _within(String(w["name"]))], "bad": true}
		var fc := warden_forecast(gs, holder)
		return {"text": "%s attacks %s when your next turn begins. Your officers call the fight: %s." % [w["name"], holder["name"], fc["word"]], "bad": float(fc["odds"]) < 0.4}
	if owner >= 0:
		var prize := "they complete the story objective" if hold_turns_left(gs, owner) == 1 else "the place stays theirs"
		return {"text": "%s attacks %s at the %s when their next turn begins. If they beat it, %s." % [w["name"], gs.player(owner)["name"], place, prize], "bad": true}
	var hero = gs.hero_by_id(hero_id) if hero_id >= 0 else null
	if hero == null or not hero["alive"] or int(hero["owner"]) != seat:
		return {"text": "%s waits in the %s." % [w["name"], place], "bad": false}
	return {"text": "%s waits in the %s. For %s, your officers call the fight: %s." % [w["name"], place, hero["name"], warden_forecast(gs, hero)["word"]], "bad": false}


## A name as it reads inside a sentence: "The Chained One" becomes "the Chained One".
static func _within(text: String) -> String:
	return "the " + text.substr(4) if text.begins_with("The ") else text


## "7 Sisters Repentia", "1 Penitent Engine".
static func _count_name(n: int, unit_id: String) -> String:
	var unit_name := String(GameData.unit(unit_id)["name"])
	return "%d %s" % [n, unit_name.trim_suffix("s") if n == 1 else unit_name]


# --- Story cards --------------------------------------------------------------------

## Returns and clears the cards waiting for `seat`: [{"title", "by", "text", "footer"}].
## A card with "battle" and "result" is a fight that was settled when the turn began (the
## chapter's warden): the UI plays it instead of showing a text.
static func take_cards(gs: GameState, seat: int) -> Array:
	var c: Dictionary = gs.data["campaign"]
	var out: Array = c["cards"][seat].duplicate()
	c["cards"][seat] = []
	return out


## The chapter card both players see before the first turn:
## {"heading", "epigraph", "epigraph_source", "situation", "objective_title", "objective_text", "legend",
##  "rule_name", "rule_text" (the chapter's special rule, or ""), "level_cap", "first",
##  "last" (true in the chapter that decides the campaign),
##  "relic_guards" (how many guarded places on each side of the map hold a relic)}.
static func chapter_card(gs: GameState) -> Dictionary:
	var c: Dictionary = gs.data["campaign"]
	var ch := chapter_def(c)
	var sc := chapter_texts(c)
	var ob: Dictionary = ch.get("objective", {})
	var rule := gloom(c) if not gloom(c).is_empty() else warden(c)
	return {
		"heading": chapter_heading(c),
		"epigraph": sc.get("epigraph", ""),
		"epigraph_source": sc.get("epigraph_source", ""),
		"situation": sc.get("situation", ""),
		"objective_title": ob.get("title", ""),
		"objective_text": ob.get("text", ""),
		"legend": legend_name(ob["legend"], "") if ob.has("legend") else "",
		"rule_name": String(rule.get("name", "")),
		"rule_text": String(rule.get("text", "")),
		"level_cap": int(ch.get("level_cap", 0)),
		"first": String(gs.player(0)["name"]),
		"last": is_last_chapter(c),
		"relic_guards": relic_guards(String(ch["map"])),
	}


## How many guarded places on each side of a map hold a relic for the hero who beats them,
## as the map was made: the number stays the same when one has been won. Every such place
## has a twin on the other side (tools/campaign/make_maps.py).
static func relic_guards(map_id: String) -> int:
	var objects: Array = GameData.load_map(map_id).get("objects", [])
	return objects.filter(func(o): return String(o.get("artifact", "")) != "" and GameData.object_def(o["type"])["kind"] == "lair").size() >> 1


## The ending cards, the loser's first: [{"cp", "title", "by", "text", "footer"}]. Against
## the computer there is one, the person's.
static func ending_cards(c: Dictionary) -> Array:
	var out: Array = []
	if c["results"].is_empty():
		return out
	var winner: int = c["results"][-1]["winner"]
	for cp in [1 - winner, winner]:
		if is_computer(c, cp):
			continue   # nobody is there to read it
		var key := "victory" if cp == winner else "defeat"
		var faction: String = c["players"][cp]["faction"]
		var value = texts.get("endings", {}).get(key, {}).get(faction)
		if value == null:
			continue
		var card := _story_card(c, cp, "%s: %s" % [data["factions"][faction]["arc"], "Victory" if cp == winner else "Defeat"], value)
		card["cp"] = cp
		out.append(card)
	return out


## BBCode for a card's body.
static func card_bbcode(card: Dictionary) -> String:
	var parts: Array = []
	if String(card.get("by", "")) != "":
		parts.append("[color=#9a917f][i]%s[/i][/color]" % card["by"])
	parts.append(String(card["text"]))
	if String(card.get("footer", "")) != "":
		parts.append("[color=#d4a64a]%s[/color]" % card["footer"])
	return "\n\n".join(parts)


static func _event(card: Dictionary) -> Dictionary:
	return {"type": "message", "title": card["title"], "text": card_bbcode(card), "story": true}


static func _story_event(c: Dictionary, cp: int, title: String, value, footer := "") -> Dictionary:
	return _event(_story_card(c, cp, title, value, footer))


## Builds a card in the voice of cp's narrator and notes it in that player's journal.
static func _story_card(c: Dictionary, cp: int, title: String, value, footer := "") -> Dictionary:
	var by: String = data["factions"][c["players"][cp]["faction"]]["narrator"]
	if value is Dictionary and value.has("by") and not value.has("if"):
		# The narrator's line may depend on conditions, as any paragraph may.
		by = resolve(c, cp, value["by"])
		value = value["text"]
	var card := {"title": title, "by": by, "text": resolve(c, cp, value), "footer": footer}
	_journal(c, cp, card)
	return card


static func _queue_story(c: Dictionary, seat: int, key: String, title: String) -> void:
	var cp := cp_of(c, seat)
	var value = chapter_texts(c).get(key, {}).get(c["players"][cp]["faction"])
	if value != null:
		_queue(c, seat, _story_card(c, cp, title, value))


## A card waits for the player in `seat` until their next turn begins. The computer reads
## nothing, so nothing waits for it.
static func _queue(c: Dictionary, seat: int, card: Dictionary) -> void:
	if is_computer(c, cp_of(c, seat)):
		return
	c["cards"][seat].append(card)


## Everything the campaign player in this seat has read so far, oldest first:
## [{"chapter": index, "title", "by", "text"}].
static func journal_of(gs: GameState, seat: int) -> Array:
	var c: Dictionary = gs.data["campaign"]
	return c["players"][cp_of(c, seat)]["journal"]


static func _journal(c: Dictionary, cp: int, card: Dictionary) -> void:
	if is_computer(c, cp):
		return   # a chronicle keeps what its player has read
	c["players"][cp]["journal"].append({"chapter": int(c["chapter"]), "title": card["title"], "by": card["by"], "text": card["text"]})


# --- Texts --------------------------------------------------------------------------

## Turns a script text into what campaign player `cp` reads. A text is a String, or an
## Array of paragraphs; a paragraph is a String or {"if": {...}, "text": String}, shown
## only when every condition holds.
static func resolve(c: Dictionary, cp: int, value) -> String:
	var parts: Array = value if value is Array else [value]
	var out: Array = []
	for part in parts:
		if part is Dictionary:
			if conditions_hold(c, cp, part.get("if", {})):
				out.append(_fill(c, cp, String(part["text"])))
		else:
			out.append(_fill(c, cp, String(part)))
	return "\n\n".join(out)


static func conditions_hold(c: Dictionary, cp: int, cond: Dictionary) -> bool:
	var me: Dictionary = c["players"][cp]
	var foe: Dictionary = c["players"][1 - cp]
	for key in cond:
		var want = cond[key]
		var ok := true
		match key:
			"enemy":
				ok = _among(foe["faction"], want)
			"sub":
				ok = _among(me["subfaction"], want)
			"enemy_sub":
				ok = _among(foe["subfaction"], want)
			"absent":
				ok = me["faction"] != want and foe["faction"] != want
			"present":
				ok = me["faction"] == want or foe["faction"] == want
			"holds":
				ok = me["legends"].has(want)
			"enemy_holds":
				ok = foe["legends"].has(want)
			"won_last":
				ok = not c["results"].is_empty() and (int(c["results"][-1]["winner"]) == cp) == bool(want)
			"min_level":
				ok = int(me["hero"].get("level", 1)) >= int(want)
			"min_deaths":
				ok = int(me["deaths"]) >= int(want)
			"max_deaths":
				ok = int(me["deaths"]) <= int(want)
			"min_wins":
				ok = int(me["wins"]) >= int(want)
			"max_wins":
				ok = int(me["wins"]) <= int(want)
			"titled":
				ok = is_titled(me) == bool(want)
			"spawn":
				ok = _is_spawn(me) == bool(want)
			"enemy_spawn":
				ok = _is_spawn(foe) == bool(want)
			"warden":
				ok = warden_alive(c) == bool(want)
			"fell":
				# In the warden's last fight, or else in the fight that completed a "defeat" objective.
				var fallen: int = c["warden"].get("fell", -1) if c.has("warden") else c.get("objective", {}).get("fell", -1)
				ok = (fallen == cp) == bool(want)
			"did":
				ok = objective_by(c, String(want)) == cp
			"enemy_did":
				ok = objective_by(c, String(want)) == 1 - cp
			"nobody_did":
				ok = objective_by(c, String(want)) == -1
			_:
				push_error("Campaign: unknown text condition '%s'" % key)
				ok = false
		if not ok:
			return false
	return true


## The campaign player who completed the story objective of an earlier chapter (by its id),
## or -1 if nobody did: its Legend then went to that chapter's winner by default. Texts ask
## with the conditions "did", "enemy_did" and "nobody_did", because holding a Legend does not
## say how it was come by: the Forge Writ can be held while the Chained One still stands.
static func objective_by(c: Dictionary, chapter_id: String) -> int:
	for r in c["results"]:
		if String(r.get("chapter", "")) == chapter_id:
			return -1 if bool(r.get("by_default", false)) else int(r["legend_by"])
	return -1


## True if this campaign player's hero has reached the level at which the endings give a
## title: Master of the Relief, Prophet of da Fizz, a Daemon Prince ("title_level" in the
## campaign's data; the text condition "titled").
static func is_titled(p: Dictionary) -> bool:
	return int(p["hero"].get("level", 1)) >= int(data.get("title_level", 0))


## True if this campaign player's Chaos Lord has become a Chaos Spawn (see _note_spawn).
static func _is_spawn(p: Dictionary) -> bool:
	return bool(p.get("spawn", false)) or String(p["hero"].get("class_id", "")) == "chaos_spawn"


static func _among(value, want) -> bool:
	return want.has(value) if want is Array else value == want


static func _fill(c: Dictionary, cp: int, text: String) -> String:
	if not text.contains("{"):
		return text
	var me: Dictionary = c["players"][cp]
	var foe: Dictionary = c["players"][1 - cp]
	var mine: Dictionary = data["factions"][me["faction"]]
	var names: Dictionary = mine["foes"].get(foe["faction"], {"foe": "the enemy", "foe_leader": "their commander"})
	var words := {
		"hero": me["hero_short"],
		"companion": mine["companion"],
		"sub": GameData.subfaction(me["faction"], me["subfaction"]).get("name", ""),
		"enemy_sub": GameData.subfaction(foe["faction"], foe["subfaction"]).get("name", ""),
		"foe": names["foe"],
		"Foe": _capital(names["foe"]),
		"foe_leader": names["foe_leader"],
		"Foe_leader": _capital(names["foe_leader"]),
		"enemy_hero": foe["hero_short"],
	}
	var sub_words: Dictionary = mine.get("sub_words", {}).get(me["subfaction"], {})
	for k in sub_words:
		words[k] = sub_words[k]
	return text.format(words)


static func _capital(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


static func _add(total: Dictionary, effects: Dictionary) -> void:
	for key in effects:
		total[key] = total.get(key, 0) + effects[key]


static func _read(path: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Campaign: could not read %s" % path)
		return {}
	return parsed
