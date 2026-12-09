extends RefCounted
## Data-driven Town & Expedition World configuration (M3-E Phase E1).
## Defines the 4 initial campaign regions, visual backdrop tint palettes (0 new atlases!),
## Expedition objectives, and shared spatial landmarks for Town HQ & Expedition maps.
const Balance = preload("res://rpg/RpgBalance.gd")

const TOWN_WIDTH := 1280.0
const EXPEDITION_WIDTH := 1280.0
const TOWN_PORTAL_X := 1228.0
const TOWN_PORTAL_STAND_X := 1178.0
const EXPEDITION_RETURN_X := 50.0
const EXPEDITION_SPAWN_X := 104.0
const EXPEDITION_STAGING_X := 585.0
const EXPEDITION_BEACON_X := 620.0
const MONSTER_PORTAL_X := 1228.0
const MONSTER_SPAWN_X := 1220.0
const EXPEDITION_CARGO_CAP := 20

const REGION_ORDER := ["goblin_forest", "orc_highlands", "blood_caverns", "demon_wastes"]

const OBJECTIVE_ORDER := ["balanced", "gather_wood", "gather_stone", "hunt", "xp"]
const OBJECTIVES := {
	"balanced": {"label": "BALANCED", "short": "BAL", "desc": "GATHER + STAGE FOR FIGHT"},
	"gather_wood": {"label": "LUMBER", "short": "WOOD", "desc": "PRIORITIZE OAK TREES"},
	"gather_stone": {"label": "STONE", "short": "STN", "desc": "PRIORITIZE STONE DEPOSITS"},
	"hunt": {"label": "HUNT", "short": "HUNT", "desc": "STAGE AT BEACON FOR COMBAT"},
	"xp": {"label": "GAIN XP", "short": "XP", "desc": "STAGE FOR COMBAT XP RUNS"}
}

const REGIONS := {
	"goblin_forest": {
		"id": "goblin_forest",
		"index": 1,
		"label": "GOBLIN FOREST",
		"short": "R1 FOREST",
		"boss_name": "GOBLIN KING",
		"legacy_stage_id": 1,
		"stage_count": 1,
		"resources": ["wood", "stone"],
		"sky_tint": Color(1.0, 1.0, 1.0, 1.0),
		"mountain_tint": Color(1.0, 1.0, 1.0, 1.0),
		"foliage_tint": Color(1.0, 1.0, 1.0, 1.0),
		"ground_tint": Color(1.0, 1.0, 1.0, 1.0),
		"accent": Color("9ee69a")
	},
	"orc_highlands": {
		"id": "orc_highlands",
		"index": 2,
		"label": "ORC HIGHLANDS",
		"short": "R2 HIGHLAND",
		"boss_name": "ORC WARLORD",
		"legacy_stage_id": 2,
		"stage_count": 1,
		"resources": ["wood", "stone"],
		"sky_tint": Color(1.08, 0.88, 0.72, 1.0),
		"mountain_tint": Color(0.95, 0.80, 0.68, 1.0),
		"foliage_tint": Color(0.88, 0.78, 0.56, 1.0),
		"ground_tint": Color(1.02, 0.90, 0.76, 1.0),
		"accent": Color("f0b468")
	},
	"blood_caverns": {
		"id": "blood_caverns",
		"index": 3,
		"label": "BLOOD CAVERNS",
		"short": "R3 CAVERNS",
		"boss_name": "BLOOD OVERLORD",
		"legacy_stage_id": 3,
		"stage_count": 1,
		"resources": ["wood", "stone"],
		"sky_tint": Color(0.58, 0.34, 0.42, 1.0),
		"mountain_tint": Color(0.68, 0.38, 0.46, 1.0),
		"foliage_tint": Color(0.62, 0.34, 0.42, 1.0),
		"ground_tint": Color(0.84, 0.62, 0.68, 1.0),
		"accent": Color("ff7a8a")
	},
	"demon_wastes": {
		"id": "demon_wastes",
		"index": 4,
		"label": "DEMON WASTES",
		"short": "R4 WASTES",
		"boss_name": "DEMON OVERLORD",
		"legacy_stage_id": 4,
		"stage_count": 1,
		"resources": ["wood", "stone"],
		"sky_tint": Color(0.46, 0.24, 0.28, 1.0),
		"mountain_tint": Color(0.56, 0.30, 0.32, 1.0),
		"foliage_tint": Color(0.52, 0.28, 0.26, 1.0),
		"ground_tint": Color(0.72, 0.54, 0.52, 1.0),
		"accent": Color("ff9f5a")
	}
}

const EXPEDITION_NODE_SPECS := {
	"oak_1": {"kind": "oak", "res_type": "wood", "x": 240.0, "max_yield": 4, "replenish_clears": 1},
	"stone_deposit_1": {"kind": "stone_deposit", "res_type": "stone", "x": 350.0, "max_yield": 3, "replenish_clears": 2},
	"oak_2": {"kind": "oak", "res_type": "wood", "x": 450.0, "max_yield": 4, "replenish_clears": 1},
	"stone_deposit_2": {"kind": "stone_deposit", "res_type": "stone", "x": 550.0, "max_yield": 3, "replenish_clears": 2}
}

static func region_spec(region_id: String) -> Dictionary:
	return REGIONS.get(region_id, REGIONS["goblin_forest"])

static func region_id_for_legacy_stage(stage_id: int) -> String:
	if stage_id <= 1:
		return "goblin_forest"
	if stage_id == 2:
		return "orc_highlands"
	if stage_id == 3:
		return "blood_caverns"
	return "demon_wastes"

static func stage_spec(region_id: String, stage_index: int, legacy_selected := 0) -> Dictionary:
	var reg := region_spec(region_id)
	var legacy_id := int(reg.legacy_stage_id)
	if region_id == "demon_wastes" and legacy_selected > 4:
		legacy_id = legacy_selected
	var base := Balance.dungeon_stage(legacy_id).duplicate(true)
	base["region_id"] = str(reg.id)
	base["region_index"] = int(reg.index)
	base["stage_index"] = clampi(stage_index, 1, maxi(1, int(reg.stage_count)))
	base["stage_code"] = "R%d-%d" % [int(reg.index), int(base.stage_index)]
	base["is_boss_stage"] = false
	return base

static func next_region_id(region_id: String) -> String:
	var idx := REGION_ORDER.find(region_id)
	if idx < 0 or idx + 1 >= REGION_ORDER.size():
		return ""
	return str(REGION_ORDER[idx + 1])

static func objective_spec(obj_id: String) -> Dictionary:
	return OBJECTIVES.get(obj_id, OBJECTIVES["balanced"])
