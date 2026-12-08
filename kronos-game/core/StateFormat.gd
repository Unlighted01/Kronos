extends RefCounted
## Validated RPG save schema v4 with seamless v1->v2->v3->v4 migration; strict finite bounds.
const VERSION := 4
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
const MAX_STAGE_ID := 99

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
		"highest_dungeon_unlocked": 1,
		"selected_dungeon": 1,
		"highest_dungeon_cleared": 0,
		"stage_clears": {"1": 0, "2": 0, "3": 0, "4": 0},
		"current_progression_objective": "build:cottage_1",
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
	next.rpg.version = 3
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
	return migrate_v3(next)

static func migrate_v3(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	next.rpg.version = VERSION
	next.rpg.phase = "safe"
	var clears := maxi(0, int(next.rpg.get("dungeon_clears", 0)))
	var unlocked := 1
	var cleared := 0
	if clears >= 1:
		cleared = 1
		if int(next.rpg.get("gear_level", 0)) >= 1 or int(next.rpg.get("hero", {}).get("level", 1)) >= 3:
			unlocked = 2
	if clears >= 3 and unlocked >= 2:
		cleared = 2
		if int(next.rpg.get("town_hall_stage", 0)) >= 1 or int(next.rpg.get("gear_level", 0)) >= 3 or int(next.rpg.get("hero", {}).get("level", 1)) >= 6:
			unlocked = 3
	if clears >= 6 and unlocked >= 3:
		cleared = 3
		if int(next.rpg.get("barracks_stage", 0)) >= 1 or int(next.rpg.get("medical_camp_stage", 0)) >= 1 or int(next.rpg.get("gear_level", 0)) >= 5:
			unlocked = 4
	if not next.rpg.has("highest_dungeon_unlocked"):
		next.rpg.highest_dungeon_unlocked = unlocked
	if not next.rpg.has("highest_dungeon_cleared"):
		next.rpg.highest_dungeon_cleared = cleared
	if not next.rpg.has("selected_dungeon"):
		next.rpg.selected_dungeon = clampi(unlocked, 1, int(next.rpg.highest_dungeon_unlocked))
	if not next.rpg.has("stage_clears"):
		next.rpg.stage_clears = {"1": clears, "2": 0, "3": 0, "4": 0}
	if not next.rpg.has("current_progression_objective"):
		next.rpg.current_progression_objective = "build:cottage_1" if int(next.rpg.get("cottage_stage", 0)) == 0 else "ready_dungeon"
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
	if not _is_int(rpg.get("highest_dungeon_unlocked"), 1, MAX_STAGE_ID):
		return false
	var max_unlocked := int(rpg.highest_dungeon_unlocked)
	if not _is_int(rpg.get("selected_dungeon"), 1, max_unlocked):
		return false
	if not _is_int(rpg.get("highest_dungeon_cleared"), 0, MAX_STAGE_ID):
		return false
	if not rpg.get("stage_clears") is Dictionary:
		return false
	var sc: Dictionary = rpg.stage_clears
	if sc.is_empty() or sc.size() > MAX_STAGE_ID:
		return false
	for k: Variant in sc.keys():
		if not k is String or not str(k).is_valid_int():
			return false
		var sid := int(str(k))
		if sid < 1 or sid > MAX_STAGE_ID:
			return false
		if not _is_int(sc[k], 0, 100000):
			return false
	var obj: Variant = rpg.get("current_progression_objective")
	if not obj is String or str(obj).is_empty() or str(obj).length() > 48:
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
