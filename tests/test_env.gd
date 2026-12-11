extends RefCounted
## What every test run shares (decision 0038): an empty folder of its own for the saves,
## the settings and the campaign save, so that a run never reads the player's settings
## (the hints seen live there), never writes autosaves among the player's saves, and
## never meets another run's files; and a counter of script errors, so that a test whose
## checks all pass still fails when a script broke on the way.
##
##   const TestEnv := preload("res://tests/test_env.gd")
##   var env := TestEnv.new("ui_smoke")   # in _initialize, before the game is made
##   ...
##   env.finish()                          # removes the folder; true if no script error
##
## The folder is user://test_runs/<name>_<process id>, so that runs side by side do not
## share it even with the same user data. The Audio autoload keeps its sound settings in
## user://settings.cfg under a name of its own; no test changes them.

const ROOT := "user://test_runs"

var dir := ""
var errors := ErrorCounter.new()


## Counts script errors (Godot only prints them) and keeps the first few lines.
class ErrorCounter:
	extends Logger
	var count := 0
	var first: Array = []

	func _log_error(function: String, file: String, line: int, _code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1
			if first.size() < 5:
				first.append("%s:%d in %s: %s" % [file, line, function, rationale])


func _init(test_name: String) -> void:
	dir = "%s/%s_%d" % [ROOT, test_name, OS.get_process_id()]
	wipe(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	SaveSlots.dir = dir + "/saves"
	SaveSlots.legacy_path = dir + "/hotseat_save.tres"
	Campaign.save_path = dir + "/campaign_save.tres"
	# Prefs is loaded by path: it names the battle screen, which needs the Audio autoload,
	# and a -s script is compiled before the autoloads exist.
	var prefs = load("res://scripts/ui/prefs.gd")
	prefs.path = dir + "/settings.cfg"
	prefs._cf = null
	OS.add_logger(errors)


## A file of this run's own: "<dir>/<file>".
func path(file: String) -> String:
	return "%s/%s" % [dir, file]


## Ends the run: prints the script errors seen, removes the folder. True when there
## were none.
func finish() -> bool:
	OS.remove_logger(errors)
	wipe(dir)
	if errors.count > 0:
		printerr("SCRIPT ERRORS: %d" % errors.count)
		for line in errors.first:
			printerr("  " + String(line))
	return errors.count == 0


## Loads a part of a test kept in its own file (tests/ui_extras.gd, ui_campaign.gd ...)
## and makes one. Null, with the reason printed, when the file does not compile: the
## caller must count that as a failure, or the run would pass, or hang on a call to null.
static func part(path: String) -> Object:
	var script = load(path)
	if script == null or not script.can_instantiate():
		printerr("TEST PART DOES NOT COMPILE: " + path)
		return null
	return script.new()


## Ends the run as a failure if it is still going after `seconds` (real time, whatever the
## battle speed): a coroutine that stops at a script error never comes back, and the test
## would otherwise wait until CI kills it hours later.
func watchdog(tree: SceneTree, seconds: float) -> void:
	tree.create_timer(seconds, true, false, true).timeout.connect(func():
		printerr("TEST HUNG: still running after %d s" % int(seconds))
		finish()
		tree.quit(1))


## Removes a folder and everything in it.
static func wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		wipe(path + "/" + sub)
	DirAccess.remove_absolute(path)
