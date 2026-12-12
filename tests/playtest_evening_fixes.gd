extends RefCounted
## Part of the UI smoke test, run by tests/ui_smoke.gd: fixes from the play-test of the
## evening build of 12 December 2026 (findings in testing/2026-12-12-play-test).
##   F26  A hint card put away ("Got it") before the window it explains closes: closing the
##        window made Godot log "Lambda capture at index 0 was freed" into the game's log,
##        and so into every F8 note.
##   F27  The short notes ("Quick saved", "Feedback kept") in bare letters in the top right
##        corner, over the top bar's buttons and resources.

var t
var main: Node
var _log := EngineErrors.new()


## Counts the engine's own errors (TestEnv counts the script errors only).
class EngineErrors:
	extends Logger
	var lines: Array = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			lines.append("%s %s" % [code, rationale])


func run(smoke) -> bool:
	t = smoke
	main = t.main
	t._check(main.modal_count == 0 and not main.busy, "the evening play-test checks start with nothing open")
	OS.add_logger(_log)
	await _hint_put_away_first()
	OS.remove_logger(_log)
	await _toast_place()
	t._check(main.modal_count == 0 and not main.busy, "the evening play-test checks leave nothing open")
	return true


## F26: a hint card about a window put away with "Got it", then the window closed.
func _hint_put_away_first() -> void:
	var prefs: GDScript = load("res://scripts/ui/prefs.gd")
	var hints_were: bool = prefs.hints_on()
	var seen_were: Dictionary = (prefs.value("hints_seen") as Dictionary).duplicate(true)
	var seen: Dictionary = seen_were.duplicate(true)
	seen.erase(Hints.AT_TITLE)
	prefs.set_value("hints_seen", seen)
	prefs.set_value("hints", true)
	Hints.clear()
	# A window over the screen, as the spellbook or the battlefield is, with its hint.
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.overlay.add_child(holder)
	var window := PanelContainer.new()
	window.custom_minimum_size = Vector2(600, 400)
	holder.add_child(window)
	Hints.show_at_title(main, "spellbook", window)
	await t._frames(4)
	t._check(Hints.showing(), "the window opens with its hint card")
	var got_it: Button = null
	if Hints.showing():
		for b in Hints._card.find_children("*", "Button", true, false):
			if (b as Button).text == "Got it":
				got_it = b
	t._check(got_it != null, "the card has its Got it button")
	if got_it != null:
		got_it.pressed.emit()
	await t._frames(3)
	t._check(not Hints.showing(), "Got it puts the card away")
	_log.lines.clear()
	holder.queue_free()
	await t._frames(4)
	var lambda_errors := _log.lines.filter(func(l: String) -> bool: return l.contains("Lambda capture"))
	t._check(lambda_errors.is_empty(), "closing the window after its card was put away logs no error (%s)" % [lambda_errors])
	Hints.clear()
	prefs.set_value("hints_seen", seen_were)
	prefs.set_value("hints", hints_were)


## F27: a toast sits on its own card in the middle of the top bar, over no button.
func _toast_place() -> void:
	var audio: Node = main.get_node("/root/Audio")
	audio.call("toast", "Quick saved")
	await t._frames(3)
	var box = audio.get("_toast_box")
	t._check(box != null and is_instance_valid(box), "a toast has its card")
	if box == null or not is_instance_valid(box):
		return
	var r: Rect2 = (box as Control).get_global_rect()
	var mid: float = main.get_viewport().get_visible_rect().size.x / 2.0
	t._check(absf(r.get_center().x - mid) < 40.0 and r.position.y < 60.0, "the toast is in the middle of the top bar (%s)" % r)
	var under: Array = []
	for b in main.find_children("*", "BaseButton", true, false):
		if (b as Control).is_visible_in_tree() and (b as Control).get_global_rect().intersects(r):
			under.append(String(b.name))
	t._check(under.is_empty(), "the toast covers no button (%s)" % [under])
