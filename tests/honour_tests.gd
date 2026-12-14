extends RefCounted
## Tests of the hosts on the battlefield and of heroes who look their legend (decision 0035):
## how many pictures a stack's host shows and how it thins, the honours a hero earns every five
## levels, and the epithets it earns by deeds. Run by tests/run_tests.gd as test_honours.

var t  # the test runner; t.check(cond, what)

const TESTS := [
	"a_host_shows_its_numbers",
	"a_host_thins_with_losses",
	"hosts_stand_in_three_styles",
	"plates_name_the_role",
	"honours_come_every_five_levels",
	"the_escort_is_the_factions_elite",
	"epithets_need_their_deeds",
	"a_boss_slain_names_the_hero",
	"strongholds_taken_name_the_hero",
	"a_fallen_foe_and_twice_the_odds",
	"old_heroes_have_no_deeds",
	"epithets_go_with_the_hero_between_chapters",
	"the_battle_report_carries_the_new_names",
]


func run(runner) -> void:
	t = runner
	GameData.ensure_loaded()
	for name in TESTS:
		t.check(call(name) == true, "honour test %s ran to its end" % name)


func new_game(f0 := "sororitas", f1 := "orks", seed := 4321) -> GameState:
	return GameState.new_game("ember_reach", [{"name": "Red", "faction": f0}, {"name": "Blue", "faction": f1}], seed)


func a_host_shows_its_numbers() -> bool:
	t.check(FigureRig.host_pictures(1, 3) == 1 and FigureRig.host_pictures(3, 3) == 1, "up to one picture's worth shows one picture")
	t.check(FigureRig.host_pictures(6, 3) == 2 and FigureRig.host_pictures(18, 3) == 6, "a picture for every three models up to six pictures")
	var last := 0
	for n in [6, 12, 30, 94, 200, 500, 2000, 100000]:
		var p := FigureRig.host_pictures(n, 3)
		t.check(p >= last, "more models never show fewer pictures (%d models: %d)" % [n, p])
		last = p
	t.check(FigureRig.host_pictures(500, 3) >= 48, "five hundred make a great host (%d)" % FigureRig.host_pictures(500, 3))
	t.check(FigureRig.host_pictures(2000, 3) == FigureRig.HOST_MAX, "two thousand show the most a host shows (%d)" % FigureRig.host_pictures(2000, 3))
	t.check(FigureRig.host_pictures(94, 3) >= 24, "a stack of ninety shows a host, not a squad (%d)" % FigureRig.host_pictures(94, 3))
	t.check(FigureRig.host_pictures(100000, 3) == FigureRig.HOST_MAX, "no host shows more than HOST_MAX")
	t.check(FigureRig.host_pictures(3, 1, true) == 3 and FigureRig.host_pictures(40, 1, true) == FigureRig.BIG_MAX, "big machines one to a picture, at most BIG_MAX")
	t.check(FigureRig.host_pictures(0, 3) == 1, "an empty stack still has its one picture")
	var prev := 2.0
	for n in [1, 2, 3, 4, 10, 20, FigureRig.HOST_MAX]:
		var k := FigureRig.size_k(n)
		t.check(k <= prev and k > 0.3, "the more pictures, the smaller each (%d: %.2f)" % [n, k])
		prev = k
	# Every unit with a battle model makes a host that knows its leader and its ground.
	for id in ["battle_sisters", "gretchin", "exorcist", "killa_kans"]:
		var fig := Art.figure(id)
		t.check(not fig.is_empty(), "%s has a battle model" % id)
		if fig.is_empty():
			continue
		var per := 1 if id in FigureRig.ONE_TO_A_PICTURE else 3
		var rig := FigureRig.host(fig, Art.figure_masks(id), FigureRig.host_pictures(500, per, int(GameData.unit(id)["tier"]) >= 4))
		t.check(rig.shown() == rig.squad, "%s: every picture stands at first" % id)
		var ls := rig.lead_size(100.0, 120.0)
		t.check(ls.x > 0.0 and ls.y > 0.0, "%s: the leader has a size" % id)
		if rig.squad > 3:
			var fp := rig.footprint()
			t.check(fp.x > 0.5 and fp.x < 3.0 and fp.y > 0.2 and fp.y < 1.3, "%s: the host keeps to its hex's neighbourhood (%s)" % [id, fp])
	return true


## Decision 0058: a host can stand in ranks (decision 0052's sixty-four small pictures, the way a
## game starts), as a vanguard (the same ranks, darker, behind a front picture that stands large)
## or few and large (at most FEW_MAX pictures). The numbers of decision 0052 hold in "ranks".
func hosts_stand_in_three_styles() -> bool:
	var was := FigureRig.host_style
	t.check(was == "ranks" and FigureRig.HOST_STYLES[0] == "ranks", "hosts stand in ranks unless the player says otherwise")
	for style in FigureRig.HOST_STYLES:
		t.check(FigureRig.HOST_STYLE_NAMES.has(style), "the host style %s has a name for the settings" % style)
	var fig := Art.figure("gretchin")
	FigureRig.host_style = "ranks"
	var ranks_n := FigureRig.host_pictures(2000, 3)
	var ranks_k := FigureRig.size_k(ranks_n)
	var ranks := FigureRig.host(fig, {}, ranks_n)
	t.check(ranks_n == FigureRig.HOST_MAX and is_equal_approx(ranks.lead_k(), 1.0), "ranks: the most pictures, every one the same size")
	FigureRig.host_style = "vanguard"
	var van_n := FigureRig.host_pictures(2000, 3)
	var van := FigureRig.host(fig, {}, van_n)
	t.check(van_n == ranks_n and is_equal_approx(FigureRig.size_k(van_n), ranks_k), "vanguard: the same ranks behind")
	t.check(van.lead_k() > 1.5, "vanguard: the front picture stands large before them (x%.2f)" % van.lead_k())
	t.check(is_equal_approx(FigureRig.host(fig, {}, 3).lead_k(), 1.0), "a squad of three has no vanguard: all three stand large already")
	FigureRig.host_style = "few"
	var few_n := FigureRig.host_pictures(2000, 3)
	t.check(few_n == FigureRig.FEW_MAX, "few and large: at most FEW_MAX pictures (%d)" % few_n)
	t.check(FigureRig.size_k(few_n) > ranks_k * 1.3, "and each stands larger than in the ranks (%.2f against %.2f)" % [FigureRig.size_k(few_n), ranks_k])
	t.check(FigureRig.host_pictures(6, 3) == 2 and FigureRig.host_pictures(40, 1, true) == FigureRig.BIG_MAX, "small squads and big machines stand as in every style")
	var prev := 0
	for n in [3, 10, 30, 100, 400, 2000]:
		var pics := FigureRig.host_pictures(n, 1)
		t.check(pics >= prev, "few and large: more models never show fewer pictures (%d: %d)" % [n, pics])
		prev = pics
	FigureRig.host_style = was
	t.check(FigureRig.host_pictures(2000, 3) == FigureRig.HOST_MAX, "back in ranks, the host is whole again")
	return true


## Decision 0058: the sign beside a stack's count says what the unit is for, read from the data.
func plates_name_the_role() -> bool:
	t.check(UnitRole.of("", true) == "hero", "a hero's plate carries the hero's star")
	var want := {"battle_sisters": "shoot", "seraphim": "jump", "dreadnought": "machine", "boyz": "melee", "burna_boyz": "flame"}
	for id in want:
		if GameData.units.has(id):
			t.check(UnitRole.of(id) == want[id], "%s is %s: %s" % [id, want[id], UnitRole.of(id)])
	t.check(UnitRole.of("_no_such_unit") == "melee", "an unknown unit gets a role all the same")
	var seen := {}
	for id in GameData.units:
		var role := UnitRole.of(String(id))
		t.check(UnitRole.NAMES.has(role), "%s has a role with a name: %s" % [id, role])
		seen[role] = true
	t.check(seen.size() >= 5, "the troops of the game show at least five roles (%s)" % str(seen.keys()))
	for f in GameData.factions:
		var roles := {}
		for id in GameData.units:
			if String(GameData.units[id].get("faction", "")) == String(f):
				roles[UnitRole.of(String(id))] = true
		t.check(roles.size() >= 3, "%s's troops show at least three roles (%s)" % [f, str(roles.keys())])
	return true


func a_host_thins_with_losses() -> bool:
	var rig := FigureRig.host(Art.figure("gretchin"), {}, FigureRig.HOST_MAX)
	t.check(rig.squad == FigureRig.HOST_MAX, "a full host")
	rig.sync_losses(250, 500)
	t.check(rig.shown() == FigureRig.HOST_MAX / 2, "half the models lost, half the pictures fall (%d)" % rig.shown())
	rig.sync_losses(1, 500)
	t.check(rig.shown() == 1, "the last model alive keeps one picture standing")
	rig.sync_losses(400, 500)
	t.check(rig.shown() == int(ceil(FigureRig.HOST_MAX * 0.8)), "raised again, the fallen stand up (%d)" % rig.shown())
	return true


func honours_come_every_five_levels() -> bool:
	var want := {1: 0, 4: 0, 5: 1, 9: 1, 10: 2, 15: 3, 19: 3, 20: 4, 30: 4}
	for lv in want:
		t.check(HeroHonours.tier({"level": lv}) == want[lv], "level %d: %d honours (got %d)" % [lv, want[lv], HeroHonours.tier({"level": lv})])
	t.check(HeroHonours.tier(null) == 0, "no hero, no honours")
	t.check(HeroHonours.size_k({"level": 20}) > HeroHonours.size_k({"level": 10}) and HeroHonours.size_k({"level": 10}) > HeroHonours.size_k({"level": 1}), "a hero stands larger as it rises")
	t.check(HeroHonours.next_words({"level": 3}).begins_with("At level 5") and HeroHonours.next_words({"level": 22}) == "", "the hero screen says what comes next")
	return true


func the_escort_is_the_factions_elite() -> bool:
	for cls in GameData.hero_classes:
		var hero := {"class_id": cls, "level": 20, "name": "Test"}
		var fac := String(GameData.hero_classes[cls]["faction"])
		var guard := String(GameData.factions[fac].get("honour_guard", ""))
		t.check(GameData.units.has(guard) and String(GameData.units[guard]["faction"]) == fac, "%s: the honour guard is one of its own units (%s)" % [cls, guard])
		var e := HeroHonours.escort(hero)
		t.check(e.size() == 3 and bool(e[0].get("banner", false)), "%s at level 20: a banner bearer and two honour guards" % cls)
		t.check(HeroHonours.escort({"class_id": cls, "level": 15}).size() == 1, "%s at level 15: the banner bearer alone" % cls)
		t.check(HeroHonours.escort({"class_id": cls, "level": 14}).is_empty(), "%s below level 15: no escort" % cls)
		var b := HeroHonours.banner(hero)
		t.check(b["emblem"] is Texture2D, "%s: the standard carries the faction's emblem" % cls)
	return true


func epithets_need_their_deeds() -> bool:
	var deeds := Epithets.deeds()
	t.check(deeds.size() >= 6, "six deeds or more")
	for d: Dictionary in deeds:
		for fac in GameData.factions:
			t.check(Epithets.name_of(String(d["id"]), fac) != "", "%s has a name in the %s's voice" % [d["id"], fac])
	var hero := {"class_id": "warboss", "name": "Warboss Grukk"}
	t.check(Epithets.note(hero, "victories", 9) == "", "nine victories are not yet ten")
	t.check(Epithets.note(hero, "victories") == "Da Most Killy", "the tenth victory names an Ork in Ork words")
	t.check(Epithets.note(hero, "victories") == "", "an epithet is earned once")
	t.check(Epithets.titled(hero) == "Warboss Grukk, Da Most Killy", "titled: %s" % Epithets.titled(hero))
	Epithets.note(hero, "boss")
	t.check(Epithets.herald(hero) == "Da Beast Killa, Da Most Killy", "the herald reads the newest first: %s" % Epithets.herald(hero))
	t.check(Epithets.note(hero, "no_such_deed") == "", "an unknown deed counts for nothing")
	return true


func a_boss_slain_names_the_hero() -> bool:
	var gs := new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var boss_id := ""
	for id in GameData.units:
		if GameData.is_boss(id):
			boss_id = id
			break
	t.check(boss_id != "", "a boss to slay")
	var battle := {"context": "lair", "lair_type": "zombie_pit", "attacker_hero_id": int(a["id"]), "defender_hero_id": -1,
		"attacker": {"player": 0, "hero": a.duplicate(true), "stacks": [{"unit": "battle_sisters", "count": 40}]},
		"defender": {"player": -1, "hero": null, "stacks": [{"unit": boss_id, "count": 1}]}}
	var res := {"winner": "attacker", "attacker": {"hero_alive": true}, "defender": {"hero_alive": false}}
	var named := Epithets.note_battle(gs, battle, res)
	t.check(named.any(func(n): return n["epithet"] == "Bane of the Beast"), "slaying a monster lord names a Canoness Bane of the Beast: %s" % [named])
	t.check(a.get("epithets", []).has("boss"), "the epithet is kept on the hero")
	var lost := {"winner": "defender", "attacker": {"hero_alive": false}, "defender": {"hero_alive": false}}
	var b: Dictionary = gs.heroes_of(1)[0]
	var before: Array = b.get("epithets", []).duplicate()
	Epithets.note_battle(gs, battle, lost)
	t.check(b.get("epithets", []) == before, "guards who win earn nobody a name")
	return true


func strongholds_taken_name_the_hero() -> bool:
	var gs := new_game("space_marines", "chaos")
	var a: Dictionary = gs.heroes_of(0)[0]
	a["deeds"] = {"strongholds": 2}
	var enemy_town: Dictionary = gs.towns_of(1)[0]
	gs._kill_hero(gs.heroes_of(1)[0])
	enemy_town["garrison"] = []
	var near: Vector2i = Hex.neighbors(enemy_town["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["pos"] = near
	a["move_left"] = 10
	var res := gs.move_hero(a, [enemy_town["pos"]])
	t.check(enemy_town["owner"] == 0, "the empty stronghold is taken")
	t.check(int(a["deeds"]["strongholds"]) == 3 and a["epithets"].has("strongholds"), "the third stronghold names the Captain")
	t.check(res["events"].any(func(e): return e["type"] == "message" and String(e["text"]).contains("Breacher of Walls")), "and the heralds say so")
	return true


func a_fallen_foe_and_twice_the_odds() -> bool:
	var gs := new_game("chaos", "space_marines")
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	var battle := {"context": "field", "attacker_hero_id": int(a["id"]), "defender_hero_id": int(d["id"]),
		"attacker": {"player": 0, "hero": a.duplicate(true), "stacks": [{"unit": "cultists", "count": 10}]},
		"defender": {"player": 1, "hero": d.duplicate(true), "stacks": [{"unit": "terminators", "count": 10}]}}
	var res := {"winner": "attacker", "attacker": {"hero_alive": true}, "defender": {"hero_alive": false}}
	var named := Epithets.note_battle(gs, battle, res)
	var words: Array = named.map(func(n): return String(n["epithet"]))
	t.check(words.has("Reaper of Champions"), "the foe's hero fell: %s" % [words])
	t.check(words.has("the Defiant"), "ten Cultists beat ten Terminators: outnumbered two to one and more")
	t.check(not d.has("epithets") or d["epithets"].is_empty(), "the beaten earn nothing")
	# The even fight names nobody outnumbered.
	var even := battle.duplicate(true)
	even["defender"]["stacks"] = [{"unit": "cultists", "count": 10}]
	even["defender"]["hero"] = null
	var b2 := Epithets.note_battle(gs, even, {"winner": "attacker", "attacker": {"hero_alive": true}, "defender": {"hero_alive": true}})
	t.check(not b2.any(func(n): return String(n["epithet"]) == "the Defiant"), "an even fight is no feat")
	return true


func old_heroes_have_no_deeds() -> bool:
	var hero := {"class_id": "librarian", "name": "Librarian Varn", "level": 9}
	t.check(Epithets.of(hero).is_empty() and Epithets.herald(hero) == "" and Epithets.titled(hero) == "Librarian Varn", "a hero from an older save has no names and needs none")
	var gs := new_game()
	var rep := WarRecord.report(gs, 0)
	t.check(rep["heroes"].all(func(h): return h.has("epithets") and String(h["epithets"]) == ""), "the war record lists a hero without names as having none")
	return true


func epithets_go_with_the_hero_between_chapters() -> bool:
	t.check(Campaign.HERO_KEYS.has("deeds") and Campaign.HERO_KEYS.has("epithets"), "a campaign hero carries its deeds and names to the next chapter")
	return true


func the_battle_report_carries_the_new_names() -> bool:
	var gs := new_game("sororitas", "orks")
	var a: Dictionary = gs.heroes_of(0)[0]
	var d: Dictionary = gs.heroes_of(1)[0]
	d["pos"] = Hex.neighbors(a["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))[0]
	a["army"] = [{"unit": "battle_sisters", "count": 5}]
	d["army"] = [{"unit": "gretchin", "count": 400}]
	var battle := {"context": "field", "attacker_hero_id": int(a["id"]), "defender_hero_id": int(d["id"]), "town_id": -1, "object_id": -1,
		"attacker": {"player": 0, "hero": a.duplicate(true), "stacks": a["army"].duplicate(true), "defense_bonus": 0},
		"defender": {"player": 1, "hero": d.duplicate(true), "stacks": d["army"].duplicate(true), "defense_bonus": 0}}
	var res := {"winner": "attacker", "rounds": 3, "log": [],
		"attacker": {"stacks": [{"unit": "battle_sisters", "count": 5}], "hero_alive": true, "kills_xp": 10},
		"defender": {"stacks": [{"unit": "gretchin", "count": 0}], "hero_alive": false, "kills_xp": 0}}
	var events := gs.finish_battle(battle, res)
	var report: Array = events.filter(func(e): return e["type"] == "battle_report")
	t.check(report.size() == 1, "one battle report")
	if report.size() == 1:
		var names: Array = report[0].get("epithets", []).map(func(n): return String(n["epithet"]))
		t.check(names.has("Slayer of Warlords") and names.has("the Unbowed"), "the report names the deeds: %s" % [names])
		t.check(Epithets.line(String(a["name"]), "the Unbowed") == "The heralds now name %s the Unbowed." % a["name"], "the herald's line")
	return true
