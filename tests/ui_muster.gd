extends RefCounted
## Part of tests/ui_tactical.gd for decision 0035: the muster shot that opens a battle. Cut short
## by a key before the herald has named anyone, it must name no one afterwards, and the stage
## must be back at rest when the first order is asked for. `t` is ui_tactical.gd, which has the
## helpers.


func run(t) -> void:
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
	scene.abort()
	await t._until(func(): return playing[0], 600)
	scene.queue_free()
	await t._frames(3)
