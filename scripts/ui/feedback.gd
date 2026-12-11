extends Node
## F8 feedback (decision 0040), an autoload. F8 on any screen takes a screenshot first,
## then asks for one line and a kind (a bug, something that looks wrong, an idea). Enter
## writes a folder under user://feedback/ with the screenshot, the note, the build, where
## the player was, a copy of the game and the end of the game's log (FeedbackFiles).
## "Send feedback" on the title screen packs them into one zip and opens its folder. The
## game sends nothing anywhere.
##
## The panel is a Window of its own: windows that take every key while they are open (the
## codex, the spellbook, the settings) would otherwise eat what is typed into it.
## It also starts the self-test when the game is run with --self-test.

const ACTION := "feedback"

## Set while the self-test drives the game: F8 waits until it is done.
var busy := false
var _panel: Window = null
var _line: LineEdit = null
var _kind := "bug"
var _kind_buttons := {}
var _shot: Image = null
var _where: Dictionary = {}
var _save_text := ""
var _modal_owner: Node = null
## The folder the last note was written to (for the tests and the toast).
var last_note := ""


func _init() -> void:
	FeedbackFiles.ensure_log()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not InputMap.has_action(ACTION):
		InputMap.add_action(ACTION)
		var key := InputEventKey.new()
		key.keycode = KEY_F8
		InputMap.action_add_event(ACTION, key)
	# The self-test from the command line: CrusadeOfEmbers.exe --self-test
	if SelfTest.asked_on_command_line():
		_self_test_from_command_line.call_deferred()


func _self_test_from_command_line() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var main := _main()
	if main != null:
		SelfTest.start(main, {"quit": true})


## F8 is read from the Input singleton, not from the events: a window that takes every key
## (the codex, the battlefield's spellbook) cannot keep it from us.
func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(ACTION) and not busy and not is_open():
		capture()


func is_open() -> bool:
	return _panel != null and is_instance_valid(_panel)


# --- Taking a note --------------------------------------------------------------------

## The screenshot first, then where the player is and a copy of the game, then the panel.
func capture() -> void:
	if is_open():
		return
	_shot = FeedbackFiles.screenshot(get_viewport())
	var main := _main()
	_where = FeedbackFiles.where(main)
	_save_text = FeedbackFiles.game_copy(main.get("gs") if main != null else null)
	_open_panel(main)


## The game's main node: the current scene in the game, the node the tests put under the root.
func _main() -> Node:
	return FeedbackFiles.main_node(get_tree())


func _open_panel(main: Node) -> void:
	_kind = "bug"
	var vp_rect := get_viewport().get_visible_rect()
	_panel = Window.new()
	_panel.borderless = true
	_panel.transparent = true
	_panel.transparent_bg = true
	_panel.unresizable = true
	_panel.wrap_controls = false
	_panel.size = Vector2i(vp_rect.size)
	_panel.position = Vector2i(vp_rect.position)
	_panel.theme = UIKit.theme()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var win := UIKit.window("Feedback")
	center.add_child(win)
	var v := UIKit.vbox(10)
	v.custom_minimum_size = Vector2(620, 0)
	win.add_child(v)
	var intro := UIKit.label("The screen is kept. What did you see? One line is enough.", 17)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(intro)
	var kinds := UIKit.hbox(8)
	for k in FeedbackFiles.KINDS:
		var id: String = k[0]
		var b := UIKit.button(String(k[1]), func(): _pick_kind(id))
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.x = 150
		kinds.add_child(b)
		_kind_buttons[id] = b
	v.add_child(kinds)
	_line = LineEdit.new()
	_line.placeholder_text = "For example: the Ork stronghold's gate floats above the ground"
	_line.max_length = 400
	_line.custom_minimum_size = Vector2(600, 40)
	_line.text_submitted.connect(func(_t): write_note())
	v.add_child(_line)
	var facts := "Kept with it: the screenshot, %s, the build and the end of the game's log." % ("a copy of the game" if _save_text != "" else "where you are")
	var small := UIKit.label(facts + " Nothing is sent: Send feedback on the title screen packs the notes into one file.", 14, UIKit.DIM)
	small.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(small)
	var row := UIKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	var cancel := UIKit.button("Cancel  [Esc]", close_panel)
	cancel.focus_mode = Control.FOCUS_NONE
	row.add_child(cancel)
	var go := UIKit.make_primary(UIKit.button("Write it  [Enter]", write_note))
	go.focus_mode = Control.FOCUS_NONE
	row.add_child(go)
	v.add_child(row)
	_pick_kind("bug")
	_panel.window_input.connect(_on_panel_input)
	_panel.close_requested.connect(close_panel)
	get_tree().root.add_child(_panel)
	_panel.popup()
	_panel.grab_focus()
	_line.grab_focus()
	# The game under the panel takes no clicks or keys meanwhile (as under the settings).
	_modal_owner = main
	if _modal_owner != null and "modal_count" in _modal_owner:
		_modal_owner.modal_count += 1
	Audio.sfx("ui_open")


func _pick_kind(id: String) -> void:
	_kind = id
	for k in _kind_buttons:
		var b: Button = _kind_buttons[k]
		b.set_pressed_no_signal(k == id)
		b.modulate = Color.WHITE if k == id else Color(1, 1, 1, 0.6)


func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		var w := _panel
		close_panel()
		if w != null:
			w.set_input_as_handled()


## Closes the panel without writing anything.
func close_panel() -> void:
	if is_open():
		_panel.queue_free()
		Audio.sfx("ui_close")
	_panel = null
	_line = null
	_kind_buttons = {}
	if _modal_owner != null and is_instance_valid(_modal_owner) and "modal_count" in _modal_owner:
		_modal_owner.modal_count = maxi(0, int(_modal_owner.modal_count) - 1)
	_modal_owner = null


## Enter: writes the note's folder and closes the panel. Returns the folder ("" if it failed).
func write_note(text := "") -> String:
	if text == "" and _line != null:
		text = _line.text
	var folder := FeedbackFiles.write_folder(_kind, text, _shot, _where, _save_text)
	close_panel()
	_shot = null
	_save_text = ""
	last_note = folder
	Audio.toast("Feedback kept" if folder != "" else "Could not keep the note")
	var main := _main()
	if main != null and main.has_method("refresh_feedback_entry"):
		main.refresh_feedback_entry()   # the title's Send feedback counts the new note
	return folder


## Writes one note's folder: screenshot.png, note.txt, game.tres (when there is a game) and
