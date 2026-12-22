class_name SelfTest
extends Node
## The self-test (decision 0040): a tour of about two minutes that nobody touches. It plays
## the title, a four-seat skirmish on The Four Spires with the camera gliding over the map,
## the full screen switched on and off once (as F11 does), each faction's stronghold, a
## field battle and a siege fought by the battle AI, a victory, and a campaign chapter's opening film (in the game itself) and card.
## On every screen it measures the frame times (average, 95th percentile, worst) and notes
## every script error. It keeps about a dozen pictures and what Godot can tell of the PC
## (Windows version, processor, graphics adapter and driver, screen, renderer), writes one
## report with pictures under user://feedback/, zips it and opens its folder.
##
## Started from the title screen ("Self-test") or with the command line switch --self-test,
## which quits the game when the tour is done (exit code 1 if it did not reach the end or
## met a script error). tests/ui_feedback.gd runs it headless with quick on.
##
## Every wait follows a condition (a screen that has opened, a battle that has ended) with
## a time limit in seconds, never a count of frames: what a wait did not see is written in
## the report and the tour goes on. The player's saves, autosaves, campaign save and
## settings are left as they were: the tour points them at a folder of its own.

signal finished

const SWITCHES := ["--self-test", "self-test", "--selftest"]
const FACTIONS := ["sororitas", "space_marines", "orks", "chaos"]
const MAP_ID := "four_spires"
## A frame slower than this is under 30 frames a second.
const SLOW_MS := 1000.0 / 30.0
const TMP := "user://self_test_scratch"
const SHOT_WIDTH := 1600

static var current: SelfTest = null
## The tour that ran last, kept with its results until the next one starts.
static var last: SelfTest = null

var main: Node
## Short stays and battles at high speed, for the headless test.
var quick := false
var quit_when_done := false
var out_dir := ""
var zip_path := ""
var reached_end := false
var done := false
## [{"name", "start", "end", "frames": PackedFloat32Array}] in the order visited.
var screens: Array = []
var shots: Array = []          # [{"file", "caption"}]
var notes: Array = []          # what did not go as planned
var fullscreen := {}           # what switching the full screen did
var _cur: Dictionary = {}
var _cur_frames := PackedFloat32Array()
var _last_us := 0
var _start_msec := 0
var _kept := {}                # what the tour points elsewhere, put back at the end
var _fb: Node = null


static func asked_on_command_line() -> bool:
	for a in OS.get_cmdline_args():
		if String(a) in SWITCHES:
			return true
	for a in OS.get_cmdline_user_args():
		if String(a) in SWITCHES:
			return true
	return false


## Starts the tour on the game's main node. opts: "quick" (headless test), "quit" (quit the
## game when done). Returns the running tour (the one already running, if any).
static func start(main_node: Node, opts := {}) -> SelfTest:
	if current != null and is_instance_valid(current):
		return current
	if last != null and is_instance_valid(last):
		last.queue_free()
	var t := SelfTest.new()
	t.name = "SelfTest"
	t.main = main_node
	t.quick = bool(opts.get("quick", false))
	t.quit_when_done = bool(opts.get("quit", false))
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.process_priority = -1000
	current = t
	main_node.get_tree().root.add_child.call_deferred(t)
	t.run.call_deferred()
	return t


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_us > 0 and not _cur.is_empty():
		_cur_frames.append((now - _last_us) / 1000.0)
	_last_us = now


# --- The tour ------------------------------------------------------------------------------

func run() -> void:
	if not is_inside_tree():
		await ready
	_start_msec = Time.get_ticks_msec()
	out_dir = "%s/self-test-%s" % [FeedbackFiles.base(), FeedbackFiles.time_tag()]
	DirAccess.make_dir_recursive_absolute(out_dir)
	print("Self-test: started, %s" % BuildInfo.stamp())
	_prepare()
	var ok := true
	ok = await _title() and ok
	if await _skirmish():
		ok = await _strongholds() and ok
		ok = await _battle("field battle", "sororitas", "orks", "field", 2) and ok
		ok = await _battle("siege", "space_marines", "chaos", "siege", 3) and ok
		ok = await _victory() and ok
	else:
		ok = false
	_back_to_title()
	ok = await _campaign_card() and ok
	_back_to_title()
	_screen("title again")
	await _wait(1.5)
	_close_screen()
	reached_end = ok
	_restore()
	_write_report()
	done = true
	current = null
	last = self
	set_process(false)
	print("Self-test: %s, report in %s" % ["reached the end" if reached_end else "stopped short", out_dir])
	finished.emit()
	if quit_when_done:
		get_tree().quit(0 if reached_end and script_errors().is_empty() else 1)
		return
	FeedbackFiles.show_in_folder(zip_path)
	var lines := "[center]%s\n\n%s\n\n[color=#8f8a7e]The report and its pictures are packed in one file in the folder that has opened:[/color]\n%s[/center]" % [
		"The tour reached its end." if reached_end else "The tour did not reach its end: the report says where it stopped.",
		summary_line(), zip_path.get_file()]
	main.dialog("Self-test done", lines, ["Close"], 640)


func _title() -> bool:
	_screen("title")
	if main.gs != null or main.setup_root == null or not is_instance_valid(main.setup_root):
		_back_to_title()
	await _wait(4.0)
	await _shot("title", "The title screen")
	return true


## A four-seat skirmish: everyone a person, so nothing moves by itself.
func _skirmish() -> bool:
	_screen("new game, first handover")
	var setups: Array = []
	for i in 4:
		var f: String = FACTIONS[i]
		setups.append({"name": "Player %d" % (i + 1), "faction": f, "hero_class": String(GameData.factions[f]["hero_classes"][0]),
			"subfaction": GameData.subfaction_ids(f)[0], "seat": i, "team": i})
	main._start_new(MAP_ID, setups)
	if not await _until(func(): return _top_has("Begin turn"), 30.0, "the first handover"):
		return false
	await _wait(1.5)
	_press_top("Begin turn")
	if not await _until(_on_map, 20.0, "the map"):
		return false
	_screen("map, camera gliding")
	await _glide(10.0)
	await _switch_fullscreen()
	return true


## The camera glides from the first stronghold over the middle and two far corners and back.
func _glide(sec: float) -> void:
	var mv: Node = main.map_view
	var size: Vector2 = mv.map_pixel_size()
	var home: Vector2 = mv.cell_center(main.gs.towns_of(main.gs.current_index())[0]["pos"])
	var points: Array = [home, size * 0.5, Vector2(size.x * 0.85, size.y * 0.2), Vector2(size.x * 0.2, size.y * 0.85), home]
	var length := sec * (0.08 if quick else 1.0)
	var t0 := Time.get_ticks_msec()
	var shot_taken := false
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0 / maxf(length, 0.01)
		if t >= 1.0 or main.map_view == null:
			break
		# The still is taken on the way back to the first stronghold: in the middle of the
		# map everything is still under the fog, and the still showed only black (play-test
		# of 12 December, F32).
		if t > 0.96 and not shot_taken:
			shot_taken = true
			await _shot("map", "The Four Spires, the camera gliding back to the first stronghold")
		var seg := t * (points.size() - 1)
		var i := mini(int(seg), points.size() - 2)
		var f := smoothstep(0.0, 1.0, seg - i)
		main.look_at_world((points[i] as Vector2).lerp(points[i + 1], f))
		main.set("_zoom_to", lerpf(1.5, 1.0, sin(t * PI)))
		await get_tree().process_frame
	if not shot_taken and main.map_view != null:
		await _shot("map", "The Four Spires, the camera back at the first stronghold")   # a slow last frame jumped past 0.96
	main.set("_zoom_to", 1.5)


## Switches the full screen on (or off, if the game runs in it) the way F11 does, stays a
## few seconds, and switches back. What the window did is kept for the report.
func _switch_fullscreen() -> void:
	var win := get_window()
	var to_full := not Prefs.fullscreen()
	fullscreen = {"asked": "full screen" if to_full else "a window", "before": _window_text(win)}
	Prefs.set_fullscreen(to_full, win)
	await _wait_real(0.8)
	fullscreen["during"] = _window_text(win)
	_screen("map, full screen" if to_full else "map, in a window")
	await _wait(3.0)
	await _shot("fullscreen", "The map after switching to %s" % fullscreen["asked"])
	Prefs.set_fullscreen(not to_full, win)
	await _wait_real(0.8)
	fullscreen["after"] = _window_text(win)
	fullscreen["changed"] = fullscreen["during"] != fullscreen["before"]
	fullscreen["back"] = fullscreen["after"] == fullscreen["before"]
	_screen("map")
	await _wait(1.0)


static func _window_text(win: Window) -> String:
	var mode: String = {Window.MODE_WINDOWED: "windowed", Window.MODE_MINIMIZED: "minimized", Window.MODE_MAXIMIZED: "maximized",
		Window.MODE_FULLSCREEN: "full screen", Window.MODE_EXCLUSIVE_FULLSCREEN: "exclusive full screen"}.get(win.mode, "mode %d" % win.mode)
	return "%s %dx%d" % [mode, win.size.x, win.size.y]


## Each player's stronghold in turn: open it, look, close it, hand the turn on.
func _strongholds() -> bool:
	var ok := true
	for i in 4:
		var gs: GameState = main.gs
		var f := String(gs.current_player()["faction"])
		_screen("stronghold: %s" % GameData.factions[f]["name"])
		main._open_first_town()
		if await _until(func(): return main.town_window != null and is_instance_valid(main.town_window), 15.0, "the %s stronghold to open" % f):
			await _wait(4.0)
			await _shot("stronghold_" + f, "The %s stronghold" % GameData.factions[f]["name"])
			main._close_town()
		else:
			ok = false
		if i == 3:
			break
		_screen("between turns")
		main._end_turn()
		if not await _until(func(): return _top_has("Begin turn"), 20.0, "the next handover"):
			return false
		await _wait(0.6)
		_press_top("Begin turn")
		if not await _until(_on_map, 20.0, "the next player's map"):
			return false
	return ok


## A battle fought by the battle AI on both sides through the battlefield screen. It plays
## for a while, is finished at once if it goes on too long, shows its end and closes.
func _battle(title: String, fa: String, fb: String, context: String, stage: int) -> bool:
	_screen(title)
	var battle := Balance.skirmish([_side(fa, 0), _side(fb, 1)], stage, 7)
	battle["context"] = context
	main._play_battle(battle, {"attacker": "ai", "defender": "ai"})   # returns once the battle is closed
	if not await _until(func(): return _battle_scene() != null, 15.0, "the battlefield"):
		return false
	var scene: Node = _battle_scene()
	var t0 := Time.get_ticks_msec()
	var plays := 3.0 if quick else 25.0
	var mid_shot := false
	var hurried := false
	while is_instance_valid(scene) and not _battle_ended(scene):
		var el := (Time.get_ticks_msec() - t0) / 1000.0
		if not mid_shot and el > (1.0 if quick else 9.0):
			mid_shot = true
			await _shot(title.replace(" ", "_"), "The %s, fought by the battle AI" % title)
		if not hurried and el > plays:
			hurried = true
			if not _press_in(scene, "Finish now") and scene.has_method("_on_finish_now"):
				scene.call("_on_finish_now")
		if el > plays + 60.0:
			notes.append("The %s did not end within %d s; it was stopped." % [title, int(plays + 60.0)])
			scene.call("abort")
			return false
		await get_tree().process_frame
	if not is_instance_valid(scene):
		notes.append("The %s closed before its end was seen." % title)
		return false
	await _wait(2.5)
	await _shot(title.replace(" ", "_") + "_end", "The end of the %s" % title)
	if not _press_in(scene, "Continue") and scene.has_method("_close"):
		scene.call("_close")
	return await _until(func(): return _battle_scene() == null and main.modal_count == 0, 20.0, "the %s to close" % title)


func _side(f: String, i: int) -> Dictionary:
	return {"name": "Player %d" % (i + 1), "faction": f, "hero_class": String(GameData.factions[f]["hero_classes"][0]),
		"subfaction": GameData.subfaction_ids(f)[0]}


func _battle_scene() -> Node:
	if main.overlay == null:
		return null
	for c in main.overlay.get_children():
		if c is TacticalScene and not c.is_queued_for_deletion():
			return c
	return null


func _battle_ended(scene: Node) -> bool:
	return bool(scene.get("_ended")) or _has_in(scene, "Continue")


## The player whose turn it is takes every other side's strongholds: the others are beaten,
## the eliminations are told, and the victory is shown until Main menu leads to the title.
func _victory() -> bool:
	_screen("victory")
	var gs: GameState = main.gs
	var me := gs.current_index()
	var events: Array = []
	for t in gs.data["towns"]:
		if int(t["owner"]) >= 0 and int(t["owner"]) != me:
			events.append_array(gs._capture_town(t, me))
	if not gs.is_game_over():
		notes.append("Taking every stronghold did not end the game.")
		return false
	main.refresh_hud()
	main.show_events(events)   # returns once the victory is closed
	var shot_taken := false
	var limit := Time.get_ticks_msec() + 90000
	while not (main.gs == null and _at_title()):
		if Time.get_ticks_msec() > limit:
			notes.append("The victory did not lead back to the title within 90 s.")
			return false
		if _top_has("Main menu"):
			if not shot_taken:
				shot_taken = true
				await _wait(3.5)
				await _shot("victory", "The victory")
			_press_top("Main menu")
		elif _top_has("Continue"):
			await _wait(1.0)
			_press_top("Continue")
		await get_tree().process_frame
	return shot_taken


## The first chapter's card, over its painting, from the title as a new campaign shows it.
## The chapter itself is not begun: the card closes into the title.
func _campaign_card() -> bool:
	var cgs := Campaign.start([{"name": "Player 1", "faction": "sororitas"}, {"name": "Player 2", "faction": "chaos"}])
	# In the game itself the chapter's opening film (decision 0051) comes before the card: the
	# tour watches a few seconds of it, then skips it as a player may (Esc). Scripts that drive
	# the game see no film.
	var film := ChapterCinematic.plays() and ChapterCinematic.has_opening(int(cgs.data["campaign"]["chapter"]))
	_screen("campaign chapter opening" if film else "campaign chapter card")
	CampaignUI.begin_chapter(main, cgs)
	if film:
		if await _until(_film_up, 10.0, "the chapter's opening film"):
			await _wait(5.0)
			await _shot("campaign_opening", "The opening film of chapter one")
			_skip_film()
		_screen("campaign chapter card")
	if not await _until(func(): return _top_has("Begin the chapter"), 30.0, "the chapter card"):
		return false
	await _wait(4.0)
	await _shot("campaign_card", "A campaign chapter card")
	main.gs = null   # so the card closes without the chapter beginning
	_press_top("Begin the chapter")
	return await _until(func(): return main.modal_count == 0, 10.0, "the chapter card to close")


func _film_up() -> bool:
	if main.overlay == null:
		return false
	for layer in main.overlay.get_children():
		for c in layer.get_children():
			if c is ChapterCinematic and not c.is_queued_for_deletion():
				return true
	return false


## Escape, as a player skips the film.
func _skip_film() -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = down
		Input.parse_input_event(ev)


## Back to the title from wherever the tour is: a step that went wrong leaves its windows.
func _back_to_title() -> void:
	if main.gs == null and _at_title() and main.modal_count == 0:
		return
	main.gs = null
	for c in main.overlay.get_children():
		if c.has_meta("modal"):
			c.queue_free()
		elif c is TacticalScene or c is BattleScene:
			c.abort()
	main.show_setup()
	main.modal_count = 0
	main.busy = false


func _at_title() -> bool:
	return main.setup_root != null and is_instance_valid(main.setup_root)


func _on_map() -> bool:
	return main.gs != null and main.map_view != null and main.map_view.visible and main.modal_count == 0


# --- Waits, buttons and pictures ---------------------------------------------------------

## Stays `sec` seconds on the screen (a tenth of that, at least a few frames, when quick).
func _wait(sec: float) -> void:
	await _wait_real(sec * (0.08 if quick else 1.0))
	await get_tree().process_frame


func _wait_real(sec: float) -> void:
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


## Waits until `cond` holds, at most `sec` seconds. A wait that runs out is written down.
func _until(cond: Callable, sec: float, what: String) -> bool:
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > until:
			notes.append("On \"%s\" the tour waited %d s for %s, which never came." % [_cur.get("name", "?"), int(sec), what])
			return false
		await get_tree().process_frame
	return true


## The newest modal window on screen (a dialog, the handover), or null.
func _top() -> Node:
	if main.overlay == null:
		return null
	for i in range(main.overlay.get_child_count() - 1, -1, -1):
		var c: Node = main.overlay.get_child(i)
		if c.has_meta("modal") and not c.is_queued_for_deletion():
			return c
	return null


func _top_has(prefix: String) -> bool:
	var t := _top()
	return t != null and _has_in(t, prefix)


func _press_top(prefix: String) -> bool:
	var t := _top()
	return t != null and _press_in(t, prefix)


func _buttons(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is BaseButton and c.is_visible_in_tree() and not c.disabled:
			out.append(c)
		_buttons(c, out)


func _has_in(node: Node, prefix: String) -> bool:
	var all: Array = []
	_buttons(node, all)
	return all.any(func(b): return String(b.get("text")).begins_with(prefix))


func _press_in(node: Node, prefix: String) -> bool:
	var all: Array = []
	_buttons(node, all)
	for b in all:
		if String(b.get("text")).begins_with(prefix):
			b.pressed.emit()
			return true
	return false


func _shot(id: String, caption: String) -> void:
	await get_tree().process_frame
	var img := FeedbackFiles.screenshot(get_viewport())
	if img == null:
		return
	if img.get_width() > SHOT_WIDTH:
		img.resize(SHOT_WIDTH, int(img.get_height() * float(SHOT_WIDTH) / img.get_width()), Image.INTERPOLATE_LANCZOS)
	var file := "%02d_%s.jpg" % [shots.size() + 1, id]
	if img.save_jpg(out_dir + "/" + file, 0.88) == OK:
		shots.append({"file": file, "caption": caption})


# --- Measuring --------------------------------------------------------------------------------

func _screen(screen_name: String) -> void:
	_close_screen()
	_cur = {"name": screen_name, "start": Time.get_ticks_msec()}
	_cur_frames = PackedFloat32Array()
	print("Self-test: ", screen_name)


func _close_screen() -> void:
	if _cur.is_empty():
		return
	_cur["end"] = Time.get_ticks_msec()
	_cur["frames"] = _cur_frames
	screens.append(_cur)
	_cur = {}
	_cur_frames = PackedFloat32Array()


## {"frames", "avg", "p95", "worst", "slow", "fps"} of a list of frame times in ms.
static func stats(frames: PackedFloat32Array) -> Dictionary:
	var n := frames.size()
	if n == 0:
		return {"frames": 0, "avg": 0.0, "p95": 0.0, "worst": 0.0, "slow": 0, "fps": 0.0}
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	var slow := 0
	for f in frames:
		total += f
		if f > SLOW_MS:
			slow += 1
	var avg := total / n
	return {"frames": n, "avg": avg, "p95": sorted[clampi(ceili(0.95 * n) - 1, 0, n - 1)], "worst": sorted[n - 1],
		"slow": slow, "fps": 1000.0 / avg if avg > 0.0 else 0.0}


## The names of the screens the tour measured, in order.
func screen_names() -> Array:
	return screens.map(func(s): return String(s["name"]))


func script_errors() -> Array:
	return FeedbackFiles.script_errors_since(_start_msec)


## The screen the tour was on at `msec`.
func screen_at(msec: int) -> String:
	for s in screens:
		if msec >= int(s["start"]) and msec <= int(s.get("end", msec)):
			return String(s["name"])
	return "between screens"


func summary_line() -> String:
	var all := PackedFloat32Array()
	for s in screens:
		all.append_array(s["frames"])
	var st := stats(all)
	return "%d screens, %.0f frames a second on average, the worst frame %.0f ms, %d script error%s." % [screens.size(), st["fps"],
		st["worst"], script_errors().size(), "" if script_errors().size() == 1 else "s"]


# --- Keeping the player's things as they were ---------------------------------------------

func _prepare() -> void:
	_fb = get_node_or_null("/root/Feedback")
	if _fb != null:
		_fb.set("busy", true)
	_kept = {"slots": SaveSlots.dir, "legacy": SaveSlots.legacy_path, "campaign": Campaign.save_path,
		"prefs": Prefs.path, "time_scale": main.battle_time_scale}
	DirAccess.make_dir_recursive_absolute(TMP)
	SaveSlots.dir = TMP + "/saves"
	SaveSlots.legacy_path = TMP + "/legacy.tres"
	Campaign.save_path = TMP + "/campaign.tres"
	# The player's settings, copied: hints off for clean pictures, and the full screen switch
	# and the hints seen land in the copy.
	var cf := ConfigFile.new()
	cf.load(Prefs.path)
	cf.set_value(Prefs.SECTION, "hints", false)
	cf.save(TMP + "/settings.cfg")
	Prefs.path = TMP + "/settings.cfg"
	Prefs._cf = null
	main.battle_time_scale = 40.0 if quick else 1.0
	Hints.clear()


func _restore() -> void:
	SaveSlots.dir = String(_kept["slots"])
	SaveSlots.legacy_path = String(_kept["legacy"])
	Campaign.save_path = String(_kept["campaign"])
	Prefs.path = String(_kept["prefs"])
	Prefs._cf = null
	main.battle_time_scale = float(_kept["time_scale"])
	Prefs.apply(get_window())   # the window as the player keeps it
	_remove_tree(TMP)
	if _fb != null:
		_fb.set("busy", false)


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + f)
	for d in DirAccess.get_directories_at(path):
		_remove_tree(path + "/" + d)
	DirAccess.remove_absolute(path)


# --- What the PC is ------------------------------------------------------------------------

## What Godot can tell of the PC and the game's window, nothing personal: no names, no paths.
static func system_facts() -> Dictionary:
	var out := {}
	var os_name := OS.get_name()
	var version := String(OS.call("get_version_alias")) if OS.has_method("get_version_alias") else OS.get_version()
	out["system"] = "%s %s" % [os_name, version]
	out["processor"] = "%s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()]
	var mem: Dictionary = OS.get_memory_info()
	if int(mem.get("physical", -1)) > 0:
		out["memory"] = "%.1f GB" % (int(mem["physical"]) / 1073741824.0)
	out["graphics adapter"] = "%s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()]
	if OS.has_method("get_video_adapter_driver_info"):
		var drv: PackedStringArray = OS.get_video_adapter_driver_info()
		if not drv.is_empty():
			out["graphics driver"] = " ".join(drv)
	out["graphics API"] = RenderingServer.get_video_adapter_api_version()
	out["renderer"] = "%s, %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()]
	if DisplayServer.get_name() != "headless":
		var scr := DisplayServer.window_get_current_screen()
		var ss := DisplayServer.screen_get_size(scr)
		var hz := DisplayServer.screen_get_refresh_rate(scr)
		out["screen"] = "%dx%d at %s, scale %.2f, %d dpi, %d screen%s" % [ss.x, ss.y, ("%.0f Hz" % hz) if hz > 0.0 else "an unknown rate",
			DisplayServer.screen_get_scale(scr), DisplayServer.screen_get_dpi(scr), DisplayServer.get_screen_count(), "" if DisplayServer.get_screen_count() == 1 else "s"]
		out["vsync"] = ["off", "on", "adaptive", "mailbox"][clampi(DisplayServer.window_get_vsync_mode(), 0, 3)]
	else:
		out["screen"] = "none (headless)"
	out["display server"] = DisplayServer.get_name()
	out["engine"] = String(Engine.get_version_info().get("string", ""))
	return out


## The same in one line, for a note.
static func system_line() -> String:
	var f := system_facts()
	return "%s; %s; %s; %s" % [f.get("system", ""), f.get("processor", ""), f.get("graphics adapter", ""), f.get("renderer", "")]


# --- The report ---------------------------------------------------------------------------------

func _write_report() -> void:
	var facts := system_facts()
	var errs := script_errors()
	var other: Array = FeedbackFiles.errors_since(_start_msec).filter(func(e): return String(e["kind"]) != "script error")
	var took := (Time.get_ticks_msec() - _start_msec) / 1000.0
	var t: Array = [BuildInfo.stamp(), "", "Self-test of %s: %s, in %.0f s." % [FeedbackFiles.local_time(), "the tour reached its end" if reached_end else "the tour did NOT reach its end", took], summary_line(), ""]
	t.append("The PC:")
	for k in facts:
		t.append("  %s: %s" % [k, FeedbackFiles.scrub(str(facts[k]))])
	t.append("")
	t.append("Frame times by screen, in milliseconds (16.7 is 60 frames a second, 33.3 is 30):")
	t.append("  %-34s %7s %8s %8s %8s %6s" % ["screen", "frames", "average", "95th %", "worst", "slow"])
	var all := PackedFloat32Array()
	for s in screens:
		var st := stats(s["frames"])
		all.append_array(s["frames"])
		t.append("  %-34s %7d %8.1f %8.1f %8.1f %6d" % [String(s["name"]).left(34), st["frames"], st["avg"], st["p95"], st["worst"], st["slow"]])
	var tot := stats(all)
	t.append("  %-34s %7d %8.1f %8.1f %8.1f %6d" % ["the whole tour", tot["frames"], tot["avg"], tot["p95"], tot["worst"], tot["slow"]])
	t.append("  (slow: frames longer than 33.3 ms)")
	t.append("")
	t.append("Full screen (as F11): " + _fullscreen_text())
	t.append("")
	t.append("Script errors: %s" % ("none" if errs.is_empty() else str(errs.size())))
	for e in errs:
		t.append("  [%s] %s  at %s" % [screen_at(int(e["msec"])), FeedbackFiles.scrub(String(e["what"])), FeedbackFiles.scrub(String(e["where"]))])
	if not other.is_empty():
		t.append("Other errors and warnings: %d" % other.size())
		for e in other.slice(0, 40):
			t.append("  [%s] %s: %s  at %s" % [screen_at(int(e["msec"])), e["kind"], FeedbackFiles.scrub(String(e["what"])), FeedbackFiles.scrub(String(e["where"]))])
	t.append("")
	t.append("What did not go as planned: %s" % ("nothing" if notes.is_empty() else ""))
	for n in notes:
		t.append("  " + n)
	t.append("")
	t.append("Pictures:")
	for s in shots:
		t.append("  %s: %s" % [s["file"], s["caption"]])
	var text := "\n".join(PackedStringArray(t)) + "\n"
	_write(out_dir + "/report.txt", text)
	_write(out_dir + "/report.html", _html(facts, errs, tot))
	_write(out_dir + "/log.txt", FeedbackFiles.log_text())
	# One zip beside the folder, to drag into the project chat.
	var files: Array = []
	var folder := out_dir.get_file()
	for f in DirAccess.get_files_at(out_dir):
		files.append([folder + "/" + f, FileAccess.get_file_as_bytes(out_dir + "/" + f)])
	zip_path = out_dir + ".zip"
	if FeedbackFiles.zip_files(zip_path, files) != OK:
		zip_path = ""


func _fullscreen_text() -> String:
	if fullscreen.is_empty():
		return "not reached."
	if DisplayServer.get_name() == "headless":
		return "no screen to switch (headless)."
	return "asked for %s. Before: %s. After switching: %s%s. After switching back: %s%s." % [fullscreen["asked"], fullscreen["before"],
		fullscreen.get("during", "?"), "" if fullscreen.get("changed", false) else " (NOTHING CHANGED)", fullscreen.get("after", "?"),
		"" if fullscreen.get("back", false) else " (NOT AS BEFORE)"]


func _html(facts: Dictionary, errs: Array, tot: Dictionary) -> String:
	var h: Array = ["<!DOCTYPE html><html><head><meta charset=\"utf-8\"><title>Crusade of Embers self-test</title><style>",
		"body{background:#14110e;color:#e8dcc0;font:15px/1.5 Georgia,serif;max-width:1100px;margin:24px auto;padding:0 16px}",
		"h1,h2{color:#d4a64a;font-weight:normal}table{border-collapse:collapse;margin:8px 0}td,th{padding:3px 10px;border-bottom:1px solid #3a3226;text-align:right}",
		"td:first-child,th:first-child{text-align:left}.bad{color:#d65a4a}.good{color:#8fc26a}.dim{color:#9a917f}",
		"figure{margin:16px 0}img{max-width:100%;border:1px solid #6b5530}figcaption{color:#9a917f}</style></head><body>"]
	h.append("<h1>Self-test</h1><p class=\"dim\">%s</p>" % _esc(BuildInfo.stamp()))
	h.append("<p class=\"%s\">%s</p><p>%s</p>" % ["good" if reached_end and errs.is_empty() else "bad",
		"The tour reached its end." if reached_end else "The tour did not reach its end.", _esc(summary_line())])
	h.append("<h2>The PC</h2><table>")
	for k in facts:
		h.append("<tr><td>%s</td><td>%s</td></tr>" % [_esc(k), _esc(FeedbackFiles.scrub(str(facts[k])))])
	h.append("</table><h2>Frame times by screen</h2><p class=\"dim\">Milliseconds: 16.7 is 60 frames a second, 33.3 is 30. Slow: frames longer than 33.3 ms.</p>")
	h.append("<table><tr><th>Screen</th><th>Frames</th><th>Average</th><th>95th %</th><th>Worst</th><th>Slow</th></tr>")
	for s in screens:
		var st := stats(s["frames"])
		h.append("<tr><td>%s</td><td>%d</td><td>%.1f</td><td>%.1f</td><td class=\"%s\">%.1f</td><td>%d</td></tr>" % [_esc(String(s["name"])),
			st["frames"], st["avg"], st["p95"], "bad" if float(st["worst"]) > 100.0 else "", st["worst"], st["slow"]])
	h.append("<tr><td><b>The whole tour</b></td><td>%d</td><td>%.1f</td><td>%.1f</td><td>%.1f</td><td>%d</td></tr></table>" % [tot["frames"], tot["avg"], tot["p95"], tot["worst"], tot["slow"]])
	h.append("<h2>Full screen</h2><p>%s</p>" % _esc(_fullscreen_text()))
	h.append("<h2>Script errors</h2>")
	if errs.is_empty():
		h.append("<p class=\"good\">None.</p>")
	for e in errs:
		h.append("<p class=\"bad\">[%s] %s <span class=\"dim\">at %s</span></p>" % [_esc(screen_at(int(e["msec"]))), _esc(FeedbackFiles.scrub(String(e["what"]))), _esc(FeedbackFiles.scrub(String(e["where"])))])
	if not notes.is_empty():
		h.append("<h2>What did not go as planned</h2>")
		for n in notes:
			h.append("<p class=\"bad\">%s</p>" % _esc(n))
	h.append("<h2>Pictures</h2>")
	for s in shots:
		h.append("<figure><img src=\"%s\"><figcaption>%s</figcaption></figure>" % [s["file"], _esc(String(s["caption"]))])
	h.append("</body></html>")
	return "\n".join(PackedStringArray(h)) + "\n"


static func _esc(s: String) -> String:
	return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
