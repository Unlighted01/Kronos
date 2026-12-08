extends RefCounted
## Centralized M3-A RPG balance authority (extensible early-chapter tables).
## Covers building classifications/costs, gathering/recovery pacing, leveling/forging curves,
## and 4 explicit dungeon stages + optional Stage 4+ endgame scaling tiers.

const WORLD_WIDTH := 1280.0
const NODE_MAX_HITS := 3
const NODE_RESPAWN_SECONDS := 11.0

const REGEN_BASE := 3.2
const REGEN_PER_COTTAGE := 0.8
const MEDICAL_REGEN_MULT := 2.0

const LEVEL_XP_BASE := 55
const LEVEL_XP_STEP := 45
const LEVEL_HP_GAIN := 12
const LEVEL_ATK_GAIN := 2
const LEVEL_HEAL_FRACTION := 0.30

const COTTAGE_STAGE_NAMES := ["STAKES", "FOOTING", "TIMBER", "PLASTER", "COTTAGE"]
const COTTAGE_COSTS := [
	{"wood": 5, "stone": 3, "gold": 0},
	{"wood": 8, "stone": 5, "gold": 0},
	{"wood": 12, "stone": 8, "gold": 0},
	{"wood": 16, "stone": 12, "gold": 0}
]

const BUILDING_META := {
	"cottage": {"kind": "upgradeable", "max_stage": 4, "max_instances": 1},
	"smithy": {"kind": "unique", "max_stage": 1, "max_instances": 1},
	"town_hall": {"kind": "unique", "max_stage": 1, "max_instances": 1},
	"barracks": {"kind": "unique", "max_stage": 1, "max_instances": 1},
	"medical_camp": {"kind": "unique", "max_stage": 1, "max_instances": 1}
}

const BUILDING_COSTS := {
	"smithy": {"wood": 10, "stone": 7, "gold": 0},
	"town_hall": {"wood": 16, "stone": 12, "gold": 65},
	"barracks": {"wood": 16, "stone": 12, "gold": 115},
	"medical_camp": {"wood": 16, "stone": 10, "gold": 100}
}

const GEAR_CAP_BASE := 5
const GEAR_CAP_TOWN_HALL := 20
const TOWN_HALL_GOLD_MULT := 1.25
const BARRACKS_ATK_BONUS := 4
const BARRACKS_CRIT_CHANCE := 0.15
const BARRACKS_CRIT_MULT := 1.6
const MEDICAL_MAX_HP_BONUS := 30
const MAX_STAGE_ID := 99

const ENEMY_TABLE := {
	"goblin": {
		"label": "GOBLIN",
		"actor": "goblin",
		"kill_key": "goblin",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"scale": 1.0,
		"max_hp": 72,
		"atk": 6,
		"def": 0,
		"xp": 12,
		"gold": 5,
		"speed": 40.0,
		"reach": 22.0
	},
	"orc": {
		"label": "ORC",
		"actor": "orc",
		"kill_key": "orc",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"scale": 1.0,
		"max_hp": 142,
		"atk": 10,
		"def": 2,
		"xp": 20,
		"gold": 9,
		"speed": 35.0,
		"reach": 24.0
	},
	"blood_monster": {
		"label": "BLOOD",
		"actor": "blood_monster",
		"kill_key": "blood_monster",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"scale": 1.0,
		"max_hp": 240,
		"atk": 15,
		"def": 4,
		"xp": 36,
		"gold": 16,
		"speed": 38.0,
		"reach": 25.0
	},
	"demon": {
		"label": "DEMON",
		"actor": "demon",
		"kill_key": "demon",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"scale": 1.0,
		"max_hp": 390,
		"atk": 19,
		"def": 5,
		"xp": 65,
		"gold": 28,
		"speed": 32.0,
		"reach": 28.0
	},
	"demon_boss": {
		"label": "OVERLORD",
		"actor": "demon",
		"kill_key": "demon",
		"tint": Color(1.22, 0.78, 0.78, 1.0),
		"scale": 1.18,
		"max_hp": 1080,
		"atk": 22,
		"def": 7,
		"xp": 140,
		"gold": 65,
		"speed": 30.0,
		"reach": 30.0
	}
}

static func xp_for_level(level: int) -> int:
	return LEVEL_XP_BASE + maxi(0, level - 1) * LEVEL_XP_STEP

static func forge_cost(gear_level: int) -> Dictionary:
	var n := maxi(0, gear_level)
	var gold := 30 + n * 20
	if n < GEAR_CAP_BASE:
		return {"gold": gold, "wood": 0, "stone": 0}
	var over := n - GEAR_CAP_BASE + 1
	return {
		"gold": gold,
		"wood": 1 + int(over / 3),
		"stone": 1 + int(over / 4)
	}

static func stage_tag(stage_id: int) -> String:
	var s := clampi(stage_id, 1, MAX_STAGE_ID)
	return "D%d" % s if s <= 4 else "D4+%d" % (s - 4)

static func dungeon_stage(stage_id: int) -> Dictionary:
	var s := clampi(stage_id, 1, MAX_STAGE_ID)
	if s == 1:
		return {
			"stage_id": 1,
			"tag": "D1",
			"label": "GOBLINS",
			"role": "farm",
			"spawn_interval": 2.0,
			"roster": ["goblin", "goblin", "goblin", "goblin", "goblin"],
			"clear_gold": 18,
			"clear_xp": 20,
			"hp_mult": 1.0,
			"atk_mult": 1.0,
			"gold_mult": 1.0
		}
	if s == 2:
		return {
			"stage_id": 2,
			"tag": "D2",
			"label": "ORCS",
			"role": "progression",
			"spawn_interval": 2.2,
			"roster": ["goblin", "goblin", "orc", "orc", "orc", "orc", "orc", "orc", "orc"],
			"clear_gold": 38,
			"clear_xp": 40,
			"hp_mult": 1.0,
			"atk_mult": 1.0,
			"gold_mult": 1.0
		}
	if s == 3:
		return {
			"stage_id": 3,
			"tag": "D3",
			"label": "BLOOD",
			"role": "progression",
			"spawn_interval": 2.2,
			"roster": ["orc", "orc", "blood_monster", "blood_monster", "blood_monster", "blood_monster", "blood_monster", "blood_monster", "blood_monster"],
			"clear_gold": 65,
			"clear_xp": 65,
			"hp_mult": 1.0,
			"atk_mult": 1.0,
			"gold_mult": 1.0
		}
	var extra := maxi(0, s - 4)
	var tag := stage_tag(s)
	return {
		"stage_id": s,
		"tag": tag,
		"label": "BOSS" if extra == 0 else "BOSS +%d" % extra,
		"role": "boss",
		"spawn_interval": 2.4,
		"roster": ["blood_monster", "blood_monster", "demon", "demon", "demon", "demon", "demon", "demon", "demon_boss"],
		"clear_gold": int(round(110.0 * (1.0 + float(extra) * 0.20))),
		"clear_xp": 120 + extra * 30,
		"hp_mult": 1.0 + float(extra) * 0.15,
		"atk_mult": 1.0 + float(extra) * 0.10,
		"gold_mult": 1.0 + float(extra) * 0.20
	}

static func scaled_enemy_spec(kind: String, hp_mult: float, atk_mult: float, gold_mult := 1.0) -> Dictionary:
	var base: Dictionary = ENEMY_TABLE.get(kind, ENEMY_TABLE["goblin"]).duplicate(true)
	base["max_hp"] = maxi(1, int(round(float(base.max_hp) * hp_mult)))
	base["atk"] = maxi(1, int(round(float(base.atk) * atk_mult)))
	base["gold"] = maxi(1, int(round(float(base.gold) * gold_mult)))
	return base
