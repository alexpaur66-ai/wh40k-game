class_name DeathThroes
extends RefCounted
## How the battlefield shows the two deaths that still strike (decision 0052). A stack destroyed
## by a blow strikes nothing back, unless its lore says so:
##   - a Sister's stack strikes a martyr's last blow: it holds on in a pale gold light with feathers
##     of light falling about it, "Martyr's Last Blow" is stamped over it, it strikes, and then it
##     falls while its soul rises (martyr_rises before its blow, martyr_falls after);
##   - a machine's wreck may blow apart (Deadly Demise): the hulk glows and spits sparks, then goes
##     up in a fireball whose shock ring runs over the hexes around it, scorching the ground and
##     shaking the field, before the units beside it take their damage (wreck_blows).
## The rules are TacticalBattle's and AutoResolver's; this file only draws and sounds them, from
## the events, through the battlefield's own effect layers.

const MARTYR_GOLD := Color(1.0, 0.86, 0.5)
const WRECK_FIRE := Color(1.0, 0.55, 0.2)


## Before a martyr's last blow: the stack the blow destroyed holds on in a pale gold light.
static func martyr_rises(s: TacticalScene, t, title := "Martyr's Last Blow") -> void:
	if t == null or s._fast:
		return
	var c: Vector2 = s._chest(t)
	t.flash_col = MARTYR_GOLD
	t.flash = 0.9
	var fl := s._tw()
	fl.tween_property(t, "flash", 0.25, s._dt(0.5))
	s._vfx.aura(c, MARTYR_GOLD, 1.1, s._dt(0.7))
	s._vfx.gather(c, MARTYR_GOLD.lightened(0.2), 18, s._hex * 1.6, 0.4)
	s._ground_fx.ground_ring(s._foot(t), MARTYR_GOLD, s._hex * 1.05, 0.6, 2.5)
	s._sheet("pv_angel_feathers", t, {"size": 0.9})
	if s._nums != null:
		s._nums.stamp(c + Vector2(0, -s._hex * 0.55), title, MARTYR_GOLD, 24)
	Audio.sfx("shrine", -6.0)
	await s._wait(0.45)


## After a martyr's last blow: the stack falls at last, and its soul rises.
static func martyr_falls(s: TacticalScene, t) -> void:
	if t == null:
		return
	t.flash = 0.0
	if not s._fast:
		s._sheet(FxRecipes.HERO_DEATH, t, {"size": 0.9})
		s._vfx.aura(s._chest(t), MARTYR_GOLD.lightened(0.3), 0.7, s._dt(0.6))
	t.count = 0
	if t.alive:
		s._fall(t, s._fast)


## A machine's wreck blows apart; `d` is the event's "demise" (side, slot and, on the battlefield,
## its hex), `near` the event's targets, who reel from the blast.
static func wreck_blows(s: TacticalScene, d: Dictionary, near: Array) -> void:
	if s._fast:
		return
	var t = s._tok(d["side"], d["slot"])
	var at: Vector2
	if d.has("cell"):
		at = s._cell_pos(d["cell"])
	elif t != null:
		at = t.pos
	else:
		return
	var foot: Vector2 = at + Vector2(0, s._hex * 0.5)
	var core: Vector2 = at - Vector2(0, s._hex * 0.45)
	# The hulk catches: a red glow inside it, sparks spitting out.
	s._vfx.aura(core, WRECK_FIRE, 0.8, s._dt(0.4))
	s._vfx.embers(core, 14, s._hex * 0.35, Color(1.0, 0.75, 0.3))
	Audio.sfx("hit_armour", -6.0)
	await s._wait(0.32)
	# And goes up.
	Audio.sfx("explosion", 2.0)
	Audio.sfx("death_big", -4.0)
	var played: float = s._vfx.sheet("pv_barrel_blast", core, {"size": 1.6}) if FxSheet.has("pv_barrel_blast") else 0.0
	if s._vfx.sheet(FxRecipes.MACHINE_DEATH, core + Vector2(0, -s._hex * 0.2), {"size": 1.3}) <= 0.0 and played <= 0.0:
		s._vfx.blast(core, 1.6)
	if FxSheet.has("pv_shrapnel"):
		s._vfx.sheet("pv_shrapnel", core, {"size": 1.4})
	s._ground_fx.ground_ring(foot, WRECK_FIRE.lightened(0.15), s._hex * 2.1, 0.55, 5.0)
	s._ground_fx.ground_ring(foot, Color(1.0, 0.9, 0.7), s._hex * 1.3, 0.35, 3.0)
	s._ground_fx.decal(foot, 2.2, "scorch")
	s._vfx.embers(core, 36, s._hex * 1.1)
	s._vfx.smoke(core - Vector2(0, s._hex * 0.3), 1.8)
	s._vfx.smolder(foot, 1.3)
	s._screen_shake(TacticalScene.SHAKE_MAX)
	if s._cam != null:
		s._cam.punch(core, 0.06, 0.5)
	if s._nums != null:
		s._nums.stamp(core + Vector2(0, -s._hex * 0.5), "Deadly Demise", WRECK_FIRE.lightened(0.2), 24)
	# Those beside it reel from the blast before their wounds are counted.
	for tg in near:
		var n = s._tok(tg["side"], tg["slot"])
		if n != null and n.alive:
			n.flash_col = WRECK_FIRE
			n.flash = 1.0
			n.pose = "hit"
			n.face = 1.0 if n.pos.x < at.x else -1.0
			var tw := s._tw()
			tw.tween_property(n, "flash", 0.0, s._dt(0.35))
			tw.tween_callback(s._to_idle.bind(n, "hit"))
			s._shake_tok(n, 7.0, (n.pos - at).normalized())
	await s._wait(0.4)
