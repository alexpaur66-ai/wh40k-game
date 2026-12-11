class_name FeedbackFiles
extends RefCounted
## The files of F8 feedback and the self-test (decision 0040): where they go, what a note
## holds, where the player was, the scrubbing that keeps the PC's user name, its paths and
## the players' own names out, and the zip that "Send feedback" packs. The F8 key and its
## panel are the Feedback autoload's (feedback.gd); the tour is SelfTest's.

const KINDS := [["bug", "Bug"], ["looks", "Looks wrong"], ["idea", "Idea"]]
## How many of the game's last log lines a note keeps.
const LOG_LINES := 300

## Where the notes, the self-test reports and the packed zips go. Tests point it elsewhere.
static var dir := "user://feedback"
## The feedback folder, never anywhere outside the game's own user folder.
static func base() -> String:
	return dir if dir.begins_with("user://") else "user://feedback"


## Whether a finished zip opens its folder on the PC. Tests turn it off.
static var open_folders := true
## The game's own record of what it printed and every error, since it started.
static var game_log: GameLog = null


## Keeps the last LOG_LINES lines the game printed, and every error with where it came
## from. The engine calls it from any thread.
class GameLog:
	extends Logger
	var lines: PackedStringArray = []
	var errors: Array = []   # {"msec", "kind", "where", "what"}
	var _lock := Mutex.new()

	func _log_message(message: String, _error: bool) -> void:
		_lock.lock()
		for l in message.strip_edges(false, true).split("\n"):
			lines.append(l)
		if lines.size() > LOG_LINES:
			lines = lines.slice(lines.size() - LOG_LINES)
		_lock.unlock()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind: String = ["error", "warning", "script error", "shader error"][clampi(error_type, 0, 3)]
		var what := rationale if rationale != "" else code
		var where := "%s:%d (%s)" % [file, line, function]
		_lock.lock()
		errors.append({"msec": Time.get_ticks_msec(), "kind": kind, "where": where, "what": what})
		if errors.size() > 500:
			errors = errors.slice(errors.size() - 500)
		lines.append("%s: %s  at %s" % [kind.to_upper(), what, where])
		if lines.size() > LOG_LINES:
			lines = lines.slice(lines.size() - LOG_LINES)
		_lock.unlock()

	func snapshot() -> Dictionary:
		_lock.lock()
		var out := {"lines": lines.duplicate(), "errors": errors.duplicate(true)}
		_lock.unlock()
		return out

	## Script errors since `msec` (Time.get_ticks_msec()).
	func script_errors_since(msec: int) -> Array:
		_lock.lock()
		var out: Array = errors.filter(func(e): return int(e["msec"]) >= msec and String(e["kind"]) == "script error")
		_lock.unlock()
		return out


## Starts keeping the game's log (once; the Feedback autoload does it when the game starts).
static func ensure_log() -> void:
	if game_log == null:
		game_log = GameLog.new()
		OS.add_logger(game_log)


## Script errors since `msec` (Time.get_ticks_msec()), each {"msec", "kind", "where", "what"}.
static func script_errors_since(msec: int) -> Array:
	return game_log.script_errors_since(msec) if game_log != null else []


## Every error and warning since `msec`.
static func errors_since(msec: int) -> Array:
	if game_log == null:
		return []
	return (game_log.snapshot()["errors"] as Array).filter(func(e): return int(e["msec"]) >= msec)


## The picture on screen now (null without a screen, as in the headless tests).
static func screenshot(vp: Viewport) -> Image:
	if vp == null or DisplayServer.get_name() == "headless":
		return null
	var tex := vp.get_texture()
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return null
	if img.get_width() > 2560:   # a 4K screen: halved, the note stays small enough to send
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	return img


## The game's main node: the current scene in the game, the node the tests put under the root.
static func main_node(tree: SceneTree) -> Node:
	var m := tree.current_scene
	if m != null and "gs" in m and "overlay" in m:
		return m
	for c in tree.root.get_children():
		if "gs" in c and "overlay" in c and c.has_method("show_setup"):
			return c
	return null


## Writes one note's folder: screenshot.png, note.txt, game.tres (when there is a game) and
## log.txt. Returns its path ("" if it could not be written).
static func write_folder(kind: String, text: String, shot: Image, place: Dictionary, save_text: String) -> String:
	var folder := "%s/note-%s-%s" % [base(), time_tag(), kind]
	var n := 1
	while DirAccess.dir_exists_absolute(folder):
		n += 1
		folder = "%s/note-%s-%s-%d" % [base(), time_tag(), kind, n]
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return ""
	var lines: Array = [BuildInfo.stamp(), "", "Kind: %s" % _kind_name(kind), "Note: %s" % scrub(text.strip_edges()), "Written: %s" % local_time(), ""]
	lines.append("Where the player was:")
	for k in place:
		lines.append("  %s: %s" % [k, scrub(str(place[k]))])
	lines.append("")
	lines.append("Files: %s" % ", ".join(PackedStringArray(["note.txt", "screenshot.png" if shot != null else "(no screenshot: no screen)",
		"game.tres (a copy of the game: put it in the saves folder to load it)" if save_text != "" else "(no game to copy here)", "log.txt"])))
	_write_text(folder + "/note.txt", "\n".join(PackedStringArray(lines)) + "\n")
	if shot != null:
		shot.save_png(folder + "/screenshot.png")
	if save_text != "":
		_write_text(folder + "/game.tres", save_text)
	_write_text(folder + "/log.txt", log_text())
	return folder


static func _kind_name(kind: String) -> String:
	for k in KINDS:
		if k[0] == kind:
			return String(k[1])
	return kind


static func _write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)


## The end of the game's log, and every error it has met since it started, scrubbed. The
## log file the engine keeps (user://logs/godot.log on a PC) is read as well when it can be.
static func log_text() -> String:
	var out: Array = [BuildInfo.stamp(), ""]
	if game_log != null:
		var snap := game_log.snapshot()
		var errs: Array = snap["errors"]
		out.append("Errors since the game started: %d" % errs.size())
		for e in errs.slice(maxi(0, errs.size() - 60)):
			out.append("  [%.1f s] %s: %s  at %s" % [int(e["msec"]) / 1000.0, e["kind"], scrub(String(e["what"])), scrub(String(e["where"]))])
		out.append("")
		out.append("The game's last %d lines:" % (snap["lines"] as PackedStringArray).size())
		for l in snap["lines"]:
			out.append(scrub(l))
	var engine_log := "user://logs/godot.log"
	if FileAccess.file_exists(engine_log):
		var f := FileAccess.open(engine_log, FileAccess.READ)
		if f != null:
			var all := f.get_as_text().split("\n")
			out.append("")
			out.append("The end of the engine's log file:")
			for l in all.slice(maxi(0, all.size() - 120)):
				out.append(scrub(l))
	return "\n".join(PackedStringArray(out)) + "\n"


## "20261211-213045" in the PC's own time, for folder and file names.
static func time_tag() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "%04d%02d%02d-%02d%02d%02d" % [t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"]]


static func local_time() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d %02d:%02d:%02d" % [t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"]]


# --- Where the player was ---------------------------------------------------------------

## Where the player is: the screen and what is open over it, the day, the map, the sides by
## seat (never by their names), a battle's sides, the window and the PC's graphics.
static func where(main: Node) -> Dictionary:
	var out := {}
	out["screen"] = screen_name(main)
	var open := open_windows(main)
	if not open.is_empty():
		out["open over it"] = ", ".join(PackedStringArray(open))
	var gs = main.get("gs") if main != null else null
	if gs != null:
		var d: Dictionary = gs.data
		out["map"] = "%s (%s)" % [d.get("map_name", ""), d.get("map_id", "")]
		out["day"] = "%d (week %d)" % [int(d.get("day", 1)), (int(d.get("day", 1)) - 1) / 7 + 1]
		out["turn of"] = "Player %d" % (int(d.get("current", 0)) + 1)
		var seats: Array = []
		for i in d.get("players", []).size():
			seats.append(seat_text(gs, i))
		out["sides"] = "; ".join(PackedStringArray(seats))
		if Campaign.active(gs):
			out["campaign"] = Campaign.chapter_heading(d["campaign"])
		if gs.is_game_over():
			out["game over"] = "won by Player %d" % (int(d["winner"]) + 1)
	var battle := _battle_on_screen(main)
	if not battle.is_empty():
		out["battle"] = battle
	var win := main.get_window() if main != null and main.is_inside_tree() else null
	if win != null:
		out["window"] = "%dx%d, %s" % [win.size.x, win.size.y, "full screen" if win.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else "windowed"]
	out["frames per second"] = "%d" % int(Engine.get_frames_per_second())
	out["system"] = SelfTest.system_line()
	return out


## One side by its seat: "Player 2: Orks (the computer, Hard), team 1, income 150%".
static func seat_text(gs, i: int) -> String:
	var p: Dictionary = gs.data["players"][i]
	var fac := String(GameData.factions.get(String(p.get("faction", "")), {}).get("name", p.get("faction", "")))
	var who := "a person" if String(p.get("ai", "")) == "" else "the computer, %s" % String(p["ai"])
	var bits: Array = ["Player %d: %s (%s)" % [i + 1, fac, who]]
	bits.append("team %d" % (int(p.get("team", i)) + 1))
	if int(p.get("income_pct", 100)) != 100:
		bits.append("income %d%%" % int(p["income_pct"]))
	if not bool(p.get("alive", true)):
		bits.append("beaten")
	return ", ".join(PackedStringArray(bits))


## "title", "map", "stronghold", "battle" ... : the screen underneath whatever is open.
static func screen_name(main: Node) -> String:
	if main == null:
		return "unknown"
	var overlay: Node = main.get("overlay")
	if overlay != null:
		for c in overlay.get_children():
			if c is TacticalScene:
				return "battlefield (replay)" if c.get("_replay") else "battlefield"
			if c is BattleScene:
				return "quick battle"
	if main.get("town_window") != null and is_instance_valid(main.get("town_window")):
		return "stronghold"
	if main.get("hero_window") != null and is_instance_valid(main.get("hero_window")):
		return "hero screen"
	var setup = main.get("setup_root")
	if setup != null and is_instance_valid(setup):
		return "title"
	if main.get("gs") != null:
		var mv = main.get("map_view")
		return "map" if mv != null and is_instance_valid(mv) and mv.visible else "between turns"
	return "title"


## The windows open over the screen, newest last: their kinds and a dialog's title.
static func open_windows(main: Node) -> Array:
	var out: Array = []
	if main == null:
		return out
	var known := ["SaveWindow", "Spellbook", "CodexWindow", "WarRecordWindow", "CampaignScreen", "HeroWindow", "TownWindow"]
	for n in main.find_children("*", "Control", true, false):
		var s: Script = n.get_script()
		if s != null and s.get_global_name() in known and n.is_visible_in_tree():
			out.append(String(s.get_global_name()))
	var overlay: Node = main.get("overlay")
	if overlay != null:
		for c in overlay.get_children():
			if c.has_meta("modal") and c.find_children("*", "SaveWindow", true, false).is_empty():
				var labels := c.find_children("*", "Label", true, false)
				if not labels.is_empty() and String(labels[0].text) != "":
					out.append("dialog \"%s\"" % String(labels[0].text))
	var audio := main.get_node_or_null("/root/Audio")   # the autoload, by path: tests compile this before autoloads exist
	if audio != null and audio.has_method("settings_open") and audio.settings_open():
		out.append("settings")
	return out


static func _battle_on_screen(main: Node) -> String:
	if main == null or main.get("overlay") == null:
		return ""
	for c in main.overlay.get_children():
		if c is TacticalScene or c is BattleScene:
			var b: Dictionary = c.get("battle") if c.get("battle") != null else {}
			if b.is_empty():
				return "starting"
			var sides: Array = []
			for side in ["attacker", "defender"]:
				var s: Dictionary = b.get(side, {})
				var hero = s.get("hero")
				var fac := ""
				if hero is Dictionary:
					fac = String(GameData.hero_classes.get(String(hero.get("class_id", "")), {}).get("faction", ""))
				sides.append("%s %s (%d stacks%s)" % [side, fac if fac != "" else "guards", s.get("stacks", []).size(), ", hero" if hero != null else ""])
			var round_n = c.get("_round_n")
			return "%s; %s%s" % [String(b.get("context", "field")), ", ".join(PackedStringArray(sides)), (", round %d" % int(round_n)) if round_n != null else ""]
	return ""


# --- The copy of the game ---------------------------------------------------------------

## The game as a save, with each person's name replaced by their seat ("Player 1"), and the
## build it was made by under the optional key "feedback_build". "" without a game.
static func game_copy(gs) -> String:
	if gs == null or not (gs is GameState):
		return ""
	var data: Dictionary = (gs as GameState).data.duplicate(true)
	data = anonymize(data, name_aliases(data))
	data["feedback_build"] = BuildInfo.short()
	return scrub(var_to_str(data))


static var _ident: RegEx = null


## Replaces the names in `v`'s values, never in its keys or its identifiers: a value under
## the key "name" that is a person's name becomes the seat; in any other text the name is
## replaced as a whole word; a value that is an id (lower case, digits, _) is left alone, so
## a person called "orks" or "version" leaves the faction and the save's shape as they are.
static func anonymize(v: Variant, aliases: Array, key := "") -> Variant:
	if aliases.is_empty():
		return v
	if _ident == null:
		_ident = RegEx.create_from_string("^[a-z0-9_]*$")
	match typeof(v):
		TYPE_DICTIONARY:
			var d: Dictionary = v
			for k in d.keys():
				d[k] = anonymize(d[k], aliases, str(k))
			return d
		TYPE_ARRAY:
			var a: Array = v
			for i in a.size():
				a[i] = anonymize(a[i], aliases)
			return a
		TYPE_STRING:
			var s: String = v
			if key == "name":
				for pair in aliases:
					if s == String(pair[0]):
						return String(pair[1])
			if _ident.search(s) != null:
				return s
			for pair in aliases:
				s = _replace_word(s, String(pair[0]), String(pair[1]))
			return s
	return v


## [[a person's own name, "Player N"], ...] for the players and a campaign's commanders whose
## names are their own (not "Player N", not a computer's colours).
static func name_aliases(data: Dictionary) -> Array:
	var out: Array = []
	var seen := {}
	var lists: Array = [data.get("players", [])]
	if data.get("campaign") is Dictionary:
		lists.append(data["campaign"].get("players", []))
	for list in lists:
		for i in list.size():
			var p: Dictionary = list[i]
			var name := String(p.get("name", "")).strip_edges()
			if name.length() < 2 or seen.has(name) or String(p.get("ai", "")) != "":
				continue
			if name.begins_with("Player ") or name == "Commander":
				continue
			seen[name] = true
			out.append([name, "Player %d" % (i + 1)])
	# The longest first, so that "Anna Maria" is replaced before "Anna".
	out.sort_custom(func(a, b): return String(a[0]).length() > String(b[0]).length())
	return out


static func _replace_word(text: String, word: String, with: String) -> String:
	var esc := ""
	for ch in word:
		esc += ("\\" + ch) if "\\^$.|?*+()[]{}/-".contains(ch) else ch
	var re := RegEx.create_from_string("(?<![\\p{L}\\p{N}_])" + esc + "(?![\\p{L}\\p{N}_])")
	return re.sub(text, with, true) if re.is_valid() else text.replace(word, with)


# --- Keeping private things out ---------------------------------------------------------

static var _scrubbers: Array = []


## Takes the PC's user name and every absolute path out of a text: the game's own folders
## become user:// and <game folder>, a home folder <home>, the user name <user>.
static func scrub(text: String) -> String:
	if _scrubbers.is_empty():
		_build_scrubbers()
	for s in _scrubbers:
		if s[0] is RegEx:
			text = (s[0] as RegEx).sub(text, String(s[1]), true)
		else:
			text = text.replace(String(s[0]), String(s[1]))
	return text


static func _build_scrubbers() -> void:
	var known: Array = []
	var user_dir := OS.get_user_data_dir()
	if user_dir != "":
		known.append([user_dir, "user:/"])
	var exe_dir := OS.get_executable_path().get_base_dir()
	if exe_dir.length() > 3:
		known.append([exe_dir, "<game folder>"])
	for env in ["USERPROFILE", "HOME", "APPDATA", "LOCALAPPDATA", "TEMP", "TMP"]:
		var p := OS.get_environment(env)
		if p.count("/") + p.count("\\") >= 2:   # a real folder, not "/root" (which node paths begin with too)
			known.append([p, "<%s>" % env.to_lower()])
	# The longest first; each in both slash styles.
	known.sort_custom(func(a, b): return String(a[0]).length() > String(b[0]).length())
	for k in known:
		var p := String(k[0])
		_scrubbers.append([p, k[1]])
		_scrubbers.append([p.replace("/", "\\"), k[1]])
		_scrubbers.append([p.replace("\\", "/"), k[1]])
	# Any home folder left, on Windows, Linux or a Mac, then any other absolute path.
	for pat in [["(?i)\\b[a-z]:[\\\\/]+(users|documents and settings)[\\\\/]+[^\\\\/\\s\"']+", "<home>"],
			["(?<![\\w.])/(home|Users)/[^/\\s\"']+", "<home>"],
			["(?i)(?<![\\w])[a-z]:[\\\\/][^\\s\"'<>|]*", "<path>"]]:
		_scrubbers.append([RegEx.create_from_string(String(pat[0])), pat[1]])
	for env in ["USERNAME", "USER", "LOGNAME"]:
		var u := OS.get_environment(env)
		if u.length() >= 3 and not u in ["root", "user", "runner", "claude"]:
			_scrubbers.append([RegEx.create_from_string("(?i)(?<![\\p{L}\\p{N}])" + _escape(u) + "(?![\\p{L}\\p{N}])"), "<user>"])


static func _escape(s: String) -> String:
	var esc := ""
	for ch in s:
		esc += ("\\" + ch) if "\\^$.|?*+()[]{}/-".contains(ch) else ch
	return esc


# --- Send feedback ------------------------------------------------------------------------

## The note and report folders not yet packed, oldest first.
static func unsent() -> Array:
	var out: Array = []
	var home := base()
	if DirAccess.dir_exists_absolute(home):
		for d in DirAccess.get_directories_at(home):
			if d != "sent":
				out.append(d)
	out.sort()
	return out


## Packs every folder not yet sent into one zip in the feedback folder, moves the folders to
## sent/ and opens the folder with the zip chosen. Returns the zip's path ("" when there was
## nothing to pack or it failed).
static func pack() -> String:
	var folders := unsent()
	if folders.is_empty():
		return ""
	var home := base()
	var zip_path := "%s/crusade-feedback-%s.zip" % [home, time_tag()]
	var readme: Array = [BuildInfo.stamp(), "", "Packed: %s" % local_time(), "Notes and reports in this file:"]
	for d in folders:
		readme.append("  " + d)
	var files: Array = [["README.txt", ("\n".join(PackedStringArray(readme)) + "\n").to_utf8_buffer()]]
	for d in folders:
		_gather(home + "/" + d, d, files)
	if zip_files(zip_path, files) != OK:
		return ""
	DirAccess.make_dir_recursive_absolute(home + "/sent")
	for d in folders:
		DirAccess.rename_absolute(home + "/" + d, home + "/sent/" + d)
	show_in_folder(zip_path)
	return zip_path


static func _gather(path: String, rel: String, files: Array) -> void:
	for f in DirAccess.get_files_at(path):
		files.append([rel + "/" + f, FileAccess.get_file_as_bytes(path + "/" + f)])
	for d in DirAccess.get_directories_at(path):
		_gather(path + "/" + d, rel + "/" + d, files)


## Writes [[name inside the zip, bytes], ...] into a zip file.
static func zip_files(zip_path: String, files: Array) -> Error:
	var z := ZIPPacker.new()
	var err := z.open(zip_path)
	if err != OK:
		return err
	for f in files:
		z.start_file(String(f[0]))
		z.write_file(f[1])
		z.close_file()
	return z.close()


## Opens the PC's file manager on a file, chosen (the zip to drag into the chat).
static func show_in_folder(path: String) -> void:
	if not open_folders or DisplayServer.get_name() == "headless":
		return
	OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path), true)
