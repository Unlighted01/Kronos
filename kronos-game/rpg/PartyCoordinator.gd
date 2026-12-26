extends RefCounted
## Lightweight M3-B + M3-C + M3-D SAFE-mode Party Task Coordinator.
## Decoupled from hardcoded hero IDs: keys reservations by unique unit.char_id and scores
## role preferences & ambient fallbacks by unit.class_id (supporting interchangeable heroes).
const Balance = preload("res://rpg/RpgBalance.gd")
const Format = preload("res://core/StateFormat.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")

const BUILD_SWINGS_REQUIRED := 3
const AMBIENT_RECHECK_INTERVAL := 1.0
const MAX_HARVESTERS_PER_NODE := 2

const COTTAGE_X := 100.0
const ANVIL_STAND_X := 213.0
const TOWN_HALL_X := 352.0
const BARRACKS_X := 500.0
const DUMMY_STAND_X := 516.0
const MEDICAL_CAMP_X := 648.0
const SAFE_WATCH_X := 1040.0

const CLASS_ROLE_AFFINITY := {
	"paladin": {"build": 45.0, "train": 35.0, "gather_mine": 35.0, "gather_stone": 25.0, "gather_wood": 10.0, "guard": 25.0},
	"ranger": {"gather_wood": 45.0, "scout": 30.0, "gather_mine": 20.0, "gather_stone": 15.0, "build": 25.0},
	"mage": {"gather_mine": 45.0, "gather_stone": 40.0, "support": 35.0, "gather_wood": 15.0, "build": 25.0},
	"dragoon": {"gather_mine":35.0,"gather_stone":40.0,"gather_wood":25.0,"train":35.0,"build":30.0},
	"assassin": {"gather_mine": 40.0, "scout": 35.0, "gather_wood": 30.0, "train": 25.0, "gather_stone": 25.0, "build": 30.0},
	"civilian": {"gather_wood": 20.0, "gather_stone": 20.0, "build": 20.0}
}

var hero_tasks: Dictionary = {}        # char_id -> task Dictionary
var node_reservations: Dictionary = {} # prop_key -> Array[String] (up to MAX_HARVESTERS_PER_NODE)
var build_reservations: Dictionary = {} # plot_id -> {"owner_id": String, "building": String, "swings": int, "cost": Dictionary}

var _ambient_timer := 0.0
var _train_cds: Dictionary = {}
var _scout_dirs: Dictionary = {}
var _task_switch_counts: Dictionary = {}

func clear_all() -> void:
	hero_tasks.clear()
	node_reservations.clear()
	build_reservations.clear()
	_ambient_timer = 0.0

func reset_telemetry() -> void:
	_task_switch_counts.clear()

func trigger_immediate_recheck() -> void:
	_ambient_timer = AMBIENT_RECHECK_INTERVAL

func switch_count(char_id: String) -> int:
	return int(_task_switch_counts.get(char_id, 0))

func get_task(char_id: String) -> Dictionary:
	return hero_tasks.get(char_id, {})

func _node_owners(prop_key: String) -> Array:
	var val: Variant = node_reservations.get(prop_key, [])
	if val is Array:
		return val
	if val is String and not str(val).is_empty():
		return [str(val)]
	return []

func _add_node_owner(prop_key: String, char_id: String) -> int:
	var owners := _node_owners(prop_key).duplicate()
	if not (char_id in owners):
		owners.append(char_id)
	node_reservations[prop_key] = owners
	return owners.find(char_id)

func _remove_node_owner(prop_key: String, char_id: String) -> void:
	if not node_reservations.has(prop_key):
		return
	var owners := _node_owners(prop_key).duplicate()
	owners.erase(char_id)
	if owners.is_empty():
		node_reservations.erase(prop_key)
	else:
		node_reservations[prop_key] = owners

func release_hero_task(char_id: String) -> void:
	if not hero_tasks.has(char_id):
		return
	var task: Dictionary = hero_tasks[char_id]
	var kind := str(task.get("kind", ""))
	var target_key := str(task.get("target_key", ""))
	if kind == "gather":
		_remove_node_owner(target_key, char_id)
	elif kind == "build":
		var bres: Dictionary = build_reservations.get(target_key, {})
		if str(bres.get("owner_id", "")) == char_id:
			build_reservations.erase(target_key)
	hero_tasks.erase(char_id)

func on_gather_completed(char_id: String, prop_key: String) -> void:
	_remove_node_owner(prop_key, char_id)
	var task: Dictionary = hero_tasks.get(char_id, {})
	if str(task.get("kind", "")) == "gather" and str(task.get("target_key", "")) == prop_key:
		hero_tasks.erase(char_id)
	_ambient_timer = AMBIENT_RECHECK_INTERVAL

func on_build_swing(char_id: String, plot_id: String, required_swings := BUILD_SWINGS_REQUIRED) -> bool:
	if not build_reservations.has(plot_id):
		return false
	var bres: Dictionary = build_reservations[plot_id]
	if str(bres.get("owner_id", "")) != char_id:
		return false
	bres.swings = int(bres.swings) + 1
	return int(bres.swings) >= maxi(1, required_swings)

func on_build_finished(plot_id: String) -> void:
	if build_reservations.has(plot_id):
		var owner_id := str(build_reservations[plot_id].get("owner_id", ""))
		build_reservations.erase(plot_id)
		var task: Dictionary = hero_tasks.get(owner_id, {})
		if str(task.get("kind", "")) == "build" and str(task.get("target_key", "")) == plot_id:
			hero_tasks.erase(owner_id)
	_ambient_timer = AMBIENT_RECHECK_INTERVAL

func pending_yield() -> Dictionary:
	var wood := 0
	var stone := 0
	for cid: String in hero_tasks:
		var t: Dictionary = hero_tasks[cid]
		if str(t.get("kind", "")) == "gather":
			var rtype := str(t.get("res_type", ""))
			if rtype == "wood":
				wood += 1
			elif rtype == "stone":
				stone += 1
	return {"wood": wood, "stone": stone}

func _committed_build_cost(exclude_plot := "") -> Dictionary:
	var wood := 0
	var stone := 0
	var gold := 0
	for pid: String in build_reservations:
		if pid == exclude_plot:
			continue
		var c: Dictionary = build_reservations[pid].get("cost", {})
		wood += int(c.get("wood", 0))
		stone += int(c.get("stone", 0))
		gold += int(c.get("gold", 0))
	return {"wood": wood, "stone": stone, "gold": gold}

func _can_commit_project(plot_id: String, state: RefCounted) -> bool:
	if build_reservations.has(plot_id):
		return false
	if not state.can_break_ground(plot_id):
		return false
	var proj: Dictionary = state.data.projects[plot_id]
	var bkey := str(proj.building)
	var cost: Dictionary = state.cost_for_plot_build(plot_id, bkey)
	if cost.is_empty():
		return false
	var committed := _committed_build_cost(plot_id)
	return (
		int(state.data.resources.wood) - int(committed.wood) >= int(cost.get("wood", 0))
		and int(state.data.resources.stone) - int(committed.stone) >= int(cost.get("stone", 0))
		and int(state.data.resources.gold) - int(committed.gold) >= int(cost.get("gold", 0))
	)

func request_player_priority(target_key: String, props: Dictionary, state: RefCounted, party: Array, locked_ids: Dictionary = {}) -> bool:
	var target_pid := target_key if target_key in Format.PLOT_KEYS else ""
	if target_pid.is_empty():
		for pid: String in state.data.projects:
			if str(state.data.projects[pid].get("building", "")) == target_key:
				target_pid = pid
				break
	if not target_pid.is_empty():
		if build_reservations.has(target_pid):
			var owner_id := str(build_reservations[target_pid].get("owner_id", ""))
			if hero_tasks.has(owner_id):
				hero_tasks[owner_id].priority = 1000.0
			return true
		if not _can_commit_project(target_pid, state):
			return false
		var bkey := str(state.data.projects[target_pid].building)
		var candidate := _make_build_candidate(target_pid, bkey, 1000.0, state)
		return _assign_priority_candidate(candidate, party, locked_ids)

	if target_key in Format.NODE_KEYS:
		var prop: Node2D = props.get(target_key)
		if prop == null or not prop.is_harvestable():
			return false
		var owners := _node_owners(target_key)
		if not owners.is_empty():
			var owner_id := str(owners[0])
			if hero_tasks.has(owner_id):
				hero_tasks[owner_id].priority = 1000.0
			if owners.size() >= MAX_HARVESTERS_PER_NODE:
				return true
		var candidate := _make_gather_candidate(target_key, prop, 1000.0)
		return _assign_priority_candidate(candidate, party, locked_ids)

	return false

func _assign_priority_candidate(candidate: Dictionary, party: Array, locked_ids: Dictionary) -> bool:
	var best_hero: Node2D = null
	var best_score := -1.0e9
	for allow_busy_build: bool in [false, true]:
		best_hero = null
		best_score = -1.0e9
		for unit: Variant in party:
			if not is_instance_valid(unit) or not unit.alive:
				continue
			var cid := _hero_id(unit)
			if locked_ids.has(cid):
				continue
			var cur: Dictionary = hero_tasks.get(cid, {})
			if not cur.is_empty() and float(cur.get("priority", 0.0)) >= 1000.0:
				continue
			if not allow_busy_build and str(cur.get("kind", "")) == "build":
				continue
			var busy_penalty := 0.0 if (cur.is_empty() or bool(cur.get("is_ambient", false))) else 80.0
			var score := _score_candidate(unit, candidate) - busy_penalty
			if score > best_score:
				best_score = score
				best_hero = unit
		if best_hero != null:
			break
	if best_hero == null:
		return false
	var picked_cid := _hero_id(best_hero)
	release_hero_task(picked_cid)
	_commit_candidate(best_hero, candidate)
	return true

func step_safe(delta: float, party: Array, state: RefCounted, props: Dictionary, locked_ids: Dictionary = {}, reduced_motion := false) -> void:
	for cid: String in _train_cds.keys():
		_train_cds[cid] = maxf(0.0, float(_train_cds[cid]) - delta)

	for locked_id: String in locked_ids:
		release_hero_task(locked_id)

	var needs_recheck := false
	for unit: Variant in party:
		if not is_instance_valid(unit) or not unit.alive:
			continue
		var cid := _hero_id(unit)
		if locked_ids.has(cid):
			continue
		if hero_tasks.has(cid):
			if not _is_task_valid(cid, hero_tasks[cid], state, props):
				release_hero_task(cid)
				needs_recheck = true
		else:
			needs_recheck = true

	_ambient_timer += delta
	var allow_ambient_upgrade := needs_recheck or _ambient_timer >= AMBIENT_RECHECK_INTERVAL
	if allow_ambient_upgrade:
		_ambient_timer = 0.0
		_assign_open_work(party, state, props, locked_ids)

	for idx: int in party.size():
		var unit: Variant = party[idx]
		if not is_instance_valid(unit) or not unit.alive:
			continue
		var cid := _hero_id(unit)
		if locked_ids.has(cid):
			continue
		if not hero_tasks.has(cid):
			_assign_ambient(unit, state, props, idx)

	for unit: Variant in party:
		if not is_instance_valid(unit) or not unit.alive:
			continue
		var cid := _hero_id(unit)
		if locked_ids.has(cid):
			continue
		if hero_tasks.has(cid):
			_execute_task(delta, unit, hero_tasks[cid], props, reduced_motion)

func _is_task_valid(char_id: String, task: Dictionary, state: RefCounted, props: Dictionary) -> bool:
	var kind := str(task.get("kind", ""))
	if bool(task.get("is_ambient", false)):
		if kind == "train":
			return int(state.data.barracks_stage) >= 1 and props.has("training_dummy") and props["training_dummy"].visible
		return true
	var tkey := str(task.get("target_key", ""))
	if kind == "build":
		if not state.is_in_town():
			return false
		if not build_reservations.has(tkey) or str(build_reservations[tkey].get("owner_id", "")) != char_id:
			return false
		if not state.can_break_ground(tkey):
			return false
		var bkey := str(state.data.projects[tkey].building)
		var committed := _committed_build_cost(tkey)
		var cost: Dictionary = state.cost_for_plot_build(tkey, bkey)
		return (
			int(state.data.resources.wood) - int(committed.wood) >= int(cost.get("wood", 0))
			and int(state.data.resources.stone) - int(committed.stone) >= int(cost.get("stone", 0))
			and int(state.data.resources.gold) - int(committed.gold) >= int(cost.get("gold", 0))
		)
	if kind == "gather":
		if not (char_id in _node_owners(tkey)):
			return false
		var prop: Node2D = props.get(tkey)
		if prop == null or not prop.visible or not prop.is_harvestable():
			return false
		if state.is_in_expedition():
			return state.cargo_free() > 0
		if float(task.get("priority", 0.0)) >= 1000.0 or prop.hits_left < prop.max_hits:
			return true
		var obj: Dictionary = state.compute_objective(state.data)
		var rtype := str(task.get("res_type", ""))
		var missing := int(obj.get("missing_wood", 0)) if rtype == "wood" else int(obj.get("missing_stone", 0))
		return missing > 0
	return false

func _assign_open_work(party: Array, state: RefCounted, props: Dictionary, locked_ids: Dictionary) -> void:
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
			var cid := _hero_id(unit)
			if locked_ids.has(cid):
				continue
			var cur: Dictionary = hero_tasks.get(cid, {})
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

	# Town HQ: ONLY Town construction groundbreaking (0 resource nodes in Town!)
	if state.is_in_town():
		for pid: String in Format.PLOT_KEYS:
			if not state.data.projects.has(pid):
				continue
			if _can_commit_project(pid, state):
				var bkey := str(state.data.projects[pid].building)
				var prio := 300.0 if pid == str(obj.get("plot_id", "")) else 260.0
				out.append(_make_build_candidate(pid, bkey, prio, state))
		return out

	# Expedition World: All 4 heroes farm immediately during prep timer across all objectives!
	var eobj: String = state.expedition_objective()
	var pending := pending_yield()
	var free_cargo: int = state.cargo_free() - (int(pending.wood) + int(pending.stone))
	if free_cargo <= 0:
		return out
	var wood_prio := 270.0 if eobj == "gather_wood" else (185.0 if eobj == "gather_stone" else 225.0)
	var stone_prio := 265.0 if eobj == "gather_stone" else (185.0 if eobj == "gather_wood" else 225.0)
	var mine_prio := 275.0 if eobj in ["gather_stone", "hunt", "xp"] else (210.0 if eobj == "gather_wood" else 225.0)
	if eobj == "balanced":
		var need_w := maxi(0, int(obj.get("missing_wood", 0)) - state.cargo_wood() - int(pending.wood))
		var need_s := maxi(0, int(obj.get("missing_stone", 0)) - state.cargo_stone() - int(pending.stone))
		if need_w > 0:
			wood_prio = 250.0
		if need_s > 0:
			stone_prio = 250.0
			mine_prio = 250.0
	for nkey: String in Format.NODE_KEYS:
		var owners := _node_owners(nkey)
		if owners.size() >= MAX_HARVESTERS_PER_NODE:
			continue
		var prop: Node2D = props.get(nkey)
		if prop == null or not prop.visible or not prop.is_harvestable():
			continue
		var base_prio := mine_prio if str(prop.kind) == "mine_entrance" else (wood_prio if str(prop.resource_type()) == "wood" else stone_prio)
		var share_pen := 45.0 if owners.size() >= 1 else 0.0
		out.append(_make_gather_candidate(nkey, prop, base_prio - share_pen))
	return out

func _make_build_candidate(plot_id: String, bkey: String, priority: float, state: RefCounted) -> Dictionary:
	var pspec: Dictionary = Balance.PLOT_SPECS.get(plot_id, Balance.PLOT_SPECS.plot_0)
	var px := float(pspec.x)
	var stand_x := float(pspec.stand_x)
	return {
		"kind": "build",
		"target_key": plot_id,
		"building": bkey,
		"res_type": "",
		"affinity_key": "build",
		"stand_x": stand_x,
		"face_x": px,
		"priority": priority,
		"cost": state.cost_for_plot_build(plot_id, bkey).duplicate(true),
		"is_ambient": false
	}

func _make_gather_candidate(prop_key: String, prop: Node2D, priority: float) -> Dictionary:
	var rtype: String = prop.resource_type()
	var aff := "gather_mine" if str(prop.kind) == "mine_entrance" else ("gather_" + rtype)
	return {
		"kind": "gather",
		"target_key": prop_key,
		"res_type": rtype,
		"affinity_key": aff,
		"stand_x": prop.position.x - 18.0,
		"face_x": prop.position.x,
		"priority": priority,
		"is_ambient": false
	}

func _score_candidate(unit: Node2D, cand: Dictionary) -> float:
	var cls_id := _hero_class(unit)
	var aff_map: Dictionary = CLASS_ROLE_AFFINITY.get(cls_id, {})
	var aff := float(aff_map.get(str(cand.get("affinity_key", "")), 0.0))
	var dist := absf(unit.position.x - float(cand.get("stand_x", unit.position.x)))
	var dist_penalty := minf(32.0, dist / 25.0)
	return float(cand.get("priority", 0.0)) + aff - dist_penalty

func _commit_candidate(unit: Node2D, cand: Dictionary) -> void:
	var cid := _hero_id(unit)
	var kind := str(cand.kind)
	var tkey := str(cand.target_key)
	var stand_x := float(cand.stand_x)
	if kind == "gather":
		var face_x := float(cand.face_x)
		var slot := _add_node_owner(tkey, cid)
		stand_x = (face_x - 18.0) if slot == 0 else (face_x + 18.0)
	elif kind == "build":
		build_reservations[tkey] = {
			"owner_id": cid,
			"building": str(cand.get("building", "")),
			"swings": 0,
			"cost": cand.get("cost", {}).duplicate(true)
		}

	_record_task(cid, {
		"kind": kind,
		"target_key": tkey,
		"building": str(cand.get("building", "")),
		"res_type": str(cand.get("res_type", "")),
		"stand_x": stand_x,
		"face_x": float(cand.face_x),
		"priority": float(cand.priority),
		"is_ambient": false
	})

func _assign_ambient(unit: Node2D, state: RefCounted, props: Dictionary, slot_idx: int) -> void:
	var cid := _hero_id(unit)
	var cls_id := _hero_class(unit)
	var spread := float(slot_idx - 1) * 10.0
	if state.is_in_expedition():
		# Stage neatly at Expedition Encounter Beacon (x=585) facing east, waiting for manual START STAGE!
		var role_off := 10.0 if cls_id == "paladin" else (4.0 if cls_id == "assassin" else (-18.0 if cls_id == "ranger" else -44.0))
		var sx := clampf(ExpCatalog.EXPEDITION_STAGING_X + role_off + spread * 0.4, 140.0, ExpCatalog.EXPEDITION_BEACON_X - 18.0)
		_record_task(cid, {"kind": "stage", "target_key": "encounter_beacon", "stand_x": sx, "face_x": ExpCatalog.EXPEDITION_BEACON_X + 40.0, "priority": 0.0, "is_ambient": true})
		return
	if cls_id in ["paladin","dragoon","assassin"]:
		if int(state.data.barracks_stage) >= 1 and props.has("training_dummy") and props["training_dummy"].visible:
			var dx: float = props["training_dummy"].position.x
			_record_task(cid, {"kind": "train", "target_key": "training_dummy", "stand_x": dx - 18.0 - (6.0 if cls_id == "assassin" else 0.0), "face_x": dx, "priority": 0.0, "is_ambient": true})
		elif cls_id == "assassin":
			_scout_dirs[cid] = 1.0
			_record_task(cid, {"kind": "scout", "target_key": "town_meadow", "stand_x": 1000.0 + spread, "face_x": 1050.0, "priority": 0.0, "is_ambient": true})
		else:
			_record_task(cid, {"kind": "guard", "target_key": "camp_gate", "stand_x": SAFE_WATCH_X + spread, "face_x": SAFE_WATCH_X + 40.0, "priority": 0.0, "is_ambient": true})
	elif cls_id == "ranger":
		_scout_dirs[cid] = 1.0
		_record_task(cid, {"kind": "scout", "target_key": "town_meadow", "stand_x": 960.0 + spread, "face_x": 1020.0, "priority": 0.0, "is_ambient": true})
	else:
		var stand_x := 940.0 + spread
		var face_x := 918.0
		var tkey := "campfire"
		if int(state.data.medical_camp_stage) >= 1 and props.has("herb_cauldron") and props["herb_cauldron"].visible:
			var cx: float = props["herb_cauldron"].position.x
			stand_x = cx - 18.0
			face_x = cx
			tkey = "herb_cauldron"
		elif int(state.data.town_hall_stage) >= 1 and props.has("town_hall") and props["town_hall"].visible:
			var hx: float = props["town_hall"].position.x
			stand_x = hx + 28.0
			face_x = hx
			tkey = "town_hall"
		_record_task(cid, {"kind": "support", "target_key": tkey, "stand_x": stand_x, "face_x": face_x, "priority": 0.0, "is_ambient": true})

func _record_task(cid: String, task: Dictionary) -> void:
	var prev: Dictionary = hero_tasks.get(cid, {})
	var prev_sig := "%s:%s" % [str(prev.get("kind", "")), str(prev.get("target_key", ""))]
	var next_sig := "%s:%s" % [str(task.get("kind", "")), str(task.get("target_key", ""))]
	if not prev.is_empty() and prev_sig != next_sig:
		_task_switch_counts[cid] = int(_task_switch_counts.get(cid, 0)) + 1
	hero_tasks[cid] = task

func _execute_task(delta: float, unit: Node2D, task: Dictionary, props: Dictionary, reduced_motion: bool) -> void:
	var cid := _hero_id(unit)
	var kind := str(task.get("kind", ""))
	var tkey := str(task.get("target_key", ""))
	var work_spd := float(unit.safe_walk_speed) if unit.get("safe_walk_speed") != null else -1.0
	if kind == "build":
		if unit.move_toward_x(float(task.stand_x), delta, 6.0, work_spd):
			unit.face_x(float(task.face_x))
			unit.trigger_melee("build:" + tkey)
	elif kind == "gather":
		var prop: Node2D = props.get(tkey)
		if prop == null:
			return
		if unit.move_toward_x(float(task.stand_x), delta, 6.0, work_spd):
			unit.face_x(prop.position.x)
			unit.trigger_melee("gather:" + tkey)
	elif kind == "train":
		if unit.move_toward_x(float(task.stand_x), delta, 5.0):
			unit.face_x(float(task.face_x))
			if float(_train_cds.get(cid, 0.0)) <= 0.0:
				unit.trigger_melee("train:dummy")
				_train_cds[cid] = 1.9
	elif kind == "scout":
		if reduced_motion:
			if unit.move_toward_x(960.0, delta, 5.0):
				unit.face_x(1020.0)
			return
		var dir := float(_scout_dirs.get(cid, 1.0))
		var goal_x := 1015.0 if dir > 0.0 else 930.0
		if unit.move_toward_x(goal_x, delta, 5.0):
			_scout_dirs[cid] = -dir
	else:
		if unit.move_toward_x(float(task.stand_x), delta, 5.0):
			unit.face_x(float(task.face_x))

func _hero_id(unit: Node2D) -> String:
	if unit != null:
		var cid: Variant = unit.get("char_id")
		if cid is String and not str(cid).is_empty():
			return str(cid)
		if unit.get("actor") != null:
			return str(unit.actor.actor_id)
	return "founder_paladin"

func _hero_class(unit: Node2D) -> String:
	if unit != null:
		var cls: Variant = unit.get("class_id")
		if cls is String and not str(cls).is_empty():
			return str(cls)
		if unit.get("actor") != null:
			return str(unit.actor.actor_id)
	return "paladin"
