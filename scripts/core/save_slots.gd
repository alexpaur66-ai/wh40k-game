class_name SaveSlots
extends RefCounted
## Saved games in slots (decision 0032): named saves the player makes, and autosaves
## made when a person's turn begins, of which the newest AUTOSAVES are kept.
##
## Each slot is two files in `dir`: <id>.tres, the game as GameState.save_to writes it,
## and <id>.info, a small summary (map, day, the sides, the campaign chapter, when it was
## saved) so the load window can list the slots without reading whole games. A save made
## before slots existed (user://hotseat_save.tres) is listed as the slot "legacy".
## A campaign keeps its own save as well (Campaign.save_path); its games can be put in
## slots like any other and load back into the campaign.

const AUTOSAVES := 3
const MAX_NAMED := 24
const LEGACY_ID := "legacy"
const LEGACY_PATH := "user://hotseat_save.tres"

## Where the slots live. Tests point it elsewhere.
static var dir := "user://saves"
## The save made before slots existed. Tests point it elsewhere.
static var legacy_path := LEGACY_PATH


static func path_of(id: String) -> String:
	return legacy_path if id == LEGACY_ID else "%s/%s.tres" % [dir, id]


static func _info_path(id: String) -> String:
	return "%s/%s.info" % [dir, id]


static func _ensure_dir() -> void:
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)


## Saves the game in slot `id` (a new one, or over an old one) under `label`.
static func write(gs: GameState, id: String, label: String, auto := false) -> Error:
	_ensure_dir()
	var err := gs.save_to(path_of(id))
	if err != OK:
		return err
	var info := summary(gs.data)
	info["label"] = label
	info["auto"] = auto
	info["saved_at"] = Time.get_unix_time_from_system()   # with its fraction of a second, so two saves in one second keep their order
	info["build"] = BuildInfo.short()   # optional (decision 0040): which build made the save
	var f := FileAccess.open(_info_path(id), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(var_to_str(info))
	return OK


## A new named save. Returns the id it was given ("" if it could not be written).
static func save_new(gs: GameState, label: String) -> String:
	var id := "save_%d" % int(Time.get_unix_time_from_system())
	var n := 1
	while FileAccess.file_exists(path_of(id)):
		n += 1
		id = "save_%d_%d" % [int(Time.get_unix_time_from_system()), n]
	return id if write(gs, id, label) == OK else ""


## Autosaves the game over the oldest of the AUTOSAVES autosave slots.
static func autosave(gs: GameState) -> Error:
	var oldest := ""
	var oldest_at := -1.0
	for i in AUTOSAVES:
		var id := "auto_%d" % (i + 1)
		var info := read_info(id)
		if info.is_empty():
			oldest = id
			break
		var at := float(info.get("saved_at", 0))
		if oldest == "" or at < oldest_at:
			oldest = id
			oldest_at = at
	var day := int(gs.data.get("day", 1))
	var who := String(gs.current_player().get("name", ""))
	return write(gs, oldest, "Autosave: day %d, %s" % [day, who], true)


## What a slot holds, from its .info file ({} when there is none or it is damaged).
static func read_info(id: String) -> Dictionary:
	var p := _info_path(id)
	if not FileAccess.file_exists(p):
		return {}
	var parsed = str_to_var(FileAccess.get_file_as_string(p))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## Every slot, newest first: the summary of each with "id", "label", "auto", "saved_at"
## and "problem" ("" if it loads, otherwise why it cannot).
static func list() -> Array:
	var out: Array = []
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".tres"):
				continue
			var id := f.get_basename()
			var info := read_info(id)
			if info.is_empty():
				info = _info_from_save(id)
			info["id"] = id
			info["problem"] = GameState.save_problem(path_of(id))
			out.append(info)
	if FileAccess.file_exists(legacy_path):
		var info := _info_from_save(LEGACY_ID)
		info["id"] = LEGACY_ID
		info["label"] = "Saved game"
		info["problem"] = GameState.save_problem(legacy_path)
		out.append(info)
	out.sort_custom(func(a, b): return float(a.get("saved_at", 0)) > float(b.get("saved_at", 0)))
	return out


## The newest slot that loads ({} if there is none).
static func newest() -> Dictionary:
	for info in list():
		if String(info["problem"]) == "":
			return info
	return {}


static func named_count() -> int:
	return list().filter(func(i): return not bool(i.get("auto", false)) and String(i["id"]) != LEGACY_ID).size()


static func problem(id: String) -> String:
	return GameState.save_problem(path_of(id))


static func load_slot(id: String) -> GameState:
	return GameState.load_from(path_of(id))


static func remove(id: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path_of(id)))
	if id != LEGACY_ID:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_info_path(id)))


## A slot without an .info file (the old save, or one whose summary was lost): read the
## game itself, if it can be read.
static func _info_from_save(id: String) -> Dictionary:
	var p := path_of(id)
	var info := {"label": "Saved game", "auto": id.begins_with("auto_"),
		"saved_at": int(FileAccess.get_modified_time(p))}
	var parsed = str_to_var(FileAccess.get_file_as_string(p))
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("players"):
		info.merge(summary(parsed))
	return info


## What the load window shows of a game: {"map_name", "day", "week", "players": [{"name",
## "faction", "ai", "alive", "team"}], "current" (whose turn), "campaign" (the chapter's
## heading, or ""), "winner" (-1 while the game goes on). A summary written before teams
## has no "team": each player is then alone.
static func summary(d: Dictionary) -> Dictionary:
	var players: Array = []
	for i in d.get("players", []).size():
		var p: Dictionary = d["players"][i]
		players.append({"name": String(p.get("name", "")), "faction": String(p.get("faction", "")),
			"ai": String(p.get("ai", "")), "alive": bool(p.get("alive", true)), "team": int(p.get("team", i))})
	var day := int(d.get("day", 1))
	var chapter := ""
	if d.has("campaign") and typeof(d["campaign"]) == TYPE_DICTIONARY and d["campaign"].has("chapter"):
		chapter = Campaign.chapter_heading(d["campaign"])
	return {"map_name": String(d.get("map_name", "")), "day": day, "week": (day - 1) / 7 + 1,
		"players": players, "current": int(d.get("current", 0)), "campaign": chapter,
		"winner": int(d.get("winner", -1))}


## "11 Dec, 21:40" in the PC's own time.
static func when_text(unix: int) -> String:
	if unix <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t := Time.get_datetime_dict_from_unix_time(unix + bias)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s, %02d:%02d" % [int(t["day"]), months[int(t["month"]) - 1], int(t["hour"]), int(t["minute"])]
