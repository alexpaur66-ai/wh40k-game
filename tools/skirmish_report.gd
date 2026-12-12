extends SceneTree
## Win rates of every hero class against every other in the Skirmish stages, each
## side attacking in half the fights. godot --headless --path . -s res://tools/skirmish_report.gd
## After the class tables comes "The new skills" (decision 0041): each class with its
## faction special or a shared skill, and at a table where every hero took one.
## Options after "--": n=200 fights per cell, brief (one line per stage), stage=2 one
## stage, skills (only the new skills' section), noskills (only the class tables), and
## third=/swap=/faction= to weigh a skill in every build (decision 0034).

var n := 200
var brief := false
var only := -1  # "stage=2" runs the second stage alone
var tables := true
var skill_section := true

## Shared skills that fight. Recruitment and Supply Lines do nothing in a battle: taking
## one costs the hero the rank it would have put elsewhere, like any non-fighting skill.
const SHARED_FIGHTING := ["fire_discipline", "shock_assault", "warding"]
## The band every class average keeps (decision 0007), and how far a skill that counters
## one kind of hero may take that class's average when every foe holds it (decision 0041).
const BAND := [35, 65]
const COUNTER_FLOOR := 30

var skill_n := 100  # fights per pair in the new skills' section ("sn=")
var takes: Array = []  # "take=a,b": the section's "takes" columns instead of the usual ones
var foes: Array = []  # "foes=a,b": its "all take" columns
var classes: Array = []
var typical_avg := {}  # "class/stage" -> average, from the class tables


func _initialize() -> void:
	GameData.ensure_loaded()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.substr(2))
		if a == "brief":
			brief = true
		if a == "skills":
			tables = false
		if a == "noskills":
			skill_section = false
		if a.begins_with("sn="):
			skill_n = int(a.substr(3))
		if a.begins_with("take="):
			takes = Array(a.substr(5).split(","))
		if a.begins_with("foes="):
			foes = Array(a.substr(5).split(","))
		if a.begins_with("stage="):
			only = int(a.substr(6)) - 1
		if a.begins_with("third="):
			Balance.typical_third = a.substr(6)   # "special" or a skill id: taken third (decision 0034)
		if a.begins_with("faction="):
			Balance.typical_third_faction = a.substr(8)   # only this faction's classes take it
		if a.begins_with("swap="):
			Balance.typical_swap = a.substr(5)   # the skill it replaces, if the build has it
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	if tables:
		_class_tables()
	if skill_section:
		_new_skills()
	quit()


func _class_tables() -> void:
	print("# Skirmish report\n\nWin %% of each hero class (row) against each (column) in the title screen's Skirmish stages, typical build (Balance.typical_hero), each side attacking in half of %d fights. Regenerate with tools/skirmish_report.gd." % n) if not brief else null
	for stage in Balance.SKIRMISH_STAGES.size():
		if only >= 0 and stage != only:
			continue
		var summary := "%-12s" % Balance.SKIRMISH_STAGES[stage]["name"]
		var lo := 100
		var hi := 0
		if not brief:
			print("\n## ", Balance.SKIRMISH_STAGES[stage]["name"])
		var head := "| attacker \\ defender |"
		for b in classes:
			head += " %s |" % b[1]
		if not brief:
			print(head + " avg |")
			print("|---".repeat(classes.size() + 2) + "|")
		for a in classes:
			var line := "| %s |" % a[1]
			var total := 0.0
			for b in classes:
				var win := _cell(a, b, stage, "", "")
				var pct := int(100.0 * roundi(win * n) / n)  # as 100 * wins / n, without the float's rounding
				line += " %d |" % pct
				if a != b:
					lo = mini(lo, pct)
					hi = maxi(hi, pct)
				total += win
			typical_avg["%s/%d" % [a[1], stage]] = 100.0 * total / classes.size()
			if not brief:
				print(line, " avg %d |" % int(100.0 * total / classes.size()))
			summary += " %s %d" % [a[1].substr(0, 5), int(100.0 * total / classes.size())]
		if brief:
			print(summary, "  cells %d..%d" % [lo, hi])


## Share of fights class `a` wins against class `b` in `stage`, each attacking in half.
## take_a and take_b: a skill that side's hero took (Balance.take_skill), "" for the typical build.
func _cell(a: Array, b: Array, stage: int, take_a: String, take_b: String, fights := -1) -> float:
	return Balance.class_duel(a[1], b[1], stage, n if fights < 0 else fights, take_a, take_b)


## Average win % of `a` against all eight classes.
func _avg(a: Array, stage: int, take_a: String, take_b: String) -> float:
	if take_a == "" and take_b == "" and typical_avg.has("%s/%d" % [a[1], stage]):
		return typical_avg["%s/%d" % [a[1], stage]]
	var total := 0.0
	for b in classes:
		total += _cell(a, b, stage, take_a, take_b, skill_n)
	return 100.0 * total / classes.size()


func _new_skills() -> void:
	# [heading, the row's skill, the foes' skill, "takes" or "all"]
	var cols: Array = [["typical", "", "", "typical"]]
	if takes.is_empty() and foes.is_empty():
		takes = ["special"] + SHARED_FIGHTING
		foes = ["special"] + SHARED_FIGHTING
	if not foes.is_empty() and not foes.has("supply"):
		foes.append("supply")
	for s in takes:
		cols.append(["takes " + _skill_name(s), s, "", "takes"])
	for s in foes:
		cols.append(["all take " + _skill_name(s), s, s, "price" if s == "supply" else "all"])
	if not brief:
		print("\n## The new skills\n")
		print("Average win %% of each class against all eight with one skill of decision 0034 in the build, %d fights per pair. The skill is held at the rank a hero's second skill has at that level (Basic at level 2, Advanced at level 6, Master at level 12) and paid for with Fortitude's ranks, or the build's last ranks where it has no Fortitude (at level 12 always Fortitude's place, as in decision 0034). \"Own special\" is the hero's faction's special. Bands (decision 0041):" % skill_n)
		print("\n- **typical**: the class table's build, %d-%d%% (decision 0007)." % [BAND[0], BAND[1]])
		print("- **takes**: the row's hero took the skill, every foe keeps the typical build. A skill must not make the class that takes it too strong: at most %d%%. Below %d%% only says the class's usual build is the better pick." % [BAND[1], BAND[0]])
		print("- **all take**: every hero at the table took it, the row's too. \"All take Supply Lines\" is the price of the rank alone (Supply Lines and Recruitment do nothing in a battle). In brackets, the skill's own effect: all take it, less all take Supply Lines. Added to the typical average it must not push a class the skill counters below %d%%. A class it lifts is the mirror of the classes it counters; how strong the skill makes its own holder is the takes column." % COUNTER_FLOOR)
	var outside: Array = []
	for stage in Balance.SKIRMISH_STAGES.size():
		if only >= 0 and stage != only:
			continue
		var sname: String = Balance.SKIRMISH_STAGES[stage]["name"]
		if not brief:
			print("\n### %s (level %d)" % [sname, int(Balance.SKIRMISH_STAGES[stage]["level"])])
			var head := "| class |"
			for c in cols:
				head += " %s |" % c[0]
			print(head)
			print("|---".repeat(cols.size() + 1) + "|")
		for a in classes:
			var vals: Array = []
			var typical := 0
			var price := 0
			for c in cols:
				var v := int(_avg(a, stage, c[1], c[2]))
				vals.append(v)
				if c[3] == "typical":
					typical = v
				if c[3] == "price":
					price = v
			var line := "| %s |" % a[1]
			for k in cols.size():
				var c: Array = cols[k]
				var v: int = vals[k]
				var cell := "%d" % v
				var bad := false
				match c[3]:
					"typical":
						bad = v < BAND[0] or v > BAND[1]
					"takes":
						bad = v > BAND[1]
					"all":
						cell += " (%+d)" % (v - price)
						bad = typical + v - price < COUNTER_FLOOR
				if bad:
					cell += " **!**"
					outside.append("%s, %s, %s: %s" % [sname, a[1], c[0], cell.replace(" **!**", "")])
				line += " %s |" % cell
			print((sname.substr(0, 12) + " " if brief else "") + line)
	print("\nOutside the band: ", "none" if outside.is_empty() else "; ".join(outside))
	if not brief:
		print("(**!** outside its band.)")


func _skill_name(s: String) -> String:
	return "own special" if s == "special" else String(GameData.skills[s]["name"])
