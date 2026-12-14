class_name BuildInfo
extends RefCounted
## Which build of the game this is (decision 0040). CI writes data/build.json before the
## import: the day and time (UTC) it was built, the short commit and the run number. The copy in the repo
## says "dev", so a game started from the editor or the tests calls itself a development
## build. The title screen shows label(); every file the game writes for feedback and every
## self-test report begins with stamp(); a save's summary keeps short().

const PATH := "res://data/build.json"
## When the build keeper's morning build is made each day (UTC, its scheduled task "Morning
## build"): a commit built after it first reaches players in the next morning's build.
const MORNING_BUILD := "05:17"

static var _info: Dictionary = {}


## {"build", "date", "time", "commit", "run", "ref"}: "dev" and blanks when CI did not stamp it.
static func info() -> Dictionary:
	if _info.is_empty():
		_info = {"build": "dev", "date": "", "time": "", "commit": "", "run": 0, "ref": ""}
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


## The day of the morning build that first carries this build's commit ("2026-12-14"), which
## is how What's new tags what each build added (decision 0056); "" for a development build.
static func morning_build() -> String:
	return morning_build_of(String(info()["date"]), String(info()["time"]))


## The morning build that first carries a commit CI built on `date` at `time` (UTC, "HH:MM"):
## that day's if it was built before MORNING_BUILD, else the next day's. Without a time, the
## day itself.
static func morning_build_of(date: String, time: String) -> String:
	if date == "":
		return ""
	if time == "" or time < MORNING_BUILD:
		return date
	var unix := Time.get_unix_time_from_datetime_string(date + "T12:00:00")
	return Time.get_date_string_from_unix_time(unix + 86400)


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
