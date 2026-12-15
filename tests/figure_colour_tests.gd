extends RefCounted
## Tests of decision 0059: the battle models stand in their faction's colours, so that on the
## battlefield, where a figure is 25 to 90 pixels tall, Marines read blue, Orks green-skinned, Sisters
## black and Chaos black with violet in it, not four kinds of brown. tools/art/grade_figures.py grades
## them and records which in tools/art/figure_grade.json. Run by tests/run_tests.gd as
## test_figure_colours. The shares below are counted the way the tool's own numbers were.

var t  # the test runner; t.check(cond, what)

const TESTS := [
	"the_record_names_every_faction_figure",
	"each_faction_stands_in_its_colour",
]

const FIGURES := "res://assets/art/figures/"
const RECORD := "res://tools/art/figure_grade.json"


func run(runner) -> void:
	t = runner
	GameData.ensure_loaded()
	for name in TESTS:
		t.check(call(name) == true, "figure colour test %s ran to its end" % name)


## {figure id: faction} of every unit and hero class of the four factions that has a battle model.
func faction_figures() -> Dictionary:
	var out := {}
	for uid in GameData.units:
		var fac := String(GameData.units[uid].get("faction", ""))
		if GameData.factions.has(fac) and FileAccess.file_exists(FIGURES + String(uid) + "_idle.webp"):
			out[String(uid)] = fac
	for cid in GameData.hero_classes:
		var fac := String(GameData.hero_classes[cid].get("faction", ""))
		if GameData.factions.has(fac) and FileAccess.file_exists(FIGURES + "hero_" + String(cid) + "_idle.webp"):
			out["hero_" + String(cid)] = fac
	return out


## Of a figure's solid pixels, the share that is green, blue (not violet), violet, and dark.
func shares(id: String) -> Dictionary:
	var img := Image.new()
	if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(FIGURES + id + "_idle.webp")) != OK:
		return {}
	img.convert(Image.FORMAT_RGBA8)
	var px := img.get_data()
	var n := 0
	var green := 0
	var blue := 0
	var violet := 0
	var dark := 0
	for i in range(0, px.size(), 4):
		if px[i + 3] < 128:
			continue
		var r := float(px[i])
		var g := float(px[i + 1])
		var b := float(px[i + 2])
		n += 1
		if g > r * 1.05 and g > b * 1.05:
			green += 1
		if b > g * 1.02 and g > r * 1.02:   # blue leaning to azure, as the Chapter's
			blue += 1
		if b > g * 1.08 and r > g * 1.02:   # blue leaning to red
			violet += 1
		if maxf(r, maxf(g, b)) < 0.26 * 255.0:
			dark += 1
	if n == 0:
		return {}
	return {"green": float(green) / n, "blue": float(blue) / n, "violet": float(violet) / n, "dark": float(dark) / n}


func the_record_names_every_faction_figure() -> bool:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(RECORD))
	t.check(parsed is Dictionary and parsed.has("graded") and int(parsed.get("version", 0)) >= 1, "tools/art/figure_grade.json says which figures are graded")
	if not (parsed is Dictionary):
		return true
	var graded: Array = parsed["graded"]
	var figures := faction_figures()
	t.check(figures.size() >= 40, "the factions' battle models are found (%d)" % figures.size())
	for id in figures:
		t.check(graded.has(id), "%s (%s) is graded: run tools/art/grade_figures.py after importing its sheet" % [id, figures[id]])
	for id in graded:
		t.check(figures.has(String(id)), "%s in the record is a faction figure with a battle model" % id)
	# Monsters stay as painted.
	for uid in GameData.units:
		if String(GameData.units[uid].get("faction", "")) == "neutral":
			t.check(not graded.has(String(uid)), "%s is a monster and stays as painted" % uid)
	return true


## As painted, the figures of every faction were brown: an Ork's had two pixels in a thousand green
## and a Chaos one six in a hundred violet. Graded: Marines 24 to 73% blue, Orks 12% green on average
## (a machine with one grot in it has 2%), Chaos 16 to 71% violet, Sisters a quarter and more black
## and none of the three.
func each_faction_stands_in_its_colour() -> bool:
	var by := {}
	var figures := faction_figures()
	for id in figures:
		var s := shares(String(id))
		t.check(not s.is_empty(), "%s's idle pose can be read" % id)
		if s.is_empty():
			continue
		if not by.has(figures[id]):
			by[figures[id]] = []
		by[figures[id]].append(s)
		match String(figures[id]):
			"space_marines":
				t.check(float(s["blue"]) >= 0.2, "%s stands in the Chapter's blue (%d%% of it)" % [id, int(float(s["blue"]) * 100)])
			"orks":
				t.check(float(s["green"]) >= 0.01 and float(s["blue"]) < 0.05, "%s shows green skin (%.1f%% of it)" % [id, float(s["green"]) * 100.0])
			"chaos":
				t.check(float(s["violet"]) >= 0.1, "%s stands in black with violet in it (%d%% of it)" % [id, int(float(s["violet"]) * 100)])
			"sororitas":
				t.check(float(s["dark"]) >= 0.2 and float(s["blue"]) < 0.05 and float(s["violet"]) < 0.05 and float(s["green"]) < 0.05,
					"%s stands in black, neither blue, green nor violet (%d%% dark)" % [id, int(float(s["dark"]) * 100)])
	t.check(by.size() == 4, "all four factions have battle models (%s)" % str(by.keys()))
	var mean := func(fac: String, key: String) -> float:
		var sum := 0.0
		for s in by.get(fac, []):
			sum += float(s[key])
		return sum / maxf(1.0, float(by.get(fac, []).size()))
	t.check(mean.call("orks", "green") >= 0.06, "an Ork army shows its green (%.1f%% of its figures)" % (float(mean.call("orks", "green")) * 100.0))
	t.check(mean.call("space_marines", "blue") >= 0.4, "a Marine army is blue (%d%%)" % int(float(mean.call("space_marines", "blue")) * 100))
	t.check(mean.call("chaos", "violet") >= 0.3, "a Chaos army is black and violet (%d%%)" % int(float(mean.call("chaos", "violet")) * 100))
	# No faction's colour is another's.
	t.check(mean.call("space_marines", "blue") > 5.0 * maxf(mean.call("chaos", "blue"), maxf(mean.call("sororitas", "blue"), mean.call("orks", "blue"))), "blue is the Marines' alone")
	t.check(mean.call("orks", "green") > 5.0 * maxf(mean.call("chaos", "green"), maxf(mean.call("sororitas", "green"), mean.call("space_marines", "green"))), "green is the Orks' alone")
	t.check(mean.call("chaos", "violet") > 5.0 * maxf(mean.call("sororitas", "violet"), maxf(mean.call("orks", "violet"), mean.call("space_marines", "violet"))), "violet is Chaos's alone")
	return true
