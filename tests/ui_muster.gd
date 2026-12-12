extends RefCounted
## Part of tests/ui_tactical.gd for decision 0035: the muster shot that opens a battle. Cut short
## by a key before the herald has named anyone, it must name no one afterwards, and the stage
## must be back at rest when the first order is asked for. Also the play-test's F12: orders
## dimmed while the battle opens, whole names in the turn order. `t` is ui_tactical.gd, which has the
## helpers.


func run(t) -> bool:
	var sides := [
		{"name": "Adepta Sororitas", "faction": "sororitas", "hero_class": "canoness", "subfaction": "martyred_lady"},
		{"name": "Orks", "faction": "orks", "hero_class": "warboss", "subfaction": "goffs"},
	]
	var battle := Balance.skirmish(sides, 1, 5)
	var scene: Node = t._open(battle, {"attacker": "human", "defender": "ai"}, "attacker", 1.0)
	var playing: Array = t._start(scene)
	# The camera closes in on the attacker's host: the muster has begun.
	await t._until(func(): return scene._stage != null and scene._stage.scale.x > 1.05, 3000)
	t._check(scene._stage != null and scene._stage.scale.x > 1.05, "the muster closes in on the hosts")
	# Play-test F12: no unit waits for an order yet, so its orders are dimmed and Retreat hidden.
	var b: Dictionary = scene._buttons
	t._check(b["wait"].disabled and b["defend"].disabled and b["cast"].disabled and not b["retreat"].visible,
		"while the battle opens a unit's orders are dimmed and Retreat hidden")
	# A key cuts it short (the battlefield's catcher has the focus; a click works the same way).
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	t.root.push_input(key)
	var up := key.duplicate()
	up.pressed = false
	t.root.push_input(up)
	await t._frames(3)
	t._check(scene._stage.scale.is_equal_approx(Vector2.ONE), "a key ends the muster at once")
	# For the next few seconds, while the muster would still have been running, no name is called.
	var named := false
	var since := Time.get_ticks_msec()
	await t._frames(2)
	while Time.get_ticks_msec() - since < 4500 and not named:
		if since + 200 < Time.get_ticks_msec() and scene._herald_box != null and scene._herald_box.modulate.a > 0.05:
			named = true
		await t.process_frame
	t._check(not named, "a skipped muster names no hero afterwards")
	await t._until(func(): return scene._awaiting, 2000)
	t._check(scene._awaiting and scene._stage.scale.is_equal_approx(Vector2.ONE), "the first order waits with the stage at rest")
	t._check(not b["wait"].disabled, "the first order lights the unit's orders")
	# Play-test F12: every name in the turn order is shown whole, over two lines if it must.
	await t._frames(3)
	var names: Array = []
	for row in scene._order_box.get_children():
		for l in row.find_children("*", "Label", true, false):
			if (l as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
				names.append(l)
	t._check(not names.is_empty() and names.all(func(l): return l.size.y >= 12.0 and l.get_visible_line_count() == l.get_line_count()),
		"every name in the turn order is shown whole")
	scene.abort()
	await t._until(func(): return playing[0], 600)
	scene.queue_free()
	await t._frames(3)

	# "Short great scenes" (decision 0036) plays the muster at twice the pace.
	var prefs = load("res://scripts/ui/prefs.gd")   # loaded: Prefs needs the autoloads
	prefs.set_value("short_scenes", true)
	var quick: Node = t._open(Balance.skirmish(sides, 1, 5), {"attacker": "human", "defender": "ai"}, "attacker", 1.0)
	var quick_playing: Array = t._start(quick)
	await t._until(func(): return quick._stage != null and quick._stage.scale.x > 1.05, 3000)
	t._check(is_equal_approx(quick._muster_pace, 0.5), "with short scenes on the muster plays at twice the pace")
	quick.abort()
	await t._until(func(): return quick_playing[0], 600)
	quick.queue_free()
	prefs.set_value("short_scenes", false)
	await t._frames(3)
	return true
