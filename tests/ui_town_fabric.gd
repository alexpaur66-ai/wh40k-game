extends RefCounted
## Part of the UI smoke test for decision 0054 (Saša, 12 December: "strongholds should join their
## buildings better; the troops walking in the towns are a wonderful idea, add more"): a young
## stronghold is a camp, one of the painted camp objects on each empty plot; a building that
## rises lays its court and street, its camp fades into the dust; the grown town is paved
## between its buildings, with lamps along the main road; every building of a fully grown town
## shows enough to be pointed at (the dwellings in front used to hide the relic vault and the
## treasury); troops ready to muster wait in bands before their dwelling and march off when
## they are taken; the garrison stands as a host by its numbers; patrols, machines and jump
## troops come out in their own time. Run by tests/ui_smoke.gd while the stronghold is open;
## `t` is that script (the helpers).

const GROWN := ["dwelling_1", "dwelling_2b", "dwelling_3", "dwelling_4b", "treasury", "walls", "power_hall_2", "relic_vault"]
## Of 144 points spread over a building's picture, at least this many must take the hover in a
## fully grown town (decision 0054). Measured with Saša's paintings: on the plots of decision 0019
## the relic vault took 6 to 19, the treasury 34 to 44 and the shrine of powers 22 to 49; on these
## plots every building takes 59 or more.
const SEEN_MIN := 45

var t
var main: Node


func run(smoke, _tw) -> bool:
	t = smoke
	main = t.main
	var town: Dictionary = main.town_window.town
	var keep_faction: String = town["faction"]
	var keep_built: Array = town["buildings"].duplicate()
	var keep_garrison: Array = town["garrison"].duplicate(true)
	var keep_available: Dictionary = town.get("available", {}).duplicate()
	for f in ["sororitas", "space_marines", "orks", "chaos"]:
		var own := ""
		for bid in GameData.world["buildings"]:
			if String(GameData.building(bid).get("faction", "")) == f:
				own = bid
		town["faction"] = f
		town["available"] = {}
		town["garrison"] = []

		# A young stronghold: a camp on every empty plot, the main road paved and lit.
		var tw: Control = await _open(town, [])
		if tw == null:
			continue
		var fab: TownFabric = tw.scene.life.fabric
		t._check(fab != null, "%s: the town has its paving and lamps" % f)
		if fab == null:
			continue
		t._check(fab.plots.is_empty(), "%s: nothing paved before a plot but the road and yard" % f)
		t._check(fab.props.size() >= 6, "%s: the young stronghold camps on its empty plots (%d camps)" % [f, fab.props.size()])
		t._check(fab.lamps.filter(func(l): return absf(l.at.x) < 6.0).size() >= 4, "%s: lamps stand along the main road" % f)
		await t._shot_as("town_fabric_%s_camp" % f)

		# A dwelling rises: its camp leaves, its court and street are laid behind it.
		town["buildings"] = ["dwelling_1"]
		tw.refresh()
		await t._frames(2)
		t._check(not fab.props.has("dwelling_1"), "%s: the camp on the first dwelling's plot gives way to it" % f)
		t._check(fab.plots.has("dwelling_1"), "%s: the first dwelling gets its court" % f)
		t._check(float(fab.laid.get("dwelling_1", 1.0)) < 1.0, "%s: its court is still being laid while it rises" % f)
		fab.update(TownFabric.LAY_DELAY + TownFabric.LAY_TIME + 0.1)
		t._check(float(fab.laid.get("dwelling_1", 0.0)) >= 1.0, "%s: its court and street are laid once it stands" % f)

		# The grown town: every plot paved and joined, every building in view.
		tw = await _open(town, GROWN + [own])
		if tw == null:
			continue
		fab = tw.scene.life.fabric
		var plots_built := 0
		for bid in GROWN + [own]:
			if bid != "walls":
				plots_built += 1
		t._check(fab.plots.size() == plots_built, "%s: every standing building has its court (%d of %d)" % [f, fab.plots.size(), plots_built])
		t._check(fab.props.is_empty(), "%s: no camp is left in the grown town" % f)
		var segs := int(fab.mat.get_shader_parameter("seg_count"))
		t._check(segs >= 1 + plots_built + TownFabric.LANES.size(), "%s: the main road, a street to every building and the lanes between neighbours are paved (%d)" % [f, segs])
		var lit := fab.lamps.filter(func(l): return l.want > 0.0).size()
		t._check(lit >= 8, "%s: lamps light the streets of the grown town (%d)" % [f, lit])
		for bid in GROWN + [own]:
			if bid == "walls":
				continue
			var r: Rect2 = tw.scene.picture_rect(bid)
			var seen := 0
			for i in 12:
				for j in 12:
					if tw.scene.building_at(r.position + Vector2(r.size.x * (i + 0.5) / 12.0, r.size.y * (j + 0.5) / 12.0)) == bid:
						seen += 1
			t._check(seen >= SEEN_MIN, "%s: the %s shows among the grown town (%d of 144 points)" % [f, bid, seen])
			t._check(r.position.x >= -2.0 and r.end.x <= 1602.0, "%s: the %s stands on the screen (%s)" % [f, bid, str(r)])
		await t._shot_as("town_fabric_%s_grown" % f)

		# Troops ready to muster wait before their dwelling, a band more for every few, and march off
		# when they are taken.
		var life: TownLife = tw.scene.life
		var unit := ""
		var door := ""
		for d in ["dwelling_1", "dwelling_2", "dwelling_3"]:
			var here := String(life._here.get(d, ""))
			for u in GameData.dwelling_units(f, here):
				if life._walks(u) and unit == "":
					unit = u
					door = d
		t._check(unit != "", "%s: a dwelling of the grown town musters troops that walk" % f)
		if unit != "":
			town["available"] = {unit: 1 + 2 * TownLife.CROWD_PER}
			tw.refresh()
			await t._frames(2)
			var band: Array = life.crowds.get(door, []).filter(func(w): return is_instance_valid(w) and not w.leaving)
			t._check(band.size() == 3, "%s: %d %s waiting make three bands before the %s (%d)" % [f, 1 + 2 * TownLife.CROWD_PER, unit, door, band.size()])
			town["available"] = {}
			tw.refresh()
			await t._frames(2)
			t._check(life.crowds.get(door, []).filter(func(w): return is_instance_valid(w) and w.sentry).is_empty(), "%s: once taken, the bands march off" % f)

		# The garrison stands as a host by its numbers.
		var first := String(GameData.factions[f]["units"][0])
		town["garrison"] = [{"unit": first, "count": 60}]
		tw.refresh()
		await t._frames(2)
		var stand = null
		for s in tw._standing.stands:
			# The garrison stands on the left; the visiting army, which may hold the same troop, on the right.
			if is_instance_valid(s) and s.key == first and not s.leaving and s.home.x < 0.0:
				stand = s
		t._check(stand != null, "%s: the garrison's %s stand in the town" % [f, first])
		if stand != null:
			var want := TownMuster.pictures_for(first, 60, tw._standing._big(first))
			t._check(stand.pictures == want and want > 1, "%s: 60 %s stand as a host of %d pictures (%d)" % [f, first, want, stand.pictures])

		# Patrols, machines and jump troops, each in its own time.
		var before: int = life.walkers.size()
		life._patrol()
		var patrol := life.walkers.filter(func(w): return is_instance_valid(w) and w.patrol).size()
		t._check(patrol == 0 or patrol >= TownLife.PATROL_N, "%s: a patrol marches out whole (%d)" % [f, patrol])
		if not life.machines().is_empty():
			life._machine()
			t._check(life.walkers.any(func(w): return is_instance_valid(w) and w.machine), "%s: a machine rolls out of its dwelling" % f)
		life._leap()
		var leapers := life.walkers.filter(func(w): return is_instance_valid(w) and w.leap_len > 0.0).size()
		for _i in 30:
			life.update(1.0 / 30.0)
		t._check(life.walkers.size() >= before, "%s: the town's walkers keep walking after its happenings (%d, %d leaping)" % [f, life.walkers.size(), leapers])
		await t._shot_as("town_fabric_%s_life" % f)

	# Closing the town lets its life and fabric go (neither holds the other alive).
	var life_ref: WeakRef = weakref(main.town_window.scene.life)
	var fabric_ref: WeakRef = weakref(main.town_window.scene.life.fabric)
	main._close_town()
	await t._frames(4)
	t._check(life_ref.get_ref() == null and fabric_ref.get_ref() == null, "a closed town's life and fabric are freed")
	town["faction"] = keep_faction
	town["buildings"] = keep_built
	town["garrison"] = keep_garrison
	town["available"] = keep_available
	main._open_town(town["id"])
	await t._frames(2)
	return true


## Opens the stronghold anew with these buildings standing (no rising), and returns its window.
func _open(town: Dictionary, built: Array) -> Control:
	main._close_town()
	await t._frames(2)
	town["buildings"] = built.duplicate()
	main._open_town(town["id"])
	await t._frames(3)
	var tw: Control = main.town_window
	t._check(tw != null and tw.scene != null and tw.scene.life != null, "%s: the stronghold opens with its life" % town["faction"])
	return tw if tw != null and tw.scene != null and tw.scene.life != null else null
