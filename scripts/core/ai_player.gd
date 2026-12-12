class_name AIPlayer
extends RefCounted
## The computer player: plays one player's whole turn through GameState's rules.
##
## It does what a person could do with the same knowledge. It knows the land it has
## explored, sees enemy heroes and garrisons only inside its own sight, and judges every
## fight with GameState.battle_forecast, the forecast behind the "attack or withdraw"
## preview. Difficulty levels and every weight live in data/ai.json; nothing here is
## written for one faction, so it plays whatever data/ describes.
##
## Drive it one step at a time, so the screen can show each move:
##     var ai := AIPlayer.new(gs, gs.current_index())
##     ai.start_turn()                      # strongholds: revive, build, hire, recruit
##     while true:
##         var step := ai.next_step()       # one hex of marching, or a battle to resolve
##         if step.is_empty():
##             break
##         if step["kind"] == "battle":
##             ai.battle_done(step["battle"], resolver.resolve_now(step["battle"]))
##     gs.end_turn()
## AIPlayer.play_turn(gs) runs those lines without a screen (tests, tools/ai_report.gd).
##
## Steps: {"kind": "move", "hero_id", "from", "to", "events", "why", "say"} after one hex
## ("say" is a line it has just spoken to a person, or ""),
## {"kind": "power", ..., "power"} after a map power (the same keys; "to" is where a
## teleport set the hero down), and {"kind": "battle", "hero_id", "from", "to", "battle"}
## when the hero walked into a fight. docs/ai-opponent.md explains how it thinks and how to teach it new content.

const OWN_HERO := 1            # _stops: one of this player's heroes stands there
const STOP := 2                # _stops: something that ends a path (town, object, hero)
const MAX_DECISIONS := 24      # plans per hero per turn
const MAX_STEPS := 900         # per turn; a guard against any endless loop
const FRONTIER_SAMPLES := 40   # nearest unexplored edges weighed per decision
const KNOWN_KINDS := ["site", "shrine", "cache", "lair", "school", "blessing", "camp", "trade", "watchtower", "font"]

static var _config: Dictionary = {}
## Forecasts by what decides a fight, shared by every computer player and turn.
static var _forecasts: Dictionary = {}

var gs: GameState
var me: int
## This player's settings: the level from data/ai.json with the faction's temper added.
var cfg: Dictionary
## What things are worth to it, in Requisition ("values" in data/ai.json).
var val: Dictionary
## What it did this turn, in words. For tests, tools/ai_report.gd and debugging.
var log: Array = []

var _rng := RandomNumberGenerator.new()
var _started := false
var _finished := false
var _steps := 0
var _heroes: Array = []        # hero ids still to act this turn, in order
var _active_id := -1
var _main_id := -1             # the hero the army gathers around
var _path: Array = []          # cells the acting hero still walks
var _zone: Dictionary = {}     # cells where a roaming band could fall upon the acting hero tomorrow
var _goal: Dictionary = {}     # what the acting hero is after
var _decisions := 0
var _goal_dist: Dictionary = {}   # march cost from the acting hero to every cell, as of its last plan
var _sig := 0                  # what was known when the path was planned
var _blocked: Dictionary = {}  # hero id -> {cell: true}: goals given up this turn
var _stuck: Dictionary = {}    # building ids the rules refused this turn
var _pending: Dictionary = {}  # battle waiting for battle_done()
var _said := ""                # the last line spoken to a person, until a step has carried it
var _explored: Dictionary = {}
var _visible: Dictionary = {}
var _met: Dictionary = {}       # enemy hero id -> where it stood when it was seen this turn
var _stops: Dictionary = {}     # cell -> OWN_HERO or STOP, heroes in sight included
var _static: Dictionary = {}    # cell -> STOP for towns and map objects only
var _income: Dictionary = {}
var _home_dist: Dictionary = {} # cell -> march cost from its nearest own stronghold
var _foe_dist: Dictionary = {}  # cell -> march cost from the nearest known enemy stronghold
var _dist_key := 0
var _foe_fields: Dictionary = {}  # enemy hero id -> march cost from where it stands
var _town_fields: Dictionary = {} # own stronghold id -> march cost from it to every cell
var _adj: Dictionary = {}         # cell -> [neighbour, cost to enter it, ...] of passable land
var _seen_dirty := true           # someone moved: sight must be worked out again
var _frontier: Array = []         # known cells that border the shroud
var _unseen: Dictionary = {}      # cell and radius as one number -> shrouded cells around it
var _frontier_key := -1
var _make_room: Dictionary = {}   # hero ids that must leave a stronghold for the main hero
var _threats: Dictionary = {}    # town id -> {"enemy": hero, "eta": turns, "win": share}
var _defenders: Dictionary = {}  # hero id -> town id it must hold


# --- Settings ----------------------------------------------------------------

static func config() -> Dictionary:
	if _config.is_empty():
		GameData.ensure_loaded()
		_config = GameData._read("res://data/ai.json")
	return _config


## Difficulty ids, easiest first.
static func level_ids() -> Array:
	return config()["order"]


## Settings of a difficulty level, with a faction's temper added when one is given.
static func level(id: String, faction := "") -> Dictionary:
	var conf := config()
	var levels: Dictionary = conf["levels"]
	var key: String = id if levels.has(id) else String(conf["default"])
	var out: Dictionary = conf["defaults"].duplicate(true)
	var base := String(levels[key].get("like", ""))
	if levels.has(base):
		out.merge(levels[base], true)   # "like": the level it starts from
	out.merge(levels[key], true)
	out["id"] = key
	var temper: Dictionary = conf.get("tempers", {}).get(faction, {})
	for k in temper:
		out[k] = float(out.get(k, 0.0)) + float(temper[k])
	return out


## True if a computer plays this player. The neutral side (-1) is not a player.
static func is_ai(state: GameState, player_index: int) -> bool:
	if state == null or player_index < 0 or player_index >= state.data["players"].size():
		return false
	return String(state.data["players"][player_index].get("ai", "")) != ""


## Indices of the living players a person controls.
static func humans(state: GameState) -> Array:
	var out: Array = []
	for i in state.data["players"].size():
		var p: Dictionary = state.data["players"][i]
		if p["alive"] and String(p.get("ai", "")) == "":
			out.append(i)
	return out


## The person whose view the screen keeps while computers move: the one person in the
## game, or the first of several people who are all allies, since allies share their
## sight (decision 0029). -1 when people of different sides must not see each other's map.
static func watcher(state: GameState) -> int:
	var hs := humans(state)
	if hs.is_empty():
		return -1
	for h in hs:
		if not state.allied(int(h), int(hs[0])):
			return -1
	return int(hs[0])


## Plays the current player's whole turn without a screen. Battles go through
## `resolver` (AutoResolver when none is given). Does not end the turn.
static func play_turn(state: GameState, resolver: BattleResolver = null) -> AIPlayer:
	var ai := AIPlayer.new(state, state.current_index())
	var r: BattleResolver = resolver if resolver != null else AutoResolver.new()
	ai.start_turn()
	while true:
		var step := ai.next_step()
		if step.is_empty():
			break
		if step["kind"] == "battle":
			var fled := pre_battle_retreat(state, step["battle"])
			ai.battle_done(step["battle"], fled if not fled.is_empty() else r.resolve_now(step["battle"]))
	return ai


func _init(state: GameState, player_index: int) -> void:
	gs = state
	me = player_index
	var p: Dictionary = gs.player(me)
	cfg = level(String(p.get("ai", "")), String(p["faction"]))
	val = config()["values"]
	_rng.seed = hash([gs.data["seed"], gs.data["day"], me, "ai"])


# --- The turn ----------------------------------------------------------------

## Opens the turn: level-ups left over from defending, then every stronghold revives,
## builds, hires and recruits. Safe to call twice.
func start_turn() -> void:
	if _started:
		return
	_started = true
	if gs.is_game_over() or not gs.player(me)["alive"]:
		_finished = true
		return
	gs.take_news(me)      # nobody reads a computer's mail; keep saves small
	gs.take_replays(me)
	_tithe()
	for h in gs.heroes_of(me):
		_level_up(h)
	_look()
	_pick_main()
	_plan_defence()
	for town in gs.towns_of(me):
		_run_town(town)
	_order_heroes()


## Does the next visible thing and returns it, or {} when the turn's work is done.
func next_step() -> Dictionary:
	start_turn()
	while not _finished:
		_steps += 1
		if _steps > MAX_STEPS or gs.is_game_over():
			_finished = true
			break
		if not _pending.is_empty():
			push_error("AIPlayer: battle_done() was not called for the last battle step")
			_pending = {}
		# A roaming band that fell upon one of its heroes is fought first (decision 0049).
		var ambush := gs.next_ambush(me)
		if not ambush.is_empty():
			var struck = gs.hero_by_id(int(ambush["attacker_hero_id"]))
			_pending = ambush
			_note("%s: %s." % [struck["name"], ambush["title"]])
			return {"kind": "battle", "hero_id": struck["id"], "from": struck["pos"], "to": ambush["target_pos"], "battle": ambush, "say": take_said()}
		var hero = _acting()
		if hero == null:
			_end_of_turn()
			break
		var step := _advance(hero)
		if not step.is_empty():
			return step
	return {}


## Applies the result of the battle the last step started and returns
## GameState.finish_battle's events (the caller shows what concerns a person).
func battle_done(battle: Dictionary, result: Dictionary) -> Array:
	var events := gs.finish_battle(battle, result)
	after_battle()
	return events


## Call instead of battle_done() when someone else already applied the result with
## GameState.finish_battle (main.gd's _run_battle does, for fights a person is in).
func after_battle() -> void:
	_gloat(_pending)
	_pending = {}
	_seen_dirty = true
	_path = []
	if gs.is_game_over():
		return
	for h in gs.heroes_of(me):
		_level_up(h)


## A computer player who is attacked may run before battle is joined (decision 0029):
## when it may retreat (GameState.can_retreat), its hero has earned a few levels
## ("retreat_min_level") and the forecast gives the attacker at least "retreat_odds" of
## the field, it returns the result of that retreat, which the caller applies with
## GameState.finish_battle. {} means it stands and fights.
static func pre_battle_retreat(state: GameState, battle: Dictionary) -> Dictionary:
	if bool(battle.get("ambush", false)):
		return _ambush_retreat(state, battle)
	var side: Dictionary = battle.get("defender", {})
	if not bool(side.get("retreat_auto", false)) or not GameState.can_retreat(battle, "defender"):
		return {}
	var p: Dictionary = state.player(int(side["player"]))
	var conf := level(String(p.get("ai", "")), String(p["faction"]))
	if int(side["hero"].get("level", 1)) < int(conf.get("retreat_min_level", 2)):
		return {}
	if float(GameState.battle_forecast(battle, int(conf.get("forecast_sims", 9)))["win"]) < float(conf.get("retreat_odds", 0.9)):
		return {}
	return GameState.retreat_result(battle, "defender")


## A computer hero that a roaming band falls upon (decision 0049) is that battle's attacker:
## it runs for its stronghold on the same terms as a defender would, judged by the band's
## odds of winning.
static func _ambush_retreat(state: GameState, battle: Dictionary) -> Dictionary:
	var side: Dictionary = battle.get("attacker", {})
	if not bool(side.get("retreat_auto", false)) or not GameState.can_retreat(battle, "attacker"):
		return {}
	var p: Dictionary = state.player(int(side["player"]))
	var conf := level(String(p.get("ai", "")), String(p["faction"]))
	if int(side["hero"].get("level", 1)) < int(conf.get("retreat_min_level", 2)):
		return {}
	if 1.0 - float(GameState.battle_forecast(battle, int(conf.get("forecast_sims", 9)))["win"]) < float(conf.get("retreat_odds", 0.9)):
		return {}
	return GameState.retreat_result(battle, "attacker")


## Forgets every cached battle forecast, so a test or report starts from the same state.
static func forget_forecasts() -> void:
	_forecasts.clear()


func is_finished() -> bool:
	return _finished


func _end_of_turn() -> void:
	# The heroes have moved: a stronghold may be free for a new hero now, and loot
	# may pay for something that was out of reach this morning.
	if not gs.is_game_over() and gs.player(me)["alive"]:
		_look()
		_plan_defence()
		for town in gs.towns_of(me):
			_run_town(town)
	_finished = true


func _acting() -> Variant:
	while not _heroes.is_empty():
		var h = gs.hero_by_id(_heroes[0])
		if h != null and h["alive"] and h["owner"] == me:
			if _active_id != h["id"]:
				_active_id = h["id"]
				_path = []
				_goal = {}
				_decisions = 0
				if not _defenders.has(h["id"]) and _rng.randf() * 100.0 < float(cfg["rest_pct"]):
					_note("%s rests today." % h["name"])
					_heroes.pop_front()
					_active_id = -1
					continue
			return h
		_heroes.pop_front()
		_active_id = -1
	return null


func _done_with_hero() -> void:
	if not _heroes.is_empty():
		_heroes.pop_front()
	_active_id = -1
	_path = []
	_goal = {}


## One hex for the acting hero. {} when nothing visible happened (a new plan was made,
## a goal was dropped or the hero is done), so the caller simply asks again.
func _advance(hero: Dictionary) -> Dictionary:
	if int(hero["move_left"]) <= 0:
		_done_with_hero()
		return {}
	if _path.is_empty():
		if _decisions >= MAX_DECISIONS:
			_done_with_hero()
			return {}
		_decisions += 1
		var plan := _decide(hero)
		if plan.is_empty() or plan["path"].is_empty():
			_done_with_hero()
			return {}
		var cast := _cast_for(hero, plan, _goal_dist)
		if not cast.is_empty():
			return cast   # the hero stands elsewhere or can march further: plan again from there
		_goal = plan
		_path = plan["path"]
		_zone = plan.get("zone", {})
		_sig = _knowledge_sig()
		_announce(hero, plan)
	var cell: Vector2i = _path[0]
	var cost := gs.move_cost(cell)
	if cost < 0 or cost > int(hero["move_left"]):
		_done_with_hero()   # the rest of the march waits for tomorrow
		return {}
	var goal_cell: Vector2i = _goal["cell"]
	if _zone.has(cell) and not _zone.has(hero["pos"]) and _path_cost() > int(hero["move_left"]):
		# The march would end the day where a roaming band could fall upon the hero
		# (decision 0049): it waits out of reach until it can cross in one day.
		_note("%s: keeps out of a roaming band's reach today." % hero["name"])
		_path = []
		_done_with_hero()
		return {}
	var pv := gs.battle_preview(hero, cell)
	if not pv.is_empty():
		# The same question the player gets before a fight: attack or withdraw?
		var odds_key := "safe"
		var odds_min := float(cfg["min_safe"])
		if cell == goal_cell and bool(_goal.get("fight", false)):
			odds_key = String(_goal.get("odds", "safe"))
			odds_min = float(_goal.get("odds_min", odds_min))
		if float(_forecast(pv)[odds_key]) < odds_min:
			_block(hero, cell)
			_block(hero, goal_cell)
			_path = []
			return {}
	var from: Vector2i = hero["pos"]
	var obj = gs.object_at(cell)
	var owner_before: int = int(obj.get("owner", -1)) if obj != null else -1
	var res := gs.move_hero(hero, [cell])
	_seen_dirty = true
	_path.pop_front()
	var offer := _band_offer(res["events"])
	if not offer.is_empty():
		# A band far weaker than its army: take it in when it offers, else let it run.
		var answer := gs.answer_band(hero, int(offer["band_id"]), "join" if String(offer["offer"]) == "join" else "go")
		_note("%s: the %s %s." % [hero["name"], String(offer["title"]).to_lower(), "joins" if String(offer["offer"]) == "join" else "flees"])
		_path = []
		return {"kind": "move", "hero_id": hero["id"], "from": from, "to": hero["pos"], "events": answer["events"], "why": _goal.get("why", ""), "say": take_said()}
	if res["battle"] != null:
		_pending = res["battle"]
		_note("%s: %s." % [hero["name"], res["battle"].get("title", "battle")])
		return {"kind": "battle", "hero_id": hero["id"], "from": from, "to": cell, "battle": res["battle"], "say": take_said()}
	if hero["pos"] == from:
		_block(hero, cell)
		_block(hero, goal_cell)
		_path = []
		return {}
	_after_move(hero, obj, owner_before)
	if hero["alive"] and hero["pos"] == goal_cell:
		_note("%s: %s." % [hero["name"], _goal.get("why", "moved")])
		_path = []
	elif _knowledge_sig() != _sig:
		# Something new came into view: think again before the next hex.
		_path = []
		_look()
		_plan_defence()
	return {"kind": "move", "hero_id": hero["id"], "from": from, "to": hero["pos"], "events": res["events"], "why": _goal.get("why", ""), "say": take_said()}


## The offer of a roaming band among a march's events, or {}.
static func _band_offer(events: Array) -> Dictionary:
	for e in events:
		if e.get("band_id", -1) != -1 and String(e.get("type", "")) == "choice":
			return e
	return {}


func _after_move(hero: Dictionary, obj, owner_before: int) -> void:
	if obj != null:
		var def := GameData.object_def(obj["type"])
		if int(obj.get("owner", -1)) == me and owner_before >= 0 and owner_before != me:
			_tell(owner_before, "%s of %s has seized your %s." % [hero["name"], gs.player(me)["name"], def["name"]],
				"site", {"site": def["name"]})
		if not KNOWN_KINDS.has(String(def.get("kind", ""))):
			_mem()["tried"]["%d:%d" % [obj["id"], hero["id"]]] = gs.data["day"]
		if hero["alive"] and hero["pos"] == obj["pos"]:
			_use_place(hero, obj)
	_level_up(hero)


## At a place that offers a choice (decision 0034), does what a person would: buys the
## scholam's level, hires the camp's troops, and at a trade post buys the Promethium or
## Relic it lacks when Requisition is plentiful.
func _use_place(hero: Dictionary, obj: Dictionary) -> void:
	var kind := String(GameData.object_def(obj["type"]).get("kind", ""))
	if not kind in ["school", "camp", "trade"]:
		return
	for _i in 12:
		var pick := ""
		for o in gs.place_options(hero, obj):
			var id := String(o["id"])
			if id == "level" or id.begins_with("hire:"):
				pick = id
			elif id == "trade:buy_relic" and int(gs.player(me)["res"].get("relics", 0)) < 2 and int(gs.player(me)["res"].get("req", 0)) >= 6000:
				pick = id
			elif id == "trade:buy_prom" and int(gs.player(me)["res"].get("prom", 0)) < 4 and int(gs.player(me)["res"].get("req", 0)) >= 4000:
				pick = id
			if pick != "":
				break
		if pick == "":
			return
		_note("%s at the %s: %s." % [hero["name"], GameData.object_def(obj["type"])["name"], pick])
		gs.place_action(hero, obj, pick)


func _block(hero: Dictionary, cell: Vector2i) -> void:
	if not _blocked.has(hero["id"]):
		_blocked[hero["id"]] = {}
	_blocked[hero["id"]][cell] = true


func _note(text: String) -> void:
	log.append(text)


## What it remembers between turns. Kept in the player's dictionary so it is saved.
func _mem() -> Dictionary:
	var p: Dictionary = gs.player(me)
	if not p.has("ai_mem"):
		p["ai_mem"] = {"scouted": {}, "tried": {}}
	return p["ai_mem"]


# --- Its voice -----------------------------------------------------------------
# A computer speaks to the people it plays against, in its faction's voice ("taunts" in
# data/ai.json): when it takes a site of theirs, beats them in battle or sets out for
# their stronghold. The words reach a person as news at their next turn, and a step
# carries them ("say") so the screen can show them at once. They change nothing in play.

## A line for `event` ("site", "battle", "march") with `words` put in, or "" if the
## faction has none.
func _line(event: String, words: Dictionary) -> String:
	var lines: Array = config().get("taunts", {}).get(String(gs.player(me)["faction"]), {}).get(event, [])
	if lines.is_empty():
		return ""
	var mem := _mem()
	var n := int(mem.get("said", 0))
	mem["said"] = n + 1
	return String(lines[absi(hash([gs.data["seed"], me, event, n])) % lines.size()]).format(words)


## News for player `to`: the plain fact, and for a person a line in the faction's voice.
func _tell(to: int, fact: String, event: String, words: Dictionary) -> void:
	if to < 0 or to >= gs.data["players"].size():
		return
	var line := "" if is_ai(gs, to) or not gs.is_foe(me, to) else _line(event, words)   # no taunts for an ally
	if line == "":
		if fact != "":
			gs._news(to, fact)
		return
	gs._news(to, ("%s \"%s\"" % [fact, line]).strip_edges())
	_said = line


## The line just spoken to a person, once: the screen shows it beside the hero who said it.
func take_said() -> String:
	var line := _said
	_said = ""
	return line


## After a battle it won against a person: a line from the hero who won it.
func _gloat(battle: Dictionary) -> void:
	if battle.is_empty():
		return
	var to := int(battle["defender"].get("player", -1))
	var hero = gs.hero_by_id(int(battle.get("attacker_hero_id", -1)))
	if to < 0 or is_ai(gs, to) or hero == null or not hero["alive"]:
		return
	var foe := ""
	var town = gs.town_by_id(int(battle.get("town_id", -1))) if battle["context"] == "siege" else null
	var fallen = gs.hero_by_id(int(battle.get("defender_hero_id", -1)))
	if town != null:
		if town["owner"] != me:
			return   # the walls held
		foe = String(fallen["name"]) if fallen != null else "the garrison of the %s" % town["name"]
	elif fallen != null and not fallen["alive"]:
		foe = String(fallen["name"])
	else:
		return
	var line := _line("battle", {"foe": foe})
	if line != "":
		gs._news(to, "%s: \"%s\"" % [hero["name"], line])
		_said = line


## When a hero sets out for a person's stronghold, it says so, once a week for each.
func _announce(hero: Dictionary, plan: Dictionary) -> void:
	if not plan.has("town_id"):
		return
	var town = gs.town_by_id(int(plan["town_id"]))
	if town == null or int(town["owner"]) < 0 or is_ai(gs, int(town["owner"])):
		return
	var mem := _mem()
	if not mem.has("warned"):
		mem["warned"] = {}
	var tid := str(town["id"])
	if mem["warned"].has(tid) and int(gs.data["day"]) - int(mem["warned"][tid]) < 7:
		return
	mem["warned"][tid] = int(gs.data["day"])
	_tell(int(town["owner"]), "%s of %s marches on your %s." % [hero["name"], gs.player(me)["name"], town["name"]], "march", {"town": town["name"]})


# --- Economy -----------------------------------------------------------------

## The difficulty's income bonus or malus, taken on top of the day's normal income.
func _tithe() -> void:
	var pct := int(cfg["income_pct"])
	if pct == 100:
		return
	var inc := gs.daily_income(me)
	var res: Dictionary = gs.player(me)["res"]
	for k in inc:
		res[k] = maxi(0, int(res.get(k, 0)) + int(round(float(inc[k]) * (pct - 100) / 100.0)))


func _run_town(town: Dictionary) -> void:
	var threat: Dictionary = _threats.get(town["id"], {})
	_revive(town)
	if not threat.is_empty():
		# Under threat: every blade on the walls first, then the walls themselves.
		_recruit(town, {})
		var wall := _want_item(town, "defense")
		if not wall.is_empty() and gs.build(town, wall["id"]) == "":
			_note("%s raises %s against %s." % [town["name"], GameData.building(wall["id"])["name"], threat["enemy"]["name"]])
	var want := {}
	for _i in 6:
		want = _next_want(town)
		if want.is_empty():
			break
		var done := false
		if want["kind"] == "build":
			if not town["built_today"]:
				done = gs.build(town, want["id"]) == ""
				if done:
					_note("%s builds %s." % [town["name"], GameData.building(want["id"])["name"]])
				elif gs.can_afford(me, want["cost"]):
					_stuck[want["id"]] = true   # the rules say no for a reason this code does not know
					continue
		else:
			done = gs.hire_hero(town, want["class"]) == ""
			_seen_dirty = true
			if done:
				_note("%s hires a %s." % [town["name"], GameData.hero_classes[want["class"]]["name"]])
		if not done:
			break
	var here = gs.hero_at(town["pos"])
	var mustering: bool = here != null and here["owner"] == me and here["id"] == _main_id
	var reserve: Dictionary = {}
	if threat.is_empty() and not mustering and not want.is_empty():
		reserve = want["cost"]   # save for it instead of spending everything on troops
	_recruit(town, reserve)


## The first thing on the build order this stronghold still lacks and can pay for
## now or within the level's "save_days". {"kind": "build", "id", "cost"} or
## {"kind": "hero", "class", "cost"}; {} when there is nothing to save for.
func _next_want(town: Dictionary) -> Dictionary:
	var res: Dictionary = gs.player(me)["res"]
	var income := gs.daily_income(me)
	for want: String in cfg["build_order"]:
		var item := _want_item(town, want)
		if item.is_empty():
			continue
		if _days_to_afford(item["cost"], res, income) <= float(cfg["save_days"]):
			return item
	return {}


## Turns one build-order entry into a purchase, or {} if it is already satisfied or
## not possible yet. Entries: "tier:N" (a dwelling of that tier), "income", "defense",
## "other" (any building this code has no name for), "hero:N" (own N heroes).
func _want_item(town: Dictionary, want: String) -> Dictionary:
	if want.begins_with("hero:"):
		var target := mini(int(want.substr(5)), int(cfg["max_heroes"]))
		var owned := 0
		for h in gs.data["heroes"]:
			if h["owner"] == me:
				owned += 1
		if owned >= target:
			return {}
		return {"kind": "hero", "class": _hire_class(town), "cost": {"req": GameData.world["hire_cost"]}}
	var options: Array = []
	var buildings: Dictionary = GameData.world["buildings"]
	if want.begins_with("tier:"):
		var tier := int(want.substr(5))
		for id in town["buildings"]:
			if int(GameData.building(id).get("tier", 0)) == tier:
				return {}
		for id: String in buildings:
			if int(buildings[id].get("tier", 0)) == tier and _possible(town, id):
				options.append(id)
		if options.is_empty():
			return {}
		# Which of the two dwellings: a coin that stays the same for this stronghold.
		options.sort()
		var pick: String = options[absi(hash([gs.data["seed"], town["id"], tier])) % options.size()]
		return {"kind": "build", "id": pick, "cost": buildings[pick].get("cost", {})}
	for id: String in buildings:
		var b: Dictionary = buildings[id]
		var is_income: bool = float(b.get("income_req", 0)) > 0.0
		var is_defense: bool = float(b.get("siege_defense", 0)) > 0.0
		var fits := false
		match want:
			"income":
				fits = is_income
			"defense":
				fits = is_defense
			"other":
				fits = not is_income and not is_defense and int(b.get("tier", 0)) == 0
		if fits and _possible(town, id):
			options.append(id)
	if options.is_empty():
		return {}
	options.sort_custom(func(a, b): return Balance.value(buildings[a].get("cost", {})) < Balance.value(buildings[b].get("cost", {})))
	return {"kind": "build", "id": options[0], "cost": buildings[options[0]].get("cost", {})}


## Could this stronghold ever build it as things stand (money and the one-a-day rule aside)?
func _possible(town: Dictionary, building_id: String) -> bool:
	if town["buildings"].has(building_id) or _stuck.has(building_id):
		return false
	if not GameData.building_allowed(building_id, town["faction"]):
		return false
	var b := GameData.building(building_id)
	if b.has("blocks") and town["buildings"].has(b["blocks"]):
		return false
	var reqs := GameData.building_requires(building_id)
	if reqs.is_empty():
		return true
	for r in reqs:
		if town["buildings"].has(r):
			return true
	return false


func _days_to_afford(cost: Dictionary, res: Dictionary, income: Dictionary) -> float:
	var worst := 0.0
	for k in cost:
		var need := float(cost[k]) - float(res.get(k, 0))
		if need <= 0.0:
			continue
		var per_day := float(income.get(k, 0))
		if per_day <= 0.0:
			return INF
		worst = maxf(worst, need / per_day)
	return worst


## Buys troops, best tier first, without touching `reserve`.
func _recruit(town: Dictionary, reserve: Dictionary) -> void:
	var units: Array = gs.recruitable_units(town)
	units.reverse()
	var res: Dictionary = gs.player(me)["res"]
	for u: String in units:
		var n := gs.max_recruit(town, u)
		var cost: Dictionary = GameData.unit(u)["cost"]
		for k in cost:
			if float(cost[k]) > 0.0:
				n = mini(n, int(floor((float(res.get(k, 0)) - float(reserve.get(k, 0))) / float(cost[k]))))
		if n > 0 and gs.recruit(town, u, n) == "":
			_note("%s recruits %d %s." % [town["name"], n, GameData.unit(u)["name"]])


## Troops this stronghold could still buy today with everything in the coffers.
func _affordable_recruits(town: Dictionary) -> Dictionary:
	var out := {}
	var res: Dictionary = gs.player(me)["res"].duplicate()
	var units: Array = gs.recruitable_units(town)
	units.reverse()
	for u: String in units:
		var n: int = int(town["available"].get(u, 0))
		var cost: Dictionary = GameData.unit(u)["cost"]
		for k in cost:
			if float(cost[k]) > 0.0:
				n = mini(n, int(floor(float(res.get(k, 0)) / float(cost[k]))))
		if n > 0:
			out[u] = n
			for k in cost:
				res[k] = float(res.get(k, 0)) - float(cost[k]) * n
	return out


func _revive(town: Dictionary) -> void:
	var dead: Array = gs.dead_heroes_of(me)
	if dead.is_empty():
		return
	dead.sort_custom(func(a, b): return int(a["level"]) > int(b["level"]))
	_seen_dirty = true
	if gs.revive_hero(town, dead[0]) == "":
		_note("%s returns at the %s." % [dead[0]["name"], town["name"]])


## The hero class this faction does not field yet, so the two classes both see play.
func _hire_class(town: Dictionary) -> String:
	var classes: Array = GameData.factions[town["faction"]]["hero_classes"]
	var owned := {}
	for h in gs.data["heroes"]:
		if h["owner"] == me:
			owned[h["class_id"]] = true
	for c: String in classes:
		if not owned.has(c):
			return c
	return classes[_rng.randi_range(0, classes.size() - 1)]


# --- Heroes: skills ----------------------------------------------------------

func _level_up(hero: Dictionary) -> void:
	_wear_best(hero)
	var guard := 0
	while hero["alive"] and int(hero["pending_levels"]) > 0 and not hero["offer"].is_empty() and guard < 60:
		guard += 1
		var pick := _pick_skill(hero)
		_note("%s learns %s." % [hero["name"], GameData.skills[hero["offer"][pick]]["name"]])
		gs.choose_skill(hero, pick)


func _pick_skill(hero: Dictionary) -> int:
	var offer: Array = hero["offer"]
	if offer.size() < 2:
		return 0
	if _rng.randf() * 100.0 < float(cfg["random_skill_pct"]):
		return _rng.randi_range(0, offer.size() - 1)
	var best := 0
	var best_gain := -INF
	for i in offer.size():
		var gain := skill_gain(hero, String(offer[i]))
		if gain > best_gain:
			best = i
			best_gain = gain
	return best


## How much one more rank of a skill is worth to this hero: every effect it adds
## (title effects included) times the weight of that effect for the hero's role.
## Effects this code has never heard of get a flat "unknown_key" each.
func skill_gain(hero: Dictionary, skill_id: String) -> float:
	if int(hero["skills"].get(skill_id, 0)) >= GameData.skill_ranks.size():
		return 0.0
	var trial: Dictionary = hero.duplicate(true)
	trial["skills"][skill_id] = int(trial["skills"].get(skill_id, 0)) + 1
	var before := HeroStats.skill_effects(hero)
	var after := HeroStats.skill_effects(trial)
	var weights: Dictionary = config()["skill_weights"]
	var w: Dictionary = weights["default"].duplicate()
	w.merge(weights.get(String(GameData.hero_classes[hero["class_id"]].get("role", "")), {}), true)
	var gain := 0.0
	for k in after:
		var d := float(after[k]) - float(before.get(k, 0))
		if d == 0.0:
			continue
		if w.has(k):
			gain += d * float(w[k])
		else:
			gain += signf(d) * float(weights.get("unknown_key", 25.0))
	return gain


# --- Heroes: relics and map powers --------------------------------------------
# What a person does with a click on the hero screen, in the Relic Vault and with the
# map powers. "relics" in data/ai.json: 0 = takes what falls into a free slot, 1 = wears
# the best it carries, 2 = also sells the rest and buys better in the vault when it is
# rich. "map_powers": casts the powers that move a hero when they save a day.

## Puts on the best relics the hero carries: by worth, slot by slot.
func _wear_best(hero: Dictionary) -> void:
	if int(cfg.get("relics", 0)) < 1 or not hero["alive"]:
		return
	var by_slot := {}   # slot kind ("weapon", "wargear", ...) -> ids it can wear, best first
	for id: String in GameState.artifacts_of(hero):
		if GameState.artifact_problem(hero, id) != "":
			continue
		var kind: String = GameData.artifact(id)["slot"]
		if not by_slot.has(kind):
			by_slot[kind] = []
		if not by_slot[kind].has(id):
			by_slot[kind].append(id)
	var worn: Dictionary = hero.get("artifacts", {})
	for kind: String in by_slot:
		var ids: Array = by_slot[kind]
		ids.sort_custom(func(a, b): return GameState.artifact_price(a) > GameState.artifact_price(b))
		var slots: Array = GameState.artifact_slots(ids[0])
		var want: Array = ids.slice(0, slots.size())
		for id: String in want:
			if worn.values().has(id):
				continue
			# Into a free slot of its kind, else over the piece that is not wanted.
			var into := ""
			for sl: String in slots:
				if not worn.has(sl):
					into = sl
					break
			if into == "":
				for sl: String in slots:
					if not want.has(worn[sl]):
						into = sl
						break
			if into != "" and gs.equip_artifact(hero, id, into) == "":
				_seen_dirty = true
				_note("%s takes up the %s." % [hero["name"], GameData.artifact(id)["name"]])


## The hero stands in its own stronghold: sell what it carries and does not wear, and
## buy what is better than what it wears, as long as "vault_keep" Requisition stays in
## the coffers on top of what the next building costs.
func _visit_vault(hero: Dictionary, town: Dictionary, reserve: Dictionary) -> void:
	_wear_best(hero)
	if int(cfg.get("relics", 0)) < 2 or not gs.has_vault(town) or hero["pos"] != town["pos"]:
		return
	for id: String in hero.get("pack", []).duplicate():
		if gs.sell_artifact(town, hero, id) == "":
			_note("%s sells the %s." % [hero["name"], GameData.artifact(id)["name"]])
	var keep := float(cfg.get("vault_keep", 0)) + float(reserve.get("req", 0))
	for _i in 6:
		var stock: Array = gs.vault_stock(town)
		var best := -1
		var best_gain := 0
		for i in stock.size():
			var id: String = stock[i]
			var price := GameState.artifact_price(id)
			if GameState.artifact_problem(hero, id) != "" or float(gs.player(me)["res"].get("req", 0)) - price < keep:
				continue
			var gain := price - _worst_worn(hero, id)
			if gain > best_gain:
				best = i
				best_gain = gain
		if best < 0:
			break
		var bought: String = stock[best]
		if gs.buy_artifact(town, hero, best) != "":
			break
		_note("%s buys the %s." % [hero["name"], GameData.artifact(bought)["name"]])
		_wear_best(hero)
		for id: String in hero.get("pack", []).duplicate():
			gs.sell_artifact(town, hero, id)


## Worth of the piece a new relic would replace: 0 for a free slot, the cheapest worn
## piece of its kind otherwise. A relic the hero already wears replaces itself.
func _worst_worn(hero: Dictionary, artifact_id: String) -> int:
	var worn: Dictionary = hero.get("artifacts", {})
	if worn.values().has(artifact_id):
		return GameState.artifact_price(artifact_id)
	var worst := -1
	for sl: String in GameState.artifact_slots(artifact_id):
		if not worn.has(sl):
			return 0
		var v := GameState.artifact_price(worn[sl])
		if worst < 0 or v < worst:
			worst = v
	return maxi(0, worst)


## Before a march: cast a map power if it saves the hero a good part of a day. A march
## power when the goal lies beyond today's march and within it after the cast; a
## teleport to the explored hex nearest the goal when that shortens the way by at least
## "teleport_min_gain". The leader of the army keeps "pp_keep" of its points for battle.
## Returns the step to show ({} when nothing was cast).
func _cast_for(hero: Dictionary, plan: Dictionary, dist: Dictionary) -> Dictionary:
	if not bool(cfg.get("map_powers", false)) or bool(plan.get("wait", false)):
		return {}
	var goal: Vector2i = plan["cell"]
	var cost: int = int(dist.get(goal, 0))
	var left: int = int(hero["move_left"])
	var keep := 0
	if hero["id"] == _main_id:
		keep = int(ceil(float(Powers.max_points(hero)) * float(cfg.get("pp_keep", 0.5))))
	for power_id: String in Powers.map_powers(hero):
		if gs.can_cast_map_power(hero, power_id) != "" or Powers.points(hero) - Powers.cost(power_id) < keep:
			continue
		var fx := Powers.map_fx(power_id)
		var from: Vector2i = hero["pos"]
		match String(fx["type"]):
			"march":
				if cost > left and cost <= left + int(fx["move"]) and gs.cast_map_power(hero, power_id) == "":
					_note("%s calls on %s." % [hero["name"], GameData.powers[power_id]["name"]])
					return {"kind": "power", "hero_id": hero["id"], "power": power_id, "from": from, "to": from, "events": [], "why": plan.get("why", "")}
			"teleport":
				var to_goal: Dictionary = _flood(goal, _static)["dist"]
				var best := GameState.NOWHERE
				var best_cost := cost - int(val.get("teleport_min_gain", 6))
				for c: Vector2i in gs.map_power_cells(hero, power_id):
					if to_goal.has(c) and int(to_goal[c]) < best_cost and not _stops.has(c):
						best = c
						best_cost = int(to_goal[c])
				if best != GameState.NOWHERE and gs.cast_map_power(hero, power_id, best) == "":
					_seen_dirty = true
					_note("%s steps through %s." % [hero["name"], GameData.powers[power_id]["name"]])
					return {"kind": "power", "hero_id": hero["id"], "power": power_id, "from": from, "to": best, "events": [], "why": plan.get("why", "")}
	return {}


# --- Heroes: who goes first --------------------------------------------------

static func unit_value(unit_id: String) -> float:
	var u := GameData.unit(unit_id)
	var v := Balance.value(u.get("cost", {}))
	return v if v > 0.0 else float(u.get("xp", 10)) * 8.0


static func army_value(stacks: Array) -> float:
	var v := 0.0
	for s in stacks:
		v += float(s["count"]) * unit_value(s["unit"])
	return v


func _force(hero: Dictionary) -> float:
	return army_value(hero["army"]) + float(hero["level"]) * float(val["hero_level_value"])


func _pick_main() -> void:
	_main_id = -1
	var best := -1.0
	for h in gs.heroes_of(me):
		var f := _force(h)
		if f > best:
			best = f
			_main_id = h["id"]


## Other heroes standing in a stronghold go first, so the main hero finds the gate free.
func _order_heroes() -> void:
	_pick_main()
	var heroes: Array = gs.heroes_of(me)
	var rank := func(h: Dictionary) -> int:
		if h["id"] == _main_id:
			return 1
		var t = gs.town_at(h["pos"])
		return 0 if t != null and t["owner"] == me else 2
	heroes.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	_heroes = heroes.map(func(h): return h["id"])


# --- What it knows -----------------------------------------------------------

## What this player sees right now, worked out once after each change.
func _seen() -> Dictionary:
	if _seen_dirty:
		_seen_dirty = false
		_visible = gs.visible_cells(me)
		for h in gs.data["heroes"]:
			if h["alive"] and gs.is_foe(me, h["owner"]) and _visible.has(h["pos"]):
				_met[h["id"]] = h["pos"]
	return _visible


## True for an enemy hero in sight, or seen earlier this turn and still where it stood.
## Nobody else moves during this player's turn, so a hero that one step took out of
## sight is still there, as a person would remember. Without this a hero told to defend
## forgot the order with the step that hid the enemy, turned back to its old goal, saw
## the enemy again, and spent its whole day walking between two hexes (decision 0039).
func _known_foe(h: Dictionary) -> bool:
	if not h["alive"] or not gs.is_foe(me, h["owner"]):
		return false
	return _visible.has(h["pos"]) or (_met.has(h["id"]) and _met[h["id"]] == h["pos"])


func _look() -> void:
	_explored = gs.player(me)["explored"]
	_seen()
	_income = gs.daily_income(me)
	_stops = {}
	_static = {}
	# What ends a march here is what ends one in GameState._is_stop. The ruins of a purged
	# lair stop nobody: a pass whose guards are beaten is a way through, for it as well.
	for o in gs.data["objects"]:
		var standing = gs.object_at(o["pos"])
		if standing != null and not gs._is_ruin(standing):
			_static[o["pos"]] = STOP
	for t in gs.data["towns"]:
		_static[t["pos"]] = STOP
	_stops = _static.duplicate()
	for h in gs.data["heroes"]:
		if not h["alive"]:
			continue
		if gs.allied(me, h["owner"]):
			_stops[h["pos"]] = OWN_HERO   # its own and its allies' heroes: nobody walks into them
		elif _known_foe(h):
			_stops[h["pos"]] = STOP
	# Roaming bands in sight end a march as a hero does (decision 0049). The computer
	# remembers each band it has seen, as a person would, and where its lair is.
	for b in gs.data.get("bands", []):
		if _visible.has(b["pos"]):
			_stops[b["pos"]] = STOP
			var seen_bands: Dictionary = gs.player(me).get("bands_seen", {})
			seen_bands[int(b["id"])] = true
			gs.player(me)["bands_seen"] = seen_bands
	# How far everything is from home and from the enemy, as far as the land is known.
	var mine: Array = []
	var theirs: Array = []
	for t in gs.data["towns"]:
		if t["owner"] == me:
			mine.append(t["pos"])
		elif gs.allied(me, t["owner"]):
			_stops[t["pos"]] = OWN_HERO   # an ally's stronghold is not to be walked into
		elif _explored.has(t["pos"]):
			theirs.append(t["pos"])
	var key := hash([_explored.size(), mine, theirs, _static.size()])
	if key != _dist_key:
		_dist_key = key
		_foe_fields = {}
		_town_fields = {}
		_home_dist = {}
		for t in gs.towns_of(me):
			var d: Dictionary = _flood(t["pos"], _static)["dist"]
			_town_fields[t["id"]] = d
			for c in d:
				if not _home_dist.has(c) or int(d[c]) < int(_home_dist[c]):
					_home_dist[c] = d[c]
		_foe_dist = _nearest(theirs)


## March cost from the nearest of `starts` to every known cell.
func _nearest(starts: Array) -> Dictionary:
	var out := {}
	for start: Vector2i in starts:
		var d: Dictionary = _flood(start, _static)["dist"]
		for c in d:
			if not out.has(c) or int(d[c]) < int(out[c]):
				out[c] = d[c]
	return out


## March cost from an enemy hero in sight to every cell, over the land this player knows.
func _foe_field(e: Dictionary) -> Dictionary:
	var key := [e["id"], e["pos"]]
	if not _foe_fields.has(key):
		_foe_fields[key] = _flood(e["pos"], _static)["dist"]
	return _foe_fields[key]


## Enemy heroes in sight, and those seen earlier this turn (see _known_foe).
func _enemies_in_sight() -> Array:
	var out: Array = []
	for h in gs.data["heroes"]:
		if _known_foe(h):
			out.append(h)
	return out


## Changes when something worth a new plan comes into view: a map object, a
## stronghold, an enemy hero.
func _knowledge_sig() -> int:
	var explored: Dictionary = gs.player(me)["explored"]
	var seen := _seen()
	var parts: Array = []
	for o in gs.data["objects"]:
		if explored.has(o["pos"]):
			parts.append(o["id"])
	for t in gs.data["towns"]:
		if explored.has(t["pos"]):
			parts.append([t["id"], t["owner"], seen.has(t["pos"])])
	for h in gs.data["heroes"]:
		if _known_foe(h):
			parts.append([h["id"], h["pos"]])
	return hash(parts)


## Cheapest march cost from `start` to every cell this player knows a way to, counted
## the way GameState.find_path counts: whatever is in `stops` ends a path (pass _stops
## for a hero's own march, _static to ignore heroes). Only explored land is used, and
## only heroes in sight are in the way, so the shroud keeps its secrets.
func _flood(start: Vector2i, stops: Dictionary) -> Dictionary:
	if _adj.is_empty():
		for y in gs.height():
			for x in gs.width():
				var cell := Vector2i(x, y)
				var around: Array = []
				for n: Vector2i in Hex.neighbors(cell):
					var c := gs.move_cost(n)
					if c >= 0:
						around.append(n)
						around.append(c)
				_adj[cell] = around
	var dist := {start: 0}
	var prev := {}
	var buckets: Array = [[start]]
	var at := 0
	while at < buckets.size():
		var bucket: Array = buckets[at]
		var i := 0
		while i < bucket.size():
			var cur: Vector2i = bucket[i]
			i += 1
			if int(dist[cur]) != at or (cur != start and stops.has(cur)):
				continue
			var near: Array = _adj[cur]
			for k in range(0, near.size(), 2):
				var n: Vector2i = near[k]
				if not _explored.has(n) or int(stops.get(n, 0)) == OWN_HERO:
					continue
				var nd: int = at + int(near[k + 1])
				if not dist.has(n) or nd < int(dist[n]):
					dist[n] = nd
					prev[n] = cur
					while buckets.size() <= nd:
						buckets.append([])
					buckets[nd].append(n)
		at += 1
	return {"dist": dist, "prev": prev}


func _path_to(field: Dictionary, start: Vector2i, target: Vector2i) -> Array:
	var prev: Dictionary = field["prev"]
	var path: Array = []
	var cur := target
	while cur != start:
		if not prev.has(cur):
			return []
		path.push_front(cur)
		cur = prev[cur]
	return path


## The outcome to expect from a battle, cached by what decides it (armies, heroes,
## walls), so the same question is simulated once.
func _forecast(battle: Dictionary) -> Dictionary:
	var sims := int(cfg["forecast_sims"])
	var parts: Array = [battle["context"], sims]
	var total := 0
	for side_key in ["attacker", "defender"]:
		var side: Dictionary = battle[side_key]
		parts.append(side["stacks"])
		parts.append(side.get("defense_bonus", 0))
		for s in side["stacks"]:
			total += int(s["count"])
		var hero = side.get("hero")
		if hero == null:
			parts.append(0)
		else:
			var h: Dictionary = hero.duplicate()
			for k in ["id", "name", "pos", "move_left", "visited", "xp", "offer", "pending_levels", "army"]:
				h.erase(k)
			parts.append(h)
	var key := "%d:%d" % [hash(parts), total]
	if not _forecasts.has(key):
		if _forecasts.size() > 5000:
			_forecasts.clear()
		_forecasts[key] = GameState.battle_forecast(battle, sims)
	return _forecasts[key]


# --- Heroes: what to do next -------------------------------------------------

## Picks the acting hero's next goal: the best value for the march it costs.
## Returns {"cell", "path", "value", "why", ...} or {} when nothing is worth doing.
func _decide(hero: Dictionary) -> Dictionary:
	_look()
	var here: Vector2i = hero["pos"]
	var is_main: bool = hero["id"] == _main_id
	var town_here = gs.town_at(here)
	if town_here != null and town_here["owner"] != me:
		town_here = null
	if town_here != null:
		var saving: Dictionary = {} if _threats.has(town_here["id"]) else _next_want(town_here).get("cost", {})
		_visit_vault(hero, town_here, saving)
	if town_here != null and is_main:
		_muster(hero, town_here)
	var move_max: int = maxi(1, int(HeroStats.compute(hero)["move"]))
	var field := _flood(here, _stops)
	var dist: Dictionary = field["dist"]
	_goal_dist = dist
	if _make_room.has(hero["id"]) and town_here != null:
		# The main hero is needed inside these walls: step out of the gate.
		_make_room.erase(hero["id"])
		var out := _step_outside(here, dist)
		if not out.is_empty():
			return out
	var my_value := army_value(hero["army"])
	var cands: Array = []

	var guard_town = null
	if _defenders.has(hero["id"]):
		guard_town = gs.town_by_id(_defenders[hero["id"]])
	var holding: bool = guard_town != null and guard_town["pos"] == here

	_add_hero_targets(cands, hero, dist, move_max, my_value)
	var predators: Array = []
	var zone := {}
	if not holding:
		if guard_town != null:
			cands.append({"cell": guard_town["pos"], "value": float(val["defend"]), "safe_spot": true, "why": "hurries to defend the %s" % guard_town["name"]})
		_add_town_targets(cands, hero, dist, my_value)
		_add_object_targets(cands, hero, dist, my_value)
		_add_band_targets(cands, hero, dist, my_value)
		_add_home_targets(cands, hero, dist, my_value)
		_add_frontier_targets(cands, hero, dist, my_value)
		if bool(cfg["caution"]):
			predators = _predators(hero)
			zone = _band_zone(hero)
			if _in_danger(here, predators):
				for t in gs.towns_of(me):
					cands.append({"cell": t["pos"], "value": float(val["retreat"]), "safe_spot": true, "why": "falls back to the %s" % t["name"]})

	# The hero told to hold a stronghold may strike the enemy that threatens it instead,
	# when it can catch and beat that enemy (the hero targets above): that defends the
	# walls as well as standing on them, and does not send a far stronger army home to
	# wait for a foe that will never knock (decision 0039).
	if guard_town != null and _threats.has(guard_town["id"]):
		var threat_id: int = _threats[guard_town["id"]]["enemy"]["id"]
		for c: Dictionary in cands:
			if int(c.get("hero_id", -1)) == threat_id:
				c["value"] = maxf(float(c["value"]), float(val["defend"]))
	# The main hero keeps close to home until it marches on the enemy.
	var leash := float(cfg["leash_days"]) * move_max if is_main else 0.0
	var best := {}
	var best_score := 0.0
	var blocked: Dictionary = _blocked.get(hero["id"], {})
	for cand: Dictionary in cands:
		var cell: Vector2i = cand["cell"]
		if cell == here or blocked.has(cell) or not dist.has(cell):
			continue
		var score := float(cand["value"]) / (1.0 + float(dist[cell]) / move_max)
		var free: bool = bool(cand.get("safe_spot", false)) or bool(cand.get("far_ok", false))
		if not bool(cand.get("safe_spot", false)) and zone.has(cell):
			continue   # a roaming band that would beat the hero could fall upon it there (decision 0049)
		if not bool(cand.get("safe_spot", false)) and _in_danger(cell, predators):
			score *= float(val["danger_factor"])
		if leash > 0.0 and not free and float(_home_dist.get(cell, 0)) > leash:
			score *= float(val["leash_factor"])
		if score > best_score:
			best = cand
			best_score = score
	if best.is_empty():
		# Nothing to do. A lesser hero idling in the stronghold steps outside, so the
		# main hero can come in for troops and a new hero can be hired.
		if not holding and town_here != null and not is_main:
			return _step_outside(here, dist)
		return {}
	best["path"] = _path_to(field, here, best["cell"])
	best["zone"] = zone
	return best


func _step_outside(here: Vector2i, dist: Dictionary) -> Dictionary:
	for n: Vector2i in Hex.neighbors(here):
		if dist.has(n) and not _stops.has(n):
			return {"cell": n, "path": [n], "value": 0.0, "why": "makes room in the stronghold"}
	return {}


## Enemy heroes in sight (or seen this turn) that can be caught today or tomorrow and beaten.
func _add_hero_targets(cands: Array, hero: Dictionary, dist: Dictionary, move_max: int, my_value: float) -> void:
	for e in _enemies_in_sight():
		var pos: Vector2i = e["pos"]
		if not dist.has(pos) or int(dist[pos]) > int(hero["move_left"]) + move_max:
			continue
		var pv := gs.battle_preview(hero, pos)
		if pv.is_empty() or pv["context"] != "field":
			continue   # a hero inside a stronghold is a siege, weighed with the strongholds
		var f := _forecast(pv)
		if float(f["safe"]) < float(cfg["min_safe"]):
			continue
		var gain := army_value(e["army"]) * float(val["kill_army"]) + float(val["kill_hero"]) + float(e["level"]) * float(val["kill_hero_per_level"])
		var value := gain - float(f["losses"]) * my_value * float(val["loss_weight"])
		if value >= float(val["min_fight_value"]):
			cands.append({"cell": pos, "value": value, "fight": true, "far_ok": true, "odds": "safe", "odds_min": float(cfg["min_safe"]), "hero_id": e["id"], "why": "attacks %s" % e["name"]})


## Strongholds of other players. Any hero walks into an empty one or storms one it
## expects to take. The main hero also marches over for a look when its army has grown
## since the last look, and if only everything it has at home would tip the fight, it
## goes back for every blade first ("all in").
func _add_town_targets(cands: Array, hero: Dictionary, dist: Dictionary, my_value: float) -> void:
	var day: int = gs.data["day"]
	var early := day < int(cfg["no_assault_before_day"])
	var mem := _mem()
	var scouted: Dictionary = mem["scouted"]
	var all_in := _all_in()
	var is_main: bool = hero["id"] == _main_id
	for town in gs.data["towns"]:
		var pos: Vector2i = town["pos"]
		if not gs.is_foe(me, town["owner"]) or not _explored.has(pos) or not dist.has(pos):
			continue
		if early and int(town["owner"]) >= 0:
			continue   # a player's stronghold waits; a neutral one is a prize like a lair
		var tid := str(town["id"])
		var last: bool = int(town["owner"]) >= 0 and gs.towns_of(town["owner"]).size() == 1
		var prize := float(val["last_town"]) if last else float(val["town"])
		if _visible.has(pos):
			var pv := gs.battle_preview(hero, pos)
			if pv.is_empty():
				cands.append({"cell": pos, "value": prize, "far_ok": true, "town_id": town["id"], "why": "walks into the undefended %s" % town["name"]})
				continue
			var need := assault_odds()
			var win := float(_forecast(pv)["win"])
			if win >= need:
				cands.append({"cell": pos, "value": prize * win, "fight": true, "far_ok": true, "odds": "win", "odds_min": need, "town_id": town["id"], "why": "storms the %s" % town["name"]})
				continue
			if not is_main:
				continue
			scouted[tid] = {"day": day, "force": my_value}
			if String(all_in.get("town", "")) == tid and bool(all_in.get("mustered", false)):
				mem.erase("all_in")   # every blade was not enough after all
				all_in = {}
			elif all_in.is_empty():
				var full := _full_force(hero)
				if army_value(full) >= my_value * 1.15:
					var trial := pv.duplicate(true)
					trial["attacker"]["stacks"] = full
					if float(_forecast(trial)["win"]) >= need:
						all_in = {"town": tid, "until": day + 8, "mustered": false}
						mem["all_in"] = all_in
						_note("%s has seen the %s: with every blade from home it can be taken." % [hero["name"], town["name"]])
		elif is_main:
			if String(all_in.get("town", "")) == tid:
				if bool(all_in.get("mustered", false)):
					cands.append({"cell": pos, "value": float(val["town"]), "far_ok": true, "town_id": town["id"], "why": "marches on the %s with everything" % town["name"]})
			elif all_in.is_empty() and my_value >= float(cfg["assault_min_value"]):
				var seen: Dictionary = scouted.get(tid, {})
				if seen.is_empty() or my_value >= float(seen["force"]) * 1.25 or day - int(seen["day"]) >= 7:
					cands.append({"cell": pos, "value": float(val["scout_town"]), "far_ok": true, "town_id": town["id"], "why": "marches on the %s" % town["name"]})


## True once the computer knows a foe's stronghold and may storm it: from then on its main
## army does not go after what the monsters' months bring back (decision 0049).
func _at_war() -> bool:
	if int(gs.data["day"]) < int(cfg["no_assault_before_day"]):
		return false
	for t in gs.data["towns"]:
		if int(t["owner"]) >= 0 and gs.is_foe(me, int(t["owner"])) and _explored.has(t["pos"]):
			return true
	return false


## The share of forecast battles it must win before storming a stronghold. It grows
## bolder each week after the third, so two cautious sides do not wait forever.
func assault_odds() -> float:
	var bolder := float(cfg["boldness_per_week"]) * maxf(0.0, float(gs.week() - 3))
	return maxf(float(val["min_win_floor"]), float(cfg["min_win_assault"]) - bolder)


## The standing decision to gather everything and storm one stronghold:
## {"town": id as text, "until": day, "mustered": bool}, or {} when there is none.
func _all_in() -> Dictionary:
	var mem := _mem()
	var plan: Dictionary = mem.get("all_in", {})
	if not plan.is_empty() and int(gs.data["day"]) > int(plan["until"]):
		mem.erase("all_in")
		return {}
	return plan


## The largest army the hero could lead if it took the best of everything: its own
## troops, every garrison, and what the strongholds can still buy today.
func _full_force(hero: Dictionary) -> Array:
	var total := {}
	for s in hero["army"]:
		total[s["unit"]] = int(total.get(s["unit"], 0)) + int(s["count"])
	for town in gs.towns_of(me):
		for s in town["garrison"]:
			total[s["unit"]] = int(total.get(s["unit"], 0)) + int(s["count"])
		var buy := _affordable_recruits(town)
		for u in buy:
			total[u] = int(total.get(u, 0)) + int(buy[u])
	var units: Array = total.keys()
	units.sort_custom(func(a, b): return float(total[a]) * unit_value(a) > float(total[b]) * unit_value(b))
	var out: Array = []
	for u in units.slice(0, int(GameData.world["max_stacks"])):
		out.append({"unit": u, "count": total[u]})
	return out


## Map objects it has found: sites to capture, caches, shrines, lairs it can clear,
## and anything of a kind it does not know (visited once per hero).
func _add_object_targets(cands: Array, hero: Dictionary, dist: Dictionary, my_value: float) -> void:
	for o in gs.data["objects"]:
		var pos: Vector2i = o["pos"]
		if not _explored.has(pos) or not dist.has(pos) or pos == hero["pos"] or not is_same(gs.object_at(pos), o):
			continue
		var worth := _object_worth(hero, o)
		if worth <= 0.0:
			continue
		if int(o.get("retaken", 0)) > 0 and hero["id"] == _main_id and _at_war():
			continue   # a lair the month filled again does not keep the main army from the war (decision 0049)
		var cand := {"cell": pos, "value": worth, "why": "takes the %s" % GameData.object_def(o["type"])["name"]}
		var pv := gs.battle_preview(hero, pos)
		if not pv.is_empty():
			if pv["context"] != "lair":
				continue   # an enemy hero stands on it; that fight is weighed with the heroes
			var f := _forecast(pv)
			if float(f["safe"]) < float(cfg["min_safe_lair"]) or float(f["losses"]) > float(cfg["max_losses"]):
				continue
			var xp := 0.0
			for g in pv["defender"]["stacks"]:
				xp += float(g["count"]) * float(GameData.unit(g["unit"]).get("xp", 0))
			cand["value"] = worth + xp * float(val["xp"]) - float(f["losses"]) * my_value * float(val["loss_weight"])
			if float(cand["value"]) < float(val["min_fight_value"]):
				continue
			cand["fight"] = true
			cand["odds"] = "safe"
			cand["odds_min"] = float(cfg["min_safe_lair"])
			cand["why"] = "purges the %s" % GameData.object_def(o["type"])["name"]
		cands.append(cand)


## Roaming bands in sight (decision 0049). One that would fight is weighed like a lair with
## no spoils: its experience against the troops it costs, and more for each of this player's
## sites in its reach (it tears their banners down). One that offers to join is free troops.
## One that would flee is not worth the walk.
func _add_band_targets(cands: Array, hero: Dictionary, dist: Dictionary, my_value: float) -> void:
	var leash := int(Bands.cfg().get("leash", 4))
	for b in gs.data.get("bands", []):
		var pos: Vector2i = b["pos"]
		if not _seen().has(pos) or not dist.has(pos):
			continue
		var kind := Bands.offer_kind(gs, hero, b)
		if kind == "join":
			cands.append({"cell": pos, "value": army_value(b["guards"]) * float(val["band_join_share"]), "why": "takes the %s into its army" % Bands.name_of(b)})
			continue
		if kind == "flee":
			continue
		var pv := gs.battle_preview(hero, pos)
		if pv.is_empty():
			continue
		var f := _forecast(pv)
		if float(f["safe"]) < float(cfg["min_safe_lair"]) or float(f["losses"]) > float(cfg["max_losses"]):
			continue
		var xp := 0.0
		for g in pv["defender"]["stacks"]:
			xp += float(g["count"]) * float(GameData.unit(g["unit"]).get("xp", 0))
		var nuisance := 0.0
		for o in gs.data["objects"]:
			if int(o.get("owner", -1)) == me and Hex.distance(o["pos"], b["home_pos"]) <= leash + 1:
				nuisance += float(val["band_nuisance"])
		if nuisance <= 0.0 and hero["id"] == _main_id and _at_war():
			continue   # the main army hunts a band only when it troubles its own land
		var value := xp * float(val["xp"]) + nuisance - float(f["losses"]) * my_value * float(val["loss_weight"])
		if value < float(val["min_fight_value"]):
			continue
		cands.append({"cell": pos, "value": value, "fight": true, "odds": "safe", "odds_min": float(cfg["min_safe_lair"]),
			"why": "hunts down the %s" % Bands.name_of(b)})


## What visiting a map object is worth to this hero, fights aside. 0 = nothing to gain.
func _object_worth(hero: Dictionary, o: Dictionary) -> float:
	var def := GameData.object_def(o["type"])
	match String(def.get("kind", "")):
		"site":
			if gs.allied(me, int(o.get("owner", -1))):
				return 0.0   # its own, or an ally's
			var per_day := 0.0
			var income: Dictionary = def.get("income", {})
			for k in income:
				var v := float(income[k]) * float(Balance.RESOURCE_VALUE.get(k, 100.0))
				if float(_income.get(k, 0)) <= 0.0:
					v *= float(val["scarce_factor"])   # the first source of a resource opens new tiers
				per_day += v
			var worth := per_day * float(val["horizon_days"]) * _hold_factor(o["pos"])
			return worth * float(val["enemy_site_factor"]) if int(o.get("owner", -1)) >= 0 else worth
		"cache":
			return 0.0 if bool(o.get("cleared", false)) else _loot_worth(o.get("loot", {"req": 1000}))
		"shrine":
			if o.get("visited", []).has(hero["id"]):
				return 0.0
			var worth := float(def.get("xp", 0)) * float(val["xp"])
			var bonus: Dictionary = def.get("bonus", {})
			for k in bonus:
				worth += float(bonus[k]) * float(val["stat_point"])
			return worth
		"lair":
			return 0.0 if bool(o.get("cleared", false)) else maxf(1.0, _loot_worth(o.get("loot", {})))
		"school":
			if o.get("visited", []).has(hero["id"]) or gs.place_options(_at(hero, o), o).is_empty():
				return 0.0
			var need := HeroStats.xp_for_level(int(hero["level"]) + 1) - int(hero["xp"])
			return maxf(0.0, float(need) * float(val["xp"]) - Balance.value(def.get("level_cost", {})))
		"blessing":
			var left := gs.week() * 7 - int(gs.data["day"]) + 1
			for b in hero.get("blessings", []):
				if String(b["from"]) == String(o["type"]) and int(b["until"]) >= int(gs.data["day"]):
					return 0.0
			return float(val["blessing_day"]) * float(left)
		"camp":
			var worth := 0.0
			var visitor := _at(hero, o)
			for uid in gs.camp_stock(o, visitor).duplicate():
				worth += float(gs._camp_affordable(visitor, uid, int(gs.camp_stock(o, visitor)[uid]))) * unit_value(uid)
			return worth * float(val["camp_share"])
		"trade":
			return 0.0   # visited on the way only (_use_place)
		"watchtower":
			var cells := {}
			gs._reveal(cells, o["pos"], int(def.get("reveal", 10)))
			var explored: Dictionary = gs.player(me)["explored"]
			var dark := 0
			for c in cells:
				if not explored.has(c):
					dark += 1
			return float(dark) * float(val["reveal_cell"])
		"font":
			if int(o.get("used", {}).get(hero["id"], 0)) == int(gs.data["day"]):
				return 0.0
			return float(Powers.max_points(hero) - Powers.points(hero)) * float(val["pp_point"])
	# A kind of object this code has no name for: worth one visit per hero.
	if _mem()["tried"].has("%d:%d" % [o["id"], hero["id"]]):
		return 0.0
	return float(val["unknown_object"])


## The hero as if it stood on the place, for asking what it could do there.
func _at(hero: Dictionary, o: Dictionary) -> Dictionary:
	var h := hero.duplicate()
	h["pos"] = o["pos"]
	return h


## A site near the enemy's stronghold will not stay taken for long: 1 at equal
## distance from both homes or nearer its own, less the deeper it lies in enemy land.
func _hold_factor(cell: Vector2i) -> float:
	if not _foe_dist.has(cell) or not _home_dist.has(cell):
		return 1.0
	var home := float(_home_dist[cell])
	var foe := float(_foe_dist[cell])
	return clampf(2.0 * foe / maxf(1.0, home + foe), float(val["hold_min"]), 1.0)


func _loot_worth(loot: Dictionary) -> float:
	var v := 0.0
	for k in loot:
		var amount = loot[k]
		if (amount is int or amount is float) and Balance.RESOURCE_VALUE.has(k):
			v += float(amount) * float(Balance.RESOURCE_VALUE[k])
		else:
			v += float(val["unknown_loot"])
	return v


## The main hero goes home when enough troops wait there, when it has decided to
## gather everything for an assault, and when nothing else calls.
func _add_home_targets(cands: Array, hero: Dictionary, dist: Dictionary, my_value: float) -> void:
	if hero["id"] != _main_id:
		return
	var all_in := _all_in()
	var gathering: bool = not all_in.is_empty() and not bool(all_in.get("mustered", false))
	for town in gs.towns_of(me):
		if not dist.has(town["pos"]):
			continue
		if gathering:
			cands.append({"cell": town["pos"], "value": float(val["town"]), "safe_spot": true, "why": "returns to the %s for every blade" % town["name"]})
			continue
		var plan := _muster_plan(hero, town, _affordable_recruits(town), false)
		var gain := float(plan["value"]) - my_value
		if gain >= maxf(float(val["reinforce_min"]), my_value * float(val["reinforce_min_share"])):
			cands.append({"cell": town["pos"], "value": gain * float(val["reinforce_weight"]), "safe_spot": true, "why": "returns to the %s for troops" % town["name"]})
		else:
			cands.append({"cell": town["pos"], "value": 60.0, "safe_spot": true, "why": "returns to the %s" % town["name"]})


## The edge of the known land: the more shroud a step would lift, the better. A hero that
## searches for a stronghold (see _searches) counts that edge for `find_town` more, however
## far from home it lies: somewhere behind it the enemy lives.
func _add_frontier_targets(cands: Array, hero: Dictionary, dist: Dictionary, my_value: float) -> void:
	if _frontier_key != _explored.size():
		_frontier_key = _explored.size()
		_unseen = {}
		_frontier = []
		for c: Vector2i in _explored:
			for n: Vector2i in Hex.neighbors(c):
				if gs.in_bounds(n) and not _explored.has(n):
					_frontier.append(c)
					break
	var frontier: Array = []
	for c: Vector2i in _frontier:
		if dist.has(c) and not _stops.has(c) and c != hero["pos"]:
			frontier.append(c)
	if frontier.is_empty():
		return
	frontier.sort_custom(func(a, b): return int(dist[a]) < int(dist[b]))
	var sight: int = int(HeroStats.compute(hero)["sight"])
	var searching := _searches(hero, my_value)
	for i in mini(frontier.size(), FRONTIER_SAMPLES):
		var c: Vector2i = frontier[i]
		var worth := float(_unseen_around(c, sight)) * float(val["explore_cell"])
		if gs.move_cost(c) == 1:
			worth += float(val["explore_road_bonus"])   # roads lead somewhere
		if searching:
			cands.append({"cell": c, "value": worth + float(val["find_town"]), "far_ok": true, "why": "searches for the enemy's stronghold"})
		else:
			cands.append({"cell": c, "value": worth, "why": "explores"})


## True when `hero` is the one that would march over for a look at a stronghold (the main
## hero, from the day it may, with an army worth the march) and no stronghold of another
## player lies in the land it knows. A person in that place goes looking for one.
## `find_town` at 0 switches the search off.
func _searches(hero: Dictionary, my_value: float) -> bool:
	if float(val.get("find_town", 0.0)) <= 0.0:
		return false
	if hero["id"] != _main_id or int(gs.data["day"]) < int(cfg["no_assault_before_day"]):
		return false
	if my_value < float(cfg["assault_min_value"]) or not _all_in().is_empty():
		return false
	for town in gs.data["towns"]:
		if gs.is_foe(me, town["owner"]) and _explored.has(town["pos"]):
			return false
	return true


func _unseen_around(c: Vector2i, radius: int) -> int:
	var key := (c.x * 1000 + c.y) * 100 + radius
	if not _unseen.has(key):
		_unseen[key] = _count_unseen(c, radius)
	return _unseen[key]


func _count_unseen(c: Vector2i, radius: int) -> int:
	var n := 0
	for y in range(maxi(0, c.y - radius), mini(gs.height(), c.y + radius + 1)):
		for x in range(maxi(0, c.x - radius - 1), mini(gs.width(), c.x + radius + 2)):
			var p := Vector2i(x, y)
			if not _explored.has(p) and Hex.distance(c, p) <= radius:
				n += 1
	return n


## Enemy heroes in sight that would beat this hero where it stands, each as
## {"reach": march cost from the enemy to every cell, "move": what it can march in a day}.
func _predators(hero: Dictionary) -> Array:
	var out: Array = []
	for e in _enemies_in_sight():
		var pv := gs.battle_preview(e, hero["pos"])
		if pv.is_empty() or float(_forecast(pv)["safe"]) < float(val["predator_safe"]):
			continue
		out.append({"reach": _foe_field(e), "move": int(HeroStats.compute(e)["move"])})
	# A roaming band in sight that would beat the hero (decision 0049).
	for b in gs.data.get("bands", []):
		var reach := _band_reach(hero, b)
		if not reach.is_empty():
			out.append({"reach": reach, "move": 0})
	return out


## The cells where roaming band `b` could fall upon `hero` tomorrow morning ({} when it would
## not): in sight, next to any cell it can march to, as far as it hunts from its lair
## (Bands._hunt); seen before but out of sight now, all its hunting ground around its lair.
## Strongholds are safe.
func _band_reach(hero: Dictionary, b: Dictionary) -> Dictionary:
	var in_sight := _seen().has(b["pos"])
	if not in_sight and not gs.player(me).get("bands_seen", {}).has(int(b["id"])):
		return {}
	if Bands.offer_kind(gs, hero, b) != "":
		return {}
	var pv := Bands.battle(gs, hero, b, true)
	if float(_forecast(pv)["win"]) > float(Bands.cfg().get("strike_win", 0.5)):
		return {}
	var hunts := int(Bands.cfg().get("leash", 4)) + 1
	var reach := {}
	if not in_sight:
		for c: Vector2i in Hex.within(b["home_pos"], hunts):
			if gs.in_bounds(c) and gs.town_at(c) == null:
				reach[c] = 0
		return reach
	for c: Vector2i in Bands.reach(gs, b, Bands.roam_points(b)):
		for n: Vector2i in Hex.neighbors(c):
			if gs.town_at(n) == null and Hex.distance(n, b["home_pos"]) <= hunts:
				reach[n] = 0
	return reach


## Every cell where a roaming band in sight could fall upon `hero` tomorrow morning. The
## main hero, who carries the war, is not held back by it (a band is weighed as any danger).
func _band_zone(hero: Dictionary) -> Dictionary:
	var zone := {}
	if not bool(cfg["caution"]) or hero["id"] == _main_id:
		return zone
	for b in gs.data.get("bands", []):
		zone.merge(_band_reach(hero, b))
	return zone


func _path_cost() -> int:
	var total := 0
	for c: Vector2i in _path:
		total += maxi(0, gs.move_cost(c))
	return total


## True if one of `predators` can strike `cell` on its next turn.
func _in_danger(cell: Vector2i, predators: Array) -> bool:
	for p: Dictionary in predators:
		var reach: Dictionary = p["reach"]
		if reach.has(cell) and int(reach[cell]) <= int(p["move"]):
			return true
	return false


# --- Strongholds: troops and defence -----------------------------------------

## Which unit kinds the hero should lead away from this stronghold, out of its own
## army, the garrison and `extra` ({unit: count} still to be bought). Normally the
## field army is every kind of tier "field_min_tier" and up, and the lower tiers hold
## the walls. Where that rule keeps nothing back (level Easy, or no better troops yet)
## the cheapest kind stays as the home guard, unless it is too large a share.
## `all_in` takes the most valuable kinds and leaves no one on purpose.
## Returns {"keep": [unit ids], "value": worth of what it keeps}.
func _muster_plan(hero: Dictionary, town: Dictionary, extra: Dictionary, all_in: bool) -> Dictionary:
	var total := {}
	for s in hero["army"]:
		total[s["unit"]] = int(total.get(s["unit"], 0)) + int(s["count"])
	for s in town["garrison"]:
		total[s["unit"]] = int(total.get(s["unit"], 0)) + int(s["count"])
	for u in extra:
		total[u] = int(total.get(u, 0)) + int(extra[u])
	var worth := {}
	var all := 0.0
	for u: String in total:
		worth[u] = float(total[u]) * unit_value(u)
		all += float(worth[u])
	var units: Array = total.keys()
	units.sort_custom(func(a, b): return float(worth[a]) > float(worth[b]))
	var room := int(GameData.world["max_stacks"])
	var keep: Array = []
	if not all_in:
		var field_tier := int(cfg["field_min_tier"])
		for u: String in units:
			if keep.size() < room and int(GameData.unit(u).get("tier", 1)) >= field_tier:
				keep.append(u)
	if keep.is_empty() or keep.size() == units.size():
		keep = units.slice(0, room)
		if not all_in and keep.size() == units.size() and keep.size() >= 2 and float(worth[keep[-1]]) <= all * float(val["guard_max_share"]):
			keep.pop_back()
	var kept := 0.0
	for u in keep:
		kept += float(worth[u])
	return {"keep": keep, "value": kept}


## The main hero in its own stronghold: buy what can be bought, take the field army,
## leave the home guard. When it has decided to go all in, it takes everything.
func _muster(hero: Dictionary, town: Dictionary) -> void:
	_recruit(town, {})
	var all_in := _all_in()
	var everything: bool = not all_in.is_empty() and not _threats.has(town["id"])
	var keep: Array = _muster_plan(hero, town, {}, everything)["keep"]
	var before := army_value(hero["army"])
	for _i in 40:
		var moved := false
		for i in hero["army"].size():
			if not keep.has(hero["army"][i]["unit"]) and gs.transfer_stack(town, hero, false, i) == "":
				moved = true
				break
		if moved:
			continue
		for i in town["garrison"].size():
			if keep.has(town["garrison"][i]["unit"]) and gs.transfer_stack(town, hero, true, i) == "":
				moved = true
				break
		if not moved:
			break
	if everything:
		all_in["mustered"] = true
	if army_value(hero["army"]) != before:
		_note("%s musters at the %s (army worth %d)." % [hero["name"], town["name"], int(army_value(hero["army"]))])


## Finds strongholds an enemy hero in sight could take soon, and names the hero that
## must hold each: the main hero if it can be there in time or a turn late, otherwise
## the strongest hero that can.
func _plan_defence() -> void:
	_threats = {}
	_defenders = {}
	_make_room = {}
	if _enemies_in_sight().is_empty():
		return
	for town in gs.towns_of(me):
		var threat := _town_threat(town)
		if threat.is_empty():
			continue
		_threats[town["id"]] = threat
		var inside = gs.hero_at(town["pos"])
		var from_town: Dictionary = _town_fields.get(town["id"], {})
		var best = null
		var best_force := -1.0
		var best_late := true
		for h in gs.heroes_of(me):
			if _defenders.has(h["id"]):
				continue
			var turns := 1
			if h["pos"] != town["pos"]:
				# The march there costs what the march from there costs, give or take the two ends.
				var back: int = int(from_town.get(h["pos"], -1))
				if back < 0:
					continue
				var cost: int = maxi(1, back - gs.move_cost(h["pos"]) + gs.move_cost(town["pos"]))
				var move: int = maxi(1, int(HeroStats.compute(h)["move"]))
				turns = 1 if cost <= int(h["move_left"]) else 1 + int(ceil(float(cost - int(h["move_left"])) / move))
			if h["id"] == _main_id and turns <= int(threat["eta"]) + 1:
				best = h
				break
			var late: bool = turns > int(threat["eta"])
			var f := _force(h)
			if best == null or (best_late and not late) or (late == best_late and f > best_force):
				best = h
				best_force = f
				best_late = late
		if best != null:
			_defenders[best["id"]] = town["id"]
			if inside != null and inside["owner"] == me and inside["id"] != best["id"]:
				_make_room[inside["id"]] = true


## The worst enemy hero in sight for this stronghold: one that can reach it within
## "threat_days" turns and would win often enough against what holds it once the
## hero inside (if any) has marched out. "win" is that share, "win_now" the share
## against everything standing there at the moment.
func _town_threat(town: Dictionary) -> Dictionary:
	var worst := {}
	var guard := _home_guard(town)
	for e in _enemies_in_sight():
		var cost: int = int(_foe_field(e).get(town["pos"], -1))
		if cost < 0:
			continue
		var move: int = maxi(1, int(HeroStats.compute(e)["move"]))
		var eta := maxi(1, int(ceil(float(cost) / move)))
		if eta > int(val["threat_days"]):
			continue
		var win_now := 1.0   # nothing defends it: a walk-in
		var win := 1.0
		var pv := gs.battle_preview(e, town["pos"])
		if not pv.is_empty():
			win_now = float(_forecast(pv)["win"])
			win = win_now
			if pv["defender"]["hero"] != null:
				win = 1.0
				if not guard.is_empty():
					var bare := pv.duplicate(true)
					bare["defender"]["hero"] = null
					bare["defender"]["stacks"] = guard
					win = float(_forecast(bare)["win"])
		if win < float(val["threat_min_win"]):
			continue
		if worst.is_empty() or win > float(worst["win"]):
			worst = {"enemy": e, "eta": eta, "win": win, "win_now": win_now}
	return worst


## The troops that hold this stronghold when no hero stands in it: the garrison, or
## what the main hero would leave behind if it mustered and marched out now.
func _home_guard(town: Dictionary) -> Array:
	var here = gs.hero_at(town["pos"])
	if here == null or here["owner"] != me or here["id"] != _main_id:
		return town["garrison"].duplicate(true)
	var keep: Array = _muster_plan(here, town, {}, not _all_in().is_empty())["keep"]
	var left := {}
	for s in here["army"] + town["garrison"]:
		if not keep.has(s["unit"]):
			left[s["unit"]] = int(left.get(s["unit"], 0)) + int(s["count"])
	var out: Array = []
	for u in left:
		out.append({"unit": u, "count": left[u]})
	return out
