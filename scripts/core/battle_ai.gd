class_name BattleAI
## Commands one side of a played battle: neutral guards, a computer player, or a human
## player's own army after they press Automate. It looks at the unit whose turn it is
## and returns one TacticalBattle action. It only reads the battle through the same
## calls the battle screen uses, and it does not cheat: no extra dice, no hidden facts.
##
## How it thinks, per unit:
##   1. Score every attack it could make this turn (power, shot or charge) as the worth
##      of the harm done minus the worth of the harm taken in return. Take the best.
##   2. With no attack on offer, a side that out-shoots the enemy holds its line and
##      lets them come; anyone else closes in on the nearest worthwhile target.
## Heroes weigh their own losses more heavily the more wounded they are, because a
## fallen hero costs far more than the battle.

const KILL_BONUS := 1.25       # finishing a stack is worth more than wounding it
const SHOOTER_BONUS := 1.15    # shooters are worth silencing
const HOLD_RATIO := 1.3        # hold the line when our guns outweigh theirs by this much
const ACCEPT_LOSS := 0.35      # troops still charge if the exchange costs less than this share of their strength


static func choose(tb: TacticalBattle, u: Dictionary) -> Dictionary:
	if u.is_empty():
		return {"type": "defend"}
	var foes := tb.living(TacticalBattle.other(String(u["side"])))
	if foes.is_empty():
		return {"type": "defend"}
	var best := {}
	var best_score := -INF
	var caution := _caution(u)

	for ab in tb.abilities(u):
		if String(ab["target"]) != "enemy":
			continue
		for f in foes:
			var s := _gain(f, float(tb.power_damage(u, String(ab["id"]), f)))
			if s > best_score:
				best_score = s
				best = {"type": "cast", "power": ab["id"], "target": f["uid"]}

	if tb.can_shoot(u):
		for f in foes:
			var s := _exchange(tb.forecast(u, f, true, u["cell"]), u, f, caution)
			if s > best_score:
				best_score = s
				best = {"type": "shoot", "target": f["uid"]}

	var r := tb.reach(u)
	for f in foes:
		for cell in tb.melee_cells(u, f, r):
			var s := _exchange(tb.forecast(u, f, false, cell), u, f, caution)
			# Between equal blows, strike from where fewer enemies can reach back.
			s -= 0.02 * _threat(u) * _foes_next_to(tb, cell, u, f)
			if cell == u["cell"]:
				s += 0.01 * _threat(u)
			if s > best_score:
				best_score = s
				best = {"type": "attack", "target": f["uid"], "from": cell}

	if best_score > 0.0:
		return best
	# Only losing exchanges on offer, or none at all.
	var alone: bool = u["is_hero"] and tb.living(String(u["side"])).size() == 1
	if not best.is_empty():
		if alone:
			return best  # nobody left to lead: fight on
		var bearable := best_score > -ACCEPT_LOSS * _threat(u)
		if not u["is_hero"] and not tb.engaged(u) and not _holds(tb, u) and bearable:
			return best
	if tb.engaged(u) or (u["is_hero"] and not best.is_empty()):
		# Striking first at a loss only invites a second beating: brace instead. A hero
		# with an army behind them leaves a bad duel to the troops.
		return {"type": "defend"}
	return _approach(tb, u, foes, r)


## Worth of an exchange: harm done minus harm taken, each as a share of that unit's
## fighting strength.
static func _exchange(fc: Dictionary, u: Dictionary, f: Dictionary, caution: float) -> float:
	var dmg := (float(fc["min"]) + float(fc["max"])) / 2.0
	var back := (float(fc["back_min"]) + float(fc["back_max"])) / 2.0
	var s := _gain(f, dmg) - caution * _loss(u, back)
	if u["is_hero"] and float(fc["back_max"]) >= float(u["total_hp"]):
		s -= _threat(u) * 4.0  # never trade the hero away
	return s


static func _gain(f: Dictionary, dmg: float) -> float:
	var hp := maxf(1.0, float(f["total_hp"]))
	var s := minf(dmg, hp) / hp * _threat(f)
	if dmg >= hp:
		s *= KILL_BONUS
	if f["ranged"]:
		s *= SHOOTER_BONUS
	return s


static func _loss(u: Dictionary, dmg: float) -> float:
	var hp := maxf(1.0, float(u["total_hp"]))
	return minf(dmg, hp) / hp * _threat(u)


## A rough measure of how dangerous a unit is right now.
static func _threat(u: Dictionary) -> float:
	var avg := (float(u["damage"][0]) + float(u["damage"][1])) / 2.0
	var t := avg * float(u["count"]) * (1.0 + float(u["attack"]) / 20.0)
	if u["is_hero"]:
		t += float(u.get("psy", 0)) * 1.5
		t *= 1.5  # the army's skills and healing fall with the hero
	return maxf(t, 1.0)


static func _caution(u: Dictionary) -> float:
	if not u["is_hero"]:
		return 1.0
	var frac := float(u["total_hp"]) / maxf(1.0, float(u["start_hp"]))
	return 1.15 + 2.3 * (1.0 - frac)


static func _foes_next_to(tb: TacticalBattle, cell: Vector2i, u: Dictionary, except: Dictionary) -> int:
	var n := 0
	for nb in Hex.neighbors(cell):
		var o := tb.unit_at(nb)
		if not o.is_empty() and o["side"] != u["side"] and o["uid"] != except["uid"]:
			n += 1
	return n


## No attack this turn: hold the line or close in.
static func _approach(tb: TacticalBattle, u: Dictionary, foes: Array, r: Dictionary) -> Dictionary:
	if r.is_empty() or _holds(tb, u):
		return {"type": "defend"}
	var jumper := tb.has_trait(u, "jump")
	var from_me := tb.flood(u["cell"], jumper)
	# The hex next to an enemy that is quickest to reach, weighing the enemy's worth.
	var goal := Vector2i(-1, -1)
	var goal_val := INF
	for f in foes:
		for nb in Hex.neighbors(f["cell"]):
			if not from_me.has(nb):
				continue
			var steps := float(from_me[nb])
			var turns := ceilf(steps / float(u["move"]))
			var val := turns * 100.0 + steps - 20.0 * _threat(f) / _strongest(foes) - (8.0 if f["ranged"] else 0.0)
			if val < goal_val:
				goal_val = val
				goal = nb
	if goal.x < 0:
		# Walled off: at least get as close as the ground allows.
		var near: Dictionary = foes[0]
		for f in foes:
			if Hex.distance(u["cell"], f["cell"]) < Hex.distance(u["cell"], near["cell"]):
				near = f
		goal = near["cell"]
		var near_cell: Vector2i = u["cell"]
		var near_d := Hex.distance(near_cell, goal)
		for c in r:
			var cd := Hex.distance(c, goal)
			if cd < near_d:
				near_d = cd
				near_cell = c
		return {"type": "move", "to": near_cell} if near_cell != u["cell"] else {"type": "defend"}
	if r.has(goal):
		return {"type": "move", "to": goal}
	# Too far for one turn: go as far along the way as it can.
	var to_goal := tb.flood(goal, jumper)
	var best_cell: Vector2i = u["cell"]
	var best_d: float = float(to_goal.get(best_cell, 9999))
	for c in r:
		var d: float = float(to_goal.get(c, 9999))
		if d < best_d or (d == best_d and _foes_in_reach(tb, c, u, foes) < _foes_in_reach(tb, best_cell, u, foes)):
			best_d = d
			best_cell = c
	return {"type": "move", "to": best_cell} if best_cell != u["cell"] else {"type": "defend"}


static func _strongest(foes: Array) -> float:
	var m := 1.0
	for f in foes:
		m = maxf(m, _threat(f))
	return m


## Enemies that could charge a unit standing on `cell` next turn (a rough count).
static func _foes_in_reach(_tb: TacticalBattle, cell: Vector2i, _u: Dictionary, foes: Array) -> int:
	var n := 0
	for f in foes:
		if not f["ranged"] and Hex.distance(cell, f["cell"]) <= int(f["move"]) + 1:
			n += 1
	return n


## A side whose guns outweigh the enemy's lets the enemy come to it: its troops who
## fight hand to hand guard the shooters instead of running into the open.
static func _holds(tb: TacticalBattle, u: Dictionary) -> bool:
	var mine := _gun_weight(tb.living(String(u["side"])))
	var theirs := _gun_weight(tb.living(TacticalBattle.other(String(u["side"]))))
	return mine > 0.0 and mine > theirs * HOLD_RATIO


static func _gun_weight(list: Array) -> float:
	var w := 0.0
	for c in list:
		if c["ranged"]:
			w += _threat(c)
		elif c["is_hero"] and int(c.get("psy", 0)) > 0:
			w += float(c["psy"]) * 1.5
	return w
