extends RefCounted
## Party Brain Facade (M3-D Phase D1):
## Tier 0: DUNGEON RAID — independent class-driven combat formation; continues fighting as long as >= 1 hero stands!
## Tier 1: Individual SAFE Recovery — injured/incapacitated/bed-assigned heroes heal individually at Medical Camp / Cottage
##         while healthy heroes stay free to gather/build; light background SAFE regen heals minor scratches automatically!
## Tier 2: Manual Anvil Forge (lead hero lock; companions stay free)
## Tier 3-5: SAFE PartyCoordinator (keyed by unique char_id, scored by class_id)
const Balance = preload("res://rpg/RpgBalance.gd")
const Coordinator = preload("res://rpg/PartyCoordinator.gd")

const COTTAGE_X := Coordinator.COTTAGE_X
const ANVIL_STAND_X := Coordinator.ANVIL_STAND_X
const TOWN_HALL_X := Coordinator.TOWN_HALL_X
const BARRACKS_X := Coordinator.BARRACKS_X
const DUMMY_STAND_X := Coordinator.DUMMY_STAND_X
const MEDICAL_CAMP_X := Coordinator.MEDICAL_CAMP_X
const SAFE_WATCH_X := Coordinator.SAFE_WATCH_X
const DUNGEON_WATCH_X := 960.0
const BUILD_SWINGS_REQUIRED := Coordinator.BUILD_SWINGS_REQUIRED

var coordinator := Coordinator.new()
var mode := "PATROL"
var priority_kind := ""
var priority_enemy: Node2D
var active_task := ""
var build_swings := 0
var forge_cycles_left := 0
var forge_timer := 0.0
var forge_cycle_idx := 14
var _last_impact_cycle := -1
var _heal_accums: Dictionary = {} # char_id -> float
var _resting_ids: Dictionary = {} # char_id -> bool

signal forge_impact(at_world_x: float)

func set_priority(kind: String, enemy: Node2D = null) -> void:
	priority_kind = kind
	priority_enemy = enemy

func clear_priority() -> void:
	priority_kind = ""
	priority_enemy = null

func clear_task() -> void:
	active_task = ""
	build_swings = 0
	coordinator.clear_all()

func clear_safe_tasks() -> void:
	clear_task()

func queue_forge(cycles := 2) -> void:
	forge_cycles_left = maxi(forge_cycles_left, cycles)
	forge_timer = 0.0
	forge_cycle_idx = 0
	_last_impact_cycle = -1

func is_forging_active() -> bool:
	return mode == "FORGE" and forge_cycles_left > 0

func is_resting(char_id: String) -> bool:
	return bool(_resting_ids.get(char_id, false))

func _forge_actor_id(state: RefCounted) -> String:
	return state.lead_character_id()

func _locked_ids(state: RefCounted) -> Dictionary:
	var locked: Dictionary = {}
	for cid: String in _resting_ids:
		if bool(_resting_ids[cid]):
			locked[cid] = true
	if forge_cycles_left > 0 and int(state.data.smithy_stage) >= 1:
		locked[_forge_actor_id(state)] = true
	return locked

func request_safe_priority(target_key: String, props: Dictionary, state: RefCounted, party: Array) -> bool:
	return coordinator.request_player_priority(target_key, props, state, party, _locked_ids(state))

func anvil_stand_x(props: Dictionary) -> float:
	if props.has("anvil") and props["anvil"].visible:
		return clampf(float(props["anvil"].position.x) - 19.0, 24.0, 1200.0)
	return ANVIL_STAND_X

func _rest_x(state: RefCounted, props: Dictionary) -> float:
	if int(state.data.medical_camp_stage) >= 1 and props.has("medical_camp") and props["medical_camp"].visible:
		return float(props["medical_camp"].position.x)
	return COTTAGE_X

func step_party(delta: float, party: Array, state: RefCounted, props: Dictionary, enemies: Array, reduced_motion := false) -> void:
	if party.is_empty():
		return

	if priority_kind == "enemy" and (not is_instance_valid(priority_enemy) or not priority_enemy.alive):
		clear_priority()

	# Tier 0: Active Dungeon Raid — every living hero fights strictly by combat_role!
	if state.is_dungeon_phase():
		coordinator.clear_all()
		_resting_ids.clear()
		_heal_accums.clear()
		var living_any := false
		var front_x := 690.0
		var guarded := false
		for u: Variant in party:
			if is_instance_valid(u) and u.alive:
				living_any = true
				guarded = guarded or (u.holds_line and not u.incapacitated)
				front_x = maxf(front_x, u.position.x)
		if not living_any:
			mode = "FALL"
			forge_cycles_left = 0
			return
		mode = "FIGHT"
		for idx: int in party.size():
			var unit: Variant = party[idx]
			if not is_instance_valid(unit) or not unit.alive:
				continue
			var tgt: Node2D = null
			if idx == 0 and priority_kind == "enemy" and is_instance_valid(priority_enemy) and priority_enemy.alive:
				tgt = priority_enemy
			elif unit.is_assassin_role() and not unit.holds_line:
				# Do not run past an enemy already in reach to chase a distant low-HP target.
				tgt = _flank_enemy(unit.position.x, enemies, unit.MELEE_REACH if guarded else INF)
			else:
				tgt = _nearest_enemy(unit.position.x, enemies)
			if tgt != null:
				_do_role_combat(delta, unit, tgt, state)
			else:
				var march_x := DUNGEON_WATCH_X if unit.is_melee_role() or unit.holds_line else clampf(front_x - (30.0 if str(unit.combat_role) == "ranged_bow" else 56.0), 690.0, DUNGEON_WATCH_X - 24.0)
				if unit.move_toward_x(march_x, delta, 6.0):
					unit.face_x(march_x + 30.0)
		return

	# Tier 1: Individual Town SAFE Recovery & Medical Camp Beds (Town HQ ONLY; Expedition preserves injury!)
	var locked: Dictionary = {}
	var any_resting := false
	if state.is_in_town():
		var rest_x := _rest_x(state, props)
		for idx: int in party.size():
			var unit: Variant = party[idx]
			if not is_instance_valid(unit):
				continue
			var cid := str(unit.char_id)
			var c: Dictionary = state.character(cid)
			if c.is_empty():
				continue
			var cur_hp := int(c.hp)
			var max_hp := maxi(1, int(c.max_hp))
			var ratio := float(cur_hp) / float(max_hp)
			var is_incap := bool(c.status.get("incapacitated", false))
			var in_bed := bool(c.status.get("in_med_bed", false))
			var was_rest := bool(_resting_ids.get(cid, false))
			var pending_forge := forge_cycles_left > 0 and int(state.data.smithy_stage) >= 1 and cid == _forge_actor_id(state)
			var must_rest := is_incap or in_bed or ((not pending_forge) and (ratio < 0.30 or (was_rest and ratio < 0.92)))
			_resting_ids[cid] = must_rest

			if must_rest:
				any_resting = true
				locked[cid] = true
				coordinator.release_hero_task(cid)
				var bed_x := clampf(rest_x + float(idx - 1) * 16.0, 28.0, 1200.0)
				var at_rest := true
				if unit.alive:
					at_rest = unit.move_toward_x(bed_x, delta, 6.0)
				if at_rest or is_incap or in_bed:
					if unit.alive:
						unit.face_x(rest_x)
					var acc: float = float(_heal_accums.get(cid, 0.0)) + float(state.camp_regen_per_sec(cid)) * delta
					if acc >= 1.0:
						var whole := int(acc)
						acc -= float(whole)
						state.heal_character(cid, whole)
						unit.sync_from_character(state.character(cid), state.character_stats(cid))
					_heal_accums[cid] = acc
			elif cur_hp < max_hp:
				var acc: float = float(_heal_accums.get(cid, 0.0)) + float(state.camp_regen_per_sec(cid)) * 0.50 * delta
				if acc >= 1.0:
					var whole := int(acc)
					acc -= float(whole)
					state.heal_character(cid, whole)
					unit.sync_from_character(state.character(cid), state.character_stats(cid))
				_heal_accums[cid] = acc
			else:
				_heal_accums[cid] = 0.0

		# Also tick rapid healing for any reserve characters in Medical Camp beds (Town ONLY!)
		for bid: String in state.med_bed_ids():
			if not locked.has(bid):
				var acc: float = float(_heal_accums.get(bid, 0.0)) + float(state.camp_regen_per_sec(bid)) * delta
				if acc >= 1.0:
					var whole := int(acc)
					acc -= float(whole)
					state.heal_character(bid, whole)
				_heal_accums[bid] = acc
	else:
		_resting_ids.clear()
		_heal_accums.clear()

	# Tier 2: Manual Anvil Forge (Town HQ ONLY; locks lead hero only when not resting)
	var forging := false
	var forge_cid := _forge_actor_id(state)
	var forge_unit: Node2D = _find_unit(party, forge_cid)
	if state.is_in_town() and forge_cycles_left > 0 and int(state.data.smithy_stage) >= 1 and forge_unit != null and forge_unit.alive and not locked.has(forge_cid):
		forging = true
		locked[forge_cid] = true
		coordinator.release_hero_task(forge_cid)
		var stand_x := anvil_stand_x(props)
		if forge_unit.move_toward_x(stand_x, delta, 3.0):
			forge_unit.position.x = stand_x
			forge_unit.face_x(stand_x + 20.0)
			forge_unit.actor.play("idle")
			forge_timer += delta * 12.0
			var step_num := int(floor(forge_timer))
			var completed := step_num / 18
			if completed >= forge_cycles_left:
				forge_cycles_left = 0
				forge_cycle_idx = 14
				forging = false
				locked.erase(forge_cid)
			else:
				forge_cycle_idx = step_num % 18
				if forge_cycle_idx == 6 and _last_impact_cycle != completed:
					_last_impact_cycle = completed
					forge_impact.emit(stand_x + 16.0)

	# Tier 3-5: Shared SAFE Party Coordination for all unlocked living heroes
	coordinator.step_safe(delta, party, state, props, locked, reduced_motion)
	_sync_hud_mode(forging, any_resting, state)

func _sync_hud_mode(forging: bool, any_resting: bool, state: RefCounted) -> void:
	if forging:
		mode = "FORGE"
		active_task = "forge"
		return
	var lead_id: String = str(state.lead_character_id())
	var lead_task: Dictionary = coordinator.get_task(lead_id)
	if not lead_task.is_empty() and not bool(lead_task.get("is_ambient", false)):
		var pk := str(lead_task.get("kind", ""))
		mode = "BUILD" if pk == "build" else ("GATHER" if pk == "gather" else "PATROL")
		active_task = "%s:%s" % [pk, str(lead_task.get("target_key", ""))]
		return
	var has_build := false
	var has_gather := false
	for cid: String in coordinator.hero_tasks:
		var t: Dictionary = coordinator.hero_tasks[cid]
		if not bool(t.get("is_ambient", false)):
			if str(t.get("kind", "")) == "build":
				has_build = true
			elif str(t.get("kind", "")) == "gather":
				has_gather = true
	if has_build:
		mode = "BUILD"
	elif has_gather:
		mode = "GATHER"
	elif any_resting:
		mode = "REST"
	elif str(lead_task.get("kind", "")) == "train":
		mode = "TRAIN"
	elif str(lead_task.get("kind", "")) == "stage":
		mode = "STAGE"
	else:
		mode = "PATROL"
	active_task = "%s:%s" % [str(lead_task.get("kind", "")), str(lead_task.get("target_key", ""))] if not lead_task.is_empty() else ""

func _do_role_combat(delta: float, unit: Node2D, target: Node2D, state: RefCounted = null) -> void:
	var dist := absf(target.position.x - unit.position.x)
	unit.face_x(target.position.x)
	var skill_ready: bool = state != null and bool(state.can_cast_skill(str(unit.char_id)))
	if unit.is_ranged_role():
		var is_mage := str(unit.combat_role) == "ranged_magic"
		var ideal_back := 66.0 if is_mage else 44.0
		var min_safe := 46.0 if is_mage else 32.0
		var max_range := 142.0 if is_mage else 118.0
		if unit.holds_line:
			ideal_back = 20.0
			max_range = 35.0
		elif dist < min_safe:
			if skill_ready and state.data.get("cast_first", false) and unit.trigger_signature_skill():
				return
			var retreat_x := clampf(target.position.x - ideal_back if unit.position.x <= target.position.x else target.position.x + ideal_back, Balance.COMBAT_LEFT_X, Balance.COMBAT_RIGHT_X)
			# At a wall there is no room to kite. Allow attacks while pinned.
			if absf(retreat_x - unit.position.x) > 4.0:
				unit.move_toward_x(retreat_x, delta, 4.0)
				return
		if dist <= max_range:
			if skill_ready and unit.trigger_signature_skill():
				return
			if unit.can_shoot():
				unit.trigger_ranged()
			elif not unit.is_busy():
				unit.actor.play("idle")
			return
		var stand_x := target.position.x - ideal_back if unit.position.x < target.position.x else target.position.x + ideal_back
		unit.move_toward_x(stand_x, delta, 6.0)
		return
	var reach: float = unit.MELEE_REACH
	if skill_ready:
		var skill := Balance.Abilities.active(unit.class_id)
		if dist <= float(skill.get("engage", reach)) and unit.trigger_signature_skill():
			return
	if dist <= reach:
		unit.trigger_melee("combat")
		return
	var stop_x := clampf(target.position.x - 22.0 if unit.position.x < target.position.x else target.position.x + 22.0, Balance.COMBAT_LEFT_X, Balance.COMBAT_RIGHT_X)
	unit.move_toward_x(stop_x, delta, unit.MELEE_REACH - 22.0)

func _find_unit(party: Array, char_id: String) -> Node2D:
	for u: Variant in party:
		if is_instance_valid(u) and str(u.char_id) == char_id:
			return u
	return null

func _nearest_enemy(hero_x: float, enemies: Array) -> Node2D:
	var best: Node2D = null
	var best_dist := 1.0e9
	for candidate: Variant in enemies:
		if is_instance_valid(candidate) and candidate.alive:
			var d := absf(candidate.position.x - hero_x)
			if d < best_dist:
				best_dist = d
				best = candidate
	return best

func _flank_enemy(hero_x: float, enemies: Array, prefer_within := INF) -> Node2D:
	## Assassins prioritize the weakest living enemy (tie-breaking on backline furthest east).
	var best: Node2D = null
	var best_hp := 1_000_000_000
	var best_x := -1.0e9
	var best_dist := 1.0e9
	for candidate: Variant in enemies:
		if is_instance_valid(candidate) and candidate.alive:
			var chp := int(candidate.hp)
			var cx := float(candidate.position.x)
			var dist := absf(cx - hero_x)
			if best_dist <= prefer_within and dist > prefer_within:
				continue
			if (dist <= prefer_within and best_dist > prefer_within) or chp < best_hp or (chp == best_hp and (cx > best_x or (is_equal_approx(cx, best_x) and dist < best_dist))):
				best_hp = chp
				best_x = cx
				best_dist = dist
				best = candidate
	return best
