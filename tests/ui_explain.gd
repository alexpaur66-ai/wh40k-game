extends RefCounted
## Part of the UI smoke test: the hints and codex pages that explain the maps, teams,
## handicaps and retreat of decision 0029 and the map places of decision 0034. Run by
## tests/ui_extras.gd with a game open; `t` is tests/ui_smoke.gd, which has the helpers.

const NEW_HINTS := ["new_game", "ally", "retreat", "retreat_question", "place", "autosave", "save_slots"]

var t
var main: Node


func run(smoke) -> bool:
	t = smoke
	main = t.main
	var gs: GameState = main.gs
	var prefs: GDScript = load("res://scripts/ui/prefs.gd")
	prefs.reset_hints()
	prefs.set_value("hints", true)
	Hints.clear()
	var me := gs.current_index()
	var other := 1 - me
	for id in NEW_HINTS:
		var h: Dictionary = Hints.texts().get(id, {})
		t._check(String(h.get("title", "")) != "" and String(h.get("text", "")) != "", "the hint %s has a title and a text" % id)

	# The new-game window's hint: once on this PC, and gone with the window.
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.overlay.add_child(holder)
	NewGameSetup.build(main, holder)
	await t._frames(3)
	t._check(_card_says("A new crusade"), "the new-game window brings its hint")
	holder.queue_free()
	await t._frames(3)
	t._check(not Hints.showing(), "which goes with the window")
	holder = Control.new()
	main.overlay.add_child(holder)
	NewGameSetup.build(main, holder)
	await t._frames(3)
	t._check(not Hints.showing(), "and is not shown a second time on this PC")
	holder.queue_free()
	await t._frames(2)

	# A turn's start: an ally on the map, and from the second day the autosave.
	var keep_teams: Array = [gs.player(0).get("team"), gs.player(1).get("team")]
	var keep_day := int(gs.data["day"])
	Hints.turn_begins(main)
	await t._frames(2)
	t._check(not _card_says("An ally"), "no ally hint without an ally")
	Hints.clear()
	prefs.reset_hints()
	gs.player(0)["team"] = 9
	gs.player(1)["team"] = 9
	gs.data["day"] = maxi(keep_day, 2)
	Hints.turn_begins(main)
	await t._frames(3)
	t._check(_card_says("An ally"), "a player with an ally learns what allies share")
	await t._shot_as("hint_ally")
	t._check(t._press("Got it"), "the ally hint is put away")
	await t._frames(3)
	t._check(_card_says("Saved as your turn began"), "then the autosave hint, from the second day")
	await t._shot_as("hint_autosave")
	t._press("Got it")
	await t._frames(2)
	for i in 2:
		if keep_teams[i] == null:
			gs.player(i).erase("team")
		else:
			gs.player(i)["team"] = keep_teams[i]
	gs.data["day"] = keep_day

	# Retreat: on the battlefield for a person's side that may retreat, and the question
	# put to a person attacked on another side's turn, under that person's name.
	var hero: Dictionary = gs.heroes_of(me)[0]
	var battle := {"context": "field", "attacker": {"player": me, "hero": hero, "retreat": "", "stacks": []},
		"defender": {"player": -1, "hero": null, "stacks": []}}
	Hints.battle_opens(main, battle, {"attacker": "human", "defender": "ai"})
	await t._frames(2)
	t._check(not Hints.showing(), "no retreat hint for a side that cannot retreat")
	battle["attacker"]["retreat"] = "Fortress"
	Hints.battle_opens(main, battle, {"attacker": "ai", "defender": "ai"})
	await t._frames(2)
	t._check(not Hints.showing(), "nor for a side the officers command")
	var field := Control.new()   # stands in for the battlefield the hint is about
	main.add_child(field)
	Hints.battle_opens(main, battle, {"attacker": "human", "defender": "ai"}, field)
	await t._frames(3)
	t._check(_card_says("the second sounds it"), "a person who may retreat learns how on the battlefield")
	await t._shot_as("hint_retreat")
	Hints.put_away(field)   # what the battlefield does when its result shows (play-test F25)
	await t._frames(2)
	t._check(not Hints.showing(), "the battle's hint goes when its result shows")
	field.queue_free()
	await t._frames(1)
	var other_name := String(gs.player(other)["name"])
	var my_name := String(gs.player(me)["name"])
	var foe = gs.heroes_of(other)[0] if not gs.heroes_of(other).is_empty() else {"name": "the enemy's hero"}
	var asked := {"context": "field", "attacker": {"player": me, "hero": hero, "retreat": "", "stacks": []},
		"defender": {"player": other, "hero": foe, "retreat": "Fortress", "stacks": []}}
	main._battle_commanders(asked, "quick")   # the person attacked is asked: stand, or retreat
	await t._frames(4)
	t._check(t._has_button("Retreat") and _card_says("Stand or retreat"), "the person asked to stand or retreat gets its hint")
	t._check(prefs.hints_seen(other_name).has("retreat_question") and not prefs.hints_seen(my_name).has("retreat_question"),
		"under their own name, not the name of the side whose turn it is")
	await t._shot_as("hint_retreat_question")
	t._press("Got it")
	t._check(t._press("Stand and fight"), "they stand")
	await t._frames(3)
	t._check(main.modal_count == 0, "and the question is gone")

	# A place on the map: its first visit; a cache is no such place.
	Hints.for_event(main, {"type": "message", "title": String(GameData.world["objects"]["cache"]["name"])})
	await t._frames(2)
	t._check(not Hints.showing(), "a cache brings no place hint")
	Hints.for_event(main, {"type": "choice", "title": String(GameData.world["objects"]["scholam"]["name"])})
	await t._frames(3)
	t._check(_card_says("A place on the map"), "a hero's first place to visit brings its hint")
	await t._shot_as("hint_place")
	t._press("Got it")
	await t._frames(2)

	# The save window: its hint over it, gone when it closes.
	main._on_save()
	await t._frames(4)
	t._check(_card_says("Saved games") and Hints.showing(), "the save window brings its hint, over the window")
	await t._shot_as("hint_save_slots")
	t._check(t._press("Close"), "the save window closes")
	await t._frames(3)
	t._check(not Hints.showing() and main.modal_count == 0, "and its hint goes with it")

	# A window's hint that waits behind another card, and whose window closes first, is not
	# shown over the map later, and comes the next time the window opens.
	prefs.reset_hints()
	Hints.show(main, "place")
	await t._frames(2)
	main._on_save()
	await t._frames(4)
	t._check(_holds(Hints._card, "A place on the map") and not prefs.hints_seen(my_name).has("save_slots"),
		"a window's hint waits while another card is new, and is not yet counted as seen")
	t._press("Close")
	await t._frames(3)
	t._check(t._press("Got it"), "the card before it is put away")
	await t._frames(3)
	t._check(not Hints.showing() and not prefs.hints_seen(my_name).has("save_slots"),
		"the closed window's hint is dropped, not shown over the map")
	main._on_save()
	await t._frames(4)
	t._check(_card_says("Saved games"), "and it comes when the window opens again")
	t._press("Close")
	await t._frames(3)
	t._check(not Hints.showing() and main.modal_count == 0, "and goes with it")

	# The codex: every place of the map is listed, the places to visit say what they give.
	main.open_codex()
	await t._frames(5)
	var codex: CodexWindow = main._codex
	t._check(codex != null, "the codex opens")
	if codex == null:
		return false
	codex._tabs.select(_section("places"))
	await t._frames(2)
	var listed: Array = codex._list.find_children("*", "Button", true, false).map(func(b): return b.text)
	var missing: Array = []
	for oid in GameData.world["objects"]:
		var od: Dictionary = GameData.world["objects"][oid]
		if not Campaign.data.get("objects", {}).has(oid) and not listed.has(String(od["name"])):
			missing.append(String(od["name"]))
	t._check(missing.is_empty(), "the codex lists every place of the map (missing: %s)" % ", ".join(missing))
	t._check(_open(codex, String(GameData.world["objects"]["wayside_shrine"]["name"])) and _page_says(codex, "Desecrated Shrine") and _page_says(codex, "until the week ends"),
		"the Wayside Shrine's page says what its blessing and its desecration give")
	await t._shot_as("codex_place_blessing")
	t._check(_open(codex, String(GameData.world["objects"]["trade_post"]["name"])) and _page_says(codex, "Buy 2 Promethium:"), "the trading post's page lists its deals")
	await t._shot_as("codex_place_trade")
	t._check(_open(codex, String(GameData.world["objects"]["scholam"]["name"])) and _page_says(codex, "One level, once for each hero"), "the Scholam's page gives its price")
	codex._tabs.select(_section("heroes"))
	await t._frames(2)
	t._check(_open(codex, String(GameData.skills["long_war"]["name"])) and not _page_says(codex, "\"imperium\""), "a skill's page reads as words, not as the data's keys")
	t._check(_open(codex, String(GameData.hero_classes["hospitaller"]["name"])) and _page_says(codex, "Tends the wounded: once a round") and not _page_says(codex, "{"), "the Hospitaller's page says she tends the wounded on the battlefield")
	t._check(_open(codex, String(GameData.hero_classes["canoness"]["name"])) and not _page_says(codex, "Tends the wounded"), "and the Canoness's does not")
	var rites: Dictionary = TacticalBattle.cfg()["auras"]["captain"]
	t._check(_open(codex, String(GameData.hero_classes["captain"]["name"])) and _page_says(codex, "%s: its own troops within %d hexes of it deal %d%% more damage" % [rites["name"], int(rites["reach"]), int(rites["pct"])]), "the Captain's page says what his presence does on the battlefield")
	var rod: Dictionary = TacticalBattle.cfg()["auras"]["canoness"]
	t._check(_open(codex, String(GameData.hero_classes["canoness"]["name"])) and _page_says(codex, "%s: its own troops within %d hexes of it deal %d%% more damage for each of its levels" % [rod["name"], int(rod["reach"]), int(rod["per_level"])])
		and _page_says(codex, "%s: its own troops within %d hexes of it take %d%% less harm from powers and warp blasts" % [rod["null_name"], int(rod["reach"]), int(rod["null"])]), "the Canoness's page says what her Rod of Office and her Null Rod do (decision 0074)")
	var ward: Dictionary = TacticalBattle.cfg()["auras"]["librarian"]
	t._check(_open(codex, String(GameData.hero_classes["librarian"]["name"])) and not _page_says(codex, String(rites["name"]) + ":")
		and _page_says(codex, "%s: its own troops within %d hexes of it take %d%% less of any damage" % [ward["name"], int(ward["reach"]), int(ward["ward"])]), "and the Librarian's says what his wards (decision 0071)")

	# The rules of war: weapons and their reach (decision 0060), cover and objectives, tending the wounded (0065), a Captain among his men (0066), teleporters and indirect fire (0067), retreat, teams and handicaps,
	# roaming bands, the computer's four levels, with their numbers read from the game's data.
	codex._tabs.select(_section("rules"))
	await t._frames(2)
	var rules: Dictionary = CodexWindow.lore().get("rules", {})
	t._check(rules.size() == 15, "fifteen pages of rules")
	var lv := AIPlayer.level(String(AIPlayer.config()["default"]))
	var expect := {"retreat": "level %d" % int(lv["retreat_min_level"]), "teams": "75, 100, 125 or 150 percent", "computer": "(the default)",
		"bands": "more than %d hexes from its lair" % int(GameData.neutrals["bands"]["leash"]),
		"ground": "loses %d%% of its damage" % int(TacticalBattle.cfg()["rules"]["cover_pct"]),
		"tending": "within %d hexes its health back: %d health and %d more for each of her levels" % [int(TacticalBattle.cfg()["rules"]["tend_reach"]), int(TacticalBattle.cfg()["rules"]["tend_base"]), int(TacticalBattle.cfg()["rules"]["tend_per_level"])],
		"pacts": "deals %d%% more damage. The warp may ask its price first: %d times in 100 it takes %d%% of the stack" % [int(TacticalBattle.trait_info("dark_pact").get("pct", 0)), int(TacticalBattle.trait_info("dark_pact").get("fail_pct", 0)), int(TacticalBattle.trait_info("dark_pact").get("toll_pct", 0))],
		"oath": "deals %d%% more damage to that enemy, with shots and with blows" % int(TacticalBattle.trait_info("oath_of_moment").get("pct", 0)),
		"miracles": "its side is granted a Miracle die, and may hold %d at most" % int(TacticalBattle.trait_info("miracle_dice").get("keep", 0)),
		"waaagh": "walks %d hexes farther and strikes %d%% harder hand to hand" % [int(TacticalBattle.trait_info("waaagh").get("move", 0)), int(TacticalBattle.trait_info("waaagh").get("pct", 0))],
		"specialists": "begin the battle %d columns before their line" % int(TacticalBattle.trait_info("infiltrate").get("ahead", 0)),
		"groundwork": "any free hex at least %d hexes from every enemy for %s, %d for %s" % [int(TacticalBattle.gate_of("gate_of_infinity").get("keep", 0)), String(GameData.powers["gate_of_infinity"]["name"]), int(TacticalBattle.gate_of("da_jump").get("keep", 0)), String(GameData.powers["da_jump"]["name"])],
		"signature": "appear on any free hex at least %d hexes from every enemy" % int(TacticalBattle.trait_info("teleport").get("keep", 0)),
		"presence": "within %d hexes of him deals more damage, with shot and blade alike: %d%% more, and %d%% more for each of his levels" % [int(rites["reach"]), int(rites["pct"]), int(rites["per_level"])],
		"weapons": "beyond it, %d%%. The guns of the line reach %d hexes" % [int(TacticalBattle.cfg()["rules"]["long_range_pct"]), int(TacticalBattle.cfg()["rules"]["range_full"])]}
	for rid in rules:
		t._check(_open(codex, String(rules[rid]["name"])), "the rules page %s opens" % rid)
		t._check(_page_says(codex, String(expect.get(rid, ""))), "and says %s" % expect.get(rid, ""))
		t._check(not _page_says(codex, "{"), "with every number filled in")
		await t._shot_as("codex_rules_" + String(rid))
	t._check(_open(codex, String(rules["weapons"]["name"])) and _page_says(codex, "%s fire on the move" % CodexWindow._and_list(CodexWindow._units_with_trait("assault"))), "the weapons' page names the troops that fire on the move")
	t._check(_open(codex, String(rules["signature"]["name"])) and _page_says(codex, "%s carry teleporters" % CodexWindow._and_list(CodexWindow._units_with_trait("teleport"))) and _page_says(codex, "Troops with indirect fire (%s) send their missiles in a high arc" % CodexWindow._and_list(CodexWindow._units_with_trait("indirect"))) and _page_says(codex, "at %d%% of its strength" % int(TacticalBattle.trait_info("indirect").get("pct", 0))),
		"the page of troops with ways of their own names the teleporters and the indirect guns, with the data's numbers")
	t._check(_open(codex, String(rules["groundwork"]["name"])) and _page_says(codex, "for %d rounds. Nobody on a hex under smoke shoots or is shot at" % int(TacticalBattle.ground_of("smokescreen").get("rounds", 0)))
		and _page_says(codex, "stays cursed for %d rounds" % int(TacticalBattle.ground_of("cursed_earth").get("rounds", 0)))
		and _page_says(codex, "for %d%% of what its first blow would deal them" % int(TacticalBattle.ground_of("vortex_of_doom").get("pct", 0))),
		"the page of powers that work the ground has the smoke, the cursed earth and the vortex, with the data's numbers")
	t._check(_page_says(codex, "at least %d hexes from every enemy, and it takes his machines too" % int(TacticalBattle.gate_of("tellyporta").get("keep", 0)))
		and _page_says(codex, "burns on for %d rounds" % int(TacticalBattle.ground_of("purge_the_unclean").get("rounds", 0)))
		and _page_says(codex, "stays hallowed for %d rounds" % int(TacticalBattle.ground_of("divine_ministration").get("rounds", 0)))
		and _page_says(codex, "gets back %d%% of what the hymn heals" % int(TacticalBattle.ground_of("divine_ministration").get("pct", 0)))
		and _page_says(codex, "for %d rounds. Troops standing in it are shot at, and struck by a warp blast, only from %d hexes or nearer" % [int(TacticalBattle.ground_of("dark_obscuration").get("rounds", 0)), int(TacticalBattle.ground_of("dark_obscuration").get("within", 0))]),
		"and the Tellyporta, the holy fire, the hallowed ground and the darkness of decision 0084, with the data's numbers")
	t._check(_open(codex, String(rules["specialists"]["name"])) and _page_says(codex, "%s are Infiltrators" % CodexWindow._and_list(CodexWindow._units_with_trait("infiltrate")))
		and _page_says(codex, "%d%% of the fallen fire once more" % int(TacticalBattle.trait_info("last_shot").get("pct", 0)))
		and _page_says(codex, "%s are made for the fight over ground" % CodexWindow._and_list(CodexWindow._units_with_trait("shock_assault")))
		and _page_says(codex, "deal %d%% more damage to an enemy that stands on an objective" % int(TacticalBattle.trait_info("shock_assault").get("pct", 0)))
		and _page_says(codex, "%s are Chosen Marauders" % CodexWindow._and_list(CodexWindow._units_with_trait("marauders")))
		and _page_says(codex, "%s brace their heavy weapons" % CodexWindow._and_list(CodexWindow._units_with_trait("long_range"))),
		"the specialists' page names each kind of troops and its rule, with the data's numbers")
	t._check(_open(codex, String(rules["pacts"]["name"])) and _page_says(codex, "The troops of Chaos (%s) and their lords may make a dark pact" % CodexWindow._and_list(CodexWindow._units_with_trait("dark_pact")))
		and _page_says(codex, "and every blow he answers with, deals %d%% more damage" % int(TacticalBattle.trait_info("chance_for_glory").get("pct", 0)))
		and _page_says(codex, "%s know the Unholy Bloodshed: once a battle, their first pact adds %d%%" % [CodexWindow._and_list(CodexWindow._units_with_trait("unholy_bloodshed")), int(TacticalBattle.trait_info("unholy_bloodshed").get("pct", 0))]),
		"the pacts' page names the troops of Chaos and the Possessed's Unholy Bloodshed, with the data's numbers")
	t._check(_open(codex, String(rules["waaagh"]["name"])) and _page_says(codex, "on the turn of any stack that carries it (%s, the Warboss and the Weirdboy)" % CodexWindow._and_list(CodexWindow._units_with_trait("waaagh")))
		and _page_says(codex, "%s have their Krumpin' Time: while the Waaagh! is on they take %d%% less damage" % [CodexWindow._and_list(CodexWindow._units_with_trait("krumpin_time")), int(TacticalBattle.trait_info("krumpin_time").get("ward_pct", 0))])
		and _page_says(codex, "his blows hand to hand deal %d%% more" % int(TacticalBattle.trait_info("da_biggest").get("pct", 0))),
		"the Waaagh!'s page names the Orks' troops, the Meganobz' Krumpin' Time and the Warboss, with the data's numbers")
	var fortress: Dictionary = TacticalBattle.cfg()["auras"]["librarian"]
	t._check(_open(codex, String(rules["oath"]["name"])) and _page_says(codex, "within %d hexes of him takes %d%% less damage from anything" % [int(fortress["reach"]), int(fortress["ward"])]) and _page_says(codex, "his %s" % String(fortress["name"])),
		"the oath's page has the Librarian's ward, with the data's numbers")
	t._check(_page_says(codex, "The Captain's power %s is another thing" % String(GameData.powers["oath_of_moment"]["name"])), "and tells the oath apart from the Captain's power of the same name")
	t._check(_open(codex, String(rules["specialists"]["name"])) and _page_says(codex, "%s are Righteous Paragons" % CodexWindow._and_list(CodexWindow._units_with_trait("righteous_paragons")))
		and _page_says(codex, "deal %d%% more damage to vehicles and monsters" % int(TacticalBattle.trait_info("righteous_paragons").get("pct", 0))),
		"the specialists' page names the Paragon Warsuits' rule")
	var pact_fails := int(TacticalBattle.trait_info("dark_pact").get("fail_pct", 0))
	t._check(_page_says(codex, "%s Get Da Good Bitz. Ground worth holding that they take gives the Orks %d%% more damage a round instead of %d%%" % [CodexWindow._and_list(CodexWindow._units_with_trait("good_bitz")), int(TacticalBattle.trait_info("good_bitz").get("pct", 0)), int(TacticalBattle.cfg()["rules"]["hold_pct"])])
		and _page_says(codex, "%s are Da Boss' Ladz. While their Warboss lives, wherever he stands, they take %d%% less damage" % [CodexWindow._and_list(CodexWindow._units_with_trait("da_boss_ladz")), int(TacticalBattle.trait_info("da_boss_ladz").get("ward_pct", 0))])
		and _page_says(codex, "%s march under a Chaos Icon" % CodexWindow._and_list(CodexWindow._units_with_trait("chaos_icon"))) and _page_says(codex, "it takes its toll %d times in 100 instead of %d" % [int(round(pact_fails * pact_fails / 100.0)), pact_fails]) and not _page_says(codex, "{"),
		"and the Boyz', the Nobz' and the Chaos Space Marines' rules with the data's numbers (decision 0077)")
	var rapid := TacticalBattle.trait_info("rapid_fire")
	t._check(_page_says(codex, "%s fight as two Combat Squads: in a round they answer two attacks" % CodexWindow._and_list(CodexWindow._units_with_trait("combat_squads")))
		and _page_says(codex, "(%s): a shot at an enemy within %d hexes deals %d%% more damage" % [CodexWindow._and_list(CodexWindow._units_with_trait("rapid_fire")), int(rapid.get("within", 0)), int(rapid.get("pct", 0))])
		and _page_says(codex, "%s are drilled in Target Elimination: a shot at the enemy they fired at with their last shot deals %d%% more" % [CodexWindow._and_list(CodexWindow._units_with_trait("target_elimination")), int(TacticalBattle.trait_info("target_elimination").get("pct", 0))])
		and _page_says(codex, "Troops with an Assault Ramp (%s)" % CodexWindow._and_list(CodexWindow._units_with_trait("assault_ramp"))) and _page_says(codex, "walk %d hexes farther that turn" % int(TacticalBattle.trait_info("assault_ramp").get("move", 0))) and not _page_says(codex, "{"),
		"and the Space Marines' Combat Squads, rapid fire, Target Elimination and Assault Ramp (decision 0078)")
	var loot := TacticalBattle.trait_info("thievin_scavengers")
	var die := TacticalBattle.trait_info("shooty_power_trip")
	var ram: Array = TacticalBattle.trait_info("piston_brutality").get("damage", [0, 0])
	t._check(_page_says(codex, "%s are Thievin' Scavengers" % CodexWindow._and_list(CodexWindow._units_with_trait("thievin_scavengers"))) and _page_says(codex, "%d times in 100 their hero gets %d points for its powers back" % [int(loot.get("chance", 0)), int(loot.get("points", 0))])
		and _page_says(codex, "%s go Full Throttle: every leap ends in a charge. A blow after a move of %d hex or more is a charge for them, where other troops must cover %d" % [CodexWindow._and_list(CodexWindow._units_with_trait("full_throttle")), int(TacticalBattle.trait_info("full_throttle").get("run", 0)), int(TacticalBattle.cfg()["rules"]["charge_min"])])
		and _page_says(codex, "%s strike with Piston-driven Brutality" % CodexWindow._and_list(CodexWindow._units_with_trait("piston_brutality"))) and _page_says(codex, "rams its klaws home for %d to %d more damage, which no armour turns" % [int(ram[0]), int(ram[1])])
		and _page_says(codex, "%s are on a Shooty Power Trip" % CodexWindow._and_list(CodexWindow._units_with_trait("shooty_power_trip"))) and _page_says(codex, "On %d faces of six their own guns kick back and take %d%% of their health" % [int(die.get("harm", 0)), int(die.get("toll_pct", 0))]) and _page_says(codex, "on %d faces the shot deals %d%% more, and on the others %d%% more" % [int(die.get("more", 0)), int(die.get("more_pct", 0)), int(die.get("pct", 0))]) and not _page_says(codex, "{"),
		"and the Gretchin's, the Stormboyz', the Deff Dread's and the Killa Kans' rules with the data's numbers (decision 0079)")
	var zeal := TacticalBattle.trait_info("impetuous_fervour")
	t._check(_page_says(codex, "%s are Defenders of the Faith. Ground worth holding that their side holds stays theirs while they stand next to it" % CodexWindow._and_list(CodexWindow._units_with_trait("defenders_of_the_faith")))
		and _page_says(codex, "%s fight with Impetuous Fervour: every attack of theirs deals %d%% more damage, and %d%% more to an enemy that stands on an objective or next to one" % [CodexWindow._and_list(CodexWindow._units_with_trait("impetuous_fervour")), int(zeal.get("pct", 0)), int(zeal.get("near_pct", 0))])
		and _page_says(codex, "%s answer with a Storm of Retribution" % CodexWindow._and_list(CodexWindow._units_with_trait("storm_of_retribution"))) and _page_says(codex, "takes %d%% more damage from them" % int(TacticalBattle.trait_info("storm_of_retribution").get("pct", 0)))
		and _page_says(codex, "%s are Sworn Protectors" % CodexWindow._and_list(CodexWindow._units_with_trait("sworn_protectors"))) and _page_says(codex, "they take %d%% less damage from anything" % int(TacticalBattle.trait_info("sworn_protectors").get("ward_pct", 0))) and not _page_says(codex, "{"),
		"and the Battle Sisters', the Novitiates', the Retributors' and the Celestian Sacresants' rules with the data's numbers (decision 0080)")
	var wis := TacticalBattle.trait_info("wisdom_of_the_ancients")
	var asc := TacticalBattle.trait_info("dark_ascension")
	t._check(_page_says(codex, "The %s carries the Wisdom of the Ancients: Space Marines on foot and their hero within %d hexes of it deal %d%% more damage" % [CodexWindow._and_list(CodexWindow._units_with_trait("wisdom_of_the_ancients")), int(wis.get("reach", 0)), int(wis.get("pct", 0))])
		and _page_says(codex, "%s fight For the Dark Gods" % CodexWindow._and_list(CodexWindow._units_with_trait("for_the_dark_gods"))) and _page_says(codex, "takes it when a round begins with it still standing there")
		and _page_says(codex, "%s make a Terrifying Assault: an enemy they strike hand to hand strikes back %d%% weaker" % [CodexWindow._and_list(CodexWindow._units_with_trait("terrifying_assault")), int(TacticalBattle.trait_info("terrifying_assault").get("pct", 0))])
		and _page_says(codex, "Beside the %s a dark pact is worth more (Dark Ascension): one made within %d hexes of it, its own too, adds %d%% more damage" % [CodexWindow._and_list(CodexWindow._units_with_trait("dark_ascension")), int(asc.get("reach", 0)), int(asc.get("pct", 0))])
		and _page_says(codex, "The %s is a Scuttling Walker with a Daemonforge" % CodexWindow._and_list(CodexWindow._units_with_trait("daemonforge"))) and _page_says(codex, "its dark pacts add %d%% damage where others' add %d%%" % [int(TacticalBattle.trait_info("daemonforge").get("pct", 0)), int(TacticalBattle.trait_info("dark_pact").get("pct", 0))]) and not _page_says(codex, "{"),
		"and the Dreadnought's, the Cultists', the Raptors', the Helbrute's and the Defiler's rules with the data's numbers (decision 0081)")
	t._check(_open(codex, String(rules["presence"]["name"])) and _page_says(codex, "The Space Marines' %s are as deadly" % CodexWindow._and_list(CodexWindow._units_with_trait("normal_melee"))), "the Captain's page names the troops that fight at close quarters")
	t._check(_open(codex, String(rules["presence"]["name"])) and _page_says(codex, "deals %d%% more damage for each of her levels, so %d%% under a Canoness of level 10" % [int(rod["per_level"]), 10 * int(rod["per_level"])])
		and _page_says(codex, "her troops take %d%% less harm from powers and warp blasts" % int(rod["null"])) and not _page_says(codex, "{"), "and the Canoness's Rod of Office and Null Rod (decision 0074)")
	t._check(_open(codex, String(rules["computer"]["name"])), "the computer's page opens again")
	for id in AIPlayer.level_ids():
		t._check(_page_says(codex, String(AIPlayer.config()["levels"][id]["name"])), "the computer's page names the level %s" % id)
	codex.closed.emit()
	await t._frames(3)
	t._check(main._codex == null and main.modal_count == 0, "the codex closes")
	Hints.clear()
	await load("res://tests/ui_hint_cards.gd").new().run(t)
	return true


## Whether the hint card on screen holds `text`.
func _card_says(text: String) -> bool:
	return Hints.showing() and _holds(Hints._card, text)


## The codex tab of section `id`.
func _section(id: String) -> int:
	for i in CodexWindow.SECTIONS.size():
		if String(CodexWindow.SECTIONS[i][0]) == id:
			return i
	return 0


## Presses the codex entry called `name`; true when it was found.
func _open(codex: CodexWindow, name: String) -> bool:
	for b in codex._list.find_children("*", "Button", true, false):
		if b.text == name:
			b.pressed.emit()
			return true
	return false


func _page_says(codex: CodexWindow, text: String) -> bool:
	return _holds(codex._page, text)


## Whether a Label or RichTextLabel under `node` holds `text`.
func _holds(node: Node, text: String) -> bool:
	if node is Label and text in node.text:
		return true
	if node is RichTextLabel and text in node.get_parsed_text():
		return true
	for c in node.get_children():
		if _holds(c, text):
			return true
	return false
