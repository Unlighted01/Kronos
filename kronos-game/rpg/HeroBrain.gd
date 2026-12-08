extends RefCounted
## Party Brain Facade (M3-A + M3-B):
## Tier 0: FALL / DUNGEON RAID (suspends SAFE tasks, runs strict 3-hero combat battle-line)
## Tier 1: Critical Recovery (REST at Medical Camp / Cottage when HP < 30% until >= 92%)
## Tier 2: Manual Anvil Forge (Paladin-only lock; Ranger & Mage stay free to cooperate!)
## Tier 3-5: SAFE PartyCoordinator (shared reservations, soft role preferences, anti-thrash, ambient fallbacks)
const Coordinator = preload("res://rpg/PartyCoordinator.gd")

const COTTAGE_X := Coordinator.COTTAGE_X
const ANVIL_STAND_X := Coordinator.ANVIL_STAND_X
const TOWN_HALL_X := Coordinator.TOWN_HALL_X
const BARRACKS_X := Coordinator.BARRACKS_X
const DUMMY_STAND_X := Coordinator.DUMMY_STAND_X
const MEDICAL_CAMP_X := Coordinator.MEDICAL_CAMP_X
const SAFE_WATCH_X := Coordinator.SAFE_WATCH_X
const DUNGEON_WATCH_X := 1050.0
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
var _heal_accum := 0.0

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

func _locked_ids(state: RefCounted) -> Dictionary:
	var locked: Dictionary = {}
	if forge_cycles_left > 0 and int(state.data.smithy_stage) >= 1:
		locked["paladin"] = true
	return locked

func request_safe_priority(target_key: String, props: Dictionary, state: RefCounted, party: Array) -> bool:
	return coordinator.request_player_priority(target_key, props, state, party, _locked_ids(state))

func step_party(delta: float, party: Array, state: RefCounted, props: Dictionary, enemies: Array, reduced_motion := false) -> void:
	if party.is_empty():
		return
	var leader: Node2D = party[0]
	if not is_instance_valid(leader) or not leader.alive:
		mode = "FALL"
		forge_cycles_left = 0
		coordinator.clear_all()
		for i: int in range(1, party.size()):
			if is_instance_valid(party[i]):
				party[i].actor.play("idle")
		return

	if priority_kind == "enemy" and (not is_instance_valid(priority_enemy) or not priority_enemy.alive):
		clear_priority()

	# Tier 0: Active Dungeon Raid — suspend SAFE reservations & run strict combat formation!
	if state.is_dungeon_phase():
		coordinator.clear_all()
		_heal_accum = 0.0
		var target: Node2D = priority_enemy if (priority_kind == "enemy" and is_instance_valid(priority_enemy) and priority_enemy.alive) else _nearest_enemy(leader.position.x, enemies)
		if target != null:
			_do_combat(delta, leader, target)
		else:
			mode = "FIGHT"
			leader.move_toward_x(DUNGEON_WATCH_X, delta, 6.0)
		for i: int in range(1, party.size()):
			_step_companion_combat(delta, party[i], leader, enemies, i - 1)
		return

	# Tier 1: Critical Party Health Recovery (prefers Medical Camp when built)
	var hp_ratio := float(int(state.data.hero.hp)) / float(maxi(1, int(state.data.hero.max_hp)))
	if hp_ratio < 0.30 or (mode == "REST" and hp_ratio < 0.92):
		mode = "REST"
		clear_priority()
		coordinator.clear_all()
		forge_cycles_left = 0
		var rest_x := MEDICAL_CAMP_X if int(state.data.medical_camp_stage) >= 1 else COTTAGE_X
		if leader.move_toward_x(rest_x, delta, 6.0):
			_heal_accum += state.camp_regen_per_sec() * delta
			if _heal_accum >= 1.0:
				var whole := int(_heal_accum)
				_heal_accum -= float(whole)
				state.heal_hero(whole)
				leader.sync_hp(int(state.data.hero.hp), int(state.data.hero.max_hp))
		# Gather companions calmly beside the leader during recovery
		for i: int in range(1, party.size()):
			var comp: Node2D = party[i]
			if is_instance_valid(comp) and comp.alive:
				var off := -22.0 if i == 1 else 22.0
				var cx := clampf(rest_x + off, 28.0, 1220.0)
				if comp.move_toward_x(cx, delta, 6.0):
					comp.face_x(rest_x)
		return
	_heal_accum = 0.0

	# Tier 2: Manual Anvil Forge (locks ONLY Paladin; Ranger & Mage keep cooperating!)
	var locked: Dictionary = {}
	var forging := false
	if forge_cycles_left > 0 and int(state.data.smithy_stage) >= 1:
		forging = true
		locked["paladin"] = true
		coordinator.release_hero_task("paladin")
		if leader.move_toward_x(ANVIL_STAND_X, delta, 3.0):
			leader.position.x = ANVIL_STAND_X
			leader.face_x(ANVIL_STAND_X + 20.0)
			leader.actor.play("idle")
			forge_timer += delta * 12.0
			var step_num := int(floor(forge_timer))
			var completed := step_num / 18
			if completed >= forge_cycles_left:
				forge_cycles_left = 0
				forge_cycle_idx = 14
				forging = false
				locked.erase("paladin")
			else:
				forge_cycle_idx = step_num % 18
				if forge_cycle_idx == 6 and _last_impact_cycle != completed:
					_last_impact_cycle = completed
					forge_impact.emit(ANVIL_STAND_X + 16.0)

	# Tier 3-5: Shared SAFE Party Coordination for all unlocked heroes
	coordinator.step_safe(delta, party, state, props, locked, reduced_motion)
	_sync_hud_mode(forging)

func _sync_hud_mode(forging: bool) -> void:
	if forging:
		mode = "FORGE"
		active_task = "forge"
		return
	var pal_task: Dictionary = coordinator.get_task("paladin")
	if not pal_task.is_empty() and not bool(pal_task.get("is_ambient", false)):
		var pk := str(pal_task.get("kind", ""))
		mode = "BUILD" if pk == "build" else ("GATHER" if pk == "gather" else "PATROL")
		active_task = "%s:%s" % [pk, str(pal_task.get("target_key", ""))]
		return
	# Reflect active party build/gather if companions are doing real work while Paladin is ambient
	var has_build := false
	var has_gather := false
	for hid: String in coordinator.hero_tasks:
		var t: Dictionary = coordinator.hero_tasks[hid]
		if not bool(t.get("is_ambient", false)):
			if str(t.get("kind", "")) == "build":
				has_build = true
			elif str(t.get("kind", "")) == "gather":
				has_gather = true
	if has_build:
		mode = "BUILD"
	elif has_gather:
		mode = "GATHER"
	elif str(pal_task.get("kind", "")) == "train":
		mode = "TRAIN"
	else:
		mode = "PATROL"
	active_task = "%s:%s" % [str(pal_task.get("kind", "")), str(pal_task.get("target_key", ""))] if not pal_task.is_empty() else ""

func _do_combat(delta: float, hero: Node2D, target: Node2D) -> void:
	mode = "FIGHT"
	var dist := absf(target.position.x - hero.position.x)
	hero.face_x(target.position.x)
	# Strict role boundary: Paladin (melee) never shoots; ranged roles never swing melee in combat!
	if hero.is_ranged_role():
		var min_range := 42.0 if str(hero.combat_role) == "ranged_bow" else 62.0
		var max_range := 112.0 if str(hero.combat_role) == "ranged_bow" else 138.0
		if dist < min_range:
			var retreat_dir := -1.0 if hero.position.x <= target.position.x else 1.0
			hero.move_toward_x(clampf(hero.position.x + retreat_dir * 26.0, 24.0, 1220.0), delta, 4.0)
			return
		if dist <= max_range:
			if hero.can_shoot():
				hero.trigger_ranged()
			else:
				hero.actor.play("idle")
			return
		var approach_x := target.position.x - (min_range + 16.0) if hero.position.x < target.position.x else target.position.x + (min_range + 16.0)
		hero.move_toward_x(approach_x, delta, 6.0)
		return
	if dist <= hero.MELEE_REACH:
		hero.trigger_melee("combat")
		return
	var stop_x := target.position.x - 20.0 if hero.position.x < target.position.x else target.position.x + 20.0
	hero.move_toward_x(stop_x, delta, 4.0)

func _step_companion_combat(delta: float, comp: Node2D, leader: Node2D, enemies: Array, slot_idx: int) -> void:
	if not is_instance_valid(comp) or not comp.alive:
		return
	var target := _nearest_enemy(leader.position.x, enemies)
	if target != null:
		var dist := absf(target.position.x - comp.position.x)
		var is_mage: bool = str(comp.combat_role) == "ranged_magic"
		var ideal_back := 66.0 if is_mage else 44.0
		var min_safe := 46.0 if is_mage else 32.0
		var max_range := 142.0 if is_mage else 118.0
		comp.face_x(target.position.x)
		if dist < min_safe:
			var retreat_x := clampf(target.position.x - ideal_back if comp.position.x <= target.position.x else target.position.x + ideal_back, 40.0, 1220.0)
			comp.move_toward_x(retreat_x, delta, 4.0)
			return
		if dist <= max_range:
			if comp.can_shoot():
				comp.trigger_ranged()
			elif not comp.is_busy():
				comp.actor.play("idle")
			return
		var stand_x := target.position.x - ideal_back if comp.position.x < target.position.x else target.position.x + ideal_back
		comp.move_toward_x(stand_x, delta, 6.0)
		return
	var march_offset := -28.0 if slot_idx == 0 else -54.0
	if comp.move_toward_x(clampf(leader.position.x + march_offset, 28.0, 1220.0), delta, 6.0):
		comp.face_x(leader.position.x + 30.0)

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
