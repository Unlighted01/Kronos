extends RefCounted
## Static, save-independent loadouts. Only the world dispatches active effects.
## Passive queries are pure. Callers own payment, timers and settlement.

const ACTIVES := {
	"sky_piercer": {"name":"SKY PIERCER", "cost":85, "handler":&"_cast_piercer", "power":1.65, "tip_power":2.15, "engage":54.0, "radius":78.0, "targets":3},
	"aegis_radiance": {"name": "AEGIS RADIANCE", "cost": 80, "handler": &"_cast_aegis", "power": 1.35, "radius": 55.0, "shield": 0.20, "heal": 0.14},
	"piercing_rain": {"name": "PIERCING RAIN", "cost": 90, "handler": &"_cast_rain", "power": 1.55, "crit": 0.10, "penetration": 0.25},
	"astral_tempest": {"name": "ASTRAL TEMPEST", "cost": 120, "handler": &"_cast_tempest", "power": 1.85, "radius": 72.0, "burn_scale": 0.12},
	"crimson_execution": {"name": "CRIMSON EXEC", "cost": 70, "handler": &"_cast_execution", "power": 2.10, "radius": 240.0, "overlap_power": 1.35, "crit": 0.20, "bleed_scale": 0.22}
}

# Loadouts opt into reusable passive IDs by event. A missing event has no effect.
const LOADOUTS := {
	"dragoon": {"active":"sky_piercer","followup":"pin","basic":"steady","regen":"standard","shield":"lancer"},
	"paladin": {"active": "aegis_radiance", "followup": "purify", "basic": "steady", "defend": "resolve", "regen": "standard"},
	"ranger": {"active": "piercing_rain", "followup": "expose", "basic": "precision", "shield": "backline", "regen": "standard"},
	"mage": {"active": "astral_tempest", "followup": "fracture", "basic": "focus", "shield": "spellguard", "regen": "channel"},
	"assassin": {"active": "crimson_execution", "followup": "enfeeble", "basic": "ambush", "shield": "diver", "regen": "standard", "kill": "harvest"}
}
# One reciprocal pair per formation. The caster determines the partner benefit.
const SUPPORT := {
	"dragoon": {"label":"5% HP SHIELD 3S","effect":"shield","rate":0.05,"time":3.0},
	"paladin": {"label": "7% HP SHIELD 4S", "effect": "shield", "rate": 0.07, "time": 4.0},
	"ranger": {"label": "CLEAR SLOW/MARK/SHRED", "effect": "cleanse"},
	"mage": {"label": "25% FIRE WARD 4S", "effect": "fire_ward", "rate": 0.25, "time": 4.0},
	"assassin": {"label": "6% BRACE 3S", "effect": "brace", "rate": 0.06, "time": 3.0},
}
const FOLLOWUP_CASTS := 3
const PASSIVES := {
	"followup": {
		"pin": {"name":"PIN","status":"slow","duration":3.0,"amount":0.18,"range":78.0,
			"role":"SKY LANCER","detail":["Nearest foe slowed 18% 3s","Brace -8% direct hits 3s"],"buff":"brace","buff_time":3.0,"buff_rate":0.08},
		"purify": {"name": "PURIFY", "cleanse": ["burn", "weaken"], "buff": "fire_ward", "buff_time": 5.0, "buff_rate": 0.40,
			"role": "PROTECTOR", "detail": ["Low HP% ally: burn or weaken", "Fire ward -40% fire for 5s"]},
		"expose": {"name": "EXPOSE", "status": "armor_shred", "duration": 4.0, "amount": 8.0, "marked": 14.0, "range": 150.0,
			"role": "SCOUT", "detail": ["Nearest foe loses 8 ARM.", "Marked foes lose 14. 4s"]},
		"fracture": {"name": "FRACTURE", "status": "mres_shred", "duration": 4.0, "amount": 16.0, "requires": "burn", "range": 220.0, "reaction": "shock", "shock_time": 3.0, "shock_rate": 0.20,
			"role": "SPELLBREAKER", "detail": ["Burning foe -16 MRES for 4s", "Shock +20% burn for 3s"]},
		"enfeeble": {"name": "ENFEEBLE", "status": "weaken", "duration": 3.0, "amount": 0.10, "requires": "bleed", "range": 80.0, "buff": "brace", "buff_time": 3.0, "buff_rate": 0.08,
			"role": "SABOTEUR", "detail": ["Own bleed -10% foe DMG 3s", "Brace -8% direct hits 3s"]}
	},
	"basic": {
		"steady": {"mp": 8, "crit": 0}, "precision": {"mp": 10, "crit": 8},
		"focus": {"mp": 12, "crit": 0}, "ambush": {"mp": 7, "crit": 12}
	},
	"defend": {"resolve": {"mp": 10}},
	"regen": {"standard": {"rate": 1.0}, "channel": {"rate": 4.5}},
	"shield": {
		"lancer": {"cast":0.12,"front":0.28,"opens":false,"front_mp":4},
		"spellguard": {"cast": 0.32, "front": 0.45, "opens": false, "front_mp": 8},
		"backline": {"cast": 0.32, "front": 0.45, "opens": false, "front_mp": 6},
		"diver": {"cast": 0.35, "front": 0.35, "opens": true, "front_mp": 0}
	},
	"kill": {"harvest": {"pool": 7, "cooldown": 2.0}}
}
const FINISHER_MP := 6
const GUARD_HEAL := 0.14

static func active_id(cls: String) -> String:
	return LOADOUTS.get(cls, {}).get("active", "")

static func active(cls: String) -> Dictionary:
	return ACTIVES.get(active_id(cls), {})

static func passive(cls: String, event: String) -> Dictionary:
	var id: String = LOADOUTS.get(cls, {}).get(event, "")
	return PASSIVES.get(event, {}).get(id, {})

static func hit_mana(cls: String, crit: bool, finisher: bool) -> int:
	var rule := passive(cls, "basic")
	if rule.is_empty():
		return 0
	return int(rule.mp) + (int(rule.crit) if crit else 0) + (FINISHER_MP if finisher else 0)

static func defend_mana(cls: String, guard: bool) -> int:
	var base := int(passive(cls, "defend").get("mp", 0))
	return base + (int(passive(cls, "shield").get("front_mp", 0)) if guard else 0)

static func shield_fraction(cls: String, guard: bool, opening := false) -> float:
	var rule := passive(cls, "shield")
	if rule.is_empty():
		return 0.0
	if opening:
		return 0.50 if guard or rule.opens else 0.0
	return float(rule.front if guard else rule.cast)
