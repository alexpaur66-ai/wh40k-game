extends RefCounted
## Tests of how powers are seen and heard (decision 0048): every sheet a power, a kind or a mark can
## ask for was baked; every power has a cast sound, a landing sound and (for its reach) a travel
## sound; kinds and reaches each have their own; powers that do different things never look alike;
## a power this file has never heard of looks like its kind; and the marks a power leaves on a unit
## come and go with the rules. Run by tests/run_tests.gd as test_power_looks.

var t  # the test runner; t.check(cond, what)

const TESTS := [
	"every_sheet_is_baked",
	"every_power_has_its_sounds",
	"each_kind_and_reach_has_its_own",
	"powers_that_differ_look_apart",
	"a_new_power_looks_like_its_kind",
	"marks_follow_the_rules",
	"marks_follow_the_events",
]


func run(runner) -> void:
	t = runner
	GameData.ensure_loaded()
	for name in TESTS:
		t.check(call(name) == true, "power look test %s ran to its end" % name)


## Battle powers (map powers have no battle look).
func battle_powers() -> Array:
	var out: Array = []
	for pid in GameData.powers:
		var p: Dictionary = GameData.powers[pid]
		if String(p.get("use", "")) != "map" and p.has("effect"):
			out.append(String(pid))
	out.sort()
	return out


func sound_exists(id: String) -> bool:
	for ext in ["wav", "ogg"]:
		if FileAccess.file_exists("res://assets/audio/sfx/%s_01.%s" % [id, ext]):
			return true
	return false


func every_sheet_is_baked() -> bool:
	var missing: Array = []
	for n in FxRecipes.all_names():
		if not FileAccess.file_exists("res://assets/fx/%s.json" % n) or FxSheet.info(String(n)).is_empty():
			missing.append(n)
	t.check(missing.is_empty(), "every sheet FxRecipes can ask for is baked in assets/fx: missing %s" % str(missing))
	for pid in battle_powers():
		var look := FxRecipes.power(pid, String(GameData.powers[pid]["effect"].get("type", "buff")))
		for part in ["cast", "fly", "hit", "then", "raise"]:
			var n := String(look[part])
			if n != "" and FxSheet.info(n).is_empty():
				missing.append("%s.%s=%s" % [pid, part, n])
	t.check(missing.is_empty(), "every battle power's sheets are baked: missing %s" % str(missing))
	return true


func every_power_has_its_sounds() -> bool:
	var missing: Array = []
	for pid in battle_powers():
		var look := FxRecipes.power(pid, String(GameData.powers[pid]["effect"].get("type", "buff")))
		for key in ["sfx", "cast_sfx", "reach_sfx"]:
			var id := String(look[key])
			if key == "reach_sfx" and id == "":
				continue   # a bolt, a touch or a power on the hero itself has no travel sound
			if not sound_exists(id):
				missing.append("%s.%s=%s" % [pid, key, id])
	for pid in GameData.powers:
		if String(GameData.powers[pid].get("use", "")) == "map":
			var id := String(FxRecipes.map_power(pid).get("sfx", ""))
			if not sound_exists(id):
				missing.append("%s(map)=%s" % [pid, id])
	t.check(missing.is_empty(), "every power's cast, landing, travel and map sound is in assets/audio/sfx: missing %s" % str(missing))
	for fam in FxRecipes.FAMILY_COLOR:
		t.check(sound_exists("pw_cast_" + fam), "the %s family has its own cast sound" % fam)
	return true


func each_kind_and_reach_has_its_own() -> bool:
	var sounds := {}
	var sheets := {}
	for land in FxRecipes.KIND_FX:
		var kfx: Dictionary = FxRecipes.KIND_FX[land]
		var sfx := String(kfx.get("sfx", ""))
		if sfx != "":
			t.check(not sounds.has(sfx), "kind %s has a sound of its own (%s, also %s)" % [land, sfx, sounds.get(sfx, "")])
			sounds[sfx] = land
		var sheet := String(kfx.get("sheet", ""))
		if sheet != "":
			t.check(not sheets.has(sheet), "kind %s lands with a sheet of its own (%s, also %s)" % [land, sheet, sheets.get(sheet, "")])
			sheets[sheet] = land
	var reach_sounds := {}
	for reach in FxRecipes.REACH_SFX:
		var sfx := String(FxRecipes.REACH_SFX[reach])
		t.check(not reach_sounds.has(sfx) and not sounds.has(sfx), "reach %s travels with a sound of its own (%s)" % [reach, sfx])
		reach_sounds[sfx] = reach
	# Every reach the rules know (Powers' targets) has a look.
	for target in FxRecipes.REACH:
		t.check(String(FxRecipes.REACH[target]) != "", "target %s has a reach" % target)
	return true


## Before decision 0048, 70 of 87 battle powers shared their look and sound with another and five
## sounds served them all. Now two powers look alike only if they do the same kind of thing, by the
## same reach, from the same family.
func powers_that_differ_look_apart() -> bool:
	var by_sig := {}
	var used_sounds := {}
	for pid in battle_powers():
		var sig := FxRecipes.signature(pid)
		var k := FxRecipes.kind_of(pid)
		var what := "%s|%s|%s" % [k["reach"], k["land"], FxRecipes.family(pid)]
		if by_sig.has(sig):
			t.check(by_sig[sig][1] == what, "%s and %s do different things (%s, %s) but look alike: %s" % [pid, by_sig[sig][0], what, by_sig[sig][1], sig])
		else:
			by_sig[sig] = [pid, what]
		var look := FxRecipes.power(pid, String(GameData.powers[pid]["effect"].get("type", "buff")))
		used_sounds[look["sfx"]] = true
		used_sounds[look["cast_sfx"]] = true
		if String(look["reach_sfx"]) != "":
			used_sounds[look["reach_sfx"]] = true
	var n := battle_powers().size()
	t.check(by_sig.size() * 10 >= n * 8, "at least four in five battle powers look like no other (%d looks for %d powers)" % [by_sig.size(), n])
	t.check(used_sounds.size() >= 20, "the powers use at least 20 sounds (%d)" % used_sounds.size())
	return true


## A power added to data/powers.json with no line in FxRecipes (thread 1's new ones tonight) looks
## like its kind, in its family's colour.
func a_new_power_looks_like_its_kind() -> bool:
	var cases := [
		["dark_hereticus", {"type": "blast", "target": "line", "damage": 10, "burn": 4}, "line", "burn", "land_burn_warp", ["burn"]],
		["acts_of_faith", {"type": "blast", "target": "line", "damage": 10, "burn": 4}, "line", "burn", "land_burn", ["burn"]],
		["librarius", {"type": "blast", "target": "enemies", "damage": 10, "stun_pct": 30}, "storm", "stun", "land_stun", ["stun"]],
		["rites_of_battle", {"type": "buff", "target": "ally", "shield_pct": 20}, "touch", "shield", "mark_shield", ["shield"]],
		["hymns_and_rites", {"type": "buff", "target": "allies", "ward_pct": 20}, "wave", "ward", "land_ward", ["ward"]],
		["waaagh", {"type": "heal", "target": "ally", "revive_pct": 30}, "touch", "revive", "warp_in_waaagh", []],
		["dark_pacts", {"type": "curse", "target": "enemy", "attack": -2}, "bolt", "curse", "", ["curse"]],
		["power_of_the_waaagh", {"type": "buff", "target": "near", "again": true}, "nova", "again", "land_again", []],
	]
	var id := "_look_test_power"
	for c in cases:
		GameData.powers[id] = {"discipline": c[0], "effect": c[1]}
		var look := FxRecipes.power(id, String(c[1]["type"]))
		t.check(look["reach"] == c[2] and look["land"] == c[3], "a new %s power reaches as %s and lands as %s: %s/%s" % [c[0], c[2], c[3], look["reach"], look["land"]])
		if String(c[4]) != "":
			t.check(look["hit"] == c[4], "a new %s %s power lands with %s: %s" % [c[0], c[3], c[4], look["hit"]])
		t.check(look["marks"] == c[5], "a new %s power leaves %s: %s" % [c[0], str(c[5]), str(look["marks"])])
		t.check(look["color"] == FxRecipes.FAMILY_COLOR[FxRecipes.family(id)], "a new %s power takes its family's colour" % c[0])
	# A list FxRecipes does not know: its faction's family.
	GameData.powers[id] = {"discipline": "_unknown_list", "faction": "orks", "effect": {"type": "buff", "target": "allies", "attack": 2}}
	t.check(FxRecipes.family(id) == "waaagh", "a power of an unknown Ork list is the Waaagh!'s green: %s" % FxRecipes.family(id))
	GameData.powers.erase(id)
	return true


## A stand-in for the battlefield: tokens by side and slot, as PowerMarks asks for them.
class FakeTok:
	var key := ""
	var side := ""
	var slot := 0
	var alive := true
	var alpha := 1.0
	var big := false


class FakeScene extends Node:
	var toks := {}

	func _tok(side: String, slot: int):
		return toks.get("%s:%d" % [side, slot])

	func _tok_of(u: Dictionary):
		return toks.get("%s:%d" % [u["side"], u["slot"]])


func fake_scene() -> FakeScene:
	var sc := FakeScene.new()
	for side in ["attacker", "defender"]:
		for slot in [-1, 0, 1, 2]:
			var tok := FakeTok.new()
			tok.key = "%s:%d" % [side, slot]
			tok.side = side
			tok.slot = slot
			sc.toks[tok.key] = tok
	return sc


func pick_power(test: Callable) -> String:
	for pid in battle_powers():
		if test.call(GameData.powers[pid]["effect"]):
			return pid
	return ""


func unit(side: String, slot: int, extra := {}) -> Dictionary:
	var u := {"side": side, "slot": slot, "total_hp": 100, "start_hp": 100, "effects": [], "burns": {}, "stunned": 0, "shield": 0}
	u.merge(extra, true)
	return u


func marks_follow_the_rules() -> bool:
	var m := PowerMarks.new()
	m.scene = fake_scene()
	var shield := pick_power(func(fx): return fx.has("shield_pct"))
	var ward := pick_power(func(fx): return fx.has("ward_pct") or fx.has("shot_ward_pct"))
	var burn := pick_power(func(fx): return fx.has("burn"))
	var curse := pick_power(func(fx): return String(fx.get("type", "")) == "curse" and not fx.has("burn"))
	t.check(shield != "" and ward != "" and burn != "" and curse != "", "there are shield, ward, burn and curse powers to test with")
	var units := [
		unit("attacker", 0, {"effects": [shield], "shield": 25}),
		unit("attacker", 1, {"effects": [shield], "shield": 0}),
		unit("attacker", 2, {"effects": [ward]}),
		unit("defender", 0, {"burns": {burn: 2}, "stunned": 1}),
		unit("defender", 1, {"effects": [curse]}),
		unit("defender", 2, {"effects": [curse], "total_hp": 0}),
	]
	m.from_rules(units)
	t.check(m.has_mark("attacker:0", "shield"), "a unit with a shield left stands under a dome")
	t.check(not m.has_mark("attacker:1", "shield"), "a shield broken through leaves no dome")
	t.check(is_equal_approx(float(m.marks["attacker:0"]["shield"]["amount"]), 1.0), "a shield of a quarter of the unit's health shows at full strength")
	t.check(m.has_mark("attacker:2", "ward"), "a warded unit shows its ward")
	t.check(m.has_mark("defender:0", "burn") and m.has_mark("defender:0", "stun"), "a burning, stunned unit burns and has stars")
	t.check(m.has_mark("defender:1", "curse"), "a cursed unit shows its curse")
	t.check(not m.marks.has("defender:2"), "the fallen carry no marks")
	t.check(m.badges.get("attacker:0", []) == [shield] and m.badges.get("defender:0", []) == [burn], "badges name the powers on a unit: %s" % str(m.badges))
	# The rules win: once the shield is gone and the burn put out, the marks go.
	units[0]["shield"] = 0
	units[3]["burns"] = {}
	units[3]["stunned"] = 0
	m.from_rules(units)
	t.check(not m.has_mark("attacker:0", "shield") and not m.marks.has("defender:0"), "marks go when the rules say the power is spent")
	m.scene.free()
	m.free()
	return true


func marks_follow_the_events() -> bool:
	var m := PowerMarks.new()
	m.scene = fake_scene()
	var burn := pick_power(func(fx): return fx.has("burn") and String(fx.get("type", "")) == "blast")
	var stun := pick_power(func(fx): return fx.has("stun_pct"))
	var lasting := pick_power(func(fx): return fx.has("rounds") and FxRecipes.marks_of(fx).size() == 1)
	var cleanse := pick_power(func(fx): return fx.get("cleanse", false))
	t.check(burn != "" and stun != "" and lasting != "", "there are burn, stun and lasting powers to test with")
	# A burn lands only where the dice set the target alight; a stun only where it stunned.
	m.power({"power": burn, "targets": [{"side": "defender", "slot": 0, "status": ["burn"]}, {"side": "defender", "slot": 1, "status": []}]})
	t.check(m.has_mark("defender:0", "burn") and not m.has_mark("defender:1", "burn"), "a burn shows only on the target set alight")
	m.power({"power": stun, "targets": [{"side": "defender", "slot": 1, "status": ["stun"]}, {"side": "defender", "slot": 2, "status": []}]})
	t.check(m.has_mark("defender:1", "stun") and not m.has_mark("defender:2", "stun"), "stars show only on the target stunned")
	m.stunned("defender", 1)
	t.check(not m.has_mark("defender:1", "stun"), "the stars go once the unit has lost its turn")
	# A stun of two turns keeps its stars over a round's end and through the first turn lost.
	var long_stun := pick_power(func(fx): return int(fx.get("stun_turns", 1)) >= 2)
	if long_stun != "":
		var turns := int(GameData.powers[long_stun]["effect"]["stun_turns"])
		m.power({"power": long_stun, "targets": [{"side": "defender", "slot": 2, "status": ["stun"]}]})
		m.round_passed()
		t.check(m.has_mark("defender:2", "stun"), "%s's stars last past the end of a round" % long_stun)
		for i in turns - 1:
			m.stunned("defender", 2)
		t.check(m.has_mark("defender:2", "stun"), "and until the last of its %d turns is lost" % turns)
		m.stunned("defender", 2)
		t.check(not m.has_mark("defender:2", "stun"), "then they go")
	# A power turned aside leaves nothing.
	m.power({"power": burn, "targets": [{"side": "defender", "slot": 2, "status": ["burn", "denied"]}]})
	t.check(not m.has_mark("defender:2", "burn"), "a power turned aside leaves no mark")
	# A power for some rounds counts down with the rounds.
	if lasting != "":
		var rounds := int(GameData.powers[lasting]["effect"]["rounds"])
		var mark := String(FxRecipes.marks_of(GameData.powers[lasting]["effect"])[0])
		m.power({"power": lasting, "targets": [{"side": "attacker", "slot": 0, "status": []}]})
		t.check(m.has_mark("attacker:0", mark), "%s shows its %s" % [lasting, mark])
		for i in rounds:
			m.round_passed()
		t.check(not m.has_mark("attacker:0", mark), "the %s goes when %s's %d rounds are over" % [mark, lasting, rounds])
		t.check(not m.badges.has("attacker:0"), "and its badge with it")
	if cleanse != "":
		m.power({"power": burn, "targets": [{"side": "attacker", "slot": 1, "status": ["burn"]}]})
		m.power({"power": cleanse, "targets": [{"side": "attacker", "slot": 1, "status": ["cleansed"]}]})
		t.check(not m.has_mark("attacker:1", "burn"), "a cleansing puts out a burn")
	# The fallen lose their marks.
	m.power({"power": burn, "targets": [{"side": "defender", "slot": 0, "status": ["burn"], "left": 0}]})
	t.check(not m.marks.has("defender:0"), "a stack that falls to the power keeps no marks")
	m.forget("defender:1")
	t.check(not m.marks.has("defender:1"), "a stack that falls keeps no marks")
	m.scene.free()
	m.free()
	return true
