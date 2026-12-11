extends RefCounted
## Guards the bands of decision 0041 for the skills of decision 0034, with fewer fights
## than the "The new skills" section of tools/skirmish_report.gd (docs/skirmish-report.md).
## Run by tests/run_tests.gd from test_new_skills.

var t  # the test runner; t.check(cond, what)

## Fights per pair. The dice are seeded, so the result is the same on every run.
const N := 40
const APOCALYPSE := 2


func run(runner) -> void:
	t = runner
	_take_skill_pays_with_fortitude()
	_no_pick_is_too_strong()
	_a_counter_leaves_room()


func _take_skill_pays_with_fortitude() -> void:
	var can := Balance.typical_hero("canoness", 12)
	t.check(can["skills"] == {"close_combat": 4, "fortitude": 4, "command": 4}, "a level 12 Canoness's typical build: %s" % str(can["skills"]))
	Balance.take_skill(can, "fire_discipline", 4)
	t.check(can["skills"] == {"close_combat": 4, "command": 4, "fire_discipline": 4}, "a skill taken at Master takes Fortitude's place: %s" % str(can["skills"]))
	Balance.take_skill(can, "command", 2)
	t.check(int(can["skills"]["command"]) == 4 and can["skills"].size() == 3, "a skill the build has already is left as it is")
	var hos := Balance.typical_hero("hospitaller", 6)
	Balance.take_skill(hos, "special", 2)
	t.check(hos["skills"] == {"acts_of_faith": 4, "martyrdom": 2}, "without Fortitude the build's last ranks pay, here Command's: %s" % str(hos["skills"]))
	var lib := Balance.typical_hero("librarian", 2)
	var before := Powers.max_points(lib)
	Balance.take_skill(lib, "warding", 1)
	t.check(lib["skills"] == {"psychic_mastery": 1, "warding": 1}, "at level 2 the main skill gives up a rank: %s" % str(lib["skills"]))
	t.check(int(lib["pp"]) == Powers.max_points(lib) and Powers.max_points(lib) < before, "the hero's powers and pool follow its new ranks")


## A skill one hero takes must not lift its class above 65% against typical builds.
## Before decision 0041 the Hospitaller won 85% with Fire Discipline at Master and 66%
## with Martyrdom.
func _no_pick_is_too_strong() -> void:
	for pick in [["hospitaller", "fire_discipline"], ["hospitaller", "special"]]:
		var v := _avg(pick[0], pick[1], "")
		t.check(v <= 65.0, "a %s who takes %s wins %d%% of Apocalypse fights against typical builds (at most 65)" % [pick[0], pick[1], int(v)])


## When every hero took Warding, the skill's own effect (over the price of the rank,
## measured with Supply Lines) must leave the Sorcerer at 30% or more. Before decision
## 0041 it left 21%.
func _a_counter_leaves_room() -> void:
	var typical := _avg("sorcerer", "", "")
	var warded := _avg("sorcerer", "warding", "warding")
	var price := _avg("sorcerer", "supply", "supply")
	var v := typical + warded - price
	t.check(v >= 30.0, "the Sorcerer at a table where every hero took Warding: %d%% (typical %d, Warding's own effect %+d)" % [int(v), int(typical), int(warded - price)])


func _avg(cls: String, take_a: String, take_b: String) -> float:
	var total := 0.0
	var count := 0
	for f in GameData.faction_ids():
		for b in GameData.factions[f]["hero_classes"]:
			total += Balance.class_duel(cls, b, APOCALYPSE, N, take_a, take_b)
			count += 1
	return 100.0 * total / count
