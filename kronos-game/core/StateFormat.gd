extends RefCounted
## Single validated save schema; no legacy state or art identifiers.
const VERSION := 4
const Care = preload("res://care/CareLedger.gd")
const Wardrobe = preload("res://costumes/Wardrobe.gd")
const Exploration = preload("res://exploration/ExplorationState.gd")
const MAX_CATCHUP_SECONDS := 28800.0

static func fresh(now: int) -> Dictionary:
	return {
		"last_seen_unix": now, "elapsed_world_seconds": 0.0,
		"pet": {"id": "pet_primary", "room_id": "room_home"},
		"rooms": {"room_home": {"discovered": true}, "room_garden": {"discovered": false}},
		"preferences": {"ui_scale": 1.0, "pinned": false, "last_visible_mode": 0},
		"care": Care.fresh(), "wardrobe": Wardrobe.fresh(), "exploration": Exploration.fresh()
	}

static func valid(state: Dictionary) -> bool:
	if not (valid_base(state) and state.get("care") is Dictionary and Care.valid(state.care) and state.get("wardrobe") is Dictionary and Wardrobe.valid(state.wardrobe) and state.get("exploration") is Dictionary and Exploration.valid(state.exploration)): return false
	if state.pet.room_id != state.exploration.current: return false
	for id: String in Exploration.IDS:
		if not state.rooms.get(id) is Dictionary or state.rooms[id].get("discovered") != state.exploration.discovered[id]: return false
	return true

static func migrate_v1(state: Dictionary) -> Dictionary:
	if not valid_base(state): return {}
	var next := state.duplicate(true)
	next.care = Care.fresh()
	next.wardrobe = Wardrobe.fresh()
	next.exploration = Exploration.fresh()
	next.rooms.room_garden = {"discovered": false}
	return next

static func migrate_v2(state: Dictionary) -> Dictionary:
	if not valid_base(state) or not state.get("care") is Dictionary or not Care.valid(state.care): return {}
	var next := state.duplicate(true)
	next.wardrobe = Wardrobe.fresh()
	next.exploration = Exploration.fresh()
	next.exploration.states.room_home = state.care.room.duplicate(true)
	next.exploration.states.room_home.ball_id = "room_home_ball"
	next.exploration.states.room_home.roaming = true
	next.rooms.room_garden = {"discovered": false}
	return next

static func migrate_v3(state: Dictionary) -> Dictionary:
	if not valid_base(state) or not state.get("care") is Dictionary or not Care.valid(state.care) or not state.get("wardrobe") is Dictionary or not Wardrobe.valid(state.wardrobe): return {}
	var next := state.duplicate(true)
	next.exploration = Exploration.fresh()
	next.exploration.states.room_home = state.care.room.duplicate(true)
	next.exploration.states.room_home.ball_id = "room_home_ball"
	next.exploration.states.room_home.roaming = true
	next.rooms.room_garden = {"discovered": false}
	return next

static func valid_base(state: Dictionary) -> bool:
	if not state.get("last_seen_unix") is float and not state.get("last_seen_unix") is int:
		return false
	var stamp := float(state.last_seen_unix)
	var elapsed := float(state.get("elapsed_world_seconds", -1.0)) if state.get("elapsed_world_seconds") is float or state.get("elapsed_world_seconds") is int else -1.0
	if not is_finite(stamp) or stamp < 0 or stamp != floor(stamp) or stamp > 253402300799.0:
		return false
	if not is_finite(elapsed) or elapsed < 0 or elapsed > 1.0e12:
		return false
	if not state.get("pet") is Dictionary or not state.get("rooms") is Dictionary or not state.get("preferences") is Dictionary:
		return false
	if state.pet.get("id") != "pet_primary" or state.pet.get("room_id") not in Exploration.IDS:
		return false
	if not state.rooms.get("room_home") is Dictionary or state.rooms.room_home.get("discovered") != true:
		return false
	var prefs: Dictionary = state.preferences
	if not prefs.get("ui_scale") is float and not prefs.get("ui_scale") is int:
		return false
	if float(prefs.ui_scale) not in [1.0, 1.25, 1.5, 2.0]:
		return false
	if not prefs.get("pinned") is bool:
		return false
	var visible_mode: Variant = prefs.get("last_visible_mode")
	if not (visible_mode is float or visible_mode is int) or not is_finite(float(visible_mode)) or float(visible_mode) != floor(float(visible_mode)) or int(visible_mode) not in [0, 1]:
		return false
	if prefs.has("window_position"):
		var pos: Variant = prefs.window_position
		if not pos is Array or pos.size() != 2:
			return false
		for value: Variant in pos:
			if not (value is float or value is int) or not is_finite(float(value)) or absf(float(value)) > 100000.0:
				return false
	return true
