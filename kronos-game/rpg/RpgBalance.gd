extends RefCounted
## Centralized M2 RPG balance data (costs, building buffs, forge curve, escalating dungeon waves).
## Separated from scene and HUD scripts so economy/progression stays testable and deterministic.

const WORLD_WIDTH := 1280.0
const COTTAGE_STAGE_NAMES := ["STAKES", "FOOTING", "TIMBER", "PLASTER", "COTTAGE"]
const COTTAGE_COSTS := [
	{"wood": 3, "stone": 2, "gold": 0},
	{"wood": 5, "stone": 3, "gold": 0},
	{"wood": 6, "stone": 5, "gold": 0},
	{"wood": 8, "stone": 6, "gold": 0}
]

const BUILDING_COSTS := {
	"smithy": {"wood": 4, "stone": 3, "gold": 0},
	"town_hall": {"wood": 10, "stone": 8, "gold": 25},
	"barracks": {"wood": 8, "stone": 10, "gold": 40},
	"medical_camp": {"wood": 10, "stone": 6, "gold": 35}
}

const GEAR_CAP_BASE := 5
const GEAR_CAP_TOWN_HALL := 20
const TOWN_HALL_GOLD_MULT := 1.25
const BARRACKS_ATK_BONUS := 4
const BARRACKS_CRIT_CHANCE := 0.15
const BARRACKS_CRIT_MULT := 1.6
const MEDICAL_MAX_HP_BONUS := 30
const MEDICAL_REGEN_MULT := 2.5

const ENEMY_TABLE := {
	"goblin": {
		"label": "GOBLIN",
		"actor": "orc",
		"tint": Color(1.06, 1.15, 0.88, 1.0),
		"scale": 0.90,
		"max_hp": 26,
		"atk": 5,
		"def": 0,
		"xp": 12,
		"gold": 6,
		"speed": 38.0,
		"reach": 22.0
	},
	"orc": {
		"label": "ORC",
		"actor": "orc",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"scale": 1.0,
		"max_hp": 40,
		"atk": 8,
		"def": 1,
		"xp": 18,
		"gold": 9,
		"speed": 34.0,
		"reach": 24.0
	},
	"blood_monster": {
		"label": "BLOOD",
		"actor": "blood_monster",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"scale": 1.0,
		"max_hp": 64,
		"atk": 11,
		"def": 2,
		"xp": 34,
		"gold": 15,
		"speed": 38.0,
		"reach": 25.0
	},
	"demon": {
		"label": "DEMON",
		"actor": "demon",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"scale": 1.0,
		"max_hp": 96,
		"atk": 16,
		"def": 4,
		"xp": 60,
		"gold": 28,
		"speed": 32.0,
		"reach": 28.0
	}
}

static func forge_cost(gear_level: int) -> Dictionary:
	var n := maxi(0, gear_level)
	var gold := 20 + n * 15
	if n < GEAR_CAP_BASE:
		return {"gold": gold, "wood": 0, "stone": 0}
	var over := n - GEAR_CAP_BASE + 1
	return {
		"gold": gold,
		"wood": 1 + int(over / 3),
		"stone": 1 + int(over / 4)
	}

static func dungeon_wave(clears: int) -> Dictionary:
	var c := maxi(0, clears)
	if c <= 2:
		return {
			"tier": 1,
			"dungeon_level": c + 1,
			"label": "GOBLINS",
			"roster": ["goblin", "goblin", "goblin"],
			"clear_gold": 20,
			"clear_xp": 18,
			"hp_mult": 1.0,
			"atk_mult": 1.0
		}
	if c <= 5:
		var roster: Array[String] = ["goblin", "orc", "orc"]
		if c >= 4:
			roster.append("orc")
		return {
			"tier": 2,
			"dungeon_level": c + 1,
			"label": "ORCS",
			"roster": roster,
			"clear_gold": 35,
			"clear_xp": 30,
			"hp_mult": 1.0,
			"atk_mult": 1.0
		}
	if c <= 8:
		return {
			"tier": 3,
			"dungeon_level": c + 1,
			"label": "BLOOD",
			"roster": ["orc", "blood_monster", "blood_monster", "blood_monster"],
			"clear_gold": 55,
			"clear_xp": 48,
			"hp_mult": 1.0,
			"atk_mult": 1.0
		}
	var extra := c - 9
	var demon_roster: Array[String] = ["blood_monster", "blood_monster", "demon", "demon"]
	if extra >= 2:
		demon_roster.append("demon")
	return {
		"tier": 4 + extra,
		"dungeon_level": c + 1,
		"label": "DEMONS",
		"roster": demon_roster,
		"clear_gold": 80 + extra * 15,
		"clear_xp": 70 + extra * 12,
		"hp_mult": 1.0 + float(extra) * 0.10,
		"atk_mult": 1.0 + float(extra) * 0.08
	}

static func scaled_enemy_spec(kind: String, hp_mult: float, atk_mult: float) -> Dictionary:
	var base: Dictionary = ENEMY_TABLE.get(kind, ENEMY_TABLE["goblin"]).duplicate(true)
	base["max_hp"] = maxi(1, int(round(float(base.max_hp) * hp_mult)))
	base["atk"] = maxi(1, int(round(float(base.atk) * atk_mult)))
	return base
