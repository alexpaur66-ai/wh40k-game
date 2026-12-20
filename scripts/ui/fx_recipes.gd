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

## The family of a power from a list not in FAMILY, by its faction.
const FACTION_FAMILY := {"sororitas": "holy", "space_marines": "command", "orks": "waaagh", "chaos": "warp"}

## A family's casting, travelling bolt, and what lands on targets of each kind of power.
const FAMILY_FX := {
	"holy": {"cast": "cast_holy", "blast": "smite_holy", "buff": "cast_holy", "curse": "mark_gold", "heal": "heal_holy"},
	"psy": {"cast": "cast_psy", "fly": "orb_psy", "blast": "zap_psy", "buff": "buff_psy", "curse": "null_zone", "heal": "buff_psy"},
	"command": {"cast": "cast_command", "blast": "lance_orbital", "buff": "cast_command", "curse": "mark_gold", "heal": "heal_holy"},
	"waaagh": {"cast": "cast_waaagh", "fly": "orb_waaagh", "blast": "zap_waaagh", "buff": "buff_waaagh", "curse": "mark_warp", "heal": "heal_green"},
	"warp": {"cast": "cast_warp", "fly": "orb_warp", "blast": "burst_warp", "buff": "buff_warp", "curse": "curse_warp", "heal": "buff_warp"},
}

## Powers that look like themselves rather than like their kind (decision 0048 keeps only the looks
## that tell one power from the others of its kind). Keys: "cast" at the caster, "fly" from caster to
## target, "hit" on each target ("hit_size" scales it), "then" after the hit, "raise" on stacks raised
## from the dead, "hold" how long a looped hit plays. A power added later without a line here takes its
## kind's look (KIND_FX), in its family's colour.
const POWERS := {
	"divine_guidance": {"hit": "pv_angel_feathers"},
	"spirit_of_the_martyr": {"hit": "heal_holy", "raise": "raise_holy"},
	"smite": {"fly": "orb_psy", "hit": "zap_psy"},
	"null_zone": {"hit": "null_zone"},
	"fury_of_the_ancients": {"fly": "", "hit": "star_fall"},
	"vortex_of_doom": {"hit": "vortex", "then": "blast_plasma"},
	"living_lightning": {"fly": "", "hit": "strike_psy"},
	"oath_of_moment": {"hit": "mark_gold"},
	"orbital_bombardment": {"cast": "cast_command", "hit": "lance_orbital", "then": "pv_crater"},
	"frazzle": {"way": "arc", "hit": "zap_waaagh"},
	"eadbanger": {"fly": "", "hit": "burst_waaagh", "hit_size": 0.8},
	"zzap": {"fly": "", "hit": "strike_waaagh"},
	"power_vomit": {"fly": "", "hit": "vomit", "then": "land_burn"},
	"foot_of_gork": {"fly": "", "hit": "stomp_gork", "then": "pv_ground_slam"},
	"green_tide": {"hit": "heal_green", "raise": "warp_in_waaagh"},
	"infernal_gaze": {"way": "gaze", "hit": "burst_warp", "hit_size": 0.6},
	"death_hex": {"hit": "mark_warp", "then": "curse_warp"},
	"gift_of_chaos": {"fly": "", "hit": "hands_warp", "then": "pv_blood_nova"},
	"miasma_of_pestilence": {"hit": "miasma", "hold": 1.4},
	"dark_apotheosis": {"hit": "pv_void_implosion", "hit_size": 0.8},
	# Stage 1 of the larger spell set (decision 0046)
	"the_emperors_wrath": {"fly": "", "hit": "smite_holy"},
	"linebreaker_bombardment": {"cast": "cast_command", "hit": "lance_orbital", "hit_size": 0.7, "then": "pv_shrapnel"},
	"storm_of_the_emperors_wrath": {"fly": "", "hit": "strike_psy", "then": "land_stun"},
	"da_krunch": {"fly": "", "hit": "stomp_gork", "hit_size": 0.7},
	"possession": {"hit": "pv_void_implosion", "hit_size": 0.6},
	"soultearer_portent": {"fly": "", "hit": "hands_warp"},
	# One enemy, each its own way across the field (decision 0058)
	"machine_curse": {"way": "brand"},
	"psychic_scourge": {"way": "tether"},
	"shiny_zzap": {"way": "tether"},
	"life_leech": {"way": "tether"},  # draws the life out of its victim to the psyker (decision 0057)
}

## The colour of each family (decision 0048): the tint of every sheet baked in grey (land_*, some
## mark_*) and of the marks drawn in code, so one sheet serves all five.
const FAMILY_COLOR := {
	"holy": Color(1.0, 0.8, 0.4),
	"psy": Color(0.45, 0.7, 1.0),
	"command": Color(1.0, 0.58, 0.3),
	"waaagh": Color(0.55, 0.95, 0.35),
	"warp": Color(0.86, 0.42, 1.0),
}
const FIRE_COLOR := Color(1.0, 0.55, 0.18)

## How a power travels, by its "target" (decision 0048): a bolt flies to one enemy, a touch of light
## runs to one friend, an area falls on a sigil, a line is a beam, a chain leaps, a nova rings out
## from the hero, a storm sweeps the enemy's ranks, a wave the own ranks; "self" engulfs the hero.
const REACH := {
	"enemy": "bolt", "ally": "touch", "self": "self", "area": "area", "line": "line",
	"chain": "chain", "near": "nova", "enemies": "storm", "allies": "wave",
}

## What lands, by kind: the sheet ("" = the family's own sheet for the power's type), "tint" when the
## sheet is baked grey and takes the family's colour, "warp" the sheet for the warp's own fire,
## "hold" for looped sheets; "sfx" its sound (tools/audio/sfx.py; "" = warp_blast or explosion).
const KIND_FX := {
	"blast": {"sheet": "", "sfx": ""},
	"burn": {"sheet": "land_burn", "warp": "land_burn_warp", "sfx": "pw_burn"},
	"stun": {"sheet": "land_stun", "tint": true, "sfx": "pw_stun"},
	"drain": {"sheet": "", "sfx": "pw_drain"},
	"curse": {"sheet": "", "sfx": "pw_curse"},
	"bless": {"sheet": "", "sfx": "pw_bless"},
	"ward": {"sheet": "land_ward", "tint": true, "hold": 0.9, "sfx": "pw_ward"},
	"shield": {"sheet": "mark_shield", "tint": true, "hold": 0.9, "size": 1.25, "sfx": "pw_shield"},
	"guard": {"sheet": "land_guard", "tint": true, "sfx": "pw_guard"},
	"again": {"sheet": "land_again", "tint": true, "sfx": "pw_again"},
	"deny": {"sheet": "land_deny", "tint": true, "sfx": "pw_deny"},
	"regen": {"sheet": "land_regen", "tint": true, "sfx": "pw_regen"},
	"cleanse": {"sheet": "land_cleanse", "tint": true, "sfx": "pw_cleanse"},
	"revive": {"sheet": "land_revive", "tint": true, "holy": "raise_holy", "waaagh": "warp_in_waaagh", "sfx": "revive"},
	"heal": {"sheet": "", "sfx": "heal"},
}

## The sheets of a reach itself: what flares about a hero who works a power on itself, and the spark
## where a chain leaps.
const REACH_SHEET := {"self": "land_self", "chain": "land_chain"}

## The looped sheets of the marks that last (PowerMarks draws them; the rest of the marks are drawn
## in code).
const MARK_SHEETS := {
	"burn": "mark_burn", "burn_warp": "mark_burn_warp", "stun": "mark_stun", "shield": "mark_shield",
	"curse": "mark_curse", "bleed": "mark_bleed", "reprieve": "mark_halo",
}

## The sound of a reach, played as the power travels (none for a bolt, a touch or a power on the hero).
const REACH_SFX := {"area": "pw_area", "line": "pw_beam", "chain": "pw_chain", "nova": "pw_nova", "storm": "pw_storm", "wave": "pw_wave"}

## The marks a power leaves on a unit while it lasts (PowerMarks draws them): "burn" and "stun" only
## when the dice gave them (the target's "status"), the rest whenever the power took hold.
const MARKS := ["burn", "stun", "shield", "ward", "guard", "regen", "deny", "silence", "curse", "bless", "bleed", "reprieve",
	"control", "flame", "flight", "steadfast"]
## Effect keys of a blessing that make a unit hit harder, faster or more often: a "bless" mark.
const BLESS_KEYS := ["damage_pct", "attack", "defense", "speed", "charge_pct", "counters", "first_strike", "doctrine_pct",
	"mob_pct", "armour_pierce", "hero_bane_pct", "burn_shots", "long_range", "again"]
const WARD_KEYS := ["ward_pct", "shot_ward_pct", "melee_ward_pct"]
const DENY_KEYS := ["deny_pct", "resist_pct", "immune_stun"]
## What follows a blessing's landing, by what it blesses (the first key found wins): blessed shells
## catch fire, a riposte flashes, a charge stamps the ground, a blade finds the gap, a pact draws blood,
## a cleansing lifts away.
const BLESS_THEN := [
	["burn_shots", "land_burn", false], ["counters", "land_guard", true], ["first_strike", "land_guard", true],
	["charge_pct", "landing", false], ["armour_pierce", "hit_crit", false], ["self_damage_pct", "hit_blood", false],
	["cleanse", "land_cleanse", true],
]


## The hero's free warp blast ("psy" events), by faction.
const WARP_BLAST := {
	"space_marines": "psy",
	"orks": "waaagh",
	"chaos": "warp",
	"sororitas": "holy",
}

## How harm crosses the field to one enemy (decision 0058). Until then everything aimed at one enemy
## flew as its family's orb, and so did the free warp blast of every psyker, every round: all a
## player saw was a ball of light. Now each goes its own way (the battlefield's `_deliver` plays them):
##   orb     a ball of the family's fire flies straight (only a power that names it keeps it)
##   arc     forked lightning leaps from the hand
##   lob     a ball is thrown high and comes down on the target's heads
##   crawl   a rift tears along the ground to the target's feet
##   sky     it falls on the target from above
##   gaze    twin beams from the eyes
##   tether  a thread of power held between the two while it drains or strips
##   brand   nothing flies: the mark burns onto the ground under the target and closes on it
const WAYS := ["orb", "arc", "lob", "crawl", "sky", "gaze", "tether", "brand"]
const WAY_SFX := {"arc": "pw_chain", "gaze": "pw_beam", "tether": "pw_beam", "brand": "pw_brand", "crawl": "pw_crawl"}

## The free warp blast of each family: its way across, what flies (a lob's ball), what lands, and its
## own sound. A Librarian's is lightning, a Weirdboy's a ball of Waaagh! lobbed overhand, a
## Sorcerer's a rift along the ground, and a blast given by a holy relic falls from the sky.
const WARP_BLAST_FX := {
	"psy": {"way": "arc", "hit": "zap_psy", "sfx": "wb_psy"},
	"waaagh": {"way": "lob", "fly": "orb_waaagh", "hit": "burst_waaagh", "sfx": "wb_waaagh"},
	"warp": {"way": "crawl", "hit": "hands_warp", "sfx": "wb_warp"},
	"holy": {"way": "sky", "hit": "smite_holy", "sfx": "wb_holy"},
	"command": {"way": "sky", "hit": "lance_orbital", "sfx": "wb_holy"},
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
	# a prayer before battle stands about the hero; a blessing on a stronghold rises from it (decision 0048)
	"prepare_holy": "map_prepare_holy", "prepare_warp": "map_prepare_warp", "bless_town": "map_bless_town",
}


static func melee(sfx: String) -> String:
	return String(MELEE.get(sfx, "slash"))


static func shot(sfx: String) -> Dictionary:
	var d: Dictionary = SHOTS.get(sfx, SHOTS["bolter"])
	return d


## The colour family of a power: holy, psy, command, waaagh or warp.
static func family(power_id: String) -> String:
	var p: Dictionary = GameData.powers.get(power_id, {})
	var disc := String(p.get("discipline", ""))
	if FAMILY.has(disc):
		return FAMILY[disc]
	# A list this file does not know yet (a sub-faction's own powers): its faction's family.
	var fac := String(p.get("faction", ""))
	var sf := String(p.get("subfaction", ""))
	for f in GameData.subfactions:
		if fac == "" and sf != "" and GameData.subfactions[f] is Dictionary and (GameData.subfactions[f] as Dictionary).has(sf):
			fac = String(f)
	var d: Dictionary = GameData.disciplines.get(disc, {})
	var classes: Array = d.get("classes", [])
	if fac == "" and not classes.is_empty():
		fac = String(GameData.hero_classes.get(String(classes[0]), {}).get("faction", ""))
	if d.get("psychic", false) and fac in ["sororitas", "space_marines"]:
		return "psy"
	return String(FACTION_FAMILY.get(fac, "psy"))


## The world map's sheets for a map power: {"march": name} or {"out": name, "in": name} for a teleport,
## and "sfx", its sound (decision 0048: a march, a teleport, a prayer before battle and a blessing on a
## stronghold each sound like themselves).
static func map_power(power_id: String) -> Dictionary:
	var fam := family(power_id)
	var type := String(Powers.map_fx(power_id).get("type", ""))
	if type == "teleport":
		var k := "waaagh" if fam in ["waaagh", "warp"] else "psy"
		return {"out": MAP["out_" + k], "in": MAP["in_" + k], "sfx": "pw_map_teleport"}
	if type == "prepare":
		return {"march": MAP["prepare_warp"] if fam in ["warp", "waaagh"] else MAP["prepare_holy"], "sfx": "pw_map_prepare"}
	if type == "bless":
		return {"march": MAP["bless_town"], "sfx": "pw_map_bless"}
	return {"march": MAP["march_warp"] if fam in ["warp", "waaagh"] else MAP["march_holy"], "sfx": "pw_map_march"}


## The kind of a power (decision 0048): how it travels ("reach", see REACH), what lands on its
## targets ("land", see KIND_FX) and the marks it leaves while it lasts ("marks", see MARKS).
static func kind_of(power_id: String) -> Dictionary:
	var p: Dictionary = GameData.powers.get(power_id, {})
	var fx: Dictionary = p.get("map_effect", {}) if String(p.get("use", "")) == "map" else p.get("effect", {})
	var type := String(fx.get("type", "buff"))
	var reach := String(REACH.get(String(fx.get("target", "allies")), "wave"))
	if reach == "bolt" and type in ["buff", "heal"]:
		reach = "touch"
	return {"reach": reach, "land": land_of(fx), "marks": marks_of(fx)}


## What lands, from a power's effect: the strongest thing it does, so that each kind looks like itself.
static func land_of(fx: Dictionary) -> String:
	match String(fx.get("type", "buff")):
		"heal":
			return "revive" if fx.has("revive_pct") or fx.get("raise", false) else "heal"
		"blast":
			if fx.has("stun_pct"):
				return "stun"
			if fx.has("burn"):
				return "burn"
			if fx.has("drain_pct") or fx.has("drain_pp_pct"):
				return "drain"
			return "blast"
		"curse":
			return "burn" if fx.has("burn") else "curse"
	if fx.has("guard"):
		return "guard"
	if fx.has("again"):
		return "again"
	if fx.has("shield_pct"):
		return "shield"
	for k in WARD_KEYS + ["reprieve"]:
		if fx.has(k):
			return "ward"
	for k in DENY_KEYS:
		if fx.has(k) and not (k == "resist_pct" and int(fx[k]) < 0):
			return "deny"
	if fx.has("regen_pct"):
		return "regen"
	if fx.get("cleanse", false):
		return "cleanse"
	return "bless"


## The lasting marks of a power's effect (see MARKS).
static func marks_of(fx: Dictionary) -> Array:
	var type := String(fx.get("type", "buff"))
	var out: Array = []
	if fx.has("burn"):
		out.append("burn")
	if fx.has("stun_pct"):
		out.append("stun")
	if type == "curse":
		out.append("curse")
		# Psychic schools (decision 0057): a stack turned against its own side wears strings.
		if fx.has("control"):
			out.append("control")
	if type in ["blast", "curse", "heal"]:
		return out
	if fx.has("shield_pct"):
		out.append("shield")
	for k in WARD_KEYS:
		if fx.has(k) and int(fx[k]) > 0:
			out.append("ward")
			break
	if fx.has("guard"):
		out.append("guard")
	if fx.has("regen_pct"):
		out.append("regen")
	for k in DENY_KEYS:
		if fx.has(k) and not (k == "resist_pct" and int(fx[k]) < 0):
			out.append("deny")
			break
	if fx.get("silenced", false):
		out.append("silence")
	for k in BLESS_KEYS:
		if k != "again" and fx.has(k) and float(fx[k]) > 0.0:
			out.append("bless")
			break
	if fx.has("bleed_pct"):
		out.append("bleed")
	if fx.has("reprieve"):
		out.append("reprieve")
	# Psychic schools (decision 0057): a mantle of flame that burns attackers, a unit borne up on
	# the air, a mind locked against fear.
	if fx.has("burn_back"):
		out.append("flame")
	if fx.get("flight", false):
		out.append("flight")
	if fx.get("steadfast", false):
		out.append("steadfast")
	return out


## {"cast", "way", "fly", "hit", "then", "raise", "hit_size", "hold"} for a power; empty strings for parts it
## has none of ("then_tint" is what "then" is drawn in). Also its kind ("reach", "land", "marks"), "color" (its family's), "tint" (what the hit
## sheet is drawn in: white for sheets baked in their own colours), "sfx" (what lands), "cast_sfx" and
## "reach_sfx" (decision 0048). `kind` is the effect's type, as the battle event says it.
static func power(power_id: String, kind: String) -> Dictionary:
	var fam := family(power_id)
	var base: Dictionary = FAMILY_FX[fam]
	var own: Dictionary = POWERS.get(power_id, {})
	var k := kind_of(power_id) if GameData.powers.has(power_id) else {"reach": "bolt" if kind == "blast" else "touch", "land": kind if KIND_FX.has(kind) else "bless", "marks": []}
	var land := String(k["land"])
	var kfx: Dictionary = KIND_FX.get(land, {})
	var col: Color = FAMILY_COLOR[fam]
	var hit := String(base.get(kind, base["buff"]))
	var tint := Color.WHITE
	var sheet := String(kfx.get("sheet", ""))
	if land == "burn":
		hit = String(kfx["warp"]) if fam == "warp" else sheet
	elif kfx.has(fam):
		hit = String(kfx[fam])
	elif sheet != "":
		hit = sheet
		if kfx.get("tint", false):
			tint = col
	var raise := String(own.get("raise", ""))
	if raise == "" and land == "revive":
		raise = hit
	if own.has("hit"):
		hit = String(own["hit"])
		tint = Color.WHITE
	var then := String(own.get("then", ""))
	var then_tint := Color.WHITE
	if then == "" and land in ["bless", "deny", "ward"]:
		var fx: Dictionary = GameData.powers.get(power_id, {}).get("effect", {})
		for row in BLESS_THEN:
			if fx.has(row[0]) and (land == "bless" or row[0] == "cleanse"):
				then = String(row[1])
				then_tint = col if row[2] else Color.WHITE
				break
	elif then.begins_with("land_") and tint != Color.WHITE:
		then_tint = tint
	# One enemy: the way it crosses the field (see WAYS). A curse flies nothing; a power with no ball
	# of its own falls from above; only a power that names an orb keeps one.
	var way := ""
	var fly := String(own.get("fly", base.get("fly", "") if String(k["reach"]) == "bolt" else ""))
	if String(k["reach"]) == "bolt":
		way = String(own.get("way", "brand" if kind == "curse" else ("orb" if own.has("fly") and fly != "" else "sky")))
		if way != "orb":
			fly = ""
	var sfx := String(kfx.get("sfx", ""))
	if sfx == "":
		var disc: Dictionary = GameData.disciplines.get(String(GameData.powers.get(power_id, {}).get("discipline", "")), {})
		sfx = "warp_blast" if disc.get("psychic", false) else "explosion"
	var out := {
		"family": fam,
		"reach": String(k["reach"]),
		"land": land,
		"marks": k["marks"],
		"color": col,
		"tint": tint,
		"cast": String(own.get("cast", base["cast"])),
		"way": way,
		"fly": fly,
		"hit": hit,
		"then": then,
		"then_tint": then_tint,
		"raise": raise,
		"hit_size": float(own.get("hit_size", kfx.get("size", 1.0))),
		"hold": float(own.get("hold", kfx.get("hold", 1.0))),
		"sfx": sfx,
		"cast_sfx": "pw_cast_" + fam,
		"reach_sfx": String(REACH_SFX.get(String(k["reach"]), WAY_SFX.get(way, ""))),
	}
	return out


## Every power's look in one line, for a table or a test: what flies, what lands, the marks and the sounds.
static func signature(power_id: String) -> String:
	var p: Dictionary = GameData.powers[power_id]
	var l := power(power_id, String(p["effect"]["type"]))
	return "%s|%s|%s|%s|%s|%s|%s" % [l["reach"] + (":" + String(l["way"]) if l["way"] != "" else ""), l["fly"], l["hit"], l["then"], ",".join(l["marks"]), l["sfx"], l["family"]]


## The free warp blast of a psyker hero of `faction`.
static func warp_blast(faction: String) -> Dictionary:
	var fam := String(WARP_BLAST.get(faction, "psy"))
	var base: Dictionary = FAMILY_FX[fam]
	var own: Dictionary = WARP_BLAST_FX[fam]
	return {"family": fam, "color": FAMILY_COLOR[fam], "cast": base["cast"], "way": String(own["way"]),
		"fly": String(own.get("fly", "")), "hit": String(own["hit"]), "sfx": String(own["sfx"])}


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
	for d in KIND_FX.values():
		for key in ["sheet", "warp", "holy", "waaagh"]:
			if String(d.get(key, "")) != "":
				out[d[key]] = true
	for d in WARP_BLAST_FX.values():
		for key in ["fly", "hit"]:
			if String(d.get(key, "")) != "":
				out[d[key]] = true
	for v in REACH_SHEET.values():
		out[v] = true
	for v in MARK_SHEETS.values():
		out[v] = true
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
