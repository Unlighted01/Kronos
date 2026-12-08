extends RefCounted
## Priority FSM for the auto-moving Soldier across SAFE & DUNGEON phases:
## Recover -> Forge -> Dungeon Combat -> Click Priority -> Build (4 Camp Buildings + Cottage) -> Gather -> Train/Watch.
const COTTAGE_X := 88.0
const ANVIL_STAND_X := 186.0
const TOWN_HALL_X := 296.0
const BARRACKS_X := 432.0
const DUMMY_STAND_X := 478.0
const MEDICAL_CAMP_X := 556.0
const SAFE_WATCH_X := 648.0
const DUNGEON_WATCH_X := 1050.0
const BUILD_SWINGS_REQUIRED := 3

var mode := "PATROL"
var priority_kind := ""
var priority_enemy: Node2D
var build_swings := 0
var forge_cycles_left := 0
var forge_timer := 0.0
var forge_cycle_idx := 14
var _last_impact_cycle := -1
var _heal_accum := 0.0
var _train_cd := 0.0

signal forge_impact(at_world_x: float)

func set_priority(kind: String, enemy: Node2D = null) -> void:
	priority_kind = kind
	priority_enemy = enemy

func clear_priority() -> void:
	priority_kind = ""
	priority_enemy = null

func queue_forge(cycles := 2) -> void:
	forge_cycles_left = maxi(forge_cycles_left, cycles)
	forge_timer = 0.0
	forge_cycle_idx = 0
	_last_impact_cycle = -1

func is_forging_active() -> bool:
	return mode == "FORGE" and forge_cycles_left > 0

func step(delta: float, hero: Node2D, state: RefCounted, props: Dictionary, enemies: Array) -> void:
	if not hero.alive:
		mode = "FALL"
		forge_cycles_left = 0
		return

	_train_cd = maxf(0.0, _train_cd - delta)

	# Priority 0: Urgent recovery (prefers Medical Camp when built for 2.5x faster regen)
	var hp_ratio := float(int(state.data.hero.hp)) / float(maxi(1, int(state.data.hero.max_hp)))
	if hp_ratio < 0.30 or (mode == "REST" and hp_ratio < 0.92):
		mode = "REST"
		clear_priority()
		forge_cycles_left = 0
		var rest_x := MEDICAL_CAMP_X if int(state.data.medical_camp_stage) >= 1 else COTTAGE_X
		if hero.move_toward_x(rest_x, delta, 6.0):
			_heal_accum += state.camp_regen_per_sec() * delta
			if _heal_accum >= 1.0:
				var whole := int(_heal_accum)
				_heal_accum -= float(whole)
				state.heal_hero(whole)
				hero.sync_hp(int(state.data.hero.hp), int(state.data.hero.max_hp))
		return
	_heal_accum = 0.0

	# Priority 1: Active Anvil forging animation (SAFE or between strikes)
	if forge_cycles_left > 0 and int(state.data.smithy_stage) >= 1:
		mode = "FORGE"
		if hero.move_toward_x(ANVIL_STAND_X, delta, 3.0):
			hero.position.x = ANVIL_STAND_X
			hero.face_x(ANVIL_STAND_X + 20.0)
			hero.actor.play("idle")
			forge_timer += delta * 12.0
			var step_num := int(floor(forge_timer))
			var completed := step_num / 18
			if completed >= forge_cycles_left:
				forge_cycles_left = 0
				forge_cycle_idx = 14
				mode = "PATROL"
				return
			forge_cycle_idx = step_num % 18
			if forge_cycle_idx == 6 and _last_impact_cycle != completed:
				_last_impact_cycle = completed
				forge_impact.emit(ANVIL_STAND_X + 16.0)
		return

	if priority_kind == "enemy" and (not is_instance_valid(priority_enemy) or not priority_enemy.alive):
		clear_priority()

	# Priority 2: Active Dungeon Raid combat takes precedence during DUNGEON PHASE
	if state.is_dungeon_phase():
		var target: Node2D = priority_enemy if (priority_kind == "enemy" and is_instance_valid(priority_enemy) and priority_enemy.alive) else _nearest_enemy(hero.position.x, enemies)
		if target != null:
			_do_combat(delta, hero, target)
			return
		mode = "FIGHT"
		hero.move_toward_x(DUNGEON_WATCH_X, delta, 6.0)
		return

	# Priority 3: Player click target in SAFE PHASE
	if priority_kind == "cottage":
		if state.can_build_cottage():
			_do_build(delta, hero, COTTAGE_X, COTTAGE_X - 24.0, "cottage")
			return
		clear_priority()
	elif priority_kind == "smithy":
		if state.can_build_smithy():
			_do_build(delta, hero, ANVIL_STAND_X, ANVIL_STAND_X - 18.0, "smithy")
			return
		clear_priority()
	elif priority_kind == "town_hall":
		if state.can_build_town_hall():
			_do_build(delta, hero, TOWN_HALL_X, TOWN_HALL_X - 8.0, "town_hall")
			return
		clear_priority()
	elif priority_kind == "barracks":
		if state.can_build_barracks():
			_do_build(delta, hero, BARRACKS_X, BARRACKS_X + 8.0, "barracks")
			return
		clear_priority()
	elif priority_kind == "medical_camp":
		if state.can_build_medical_camp():
			_do_build(delta, hero, MEDICAL_CAMP_X, MEDICAL_CAMP_X + 8.0, "medical_camp")
			return
		clear_priority()
	elif priority_kind in ["oak_1", "oak_2", "stone_deposit"]:
		var prop: Node2D = props.get(priority_kind)
		if prop != null and prop.is_harvestable():
			_do_gather(delta, hero, prop, priority_kind)
			return
		clear_priority()

	# Priority 4: Deterministic SAFE building order (Cottage 1 -> Blacksmith -> Town Hall -> Barracks -> Medical Camp -> Cottage 2..4)
	if int(state.data.cottage_stage) == 0 and state.can_build_cottage():
		_do_build(delta, hero, COTTAGE_X, COTTAGE_X - 24.0, "cottage")
		return
	if state.can_build_smithy():
		_do_build(delta, hero, ANVIL_STAND_X, ANVIL_STAND_X - 18.0, "smithy")
		return
	if state.can_build_town_hall():
		_do_build(delta, hero, TOWN_HALL_X, TOWN_HALL_X - 8.0, "town_hall")
		return
	if state.can_build_barracks():
		_do_build(delta, hero, BARRACKS_X, BARRACKS_X + 8.0, "barracks")
		return
	if state.can_build_medical_camp():
		_do_build(delta, hero, MEDICAL_CAMP_X, MEDICAL_CAMP_X + 8.0, "medical_camp")
		return
	if state.can_build_cottage():
		_do_build(delta, hero, COTTAGE_X, COTTAGE_X - 24.0, "cottage")
		return

	# Priority 5: Gather needed Wood or Stone for next SAFE goal
	var needed: String = state.needed_resource()
	if not needed.is_empty():
		var pick := _pick_resource_prop(needed, hero.position.x, props)
		if not pick.is_empty():
			_do_gather(delta, hero, props[pick], pick)
			return

	# Priority 6: Opportunistic stockpile gathering if any building remains unbuilt
	var camp_incomplete := (
		int(state.data.cottage_stage) < 4
		or int(state.data.smithy_stage) < 1
		or int(state.data.town_hall_stage) < 1
		or int(state.data.barracks_stage) < 1
		or int(state.data.medical_camp_stage) < 1
	)
	if camp_incomplete:
		for res_type: String in ["wood", "stone"]:
			var pick := _pick_resource_prop(res_type, hero.position.x, props)
			if not pick.is_empty():
				_do_gather(delta, hero, props[pick], pick)
				return

	# Priority 7: Barracks Training Dummy practice (if Barracks built) or Camp gate watch
	if int(state.data.barracks_stage) >= 1 and props.has("training_dummy") and props["training_dummy"].visible:
		mode = "TRAIN"
		if hero.move_toward_x(DUMMY_STAND_X, delta, 5.0):
			hero.face_x(props["training_dummy"].position.x)
			if _train_cd <= 0.0:
				hero.trigger_melee("train:dummy")
				_train_cd = 1.9
		return

	mode = "PATROL"
	hero.move_toward_x(SAFE_WATCH_X, delta, 6.0)

func _pick_resource_prop(res_type: String, hero_x: float, props: Dictionary) -> String:
	var candidates: Array = ["oak_1", "oak_2"] if res_type == "wood" else ["stone_deposit"]
	var best := ""
	var best_d := 1.0e9
	for key: String in candidates:
		var prop: Node2D = props.get(key)
		if prop != null and prop.is_harvestable():
			var d := absf(prop.position.x - hero_x)
			if d < best_d:
				best_d = d
				best = key
	return best

func _do_build(delta: float, hero: Node2D, stand_x: float, face_target_x: float, building_key: String) -> void:
	mode = "BUILD"
	if hero.move_toward_x(stand_x, delta, 6.0):
		hero.face_x(face_target_x)
		hero.trigger_melee("build:" + building_key)

func _do_gather(delta: float, hero: Node2D, prop: Node2D, prop_key: String) -> void:
	mode = "GATHER"
	var stand_x := prop.position.x - 18.0 if hero.position.x <= prop.position.x else prop.position.x + 18.0
	if hero.move_toward_x(stand_x, delta, 6.0):
		hero.face_x(prop.position.x)
		hero.trigger_melee("gather:" + prop_key)

func _do_combat(delta: float, hero: Node2D, target: Node2D) -> void:
	mode = "FIGHT"
	var dist := absf(target.position.x - hero.position.x)
	hero.face_x(target.position.x)
	if dist >= 56.0 and dist <= 108.0 and hero.can_shoot():
		hero.trigger_bow()
		return
	if dist <= hero.MELEE_REACH:
		hero.trigger_melee("combat")
		return
	var stop_x := target.position.x - 20.0 if hero.position.x < target.position.x else target.position.x + 20.0
	hero.move_toward_x(stop_x, delta, 4.0)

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
