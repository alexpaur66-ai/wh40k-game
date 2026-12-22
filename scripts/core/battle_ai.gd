class_name BattleAI
## Commands one side of a played battle: neutral guards, a computer player, or a human
## player's own army after they press Automate. It looks at the unit whose turn it is
## and returns one TacticalBattle action. It only reads the battle through the same
## calls the battle screen uses, and it does not cheat: no extra dice, no hidden facts.
##
## How it thinks, per unit:
##   0. A psyker first unleashes the warp blast, which is free and leaves it its turn.
##   1. Score every attack it could make this turn (shot or charge) as the worth of the
##      harm done minus the worth of the harm taken in return. A hero then asks the
##      spell rules (Powers.auto_pick) whether a power is worth more than its best
##      blow, or worth its points at all when it has no good blow to give, and casts
##      it if so. Otherwise take the best attack.
##   2. A shooter with no enemy within its weapon's reach (decision 0060: beyond it a
##      shot keeps only long_range_pct of itself) weighs walking to where one is against
##      what the enemy could do to it there: it walks up to guns it can outshoot and lets
##      blades come to it. Troops that fire on the move weigh every hex they could fire from.
##   3. With no attack on offer, a side that out-shoots the enemy holds its line and
##      lets them come, for as long as its guns have a shot worth taking and the enemy
##      is the worse for them (decision 0061); anyone else closes in on the nearest
##      worthwhile target. Troops locked in a fight brace rather than strike at a loss,
##      unless their side outweighs the enemy: then it presses.
## Heroes weigh their own losses more heavily the more wounded they are, because a
## fallen hero costs far more than the battle: its survivors scatter even if they win.
## So a hero whose troops can win without it stays out of harm's way (HERO_GUARD,
## HERO_BLOW, HERO_SAFE): it strikes where the return blow is light and stands where
## the enemy cannot take half its life in a round. In an even or losing fight the hero
## is needed, and fights.
## A computer player's side (never neutral guards, never a person's officers) sounds
## the retreat when the fight is lost beyond saving: its weight on the field has fallen
## below "retreat_below" of the enemy's (data/ai.json), so the hero lives to fight again
## (decision 0029).

const KILL_BONUS := 1.25       # finishing a stack is worth more than wounding it
const SHOOTER_BONUS := 1.15    # shooters are worth silencing
const HOLD_RATIO := 1.3        # hold the line when our guns outweigh theirs by this much
const ACCEPT_LOSS := 0.35      # troops still charge if the exchange costs less than this share of their strength
const HERO_GUARD := 1.0        # a hero is kept out of harm while its troops alone weigh this much of the whole enemy
const HERO_BLOW := 0.2         # such a hero declines a blow whose return costs more than this share of its health
const HERO_SAFE := 0.5         # and does not step to where the enemy could take more than this share of it in a round
const GROUND_ROUNDS := 2.0     # the AI counts an objective as worth this many rounds of what it gives
const STEP_RISK := 1.0         # a shooter choosing where to stand counts this much of what the enemy could do to it there
const ANSWER_WORTH := 1.0      # and sets this much of its own answering fire against an enemy gun's shot at it
const QUIET_ROUNDS := 2        # after this many rounds in which neither side lost anything, nobody braces or holds
const HOLD_ROUNDS := 2         # a line is held only while its guns took at least
const HOLD_WEAR := 0.04        # this share of the enemy's health over that many rounds
const TEND_KEEP_UP := 1.5      # a hero who tends the wounded walks, before it casts or strikes, to a hex with this much more of its troops within its reach
const TELEPORT_RISK := 0.2     # troops teleport only to where the enemy could take less than this share of their strength before they strike
const TELEPORT_BITE := 0.25    # and only for a blow that takes at least this share of its target's health
const PACT_PRICE := 1.0        # troops make a dark pact when what it adds to the blow outweighs this much of what the warp may take
const WAAAGH_SHARE := 0.5      # the Waaagh! is called once this share of the side's blades can land a blow in the round
const MIRACLE_KEEP := 0.7      # a lone Miracle die is kept for a stack still to act this round to which it is worth more than this stack's worth over this
const GLORY_USE := 0.6         # a Chaos Lord takes his Chance for Glory with a blow on which this share of what it adds is not wasted
const GLORY_LAST := 0.4        # or with any blow that uses some of it once he has this share of his health or less
const PRESS_RATIO := 1.5       # troops locked in a fight strike at a bearable loss when their side outweighs the enemy by this much
const SWORN_LATER := 0.5       # ground sworn to the Dark Gods falls a round late: standing on it counts this much of taking it (decision 0081)
const SMOKE_WORTH := 0.1       # smoke is popped over a stack of blades when it spares them this share of their strength in fire this round, and costs their side's guns nothing (decision 0082)
const DARK_WORTH := 0.3        # darkness is laid over a stack when it spares its side this share of that stack's strength in fire this round (decision 0084)
const DARK_CASTS := 1          # and no more often than this in a battle: it lasts two rounds and the points are worth more elsewhere
const GATE_SOON := 0.5         # a stack a power sets down before its own turn of the round counts this much of the fire it would stand under there
const GATE_WORTH := 0.1        # a hero spends its turn and its points on a gate when the blow it sets up is worth this share of the whole enemy's strength
const LOOT := 0.1              # Gretchin who would scavenge from a hex count this much of their hero's threat, by the chance of a find


static func choose(tb: TacticalBattle, u: Dictionary) -> Dictionary:
	if _calls_waaagh(tb, u):
		return {"type": "waaagh"}   # the stack keeps its turn, and is asked again
	if _takes_glory(tb, u):
		return {"type": "glory"}   # he keeps his turn as well
	var sworn := _oath_target(tb, u)
	if not sworn.is_empty():
		return {"type": "oath", "target": int(sworn["uid"])}   # it keeps its turn too
	return _with_miracle(tb, u, _with_pact(tb, u, _choose(tb, u)))


## Miracle dice (decision 0072): a shot or a blow is ordered with a die when the side
## holds a spare one, or when no stack still to act this round would gain more from it
## (by how far the most its weapons can deal lies above what they deal on average).
static func _with_miracle(tb: TacticalBattle, u: Dictionary, a: Dictionary) -> Dictionary:
	var kind := String(a.get("type", ""))
	if not (kind in ["attack", "shoot"]) or tb.miracle_problem(u) != "":
		return a
	var f: Dictionary = tb.unit(int(a["target"]))
	var from: Vector2i = a.get("from", u["cell"])
	var pact := bool(a.get("pact", false))
	var plain := tb.forecast(u, f, kind == "shoot", from, pact)
	var sure := tb.forecast(u, f, kind == "shoot", from, pact, true)
	var bare := (float(plain["min"]) + float(plain["max"])) / 2.0
	var best := (float(sure["min"]) + float(sure["max"])) / 2.0
	if _gain(f, best) <= _gain(f, bare):
		return a
	if tb.miracle_dice(String(u["side"])) < 2:
		var mine := _die_worth(u)
		for c in tb.living(String(u["side"])):
			if c != u and not c["acted"] and tb.has_trait(c, "miracle_dice") and mine < _die_worth(c) * MIRACLE_KEEP:
				return a
	var b := a.duplicate()
	b["miracle"] = true
	return b


## What a Miracle die is worth to a stack, roughly: how far the most its troops can deal
## lies above what they deal on average, over all of them.
static func _die_worth(c: Dictionary) -> float:
	return float(c["count"]) * (float(c["damage"][1]) - float(c["damage"][0])) / 2.0


## The Oath of Moment (decision 0071) is sworn against the enemy on which it adds most:
## what the side's stacks that carry it and have not had their turn could deal to each
## enemy this round (a shot from where they stand, or a blow from a hex in their reach),
## and what the oath's share on top of that is worth on the scale of the exchanges.
## {} while it would add nothing: a later stack's turn may find more.
static func _oath_target(tb: TacticalBattle, u: Dictionary) -> Dictionary:
	if u.is_empty() or tb.oath_problem(u) != "":
		return {}
	var mine := tb.living(String(u["side"])).filter(func(c): return not c["acted"] and tb.has_trait(c, "oath_of_moment"))
	var reaches := {}
	var best := {}
	var most := 0.0
	for f in tb.living(TacticalBattle.other(String(u["side"]))):
		var dealt := 0.0
		var more := 0.0
		for c in mine:
			var fc := {}
			if bool(c["ranged"]) and not tb.engaged(c):
				if tb.aims(c, c["cell"], f["cell"]):
					fc = tb.forecast(c, f, true, c["cell"])
			else:
				if not reaches.has(c["uid"]):
					reaches[c["uid"]] = tb.reach(c)
				var cells := tb.melee_cells(c, f, reaches[c["uid"]])
				if not cells.is_empty():
					fc = tb.forecast(c, f, false, cells[0])
			if fc.is_empty():
				continue
			var blow := (float(fc["min"]) + float(fc["max"])) / 2.0
			dealt += blow
			more += blow * float(c.get("oath_pct", 0)) / 100.0
		var worth := _gain(f, dealt + more) - _gain(f, dealt)
		if worth > most:
			most = worth
			best = f
	return best


## The Waaagh! (decision 0070) is called in the round in which enough of the side's
## blades can still land a blow worth striking with it: counted by health over its
## stacks that fight hand to hand, the ones that have had their turn as lost to it.
static func _calls_waaagh(tb: TacticalBattle, u: Dictionary) -> bool:
	if u.is_empty() or tb.waaagh_problem(u) != "":
		return false
	var foes := tb.living(TacticalBattle.other(String(u["side"])))
	var all := 0.0
	var ready := 0.0
	for c in tb.living(String(u["side"])):
		if not tb.has_trait(c, "waaagh") or (bool(c["ranged"]) and not tb.engaged(c)):
			continue
		var weight := float(c["total_hp"])
		all += weight
		if not c["acted"] and _lands_a_blow(tb, c, foes):
			ready += weight
	return all > 0.0 and ready / all >= WAAAGH_SHARE


## Would the unit have a blow hand to hand worth striking this turn if its side's
## Waaagh! were on? Weighed as its own turn would weigh it, with the Waaagh!'s longer
## walk, harder blow and ward.
static func _lands_a_blow(tb: TacticalBattle, c: Dictionary, foes: Array) -> bool:
	var gift := tb.waaagh_gift(c)
	c["move"] = int(c["move"]) + int(gift["move"])
	c["waaagh_pct"] = int(gift["pct"])
	c["field_ward_pct"] = int(c.get("field_ward_pct", 0)) + int(gift["ward"])
	var good := _blow_on_foot(tb, c, foes)
	c["move"] = int(c["move"]) - int(gift["move"])
	c["field_ward_pct"] = int(c["field_ward_pct"]) - int(gift["ward"])
	c.erase("waaagh_pct")
	return good


## Whether this stack, as it stands, can walk to an enemy this turn and strike a blow worth
## striking. It changes nothing on the stack.
static func _blow_on_foot(tb: TacticalBattle, c: Dictionary, foes: Array) -> bool:
	var r := tb.reach(c)
	var caution := _caution(c)
	for f in foes:
		for cell in tb.melee_cells(c, f, r):
			if _exchange(tb.forecast(c, f, false, cell), c, f, caution) > 0.0:
				return true
	return false


## Chance for Glory (decision 0073): the Chaos Lord takes his chance on the turn on which
## the blow he is about to strike makes use of it: at least GLORY_USE of what it adds
## lands on the target's health, rather than on a stack that falls anyway. With little
## health left (GLORY_LAST of what he began with) any blow that uses some of it will do,
## before the chance is lost with him.
static func _takes_glory(tb: TacticalBattle, u: Dictionary) -> bool:
	if u.is_empty() or tb.glory_problem(u) != "":
		return false
	var pct := float(TacticalBattle.trait_info("chance_for_glory").get("pct", 0))
	if pct <= 0.0:
		return false
	# The blow he would strike with the chance taken, weighed as his turn weighs it.
	u["glory_pct"] = int(pct)
	var a := _with_pact(tb, u, _choose(tb, u))
	var fc := {}
	var f := {}
	if String(a.get("type", "")) == "attack":
		f = tb.units[int(a["target"])]
		fc = tb.forecast(u, f, false, a.get("from", u["cell"]), bool(a.get("pact", false)))
	u.erase("glory_pct")
	if fc.is_empty():
		return false
	var with := (float(fc["min"]) + float(fc["max"])) / 2.0
	var without := with / (1.0 + pct / 100.0)
	var hp := float(f["total_hp"])
	var used := minf(hp, with) - minf(hp, without)
	if float(u["total_hp"]) <= GLORY_LAST * float(u["start_hp"]):
		return used > 0.0
	return used >= GLORY_USE * (with - without)


## Dark pacts (decision 0069): a shot or a blow is ordered with a pact when what the
## pact adds to it outweighs what the warp may take from the stack for it.
static func _with_pact(tb: TacticalBattle, u: Dictionary, a: Dictionary) -> Dictionary:
	var kind := String(a.get("type", ""))
	if not (kind in ["attack", "shoot"]) or tb.pact_pct(u) <= 0:
		return a
	var f: Dictionary = tb.unit(int(a["target"]))
	var from: Vector2i = a.get("from", u["cell"])
	var plain := tb.forecast(u, f, kind == "shoot", from)
	var sworn := tb.forecast(u, f, kind == "shoot", from, true)
	if int(sworn["pact"]) <= 0:
		return a
	var fail := float(sworn["pact_fail"]) / 100.0
	var toll := float(sworn["pact_toll"])
	var bare := (float(plain["min"]) + float(plain["max"])) / 2.0
	var kept := bare * (1.0 + float(sworn["pact"]) / 100.0)                  # the warp asks nothing
	var paid := kept if u["is_hero"] else kept * (1.0 - toll / maxf(1.0, float(u["total_hp"])))   # it took its toll first: fewer of them strike
	var gain := (1.0 - fail) * _gain(f, kept) + fail * _gain(f, paid) - _gain(f, bare)
	if gain <= _caution(u) * fail * _loss(u, toll) * PACT_PRICE:
		return a
	var b := a.duplicate()
	b["pact"] = true
	return b


static func _choose(tb: TacticalBattle, u: Dictionary) -> Dictionary:
	if u.is_empty():
		return {"type": "defend"}
	var foes := tb.living(TacticalBattle.other(String(u["side"])))
	if foes.is_empty():
		return {"type": "defend"}
	if should_retreat(tb, String(u["side"])):
		return {"type": "retreat"}
	var best := {}
	var best_score := -INF
	var caution := _caution(u)

	# A hero who tends the wounded does that first (decision 0065): the stack the health
	# given back is worth most to. It is free and leaves the hero its turn.
	if u["is_hero"] and int(u.get("tend", 0)) > 0 and not u["tended"]:
		var mend := {}
		var worth := 0.0
		for c in tb.tend_targets(u, u["cell"]):
			var w := _mend_worth(c, float(tb.tend_amount(u, c)))
			if w > worth:
				worth = w
				mend = c
		if not mend.is_empty():
			return {"type": "cast", "power": TacticalBattle.TEND, "target": mend["uid"]}
	# The free warp blast first, where it does the most harm; then powers that cost
	# points, which are the spell rules' call.
	for ab in tb.abilities(u):
		if String(ab["target"]) != "enemy" or int(ab["cost"]) > 0 or String(ab["why"]) != "":
			continue
		for f in tb.power_targets(u, String(ab["id"])):
			var s := _gain(f, float(tb.power_damage(u, String(ab["id"]), f)))
			if s > best_score:
				best_score = s
				best = {"type": "cast", "power": ab["id"], "target": f["uid"]}
	if not best.is_empty():
		return best

	var r := tb.reach(u)
	# What a power left on the ground (decision 0082) counts against whatever would end
	# the turn on it: cursed earth that would take hold, a vortex beside the hex.
	var haz_here := _hazard(tb, u, u["cell"])
	if tb.can_shoot(u):
		for f in tb.seen_from(u, u["cell"]):
			var s := _exchange(tb.forecast(u, f, true, u["cell"]), u, f, caution) + _loot_worth(tb, u, u["cell"]) - haz_here
			if s > best_score:
				best_score = s
				best = {"type": "shoot", "target": f["uid"]}
	if tb.fires_on_the_move(u):
		# Pistols and flamers walk into their reach and fire at once (decision 0060):
		# the same shot from a better hex, less what standing there costs over here.
		# The Chosen do it out of a fight as well (decision 0068).
		var risk_here := _standing_risk(tb, u, u["cell"], foes)
		var risks := {}
		for f in foes:
			for cell in tb.fire_cells(u, f, r):
				if not risks.has(cell):
					risks[cell] = _standing_risk(tb, u, cell, foes)
				var s := _exchange(tb.forecast(u, f, true, cell), u, f, caution) - STEP_RISK * (float(risks[cell]) - risk_here) + _ground_worth(tb, u, cell) + _loot_worth(tb, u, cell) - _hazard(tb, u, cell)
				if s > best_score:
					best_score = s
					best = {"type": "shoot", "target": f["uid"], "from": cell}

	# A hero whose troops can win the fight without it does not stake its life.
	var guarded: bool = u["is_hero"] and _troops_suffice(tb, u, foes)
	var here := _exposure(tb, u, u["cell"], foes) if guarded else 0.0
	for f in foes:
		for cell in tb.melee_cells(u, f, r):
			var fc := tb.forecast(u, f, false, cell)
			if guarded and not _hero_may(tb, u, cell, foes, here, (float(fc["back_min"]) + float(fc["back_max"])) / 2.0):
				continue
			var s := _exchange(fc, u, f, caution) - _hazard(tb, u, cell)
			# Between equal blows, strike from where fewer enemies can reach back.
			s -= 0.02 * _threat(u) * _foes_next_to(tb, cell, u, f)
			if cell == u["cell"]:
				s += 0.01 * _threat(u)
			elif not u["is_hero"]:
				s += _ground_worth(tb, u, cell)   # a blow struck from an objective takes it as well
			if s > best_score:
				best_score = s
				best = {"type": "attack", "target": f["uid"], "from": cell}

	# From here on only walks are weighed: none ends on ground that would harm the unit
	# while a hex that would not is in its reach.
	r = _safe_reach(tb, u, r)
	# A hero its troops can win without first gets out of where the enemy could take
	# most of its life before its next turn: a power can wait a round.
	if guarded and here > HERO_SAFE * float(u["total_hp"]):
		var away := _step_out(tb, u, foes, r, here)
		if not away.is_empty():
			return away
	# A hero who tends the wounded keeps up with its line (decision 0065): when far more
	# of its troops would stand within its reach from a hex it may walk to, it walks there
	# before it casts or strikes. Tending came first, and comes again with the next round.
	# It still strikes when the blow is good: kept out of every fight it won less.
	if u["is_hero"] and _tends_troops(tb, u):
		var may := {}
		for cell in r:
			if not guarded or _hero_may(tb, u, cell, foes, here, 0.0):
				may[cell] = r[cell]
		var post := _tend_post(tb, u, may)
		var troops := tb.living(String(u["side"])).filter(func(c): return not c["is_hero"])
		if post != u["cell"] and _tend_near(tb, post, troops) > TEND_KEEP_UP * _tend_near(tb, u["cell"], troops):
			return {"type": "move", "to": post}
	# A psyker who sees no enemy steps to where it sees one before anything else: its
	# free blast flies in a straight line, and a tall ruin stops it.
	if u["is_hero"] and int(u.get("psy", 0)) > 0 and not u["blasted"] and best_score <= 0.0 and tb.seen_from(u, u["cell"]).is_empty():
		var open := r
		if guarded:
			open = {}
			for cell in r:
				if _hero_may(tb, u, cell, foes, here, 0.0):
					open[cell] = r[cell]
		var look := _step_to_sight(tb, u, foes, open)
		if not look.is_empty():
			return look
	# A power that costs points, if the spell rules judge it worth more than the blow on
	# offer; with no good blow to give, any power worth its points.
	# A power that works the ground (decision 0082): a stack set down where it strikes,
	# or smoke where it spares more fire than it costs, when that is worth more than the
	# hero's own blow. The spell rules cannot weigh a hex.
	var field := _field_power(tb, u, foes, maxf(best_score, 0.0))
	if not field.is_empty():
		return field
	var paid := _paid_power(tb, u, best_score > 0.0)
	if not paid.is_empty():
		return paid
	# A shooter with no full shot from here (nobody within its weapon's reach, or only
	# troops in cover) steps to where it has one instead of wasting shots at a fraction
	# of their strength (decision 0060).
	if not u["is_hero"] and tb.can_shoot(u) and String(best.get("type", "shoot")) == "shoot" and not best.has("from") and not _in_reach(tb, u, u["cell"], foes):
		var step := _step_to_reach(tb, u, foes, r, caution, best_score if not best.is_empty() else 0.0)
		if step.is_empty() and best.is_empty():
			step = _step_to_sight(tb, u, foes, r)   # every enemy stands behind something tall
		if not step.is_empty():
			return step
	# Ground worth holding outweighs a blow or a shot worth less than it (_ground_worth is
	# on the scale of the exchanges): troops free to walk take it and strike next turn.
	if not u["is_hero"] and not tb.engaged(u) and not r.is_empty():
		var ground := _ground_to_take(tb, u, foes, r)
		if ground.x >= 0:
			var extra := _standing_risk(tb, u, ground, foes) - _standing_risk(tb, u, u["cell"], foes)
			if _ground_worth(tb, u, ground) - STEP_RISK * maxf(extra, 0.0) > maxf(best_score, 0.0):
				return {"type": "move", "to": ground}
	if best_score > 0.0:
		return best
	# Nothing worth doing from ground that will harm it: it walks off.
	if haz_here > 0.0 and not tb.engaged(u):
		var off := _leave_ground(tb, u, foes, r, haz_here)
		if not off.is_empty():
			return off
	# Teleport strike (decision 0067): troops with teleporters and no good blow from where
	# they stand appear where they will strike next turn, instead of walking under the guns.
	if not u["is_hero"] and tb.has_trait(u, "teleport") and not _holds(tb, u):
		var land := _teleport_in(tb, u, foes, caution)
		if land.x >= 0:
			return {"type": "teleport", "to": land}
	# Only losing exchanges on offer, or none at all.
	var alone: bool = u["is_hero"] and tb.living(String(u["side"])).size() == 1
	# A battle gone quiet is not won by bracing (decision 0060): when neither side has lost
	# anything for QUIET_ROUNDS rounds, strike the best blow there is, and do not hold.
	var quiet := tb.quiet_rounds() >= QUIET_ROUNDS
	if not best.is_empty():
		if alone or quiet:
			return best  # nobody left to lead, or nothing gained by waiting: fight on
		var bearable := best_score > -ACCEPT_LOSS * _threat(u)
		if not u["is_hero"] and not tb.engaged(u) and not _holds(tb, u) and bearable:
			return best
		# Locked in a fight, the stronger side presses: bracing only spares the enemy,
		# who cannot win the exchange of blows in the end (decision 0061).
		if not u["is_hero"] and tb.engaged(u) and bearable and _weight(tb.living(String(u["side"]))) >= PRESS_RATIO * _weight(foes):
			return best
	if tb.engaged(u) or (u["is_hero"] and not best.is_empty()):
		# Striking first at a loss only invites a second beating: brace instead. A hero
		# with an army behind them leaves a bad duel to the troops.
		return {"type": "defend"}
	if u["is_hero"] and int(u.get("psy", 0)) > 0:
		return {"type": "defend"}  # a psyker fights from where it stands
	# Troops on an objective they hold stay on it while an enemy could walk onto it
	# behind them: nobody takes a hex somebody stands on.
	if not u["is_hero"] and not quiet and _ground_at_stake(tb, u, foes):
		return {"type": "defend"}
	if guarded:
		# Close in only as far as it is safe to stand.
		var safe := {}
		for cell in r:
			if _hero_may(tb, u, cell, foes, here, 0.0):
				safe[cell] = r[cell]
		r = safe
	# A hero who tends the wounded keeps with its troops rather than walk at the enemy.
	if u["is_hero"] and int(u.get("tend", 0)) > 0 and not quiet:
		var post := _tend_post(tb, u, r)
		if post.x >= 0:
			return {"type": "move", "to": post} if post != u["cell"] else {"type": "defend"}
	return _approach(tb, u, foes, r, quiet)


## True for a hero who tends the wounded (decision 0065) and still has troops to tend.
static func _tends_troops(tb: TacticalBattle, u: Dictionary) -> bool:
	return int(u.get("tend", 0)) > 0 and tb.living(String(u["side"])).any(func(c): return not c["is_hero"])


## How much of its troops a hero who tends the wounded has within its reach from `cell`:
## each stack by its weight, the wounded up to twice (they need its hands now).
static func _tend_near(tb: TacticalBattle, cell: Vector2i, troops: Array) -> float:
	var hexes := int(tb.rule("tend_reach", 0))
	var near := 0.0
	for c in troops:
		if Hex.distance(cell, c["cell"]) <= hexes:
			near += sqrt(_threat(c) * maxf(1.0, float(c["start_hp"]))) * (2.0 - float(c["total_hp"]) / maxf(1.0, float(c["start_hp"])))
	return near


## Where a hero who tends the wounded should stand (decision 0065): the hex in `r` (or
## its own) with the most of its troops within its reach, the nearest of the best;
## (-1, -1) if it has no troops left to keep with.
static func _tend_post(tb: TacticalBattle, u: Dictionary, r: Dictionary) -> Vector2i:
	var troops := tb.living(String(u["side"])).filter(func(c): return not c["is_hero"])
	if troops.is_empty():
		return Vector2i(-1, -1)
	var best_cell: Vector2i = u["cell"]
	var best := _tend_near(tb, u["cell"], troops)
	var best_steps := 0
	for cell in r:
		var near := _tend_near(tb, cell, troops)
		var steps := Hex.distance(u["cell"], cell)
		if near > best + 0.001 or (absf(near - best) <= 0.001 and steps < best_steps):
			best = near
			best_steps = steps
			best_cell = cell
	return best_cell


## True when a computer player's side should quit this battle now: it may retreat, its
## hero has earned a few levels, and what it has left on the field weighs less than
## "retreat_below" of what the enemy has.
static func should_retreat(tb: TacticalBattle, side: String) -> bool:
	if not bool(tb.battle.get(side, {}).get("retreat_auto", false)) or tb.retreat_problem(side) != "":
		return false
	var conf: Dictionary = AIPlayer.config().get("defaults", {})
	var hero := tb._hero(side)
	if int(hero.get("level", 1)) < int(conf.get("retreat_min_level", 2)):
		return false
	var foes := tb.living(TacticalBattle.other(side))
	return _weight(tb.living(side)) < float(conf.get("retreat_below", 0.25)) * _weight(foes)


## A power that costs points, if the spell rules judge one worth them now: the same
## judge the quick battle uses, which weighs each power against the hero's own blow
## (`has_blow`), or against nothing when the hero has no good blow to give this turn.
## {} if the hero should fight on with what is free.
static func _paid_power(tb: TacticalBattle, u: Dictionary, has_blow: bool) -> Dictionary:
	if not u["is_hero"] or u.get("powers", []).is_empty():
		return {}
	var side := String(u["side"])
	# Its own dice, so that asking the AI never changes the battle's.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(tb.battle.get("seed", 1)), tb.round_no, int(u["uid"]), int(u.get("pp", 0))])
	# The officers leave alone what the player holds back on the hero screen.
	var all: Array = u["powers"]
	var held: Array = u.get("held_back", [])
	if not held.is_empty():
		u["powers"] = all.filter(func(id): return not held.has(id))
	var pick := Powers.auto_pick(u, tb.sides[side], tb.sides[TacticalBattle.other(side)], rng, has_blow)
	u["powers"] = all
	if pick.is_empty():
		return {}
	var action := {"type": "cast", "power": String(pick["power"])}
	if pick["target"] != null:
		action["target"] = int(pick["target"]["uid"])
	return action if tb.can(action) == "" else {}


## Worth of an exchange: harm done minus harm taken, each as a share of that unit's
## fighting strength.
static func _exchange(fc: Dictionary, u: Dictionary, f: Dictionary, caution: float) -> float:
	var dmg := (float(fc["min"]) + float(fc["max"])) / 2.0
	var back := (float(fc["back_min"]) + float(fc["back_max"])) / 2.0 + (float(fc.get("ow_min", 0)) + float(fc.get("ow_max", 0))) / 2.0
	back += (float(fc.get("fallen_min", 0)) + float(fc.get("fallen_max", 0))) / 2.0   # For the Chapter! (decision 0068)
	var s := _gain(f, dmg) - caution * _loss(u, back)
	if u["is_hero"] and float(fc["back_max"]) + float(fc.get("ow_max", 0)) + float(fc.get("fallen_max", 0)) >= float(u["total_hp"]):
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


## What `hp` health given back to the stack `c` is worth, on the scale of the exchanges:
## the share of its fighting strength (what it began with) that returns.
static func _mend_worth(c: Dictionary, hp: float) -> float:
	var whole := maxf(1.0, float(c["start_hp"]))
	var s := hp / whole * _threat(c) * float(c["start_count"]) / maxf(1.0, float(c["count"]))
	if c["ranged"]:
		s *= SHOOTER_BONUS
	return s


static func _loss(u: Dictionary, dmg: float) -> float:
	var hp := maxf(1.0, float(u["total_hp"]))
	return minf(dmg, hp) / hp * _threat(u)


## A rough measure of how dangerous a unit is right now.
static func _threat(u: Dictionary) -> float:
	var avg := (float(u["damage"][0]) + float(u["damage"][1])) / 2.0
	var t := avg * float(u["count"]) * (1.0 + float(u["attack"]) / 20.0) * maxf(0.1, (100.0 + float(u.get("dmg_pct", 0))) / 100.0)
	if u["is_hero"]:
		t += float(u.get("psy", 0)) * 1.5
		t *= 1.5  # the army's skills and healing fall with the hero
	return maxf(t, 1.0)


## Can the troops of this hero's side win without it? Then its life is worth more than
## its blows. In an even or losing fight the hero is needed and fights like anyone else.
static func _troops_suffice(tb: TacticalBattle, u: Dictionary, foes: Array) -> bool:
	var troops := tb.living(String(u["side"])).filter(func(c): return not c["is_hero"])
	return not troops.is_empty() and _weight(troops) >= HERO_GUARD * _weight(foes)


## Rough fighting weight of a group: the harm each unit deals times the harm it can take.
static func _weight(list: Array) -> float:
	var w := 0.0
	for c in list:
		w += sqrt(_threat(c) * maxf(1.0, float(c["total_hp"])))
	return w


## May a hero kept out of harm act from `cell`? Not if the return blow alone costs
## too much of its health, and not if it would stand where the enemy can take half of
## it in a round, unless that is no worse than where it stands now.
static func _hero_may(tb: TacticalBattle, u: Dictionary, cell: Vector2i, foes: Array, here: float, back: float) -> bool:
	var hp := float(u["total_hp"])
	if back > HERO_BLOW * hp:
		return false
	if cell == u["cell"]:
		return true
	var there := _exposure(tb, u, cell, foes)
	return there + back <= HERO_SAFE * hp or there <= here


## Harm the enemy could do to `u` standing on `cell` before its next turn: every foe
## free to shoot it there, or close enough to reach it for a blow, at its average.
static func _exposure(tb: TacticalBattle, u: Dictionary, cell: Vector2i, foes: Array) -> float:
	var total := 0.0
	for f in foes:
		var d := Hex.distance(f["cell"], cell)
		var mult := 0.0
		if f["ranged"] and d > 1 and not tb.engaged(f):
			mult = tb.shot_at(f, f["cell"], cell)
		elif d <= int(f["move"]) + 1:
			mult = tb.melee_mult(f, d - 1)
		if mult > 0.0:
			var span := tb._span(f, u, mult)
			total += (float(span["min"]) + float(span["max"])) / 2.0
	return total


## The hex within reach where the enemy can do the hero least harm before its next turn,
## if that is no more than HERO_SAFE of its health: the nearest of them. {} if there is
## no such hex.
static func _step_out(tb: TacticalBattle, u: Dictionary, foes: Array, r: Dictionary, here: float) -> Dictionary:
	var safe := HERO_SAFE * float(u["total_hp"])
	var best_cell := Vector2i(-1, -1)
	var best := here
	var best_steps := 999
	for cell in r:
		if cell == u["cell"]:
			continue
		var e := _exposure(tb, u, cell, foes)
		if e > safe:
			continue
		var steps := Hex.distance(u["cell"], cell)
		if e < best - 0.5 or (e <= best + 0.5 and steps < best_steps):
			best = minf(best, e)
			best_steps = steps
			best_cell = cell
	return {"type": "move", "to": best_cell} if best_cell.x >= 0 else {}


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


## What taking the objective on `cell` is worth to the unit's side, on the scale of
## _exchange: hold_pct of its troops' strength for GROUND_ROUNDS rounds, and as much
## again when it takes that from the enemy. 0 for a hex that is no objective, or its own.
static func _ground_worth(tb: TacticalBattle, u: Dictionary, cell: Vector2i) -> float:
	if not tb.objectives.has(cell):
		return 0.0
	var mine: bool = tb.objectives[cell] == u["side"]
	var later := 1.0
	if not mine and not tb.can_take(u, cell):
		if not tb.takes_later(u, cell):
			return 0.0   # Defenders of the Faith stand beside it (decision 0080): standing there takes nothing
		later = SWORN_LATER   # sworn to the Dark Gods (decision 0081): it falls when the next round begins
	# What this unit would make the ground worth (the Boyz more: Get Da Good Bitz), less
	# what its side has from it already.
	var pct := tb.ground_worth(u) - (int(tb.ground_pct.get(cell, 0)) if mine else 0)
	if pct <= 0:
		return 0.0
	var strength := 0.0
	for c in tb.living(String(u["side"])):
		strength += _threat(c)
	var w := pct / 100.0 * strength * GROUND_ROUNDS
	if not mine and tb.objectives[cell] != "":
		# Taken from the enemy, who loses what it had from it.
		w += int(tb.ground_pct.get(cell, tb.rule("hold_pct", 0))) / 100.0 * strength * GROUND_ROUNDS
	return w * later


## Thievin' Scavengers (decision 0079): what firing from `cell` is worth beyond the shot
## to a stack that scavenges, on the scale of _exchange: on or next to ground its side
## holds (or takes by standing there) it may bring its hero points when the next round
## begins, so LOOT of the hero's threat by the trait's chance, while the hero lives and
## its pool is not full. Between two shots worth much the same, the Gretchin fire from
## beside the ground.
static func _loot_worth(tb: TacticalBattle, u: Dictionary, cell: Vector2i) -> float:
	if u["is_hero"] or not tb.has_trait(u, "thievin_scavengers"):
		return 0.0
	var boss := {}
	for c in tb.sides[String(u["side"])]:
		if c["is_hero"]:
			boss = c
	if boss.is_empty() or boss["total_hp"] <= 0 or int(boss.get("pp", 0)) >= int(boss.get("pp_max", 0)):
		return 0.0
	for c in tb.objectives:
		if Hex.distance(cell, c) <= 1 and (tb.objectives[c] == u["side"] or c == cell):
			return LOOT * _threat(boss) * float(TacticalBattle.trait_info("thievin_scavengers").get("chance", 0)) / 100.0
	return 0.0


## Does the unit stand on an objective its side holds that a living enemy could walk
## onto next turn if it left?
static func _ground_at_stake(tb: TacticalBattle, u: Dictionary, foes: Array) -> bool:
	if String(tb.objectives.get(u["cell"], "")) != String(u["side"]):
		return false
	for f in foes:
		if Hex.distance(f["cell"], u["cell"]) <= int(f["move"]):
			return true
	return false


## An objective within this turn's reach that the unit's side does not hold, where
## standing until its next turn costs it no more over standing here than the ground is
## worth (_ground_worth): the nearest such hex, or (-1, -1).
static func _ground_to_take(tb: TacticalBattle, u: Dictionary, foes: Array, r: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	if tb.objectives.is_empty() or u["is_hero"]:
		return best
	var here := INF
	for c in tb.objectives:
		if not r.has(c) or c == u["cell"] or _ground_worth(tb, u, c) <= 0.0:   # its side's already, and worth no more in its hands
			continue
		if here == INF:
			here = _standing_risk(tb, u, u["cell"], foes)
		if _standing_risk(tb, u, c, foes) > here + _ground_worth(tb, u, c):
			continue
		if best.x < 0 or Hex.distance(u["cell"], c) < Hex.distance(u["cell"], best):
			best = c
	return best


## No attack this turn: hold the line or close in.
static func _approach(tb: TacticalBattle, u: Dictionary, foes: Array, r: Dictionary, quiet := false) -> Dictionary:
	if r.is_empty():
		return {"type": "defend"}
	var ground := _ground_to_take(tb, u, foes, r)
	if _holds(tb, u) and not quiet:
		# A line that holds still sends troops onto ground worth holding beside it.
		return {"type": "move", "to": ground} if ground.x >= 0 else {"type": "defend"}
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
	# Too far for one turn: go along the way, and of the hexes that leave it as few turns
	# from its goal as it can be, stand where the enemy's guns do it the least harm
	# (decision 0060): outside their reach if the charge can still be made from there,
	# so a line of blades gathers beyond the guns and falls on them together.
	var to_goal := tb.flood(goal, jumper)
	var move := maxf(1.0, float(u["move"]))
	var best_cell: Vector2i = u["cell"]
	var best_d: float = float(to_goal.get(best_cell, 9999))
	var best_turns := ceilf(best_d / move)
	var best_fire := _fire_on(tb, u, best_cell, foes)
	var best_near := _foes_in_reach(tb, best_cell, u, foes)
	for c in r:
		var d: float = float(to_goal.get(c, 9999))
		var turns := ceilf(d / move)
		if turns > best_turns:
			continue
		var fire := _fire_on(tb, u, c, foes)
		var better := turns < best_turns
		if not better and not is_equal_approx(fire, best_fire):
			better = fire < best_fire
		elif not better:
			better = d < best_d or (d == best_d and _foes_in_reach(tb, c, u, foes) < best_near)
		if better:
			best_d = d
			best_turns = turns
			best_fire = fire
			best_near = _foes_in_reach(tb, c, u, foes)
			best_cell = c
	# Ground worth holding on the way costs nothing: take it if it leaves the goal as near.
	if ground.x >= 0 and ceilf(float(to_goal.get(ground, 9999)) / move) <= best_turns:
		best_cell = ground
	return {"type": "move", "to": best_cell} if best_cell != u["cell"] else {"type": "defend"}


## Where troops with teleporters should appear (decision 0067), (-1, -1) if nowhere is
## worth it: the hex from which their best blow next turn (a charge where the walk is
## long enough, less the blow back and the fire that answers a charge) is worth most,
## less what the enemy could do to them while they stand there, plus ground worth
## holding. Only a hex whose blow is worth striking counts.
static func _teleport_in(tb: TacticalBattle, u: Dictionary, foes: Array, caution: float) -> Vector2i:
	return _landing(tb, u, tb.teleport_cells(u), foes, caution)["cell"]


## The best of `cells` for a stack that appears there instead of walking, and what it is
## worth: the blow it could strike from there with its next walk, less the fire it would
## stand under first (times `risk_weight`). {"cell": (-1, -1)} if none is worth it.
static func _landing(tb: TacticalBattle, u: Dictionary, cells: Array, foes: Array, caution: float, risk_weight := 1.0) -> Dictionary:
	var best := Vector2i(-1, -1)
	var best_score := -INF
	var ow_pct := tb.rule("overwatch_pct", 0) / 100.0
	for cell in cells:
		var blow := 0.0
		for f in foes:
			var steps := Hex.distance(cell, f["cell"]) - 1
			if steps > int(u["move"]):
				continue
			var hit := tb._span(u, f, tb.melee_mult(u, steps))
			if (float(hit["min"]) + float(hit["max"])) / 2.0 < TELEPORT_BITE * float(f["total_hp"]):
				continue   # a scratch is not worth the one teleport of the battle
			var back := tb._span(f, u, tb.melee_mult(f))
			var cost := (float(back["min"]) + float(back["max"])) / 2.0
			if f["ranged"] and not f["is_hero"] and ow_pct > 0.0:
				var ow := tb._span(f, u, ow_pct, true)
				cost += (float(ow["min"]) + float(ow["max"])) / 2.0
			blow = maxf(blow, _gain(f, (float(hit["min"]) + float(hit["max"])) / 2.0) - caution * _loss(u, cost))
		if blow <= 0.0:
			continue
		var risk := risk_weight * _standing_risk(tb, u, cell, foes, bool(u["ranged"])) + _hazard(tb, u, cell)
		if risk > TELEPORT_RISK * _threat(u):
			continue   # the whole enemy would have a round at them before they strike
		var s := blow - STEP_RISK * risk + _ground_worth(tb, u, cell)
		if s > best_score:
			best_score = s
			best = cell
	return {"cell": best, "score": best_score}


## A hero's power that works the ground (decision 0082), as a cast order, or {}. A gate
## (Gate of Infinity, Da Jump) sets down a stack of blades that cannot land a blow on
## foot this turn where its next blow is worth most, as a teleport strike is weighed.
## The blow it sets up must be worth GATE_WORTH of the whole enemy's strength: the
## gate costs the hero's turn and points that a blast or a blessing would have had.
## Smoke is popped over a stack of blades where it spares them SMOKE_WORTH of their
## strength in fire this round and costs the side's own guns nothing. Darkness (decision
## 0084) is laid once a battle over a stack of guns where it spares the side DARK_WORTH
## of that stack's strength in fire this round, when that is worth more than the hero's
## own blow.
static func _field_power(tb: TacticalBattle, u: Dictionary, foes: Array, least := 0.0) -> Dictionary:
	if not u["is_hero"] or u.get("powers", []).is_empty():
		return {}
	var held: Array = u.get("held_back", [])
	var best := {}
	var best_score := least
	for ab in tb.abilities(u):
		var id := String(ab["id"])
		if String(ab["why"]) != "" or held.has(id) or not GameData.powers.has(id) or not Powers.field_only(id):
			continue
		if not TacticalBattle.gate_of(id).is_empty():
			var enough := GATE_WORTH * _weight(foes)
			for c in tb.power_targets(u, id):
				if c["is_hero"] or bool(c["ranged"]):
					continue   # blades only: guns and the hero walk
				if not c["acted"] and _blow_on_foot(tb, c, foes):
					continue   # they get there on foot this turn
				if not tb.teleport_cells(c).is_empty():
					continue   # they have teleporters of their own
				var land := _landing(tb, c, tb.gate_cells(u, id, c), foes, _caution(c), 1.0 if c["acted"] else GATE_SOON)
				if land["cell"].x >= 0 and float(land["score"]) >= enough and float(land["score"]) > best_score:
					best_score = float(land["score"])
					best = {"type": "cast", "power": id, "target": c["uid"], "to": land["cell"]}
		elif String(TacticalBattle.ground_of(id).get("kind", "")) == "smoke":
			for c in tb.power_targets(u, id):
				if tb.smoke_at(c["cell"]) or bool(c["ranged"]) or int(c.get("psy", 0)) > 0:
					continue   # never over its own guns or its psyker: nobody in smoke shoots
				var worth := _smoke_worth(tb, u, id, c, foes)
				if worth >= SMOKE_WORTH * _threat(c) and worth > best_score:
					best_score = worth
					best = {"type": "cast", "power": id, "target": c["uid"]}
		elif String(TacticalBattle.ground_of(id).get("kind", "")) == "dark":
			if int((u.get("cast", {}) as Dictionary).get(id, 0)) >= DARK_CASTS:
				continue   # laid once: the points are worth more elsewhere
			for c in tb.power_targets(u, id):
				if tb.dark_at(c["cell"]) > 0 or c["is_hero"] or not bool(c["ranged"]):
					continue   # over guns, who fire out of it; blades walk out of it
				var spared := _dark_worth(tb, u, id, c, foes)
				if spared >= DARK_WORTH * _threat(c) and spared > best_score:
					best_score = spared
					best = {"type": "cast", "power": id, "target": c["uid"]}
	return best if not best.is_empty() and tb.can(best) == "" else {}


## What darkness over the stack `c` would be worth to its side this round (decision 0084):
## the fire it spares the side from the enemy's guns and psykers still to act this round
## that stand too far off to see into it, each counted by its best shot. Darkness costs
## the side's own guns nothing: they fire out of it.
static func _dark_worth(tb: TacticalBattle, u: Dictionary, power_id: String, c: Dictionary, foes: Array) -> float:
	var own := tb.living(String(u["side"]))
	var waiting := foes.filter(func(f): return not f["acted"])
	var before := _fire_of(tb, waiting, own)
	if before <= 0.0:
		return 0.0
	var g := TacticalBattle.ground_of(power_id)
	var added: Array = []
	for cell in Hex.within(c["cell"], int(g.get("radius", 1))):
		if not tb._dark.has(cell):
			tb._dark[cell] = int(g.get("within", 2))
			added.append(cell)
	var after := _fire_of(tb, waiting, own)
	for cell in added:
		tb._dark.erase(cell)
	return before - after


## What smoke over the stack `c` would be worth to its side this round: the fire it
## spares the side from the enemy's guns and psykers still to act this round, each
## counted by its best shot. 0 where it would cost any of the side's own guns a shot:
## smoke hides both sides alike, and it stays for the next round too.
static func _smoke_worth(tb: TacticalBattle, u: Dictionary, power_id: String, c: Dictionary, foes: Array) -> float:
	var own := tb.living(String(u["side"]))
	var waiting := foes.filter(func(f): return not f["acted"])
	var theirs_before := _fire_of(tb, waiting, own)
	if theirs_before <= 0.0:
		return 0.0
	var ours_before := _fire_of(tb, own, foes)
	var added: Array = []
	for cell in Hex.within(c["cell"], int(TacticalBattle.ground_of(power_id).get("radius", 1))):
		if not tb._smoke.has(cell):
			tb._smoke[cell] = true
			added.append(cell)
	var theirs_after := _fire_of(tb, waiting, own)
	var ours_after := _fire_of(tb, own, foes)
	for cell in added:
		tb._smoke.erase(cell)
	if ours_after < ours_before:
		return 0.0
	return theirs_before - theirs_after


## What the free guns and the psykers of `shooters` could do to `targets` this round, each
## by its best shot from where it stands, as the share of the target's strength it takes.
static func _fire_of(tb: TacticalBattle, shooters: Array, targets: Array) -> float:
	var total := 0.0
	for s in shooters:
		var best := 0.0
		for t in targets:
			var dmg := 0.0
			if s["is_hero"]:
				if int(s.get("psy", 0)) > 0 and tb.sees(s["cell"], t["cell"]):
					dmg = float(tb.power_damage(s, TacticalBattle.WARP_BLAST, t))
			elif s["ranged"] and not tb.engaged(s) and Hex.distance(s["cell"], t["cell"]) > 1:
				var span := tb._span(s, t, tb.shot_at(s, s["cell"], t["cell"]), true)
				dmg = (float(span["min"]) + float(span["max"])) / 2.0
			best = maxf(best, _loss(t, dmg))
		total += best
	return total


## What ending its turn on `cell` would cost the unit, on the scale of the exchanges: what
## a power left on the ground would do to it there (TacticalBattle.hazard_at).
static func _hazard(tb: TacticalBattle, u: Dictionary, cell: Vector2i) -> float:
	if tb.zones.is_empty():
		return 0.0
	var harm := tb.hazard_at(u, cell)
	return _loss(u, float(harm)) if harm > 0 else 0.0


## The hexes of a unit's reach that no power has made harmful to it; all of them when
## none is safe (or nothing lies on the field).
static func _safe_reach(tb: TacticalBattle, u: Dictionary, r: Dictionary) -> Dictionary:
	if tb.zones.is_empty():
		return r
	var safe := {}
	for cell in r:
		if tb.hazard_at(u, cell) <= 0:
			safe[cell] = r[cell]
	return safe if not safe.is_empty() else r


## A walk off ground that will harm the unit, to the hex of its reach where the ground
## harms it least and the enemy can do least to it; {} if no hex is better than its own.
static func _leave_ground(tb: TacticalBattle, u: Dictionary, foes: Array, r: Dictionary, here: float) -> Dictionary:
	var best := Vector2i(-1, -1)
	var best_score := -INF
	for cell in r:
		var harm := _hazard(tb, u, cell)
		if harm >= here:
			continue
		var s := -harm - STEP_RISK * _standing_risk(tb, u, cell, foes) - 0.001 * _threat(u) * Hex.distance(u["cell"], cell)
		if s > best_score:
			best_score = s
			best = cell
	return {"type": "move", "to": best} if best.x >= 0 else {}


## What the enemy's free guns would do to a unit standing on `cell`, as a share of its
## strength: each by its own weapon's reach.
static func _fire_on(tb: TacticalBattle, u: Dictionary, cell: Vector2i, foes: Array) -> float:
	var total := 0.0
	for f in foes:
		if f["is_hero"] or not f["ranged"] or tb.engaged(f):
			continue
		var d := Hex.distance(f["cell"], cell)
		if d <= 1:
			continue
		var span := tb._span(f, u, tb.shot_at(f, f["cell"], cell), true)
		total += _loss(u, (float(span["min"]) + float(span["max"])) / 2.0)
	return total


## Is any enemy within the reach of this shooter's weapon from `cell`?
static func _in_reach(tb: TacticalBattle, u: Dictionary, cell: Vector2i, foes: Array) -> bool:
	for f in foes:
		if Hex.distance(cell, f["cell"]) <= tb.range_of(u) and tb.shot_at(u, cell, f["cell"]) >= 1.0:
			return true
	return false


## Where a shooter with nobody in its weapon's reach goes (decision 0060). It weighs the
## shot it has from here, at long_range_pct of its strength, against the best shot it would
## have next turn from each hex it can walk to, and what the enemy could do to it in
## either place before then (_exposure: guns that reach it, blades that can charge it).
## So it walks up to guns it can outshoot or outrange, and lets blades come to it
## instead of meeting them halfway. Never next to an enemy, where it could not shoot.
## With no hex in one turn's walk that brings an enemy into reach, it closes the distance
## as long as that costs it nothing. {} to stay and shoot from here.
static func _step_to_reach(tb: TacticalBattle, u: Dictionary, foes: Array, r: Dictionary, caution: float, now: float) -> Dictionary:
	if r.is_empty():
		return {}
	var reach := tb.range_of(u)
	var risk_here := STEP_RISK * _standing_risk(tb, u, u["cell"], foes)
	var best_cell := Vector2i(-1, -1)
	var best_val := maxf(now, 0.0) - risk_here
	var gap_here := 999
	for f in foes:
		gap_here = mini(gap_here, Hex.distance(u["cell"], f["cell"]) - reach)
	var near_cell := Vector2i(-1, -1)
	var near_gap := gap_here
	var near_risk := risk_here
	for cell in r:
		if cell == u["cell"] or _foes_next_to(tb, cell, u, {"uid": -1}) > 0:
			continue
		var shot := -INF
		var gap := 999
		for f in foes:
			var d := Hex.distance(cell, f["cell"])
			gap = mini(gap, d - reach)
			if d <= reach:
				shot = maxf(shot, _exchange(tb.forecast(u, f, true, cell), u, f, caution))
		# Ground worth holding on the way into reach counts beside the shot it gives.
		var ground := _ground_worth(tb, u, cell)
		if ground > 0.0:
			shot = maxf(shot, 0.0) + ground
		var risk := STEP_RISK * _standing_risk(tb, u, cell, foes)
		if shot > 0.0 and shot - risk > best_val:
			best_val = shot - risk
			best_cell = cell
		# Not there in one turn: less ground left to cover, at no more risk than here.
		if gap > 0 and risk <= risk_here and (gap < near_gap or (gap == near_gap and risk < near_risk)):
			near_gap = gap
			near_risk = risk
			near_cell = cell
	if best_cell.x >= 0:
		return {"type": "move", "to": best_cell}
	if near_cell.x >= 0 and now <= 0.0:
		return {"type": "move", "to": near_cell}
	return {}


## Where a shooter or a psyker that sees no enemy goes: toward the hex it can walk to
## soonest from which it sees one (for a shooter, within its weapon's reach if there is
## such a hex no further off), never next to an enemy. `r` is where it may step this
## turn. {} if no hex of the field gives it a line, or it stands on the best one.
static func _step_to_sight(tb: TacticalBattle, u: Dictionary, foes: Array, r: Dictionary) -> Dictionary:
	if r.is_empty():
		return {}
	var jumper := tb.has_trait(u, "jump")
	var from_me := tb.flood(u["cell"], jumper)
	var reach := tb.range_of(u) if tb.can_shoot(u) else 99
	var goal := Vector2i(-1, -1)
	var goal_val := INF
	for c in from_me:
		var cell: Vector2i = c
		if cell == u["cell"] or float(from_me[cell]) >= goal_val or _foes_next_to(tb, cell, u, {"uid": -1}) > 0:
			continue
		var val := INF
		for f in foes:
			if tb.sees(cell, f["cell"]):
				val = minf(val, float(from_me[cell]) + (0.0 if Hex.distance(cell, f["cell"]) <= reach else 2.0))
		if val < goal_val:
			goal_val = val
			goal = cell
	if goal.x < 0:
		return {}
	if r.has(goal):
		return {"type": "move", "to": goal}
	var to_goal := tb.flood(goal, jumper)
	var best_cell: Vector2i = u["cell"]
	var best_d: float = float(to_goal.get(best_cell, 9999))
	for c in r:
		var d: float = float(to_goal.get(c, 9999))
		if d < best_d and _foes_next_to(tb, c, u, {"uid": -1}) == 0:
			best_d = d
			best_cell = c
	return {"type": "move", "to": best_cell} if best_cell != u["cell"] else {}


## What standing on `cell` until its next turn costs a shooter, as a share of its strength:
## every blade that can charge it there counts in full; a gun that reaches it counts less
## what its own answering fire does to that gun (a shot draws fire back, once a round), so
## two lines of guns with the same reach do not wait each other out beyond their reach.
## `answers` false leaves that answering fire out, for troops who have no guns to answer
## with: a teleport's landing is weighed so (decision 0067). The steps onto an objective
## still count it for everybody, as they were measured in decision 0062.
static func _standing_risk(tb: TacticalBattle, u: Dictionary, cell: Vector2i, foes: Array, answers := true) -> float:
	var total := 0.0
	for f in foes:
		var d := Hex.distance(f["cell"], cell)
		if f["ranged"] and d > 1 and not tb.engaged(f):
			var span := tb._span(f, u, tb.shot_at(f, f["cell"], cell), true)
			var taken := _loss(u, (float(span["min"]) + float(span["max"])) / 2.0)
			var given := 0.0
			if answers:
				var back := tb._span(u, f, tb.shot_at(u, cell, f["cell"]), true)
				given = _gain(f, (float(back["min"]) + float(back["max"])) / 2.0)
			total += maxf(0.0, taken - ANSWER_WORTH * given)
		elif d <= int(f["move"]) + 1:
			var blow := tb._span(f, u, tb.melee_mult(f, d - 1))
			total += _loss(u, (float(blow["min"]) + float(blow["max"])) / 2.0)
	return total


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
## fight hand to hand guard the shooters instead of running into the open. That only
## makes sense while its guns are doing their work. If none of them has a shot worth
## taking (every one would lose more to the return fire than it does), holding would
## mean standing still under the enemy's fire, so the side closes in instead. The same
## when the shots are taken and the enemy is none the worse for them (decision 0061):
## a psyker's blast on a hero who heals as much each round wins nothing, and the blades
## that stood by it for forty rounds could have ended the fight.
static func _holds(tb: TacticalBattle, u: Dictionary) -> bool:
	var side := String(u["side"])
	var foes := tb.living(TacticalBattle.other(side))
	var mine := _gun_weight(tb.living(side))
	if mine <= 0.0 or mine <= _gun_weight(foes) * HOLD_RATIO or not _guns_tell(tb, side, foes):
		return false
	var worn := tb.worn(TacticalBattle.other(side), HOLD_ROUNDS)
	return worn < 0.0 or worn >= HOLD_WEAR


## Does any gun of this side have a shot worth taking right now? A psyker always does:
## the warp blast draws no blow in return.
static func _guns_tell(tb: TacticalBattle, side: String, foes: Array) -> bool:
	for c in tb.living(side):
		if c["is_hero"] and int(c.get("psy", 0)) > 0:
			return true
		if not tb.can_shoot(c):
			continue
		var caution := _caution(c)
		for f in foes:
			if _exchange(tb.forecast(c, f, true, c["cell"]), c, f, caution) > 0.0:
				return true
	return false


static func _gun_weight(list: Array) -> float:
	var w := 0.0
	for c in list:
		if c["ranged"]:
			w += _threat(c)
		elif c["is_hero"] and int(c.get("psy", 0)) > 0:
			w += float(c["psy"]) * 1.5
	return w
