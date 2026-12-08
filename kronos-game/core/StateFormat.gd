extends RefCounted
## Validated RPG save schema v3 with seamless v1->v2->v3 migration; strict finite bounds.
const VERSION := 3
const MAX_CATCHUP_SECONDS := 28800.0
const MAX_WORLD_X := 1280.0
const VIEW_MODES := ["ground", "scene", "clear"]
const PHASES := ["safe", "dungeon"]
const ENEMY_KEYS := ["goblin", "orc", "blood_monster", "demon"]
const RESOURCE_KEYS := ["wood", "stone", "gold"]
const MAX_COTTAGE_STAGE := 4
const MAX_SMITHY_STAGE := 1
const MAX_TOWN_HALL_STAGE := 1
const MAX_BARRACKS_STAGE := 1
const MAX_MEDICAL_CAMP_STAGE := 1
const MAX_GEAR_LEVEL := 20

static func fresh(now: int) -> Dictionary:
	return {
		"last_seen_unix": now,
		"elapsed_world_seconds": 0.0,
		"preferences": {
			"ui_scale": 1.0,
			"pinned": true,
			"last_visible_mode": 0,
			"view_mode": "ground",
			"reduced_motion": false
		},
		"rpg": fresh_rpg()
	}

static func fresh_rpg() -> Dictionary:
	return {
		"version": VERSION,
		"phase": "safe",
		"dungeon_clears": 0,
		"last_clear_reward_id": 0,
		"hero": {
			"x": 160.0,
			"hp": 100,
			"max_hp": 100,
			"level": 1,
			"xp": 0,
			"atk": 14,
			"def": 2
		},
		"resources": {"wood": 0, "stone": 0, "gold": 0},
		"cottage_stage": 0,
		"smithy_stage": 0,
		"town_hall_stage": 0,
		"barracks_stage": 0,
		"medical_camp_stage": 0,
		"gear_level": 0,
		"kills": {"goblin": 0, "orc": 0, "blood_monster": 0, "demon": 0},
		"wave": 1
	}

static func migrate_v1(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	if not next.preferences.has("reduced_motion"):
		next.preferences.reduced_motion = false
	next.rpg.version = 2
	if not next.rpg.has("smithy_stage"):
		next.rpg.smithy_stage = 0
	if not next.rpg.has("gear_level"):
		next.rpg.gear_level = 0
	return migrate_v2(next)

static func migrate_v2(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	if not next.preferences.has("reduced_motion"):
		next.preferences.reduced_motion = false
	next.rpg.version = VERSION
	# Always reload into SAFE phase so players are never ambushed on startup/migration.
	next.rpg.phase = "safe"
	if not next.rpg.has("dungeon_clears"):
		next.rpg.dungeon_clears = 0
	if not next.rpg.has("last_clear_reward_id"):
		next.rpg.last_clear_reward_id = int(next.rpg.dungeon_clears)
	if not next.rpg.has("town_hall_stage"):
		next.rpg.town_hall_stage = 0
	if not next.rpg.has("barracks_stage"):
		next.rpg.barracks_stage = 0
	if not next.rpg.has("medical_camp_stage"):
		next.rpg.medical_camp_stage = 0
	if next.rpg.get("kills") is Dictionary and not next.rpg.kills.has("goblin"):
		next.rpg.kills.goblin = 0
	return next if valid(next) else {}

static func _is_int(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and float(value) >= low and float(value) <= high

static func _is_num(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= low and float(value) <= high

static func valid(state: Dictionary) -> bool:
	if not _is_int(state.get("last_seen_unix"), 0, 253402300799):
		return false
	if not _is_num(state.get("elapsed_world_seconds"), 0.0, 1.0e12):
		return false
	if not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return false
	if not valid_preferences(state.preferences):
		return false
	return valid_rpg(state.rpg)

static func valid_preferences(prefs: Dictionary) -> bool:
	if not _is_num(prefs.get("ui_scale"), 1.0, 2.0) or float(prefs.ui_scale) not in [1.0, 1.25, 1.5, 2.0]:
		return false
	if not prefs.get("pinned") is bool:
		return false
	if not _is_int(prefs.get("last_visible_mode"), 0, 1):
		return false
	if not prefs.get("view_mode") is String or prefs.view_mode not in VIEW_MODES:
		return false
	if not prefs.get("reduced_motion") is bool:
		return false
	if prefs.has("window_position"):
		var pos: Variant = prefs.window_position
		if not pos is Array or pos.size() != 2:
			return false
		for value: Variant in pos:
			if not _is_num(value, -100000.0, 100000.0):
				return false
	return true

static func valid_rpg(rpg: Dictionary) -> bool:
	if not _is_int(rpg.get("version"), VERSION, VERSION):
		return false
	if not rpg.get("phase") is String or rpg.phase not in PHASES:
		return false
	if not _is_int(rpg.get("dungeon_clears"), 0, 100000):
		return false
	if not _is_int(rpg.get("last_clear_reward_id"), 0, 100000):
		return false
	if not rpg.get("hero") is Dictionary or not rpg.get("resources") is Dictionary or not rpg.get("kills") is Dictionary:
		return false
	var hero: Dictionary = rpg.hero
	if not _is_num(hero.get("x"), 0.0, MAX_WORLD_X):
		return false
	if not _is_int(hero.get("max_hp"), 1, 100000):
		return false
	if not _is_int(hero.get("hp"), 0, int(hero.max_hp)):
		return false
	if not _is_int(hero.get("level"), 1, 999):
		return false
	if not _is_int(hero.get("xp"), 0, 100000000):
		return false
	if not _is_int(hero.get("atk"), 1, 10000):
		return false
	if not _is_int(hero.get("def"), 0, 10000):
		return false
	for key: String in RESOURCE_KEYS:
		if not _is_int(rpg.resources.get(key), 0, 100000000):
			return false
	if rpg.resources.size() != RESOURCE_KEYS.size():
		return false
	for key: String in ENEMY_KEYS:
		if not _is_int(rpg.kills.get(key), 0, 100000000):
			return false
	if rpg.kills.size() != ENEMY_KEYS.size():
		return false
	if not _is_int(rpg.get("cottage_stage"), 0, MAX_COTTAGE_STAGE):
		return false
	if not _is_int(rpg.get("smithy_stage"), 0, MAX_SMITHY_STAGE):
		return false
	if not _is_int(rpg.get("town_hall_stage"), 0, MAX_TOWN_HALL_STAGE):
		return false
	if not _is_int(rpg.get("barracks_stage"), 0, MAX_BARRACKS_STAGE):
		return false
	if not _is_int(rpg.get("medical_camp_stage"), 0, MAX_MEDICAL_CAMP_STAGE):
		return false
	if not _is_int(rpg.get("gear_level"), 0, MAX_GEAR_LEVEL):
		return false
	if not _is_int(rpg.get("wave"), 1, 100000):
		return false
	return true
