class_name FxRecipes
## Which baked pixelfx effect (tools/fx/sets/battle.json, decision 0018) shows which blow, shot,
## death and power on the battlefield. Plain lookups; the battlefield screen plays them. Sheets named
## pv_* come from PVFX Foundry (tools/fx/pvfx.json, decision 0027), for looks pixelfx has none of.
##
## A weapon is the unit's "sfx" in data/units.json and data/heroes.json. A power's look follows its
## discipline's colour (holy gold, Librarius blue, the warp's violet, the Waaagh!'s green), and the
## powers with a look of their own are listed by id.

## Hand-to-hand: the swing that crosses to the target.
const MELEE := {
	"blade": "slash",
	"chainsword": "flurry",
	"choppa": "cleave",
	"power_fist": "smash",
	"stomp": "smash",
	"claw": "claw",
}

## Shooting: the flash at the muzzle, what flies (a bolt in flight, or a flame that reaches), and
## what bursts where it lands. "speed" is how fast the projectile crosses, in hexes a second.
const SHOTS := {
	"bolter": {"muzzle": "muzzle", "fly": "bolt", "speed": 22.0, "hit": "hit_bullet"},
	"shoota": {"muzzle": "muzzle", "fly": "bolt", "speed": 18.0, "hit": "hit_bullet"},
	"lasgun": {"muzzle": "muzzle", "fly": "bolt", "speed": 24.0, "hit": "pv_laser_impact"},
	"heavy": {"muzzle": "muzzle", "fly": "bolt", "speed": 22.0, "hit": "pv_shrapnel", "volley": 2},
	"rokkit": {"fly": "rocket", "speed": 10.0, "hit": "pv_barrel_blast"},
	"plasma": {"muzzle": "muzzle", "fly": "plasma", "speed": 14.0, "hit": "blast_plasma", "hit_size": 0.6},
	"gauss": {"fly": "gauss", "speed": 16.0, "hit": "pv_gauss_hit"},
	"flamer": {"flame": "flamer"},
	"burna": {"flame": "flamer"},
}

## The colour family of each discipline: what a caster of it shows while working a power.
const FAMILY := {
	"acts_of_faith": "holy",
	"hymns_and_rites": "holy",
	"librarius": "psy",
	"rites_of_battle": "command",
	"power_of_the_waaagh": "waaagh",
	"waaagh": "waaagh",
	"dark_hereticus": "warp",
	"dark_pacts": "warp",
}

## A family's casting, travelling bolt, and what lands on targets of each kind of power.
const FAMILY_FX := {
	"holy": {"cast": "cast_holy", "blast": "smite_holy", "buff": "cast_holy", "curse": "mark_gold", "heal": "heal_holy"},
	"psy": {"cast": "cast_psy", "fly": "orb_psy", "blast": "zap_psy", "buff": "buff_psy", "curse": "null_zone", "heal": "buff_psy"},
	"command": {"cast": "cast_command", "blast": "lance_orbital", "buff": "cast_command", "curse": "mark_gold", "heal": "heal_holy"},
	"waaagh": {"cast": "cast_waaagh", "fly": "orb_waaagh", "blast": "zap_waaagh", "buff": "buff_waaagh", "curse": "mark_warp", "heal": "heal_green"},
	"warp": {"cast": "cast_warp", "fly": "orb_warp", "blast": "burst_warp", "buff": "buff_warp", "curse": "curse_warp", "heal": "buff_warp"},
}

## Powers that look like themselves rather than like their family. Keys: "cast" at the caster,
## "fly" from caster to target, "hit" on each target ("hit_size" scales it), "raise" on stacks
## raised from the dead.
const POWERS := {
	"divine_guidance": {"hit": "pv_angel_feathers"},
	"aegis_of_the_emperor": {"hit": "shield_holy"},
	"spirit_of_the_martyr": {"hit": "heal_holy", "raise": "raise_holy"},
	"smite": {"fly": "orb_psy", "hit": "zap_psy"},
	"null_zone": {"hit": "null_zone"},
	"fury_of_the_ancients": {"fly": "", "hit": "star_fall"},
	"vortex_of_doom": {"hit": "vortex", "then": "blast_plasma"},
	"living_lightning": {"fly": "", "hit": "strike_psy"},
	"oath_of_moment": {"hit": "mark_gold"},
	"orbital_bombardment": {"cast": "cast_command", "hit": "lance_orbital", "then": "pv_crater"},
	"frazzle": {"fly": "orb_waaagh", "hit": "zap_waaagh"},
	"eadbanger": {"fly": "", "hit": "burst_waaagh", "hit_size": 0.8},
	"zzap": {"fly": "", "hit": "strike_waaagh"},
	"power_vomit": {"fly": "", "hit": "vomit"},
	"foot_of_gork": {"fly": "", "hit": "stomp_gork", "then": "pv_ground_slam"},
	"green_tide": {"hit": "heal_green", "raise": "warp_in_waaagh"},
	"infernal_gaze": {"fly": "orb_warp", "hit": "burst_warp", "hit_size": 0.6},
	"death_hex": {"hit": "mark_warp", "then": "curse_warp"},
	"gift_of_chaos": {"fly": "", "hit": "hands_warp", "then": "pv_blood_nova"},
	"miasma_of_pestilence": {"hit": "miasma", "hold": 1.4},
	"the_long_war": {"hit": "curse_warp"},
	"dark_apotheosis": {"hit": "pv_void_implosion", "hit_size": 0.8},
	# Stage 1 of the larger spell set (decision 0046)
	"the_emperors_wrath": {"fly": "", "hit": "smite_holy"},
	"faith_is_our_shield": {"hit": "shield_holy"},
	"divine_intervention": {"hit": "pv_angel_feathers"},
	"blessed_radiance": {"fly": "", "hit": "smite_holy", "hit_size": 0.8},
	"verse_of_holy_piety": {"hit": "shield_holy"},
	"catechism_of_repugnance": {"hit": "shield_holy"},
	"chorus_of_spiritual_fortitude": {"hit": "pv_angel_feathers"},
	"suffering_and_sacrifice": {"hit": "mark_gold"},
	"final_redemption": {"hit": "heal_holy", "raise": "raise_holy"},
	"armour_of_contempt": {"hit": "shield_holy"},
	"linebreaker_bombardment": {"cast": "cast_command", "hit": "lance_orbital", "hit_size": 0.7},
	"combat_revival": {"hit": "heal_holy", "raise": "raise_holy"},
	"storm_of_the_emperors_wrath": {"fly": "", "hit": "strike_psy"},
	"jabbin_fingerz": {"fly": "", "hit": "strike_waaagh", "hit_size": 0.7},
	"da_krunch": {"fly": "", "hit": "stomp_gork", "hit_size": 0.7},
	"dark_flame": {"fly": "orb_warp", "hit": "burst_warp"},
	"cursed_earth": {"hit": "miasma", "hold": 1.2},
	"possession": {"hit": "pv_void_implosion", "hit_size": 0.6},
	"soultearer_portent": {"fly": "", "hit": "hands_warp"},
}

## The hero's free warp blast ("psy" events), by faction.
const WARP_BLAST := {
	"space_marines": "psy",
	"orks": "waaagh",
	"chaos": "warp",
	"sororitas": "holy",
}

## Machines, and what bursts when one is destroyed.
const MACHINE_DEATH := "blast_big"
## A stack cut down by gauss flayers comes apart in green light.
const GAUSS_DEATH := "die_gauss"
## A hero who falls: the soul goes up in light.
const HERO_DEATH := "die_soul"
## Jump packs in flight, and the thump of landing.
const JET := "jetpack"
const LANDING := "landing"

## The world map's effects (tools/fx/sets/map.json): what a hero's visit, level and map powers show.
const MAP := {
	"cache": "map_collect", "shrine": "map_bless", "site": "map_capture", "relic": "map_loot", "level": "map_level",
	# Heroes 4's map places (decision 0034)
	"blessing": "map_bless", "font": "map_bless", "watchtower": "map_capture", "school": "map_level",
	"crow": "map_crow",
	# map powers: a march glows in its family's colour; a teleport leaves and arrives in a warp flash
	"march_holy": "map_march_holy", "march_warp": "map_march_warp",
	"out_psy": "warp_out_psy", "in_psy": "warp_in_psy", "out_waaagh": "warp_out_waaagh", "in_waaagh": "warp_in_waaagh",
}


static func melee(sfx: String) -> String:
	return String(MELEE.get(sfx, "slash"))


static func shot(sfx: String) -> Dictionary:
	var d: Dictionary = SHOTS.get(sfx, SHOTS["bolter"])
	return d


## The colour family of a power: holy, psy, command, waaagh or warp.
static func family(power_id: String) -> String:
	var p: Dictionary = GameData.powers.get(power_id, {})
	return String(FAMILY.get(String(p.get("discipline", "")), "psy"))


## The world map's sheets for a map power: {"march": name} or {"out": name, "in": name} for a teleport.
static func map_power(power_id: String) -> Dictionary:
	var p: Dictionary = GameData.powers.get(power_id, {})
	var fam := family(power_id)
	if String(Powers.map_fx(power_id).get("type", "")) == "teleport":
		var k := "waaagh" if fam in ["waaagh", "warp"] else "psy"
		return {"out": MAP["out_" + k], "in": MAP["in_" + k]}
	return {"march": MAP["march_warp"] if fam in ["warp", "waaagh"] else MAP["march_holy"]}


## {"cast", "fly", "hit", "then", "raise", "hit_size", "hold"} for a power; empty strings for parts it has none of.
static func power(power_id: String, kind: String) -> Dictionary:
	var fam := family(power_id)
	var base: Dictionary = FAMILY_FX[fam]
	var own: Dictionary = POWERS.get(power_id, {})
	var out := {
		"family": fam,
		"cast": String(own.get("cast", base["cast"])),
		"fly": String(own.get("fly", base.get("fly", "") if kind == "blast" else "")),
		"hit": String(own.get("hit", base.get(kind, base["buff"]))),
		"then": String(own.get("then", "")),
		"raise": String(own.get("raise", "")),
		"hit_size": float(own.get("hit_size", 1.0)),
		"hold": float(own.get("hold", 1.0)),
	}
	return out


## The free warp blast of a psyker hero of `faction`.
static func warp_blast(faction: String) -> Dictionary:
	var fam := String(WARP_BLAST.get(faction, "psy"))
	var base: Dictionary = FAMILY_FX[fam]
	return {"family": fam, "cast": base["cast"], "fly": String(base.get("fly", "orb_psy")), "hit": base["blast"]}


## Every sheet name this file can ask for, so a test can check that each one was baked.
static func all_names() -> Array:
	var out := {}
	for v in MELEE.values():
		out[v] = true
	for d in SHOTS.values():
		for k in ["muzzle", "fly", "hit", "flame"]:
			if d.has(k):
				out[d[k]] = true
	for d in FAMILY_FX.values():
		for v in d.values():
			out[v] = true
	for d in POWERS.values():
		for k in ["cast", "fly", "hit", "then", "raise"]:
			if String(d.get(k, "")) != "":
				out[d[k]] = true
	for v in [MACHINE_DEATH, GAUSS_DEATH, HERO_DEATH, JET, LANDING]:
		out[v] = true
	for v in MAP.values():
		out[v] = true
	return out.keys()


## True for effects that stand on the ground (their pivot is low in the frame: place them at the
## feet); false for ones that float (orbs, bolts, bursts in the air: place them at the chest).
static func grounded(name: String) -> bool:
	var inf := FxSheet.info(name)
	if inf.is_empty():
		return false
	var size: Array = inf["size"]
	var pivot: Array = inf["pivot"]
	return float(pivot[1]) / maxf(1.0, float(size[1])) > 0.65


## pixelfx's timing of a blow (decision 0018): when the last hit lands after the effect starts,
## how long everything freezes on it, how hard the view shakes and how far the target is pushed
## (in the effect's pixels), and where the effect expects its target to stand. Defaults for effects
## without an act.
static func act_hit(name: String) -> Dictionary:
	var act: Variant = FxSheet.info(name).get("act", null)
	var out := {"t": 0.0, "freeze": 0.06, "shake": 0.0, "amp": 0.0, "push": 1.2, "target_x": 60.0, "hits": []}
	if act is Dictionary:
		var hits: Array = act.get("hits", [])
		out["hits"] = hits
		if not hits.is_empty():
			var last: Dictionary = hits[-1]
			out["t"] = float(last.get("t", 0.0))
			out["freeze"] = float(last.get("freeze", 0.06))
			out["shake"] = float(last.get("shake", 0.0))
			out["amp"] = float(last.get("amp", 0.0))
			out["push"] = float(last.get("push", 1.2))
		var targets: Array = act.get("targets", [])
		if not targets.is_empty():
			out["target_x"] = float(targets[0])
	return out
