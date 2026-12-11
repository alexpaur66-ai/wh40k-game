class_name BuildInfo
extends RefCounted
## Which build of the game this is (decision 0040). CI writes data/build.json before the
## import: the day it was built, the short commit and the run number. The copy in the repo
## says "dev", so a game started from the editor or the tests calls itself a development
## build. The title screen shows label(); every file the game writes for feedback and every
## self-test report begins with stamp(); a save's summary keeps short().

const PATH := "res://data/build.json"

static var _info: Dictionary = {}


## {"build", "date", "commit", "run", "ref"}: "dev" and blanks when CI did not stamp it.
static func info() -> Dictionary:
	if _info.is_empty():
		_info = {"build": "dev", "date": "", "commit": "", "run": 0, "ref": ""}
		if FileAccess.file_exists(PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if typeof(parsed) == TYPE_DICTIONARY:
				for k in _info:
					if parsed.has(k) and parsed[k] != null:
						_info[k] = parsed[k]
	return _info


## True for a build CI made (it has a commit), false for "dev".
static func stamped() -> bool:
	return String(info()["commit"]) != ""


## The build in a few characters: the short commit, or "dev".
static func short() -> String:
	return String(info()["commit"]) if stamped() else "dev"


## What the title screen shows: "Build 2026-12-11 · 385867a · run 212", or "Development build".
static func label() -> String:
	if not stamped():
		return "Development build"
	var parts: Array = []
	for k in ["date", "commit"]:
		if String(info()[k]) != "":
			parts.append(String(info()[k]))
	if int(info()["run"]) > 0:
		parts.append("run %d" % int(info()["run"]))
	return "Build " + " · ".join(parts)


## The first line of every feedback and self-test file: the game, the build and its engine.
static func stamp() -> String:
	var ref := String(info()["ref"])
	return "Crusade of Embers, %s%s, Godot %s" % [label().to_lower() if not stamped() else label(),
		(" (%s)" % ref) if ref != "" else "", String(Engine.get_version_info().get("string", ""))]
