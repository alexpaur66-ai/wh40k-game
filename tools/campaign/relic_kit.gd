extends RefCounted
## For the campaign's reports: the relics a campaign hero wears who has beaten every guard
## that holds one. guard_report.gd and hero_probe.gd use it for "relics=1".
##
## Which relic a guard gives is drawn when it is beaten, so there are many possible hauls;
## a report tries several (`kit` picks one) and gives the average.

## How many hauls a report tries for one number.
const KITS := 10


## The relic pools on one player's side of each campaign map, chapter by chapter. Every
## place that holds a relic has a twin that holds the same (tools/campaign/make_maps.py
## sees to it), so a side's share is every second one of the map's.
static func pools_by_chapter() -> Array:
	var out: Array = []
	for ch in Campaign.data["chapters"]:
		var held: Array = []
		for o in GameData.load_map(String(ch["map"]))["objects"]:
			if o.has("artifact"):
				held.append(String(o["artifact"]))
		held.sort()
		var side: Array = []
		for i in range(0, held.size(), 2):
			side.append(held[i])
		out.append(side)
	return out


## Gives `hero` what it would find at the guards of chapters 1 to `chapters` (a count: 0
## gives nothing). Each relic is drawn as the game draws it, for this hero
## (GameState._pick_artifact), and the hero wears the most valuable relic that fits each
## slot. As in the campaign, what is left in the pack stays behind when a chapter ends.
static func dress(gs: GameState, hero: Dictionary, chapters: int, kit: int) -> void:
	var faction: String = GameData.hero_classes[hero["class_id"]].get("faction", "")
	var pools := pools_by_chapter()
	var weights: Dictionary = GameData.artifact_rules["pools"]
	for ci in mini(chapters, pools.size()):
		var side: Array = pools[ci]
		for i in side.size():
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([kit, ci, i])
			gs.give_artifact(hero, gs._pick_artifact(rng, weights[side[i]], faction, GameState.artifacts_of(hero), hero))
			wear_best(gs, hero)
		hero["pack"] = []


## Puts on whatever in the pack is worth more than what is worn in a slot it fits.
static func wear_best(gs: GameState, hero: Dictionary) -> void:
	var swapped := true
	while swapped:
		swapped = false
		for id in hero["pack"].duplicate():
			if GameState.artifact_problem(hero, id) != "" or hero["artifacts"].values().has(id):
				continue
			var into := ""
			var least := GameState.artifact_price(id)
			for slot in GameState.artifact_slots(id):
				if not hero["artifacts"].has(slot):
					into = slot
					break
				var worn := GameState.artifact_price(String(hero["artifacts"][slot]))
				if worn < least:
					least = worn
					into = slot
			if into != "" and gs.equip_artifact(hero, id, into) == "":
				swapped = true
				break


## What the relics a hero wears are worth, in Requisition.
static func worth(hero: Dictionary) -> int:
	var total := 0
	for id in hero.get("artifacts", {}).values():
		total += GameState.artifact_price(String(id))
	return total
