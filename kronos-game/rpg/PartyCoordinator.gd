extends RefCounted
## Lightweight M3-B SAFE-mode Party Task Coordinator.
## Manages per-hero task ownership, resource-node reservations, construction ownership,
## shared resource budgeting (preserving M3-A reserved_resources), soft role preferences,
## committed task locking, and ambient Camp fallbacks with zero save-schema changes.
const Balance = preload("res://rpg/RpgBalance.gd")

const BUILD_SWINGS_REQUIRED := 3
const AMBIENT_RECHECK_INTERVAL := 1.0

const COTTAGE_X := 88.0
const ANVIL_STAND_X := 186.0
const TOWN_HALL_X := 296.0
const BARRACKS_X := 432.0
const DUMMY_STAND_X := 478.0
const MEDICAL_CAMP_X := 556.0
const SAFE_WATCH_X := 632.0

const ROLE_AFFINITY := {
	"paladin": {"build": 45.0, "train": 35.0, "gather_stone": 20.0, "gather_wood": 10.0, "guard": 25.0},
	"ranger": {"gather_wood": 45.0, "scout": 30.0, "gather_stone": 15.0, "build": 10.0},
	"mage": {"gather_stone": 45.0, "support": 35.0, "gather_wood": 15.0, "build": 10.0}
}

# Ephemeral runtime coordination state (never persisted; cleanly rebuilt on reload / SAFE return)
var hero_tasks: Dictionary = {}        # hero_id -> task Dictionary
var node_reservations: Dictionary = {} # prop_key -> hero_id
var build_reservations: Dictionary = {} # building_key -> {"owner_id": String, "swings": int, "cost": Dictionary}

var _ambient_timer := 0.0
var _train_cds: Dictionary = {}        # hero_id -> float
var _scout_dirs: Dictionary = {}       # hero_id -> float (+1 / -1)
var _task_switch_counts: Dictionary = {} # hero_id -> int (diagnostic / test telemetry)

func clear_all() -> void:
	hero_tasks.clear()
	node_reservations.clear()
	build_reservations.clear()
	_ambient_timer = 0.0

func reset_telemetry() -> void:
	_task_switch_counts.clear()

func switch_count(hero_id: String) -> int:
	return int(_task_switch_counts.get(hero_id, 0))

func get_task(hero_id: String) -> Dictionary:
	return hero_tasks.get(hero_id, {})

func release_hero_task(hero_id: String) -> void:
	if not hero_tasks.has(hero_id):
		return
	var task: Dictionary = hero_tasks[hero_id]
	var kind := str(task.get("kind", ""))
	var target_key := str(task.get("target_key", ""))
	if kind == "gather" and node_reservations.get(target_key, "") == hero_id:
		node_reservations.erase(target_key)
	elif kind == "build":
		var bres: Dictionary = build_reservations.get(target_key, {})
		if str(bres.get("owner_id", "")) == hero_id:
			build_reservations.erase(target_key)
	hero_tasks.erase(hero_id)

func on_gather_completed(hero_id: String, prop_key: String) -> void:
	if node_reservations.get(prop_key, "") == hero_id:
		node_reservations.erase(prop_key)
	var task: Dictionary = hero_tasks.get(hero_id, {})
	if str(task.get("kind", "")) == "gather" and str(task.get("target_key", "")) == prop_key:
		hero_tasks.erase(hero_id)
	_ambient_timer = AMBIENT_RECHECK_INTERVAL

func on_build_swing(hero_id: String, building_key: String) -> bool:
	if not build_reservations.has(building_key):
		return false
	var bres: Dictionary = build_reservations[building_key]
	if str(bres.get("owner_id", "")) != hero_id:
		return false
	bres.swings = int(bres.swings) + 1
	return int(bres.swings) >= BUILD_SWINGS_REQUIRED

func on_build_finished(building_key: String) -> void:
	if build_reservations.has(building_key):
		var owner_id := str(build_reservations[building_key].get("owner_id", ""))
		build_reservations.erase(building_key)
		var task: Dictionary = hero_tasks.get(owner_id, {})
		if str(task.get("kind", "")) == "build" and str(task.get("target_key", "")) == building_key:
			hero_tasks.erase(owner_id)
	_ambient_timer = AMBIENT_RECHECK_INTERVAL

func pending_yield() -> Dictionary:
	var wood := 0
	var stone := 0
	for hid: String in hero_tasks:
		var t: Dictionary = hero_tasks[hid]
		if str(t.get("kind", "")) == "gather":
			var rtype := str(t.get("res_type", ""))
			if rtype == "wood":
				wood += 1
			elif rtype == "stone":
				stone += 1
	return {"wood": wood, "stone": stone}

func _committed_build_cost(exclude_building := "") -> Dictionary:
	var wood := 0
	var stone := 0
	var gold := 0
	for bkey: String in build_reservations:
		if bkey == exclude_building:
			continue
		var c: Dictionary = build_reservations[bkey].get("cost", {})
		wood += int(c.get("wood", 0))
		stone += int(c.get("stone", 0))
		gold += int(c.get("gold", 0))
	return {"wood": wood, "stone": stone, "gold": gold}

func _can_commit_build(building_key: String, state: RefCounted, allow_player_override := false) -> bool:
	if build_reservations.has(building_key):
		return false
	if not state.can_build(building_key):
		return false
	var cost: Dictionary = state.building_cost(building_key)
	if cost.is_empty():
		return false
	var committed := _committed_build_cost(building_key)
	var avail_w := int(state.data.resources.wood) - int(committed.wood)
	var avail_s := int(state.data.resources.stone) - int(committed.stone)
	var avail_g := int(state.data.resources.gold) - int(committed.gold)
	var need_w := int(cost.get("wood", 0))
	var need_s := int(cost.get("stone", 0))
	var need_g := int(cost.get("gold", 0))
	if avail_w < need_w or avail_s < need_s or avail_g < need_g:
		return false
	if allow_player_override:
		return true
	var obj: Dictionary = state.compute_objective(state.data)
	if str(obj.get("building", "")) == building_key:
		return true
	# Preserve M3-A reserved_resources() protection for higher-priority progression objectives
	var reserve: Dictionary = state.reserved_resources()
	return (
		avail_w - need_w >= int(reserve.wood)
		and avail_s - need_s >= int(reserve.stone)
		and avail_g - need_g >= int(reserve.gold)
	)

func request_player_priority(target_key: String, props: Dictionary, state: RefCounted, party: Array, locked_ids: Dictionary = {}) -> bool:
	# 1. Building click priority
	if target_key in ["cottage", "smithy", "town_hall", "barracks", "medical_camp"]:
		if build_reservations.has(target_key):
			var owner_id := str(build_reservations[target_key].get("owner_id", ""))
			if hero_tasks.has(owner_id):
				hero_tasks[owner_id].priority = 1000.0
			return true
		if not _can_commit_build(target_key, state, true):
			return false
		var candidate := _make_build_candidate(target_key, 1000.0, state)
		return _assign_priority_candidate(candidate, party, locked_ids)

	# 2. Resource node click priority
	if target_key in ["oak_1", "oak_2", "stone_deposit"]:
		var prop: Node2D = props.get(target_key)
		if prop == null or not prop.is_harvestable():
			return false
		if node_reservations.has(target_key):
			var owner_id := str(node_reservations[target_key])
			if hero_tasks.has(owner_id):
				hero_tasks[owner_id].priority = 1000.0
			return true
		var candidate := _make_gather_candidate(target_key, prop, 1000.0)
		return _assign_priority_candidate(candidate, party, locked_ids)

	return false

func _assign_priority_candidate(candidate: Dictionary, party: Array, locked_ids: Dictionary) -> bool:
	var best_hero: Node2D = null
	var best_score := -1.0e9
	for unit: Variant in party:
		if not is_instance_valid(unit) or not unit.alive:
			continue
		var hid := _hero_id(unit)
		if locked_ids.has(hid):
			continue
		var cur: Dictionary = hero_tasks.get(hid, {})
		# Prefer idle/ambient heroes over heroes already executing player-priority work
		if not cur.is_empty() and float(cur.get("priority", 0.0)) >= 1000.0:
			continue
		var busy_penalty := 0.0 if (cur.is_empty() or bool(cur.get("is_ambient", false))) else 80.0
		var score := _score_candidate(unit, candidate) - busy_penalty
		if score > best_score:
			best_score = score
			best_hero = unit
	if best_hero == null:
		return false
	var hid := _hero_id(best_hero)
	release_hero_task(hid)
	_commit_candidate(best_hero, candidate)
	return true

func step_safe(delta: float, party: Array, state: RefCounted, props: Dictionary, locked_ids: Dictionary = {}, reduced_motion := false) -> void:
	for hid: String in _train_cds.keys():
		_train_cds[hid] = maxf(0.0, float(_train_cds[hid]) - delta)

	# 1. Release tasks for any hero currently locked by a higher-priority interrupt (e.g. Paladin FORGE)
	for locked_id: String in locked_ids:
		release_hero_task(locked_id)

	# 2. Validate existing committed tasks (keep valid locks intact; clear only finished/invalid tasks)
	var needs_recheck := false
	for unit: Variant in party:
		if not is_instance_valid(unit) or not unit.alive:
			continue
		var hid := _hero_id(unit)
		if locked_ids.has(hid):
			continue
		if hero_tasks.has(hid):
			if not _is_task_valid(hid, hero_tasks[hid], state, props):
				release_hero_task(hid)
				needs_recheck = true
		else:
			needs_recheck = true

	# 3. Throttle ambient -> work re-evaluation to prevent jitter, while assigning unassigned heroes immediately
	_ambient_timer += delta
	var allow_ambient_upgrade := needs_recheck or _ambient_timer >= AMBIENT_RECHECK_INTERVAL
	if allow_ambient_upgrade:
		_ambient_timer = 0.0
		_assign_open_work(party, state, props, locked_ids)

	# 4. Ensure every free hero with no work task has a clean role-flavored ambient task
	for unit: Variant in party:
		if not is_instance_valid(unit) or not unit.alive:
			continue
		var hid := _hero_id(unit)
		if locked_ids.has(hid):
			continue
		if not hero_tasks.has(hid):
			_assign_ambient(unit, state, props)

	# 5. Execute each free hero's active task
	for unit: Variant in party:
		if not is_instance_valid(unit) or not unit.alive:
			continue
		var hid := _hero_id(unit)
		if locked_ids.has(hid):
			continue
		if hero_tasks.has(hid):
			_execute_task(delta, unit, hero_tasks[hid], props, reduced_motion)

func _is_task_valid(hero_id: String, task: Dictionary, state: RefCounted, props: Dictionary) -> bool:
	var kind := str(task.get("kind", ""))
	if bool(task.get("is_ambient", false)):
		if kind == "train":
			return int(state.data.barracks_stage) >= 1 and props.has("training_dummy") and props["training_dummy"].visible
		return true
	var tkey := str(task.get("target_key", ""))
	if kind == "build":
		if not build_reservations.has(tkey) or str(build_reservations[tkey].get("owner_id", "")) != hero_id:
			return false
		if not state.can_build(tkey):
			return false
		var committed := _committed_build_cost(tkey)
		var cost: Dictionary = state.building_cost(tkey)
		return (
			int(state.data.resources.wood) - int(committed.wood) >= int(cost.get("wood", 0))
			and int(state.data.resources.stone) - int(committed.stone) >= int(cost.get("stone", 0))
			and int(state.data.resources.gold) - int(committed.gold) >= int(cost.get("gold", 0))
		)
	if kind == "gather":
		if node_reservations.get(tkey, "") != hero_id:
			return false
		var prop: Node2D = props.get(tkey)
		if prop == null or not prop.is_harvestable():
			return false
		# Keep player-clicked gathers or already-struck trees locked until harvested
		if float(task.get("priority", 0.0)) >= 1000.0 or prop.hits_left < prop.max_hits:
			return true
		var obj: Dictionary = state.compute_objective(state.data)
		var rtype := str(task.get("res_type", ""))
		var missing := int(obj.get("missing_wood", 0)) if rtype == "wood" else int(obj.get("missing_stone", 0))
		return missing > 0
	return false

func _assign_open_work(party: Array, state: RefCounted, props: Dictionary, locked_ids: Dictionary) -> void:
	# Greedy highest-score pairing over available (unassigned or ambient) heroes so each takes distinct work
	for _round: int in party.size():
		var candidates := _build_work_candidates(state, props)
		if candidates.is_empty():
			return
		var best_unit: Node2D = null
		var best_cand: Dictionary = {}
		var best_score := -1.0e9
		for unit: Variant in party:
			if not is_instance_valid(unit) or not unit.alive:
				continue
			var hid := _hero_id(unit)
			if locked_ids.has(hid):
				continue
			var cur: Dictionary = hero_tasks.get(hid, {})
			if not cur.is_empty() and not bool(cur.get("is_ambient", false)):
				continue
			for cand: Dictionary in candidates:
				var score := _score_candidate(unit, cand)
				if score > best_score:
					best_score = score
					best_unit = unit
					best_cand = cand
		if best_unit == null or best_cand.is_empty():
			return
		release_hero_task(_hero_id(best_unit))
		_commit_candidate(best_unit, best_cand)

func _build_work_candidates(state: RefCounted, props: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var obj: Dictionary = state.compute_objective(state.data)
	var obj_building := str(obj.get("building", ""))

	# 1. Primary objective build
	if not obj_building.is_empty() and _can_commit_build(obj_building, state, false):
		out.append(_make_build_candidate(obj_building, 300.0, state))

	# 2. Missing Wood & Stone for current objective (subtracting pending yields to prevent over-gathering!)
	var pending := pending_yield()
	var eff_wood := maxi(0, int(obj.get("missing_wood", 0)) - int(pending.wood))
	var eff_stone := maxi(0, int(obj.get("missing_stone", 0)) - int(pending.stone))
	if eff_wood > 0:
		for pkey: String in ["oak_1", "oak_2"]:
			if not node_reservations.has(pkey):
				var prop: Node2D = props.get(pkey)
				if prop != null and prop.is_harvestable():
					out.append(_make_gather_candidate(pkey, prop, 220.0))
	if eff_stone > 0:
		if not node_reservations.has("stone_deposit"):
			var sprop: Node2D = props.get("stone_deposit")
			if sprop != null and sprop.is_harvestable():
				out.append(_make_gather_candidate("stone_deposit", sprop, 220.0))

	# 3. Secondary approved builds ONLY if surplus remains above reserved_resources() + active build costs
	for bkey: String in ["smithy", "town_hall", "barracks", "medical_camp", "cottage"]:
		if bkey == obj_building:
			continue
		if _can_commit_build(bkey, state, false):
			out.append(_make_build_candidate(bkey, 120.0, state))

	return out

func _make_build_candidate(bkey: String, priority: float, state: RefCounted) -> Dictionary:
	var coords := _building_coords(bkey)
	return {
		"kind": "build",
		"target_key": bkey,
		"res_type": "",
		"affinity_key": "build",
		"stand_x": float(coords[0]),
		"face_x": float(coords[1]),
		"priority": priority,
		"cost": state.building_cost(bkey).duplicate(true),
		"is_ambient": false
	}

func _make_gather_candidate(prop_key: String, prop: Node2D, priority: float) -> Dictionary:
	var rtype: String = prop.resource_type()
	return {
		"kind": "gather",
		"target_key": prop_key,
		"res_type": rtype,
		"affinity_key": "gather_" + rtype,
		"stand_x": prop.position.x - 18.0,
		"face_x": prop.position.x,
		"priority": priority,
		"is_ambient": false
	}

func _score_candidate(unit: Node2D, cand: Dictionary) -> float:
	var hid := _hero_id(unit)
	var aff_map: Dictionary = ROLE_AFFINITY.get(hid, {})
	var aff := float(aff_map.get(str(cand.get("affinity_key", "")), 0.0))
	var dist := absf(unit.position.x - float(cand.get("stand_x", unit.position.x)))
	var dist_penalty := minf(32.0, dist / 25.0)
	return float(cand.get("priority", 0.0)) + aff - dist_penalty

func _commit_candidate(unit: Node2D, cand: Dictionary) -> void:
	var hid := _hero_id(unit)
	var kind := str(cand.kind)
	var tkey := str(cand.target_key)
	var stand_x := float(cand.stand_x)
	if kind == "gather":
		# Approach from whichever side of the resource node is closer to this hero
		var face_x := float(cand.face_x)
		stand_x = face_x - 18.0 if unit.position.x <= face_x else face_x + 18.0
		node_reservations[tkey] = hid
	elif kind == "build":
		build_reservations[tkey] = {"owner_id": hid, "swings": 0, "cost": cand.get("cost", {}).duplicate(true)}

	_record_task(hid, {
		"kind": kind,
		"target_key": tkey,
		"res_type": str(cand.get("res_type", "")),
		"stand_x": stand_x,
		"face_x": float(cand.face_x),
		"priority": float(cand.priority),
		"is_ambient": false
	})

func _assign_ambient(unit: Node2D, state: RefCounted, props: Dictionary) -> void:
	var hid := _hero_id(unit)
	if hid == "paladin":
		if int(state.data.barracks_stage) >= 1 and props.has("training_dummy") and props["training_dummy"].visible:
			_record_task(hid, {"kind": "train", "target_key": "training_dummy", "stand_x": DUMMY_STAND_X, "face_x": props["training_dummy"].position.x, "priority": 0.0, "is_ambient": true})
		else:
			_record_task(hid, {"kind": "guard", "target_key": "camp_gate", "stand_x": SAFE_WATCH_X, "face_x": SAFE_WATCH_X + 30.0, "priority": 0.0, "is_ambient": true})
	elif hid == "ranger":
		_scout_dirs[hid] = 1.0
		_record_task(hid, {"kind": "scout", "target_key": "woodland_edge", "stand_x": 672.0, "face_x": 720.0, "priority": 0.0, "is_ambient": true})
	else:
		# Mage prefers Herb Cauldron / Medical Camp -> Town Hall -> Campfire study/support post
		var stand_x := 398.0
		var face_x := 376.0
		var tkey := "campfire"
		if int(state.data.medical_camp_stage) >= 1 and props.has("herb_cauldron") and props["herb_cauldron"].visible:
			stand_x = 592.0
			face_x = props["herb_cauldron"].position.x
			tkey = "herb_cauldron"
		elif int(state.data.town_hall_stage) >= 1:
			stand_x = 330.0
			face_x = TOWN_HALL_X
			tkey = "town_hall"
		_record_task(hid, {"kind": "support", "target_key": tkey, "stand_x": stand_x, "face_x": face_x, "priority": 0.0, "is_ambient": true})

func _record_task(hid: String, task: Dictionary) -> void:
	var prev: Dictionary = hero_tasks.get(hid, {})
	var prev_sig := "%s:%s" % [str(prev.get("kind", "")), str(prev.get("target_key", ""))]
	var next_sig := "%s:%s" % [str(task.get("kind", "")), str(task.get("target_key", ""))]
	if not prev.is_empty() and prev_sig != next_sig:
		_task_switch_counts[hid] = int(_task_switch_counts.get(hid, 0)) + 1
	hero_tasks[hid] = task

func _execute_task(delta: float, unit: Node2D, task: Dictionary, props: Dictionary, reduced_motion: bool) -> void:
	var hid := _hero_id(unit)
	var kind := str(task.get("kind", ""))
	var tkey := str(task.get("target_key", ""))
	if kind == "build":
		if unit.move_toward_x(float(task.stand_x), delta, 6.0):
			unit.face_x(float(task.face_x))
			unit.trigger_melee("build:" + tkey)
	elif kind == "gather":
		var prop: Node2D = props.get(tkey)
		if prop == null:
			return
		if unit.move_toward_x(float(task.stand_x), delta, 6.0):
			unit.face_x(prop.position.x)
			unit.trigger_melee("gather:" + tkey)
	elif kind == "train":
		if unit.move_toward_x(float(task.stand_x), delta, 5.0):
			unit.face_x(float(task.face_x))
			if float(_train_cds.get(hid, 0.0)) <= 0.0:
				unit.trigger_melee("train:dummy")
				_train_cds[hid] = 1.9
	elif kind == "scout":
		if reduced_motion:
			if unit.move_toward_x(672.0, delta, 5.0):
				unit.face_x(720.0)
			return
		var dir := float(_scout_dirs.get(hid, 1.0))
		var goal_x := 712.0 if dir > 0.0 else 662.0
		if unit.move_toward_x(goal_x, delta, 5.0):
			_scout_dirs[hid] = -dir
	else:
		if unit.move_toward_x(float(task.stand_x), delta, 5.0):
			unit.face_x(float(task.face_x))

func _building_coords(bkey: String) -> Array:
	match bkey:
		"cottage": return [COTTAGE_X, COTTAGE_X - 24.0]
		"smithy": return [ANVIL_STAND_X, ANVIL_STAND_X - 18.0]
		"town_hall": return [TOWN_HALL_X, TOWN_HALL_X - 8.0]
		"barracks": return [BARRACKS_X, BARRACKS_X + 8.0]
		"medical_camp": return [MEDICAL_CAMP_X, MEDICAL_CAMP_X + 8.0]
		_: return [COTTAGE_X, COTTAGE_X]

func _hero_id(unit: Node2D) -> String:
	if unit != null and unit.get("actor") != null:
		return str(unit.actor.actor_id)
	return "paladin"
