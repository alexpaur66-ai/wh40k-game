extends RefCounted
## Part of the UI smoke test for decision 0050: each faction's own building (decision 0034)
## stands on its plot before the keep once built, rises like the others, can be pointed at
## among the grown town's buildings, and shows its picture on its Build card and up close.
## Run by tests/ui_smoke.gd while the stronghold is open; `t` is that script (the helpers).

var t


func run(smoke, tw: Control) -> bool:
	t = smoke
	var main: Node = t.main
	var town: Dictionary = tw.town
	var keep_faction: String = town["faction"]
	var keep_built: Array = town["buildings"].duplicate()
	var grown := ["dwelling_1", "dwelling_2b", "dwelling_3", "dwelling_4b", "treasury", "walls", "power_hall_2", "relic_vault"]
	for f in ["sororitas", "space_marines", "orks", "chaos"]:
		var own := ""
		for bid in GameData.world["buildings"]:
			if String(GameData.building(bid).get("faction", "")) == f:
				own = bid
		# The town screen is drawn for its faction when it opens.
		main._close_town()
		await t._frames(2)
		town["faction"] = f
		town["buildings"] = grown.duplicate()
		main._open_town(town["id"])
		await t._frames(3)
		tw = main.town_window
		t._check(tw != null, "%s: the stronghold opens" % f)
		if tw == null:
			continue
		var scene = tw.scene
		t._check(not scene.shown.has(own), "%s: no %s in the town before it is built" % [f, own])
		town["buildings"].append(own)
		tw.refresh()
		await t._frames(2)
		t._check(scene.shown.has(own), "%s: the %s stands in the town once built" % [f, own])
		var r: Rect2 = scene.picture_rect(own)
		t._check(r.size.x > 50.0 and Rect2(0, 0, 1600, 900).encloses(r), "%s: the %s has its place on the screen (%s)" % [f, own, str(r)])
		# Some of it shows between the dwellings in front: a point of it takes the hover.
		var seen := 0
		for i in 12:
			for j in 12:
				var p := r.position + Vector2(r.size.x * (i + 0.5) / 12.0, r.size.y * (j + 0.5) / 12.0)
				if scene.building_at(p) == own:
					seen += 1
		t._check(seen >= 10, "%s: the %s can be seen and pointed at among the grown town (%d of 144 points)" % [f, own, seen])
		await t._frames(40)
		# The Build window shows it where it stands, not its sign, and so does the close-up.
		tw.show_panel("build")
		await t._frames(2)
		var card: Control = tw._panel_box.find_child("Card_" + own, true, false)
		t._check(card != null and not card.find_children("TownSpot*", "", true, false).is_empty(), "%s: the %s's Build card shows its picture in the town" % [f, own])
		tw.show_close_up(own)
		await t._frames(2)
		var spots: Array = tw._zoom.find_children("TownSpot*", "", true, false) if tw._zoom != null else []
		t._check(not spots.is_empty() and spots[0].pic != null, "%s: the %s's close-up shows it where it stands" % [f, own])
		tw.close_close_up()
		tw.close_panel()
		await t._frames(1)
	await t._shot_as("town_own_building")
	main._close_town()
	await t._frames(2)
	town["faction"] = keep_faction
	town["buildings"] = keep_built
	main._open_town(town["id"])
	await t._frames(2)
	return true
