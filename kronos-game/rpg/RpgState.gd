extends RefCounted
## Durable RPG progression authority (M3-A):
## Separates dungeon farming (selected_dungeon) from flexible stage unlocking (highest_dungeon_unlocked),
## enforces unique/upgradeable building caps & resource reservations, and keeps forging/raids player-controlled.
const Format = preload("res://core/StateFormat.gd")
const Balance = preload("res://rpg/RpgBalance.gd")

const COTTAGE_STAGE_NAMES := Balance.COTTAGE_STAGE_NAMES
const COTTAGE_COSTS := Balance.COTTAGE_COSTS
const SMITHY_COST := {"wood": 10, "stone": 7, "gold": 0}
const ENEMY_TABLE := Balance.ENEMY_TABLE

signal state_changed

var data: Dictionary
var writer: Callable
var read_only := false
var _rng := RandomNumberGenerator.new()

func _init(initial: Dictionary = {}, persist: Callable = Callable()) -> void:
	data = Format.fresh_rpg() if initial.is_empty() else initial.duplicate(true)
	data.current_progression_objective = str(compute_objective(data).id)
	writer = persist
	_rng.randomize()

func _commit(candidate: Dictionary) -> bool:
	candidate.highest_dungeon_unlocked = _compute_unlocked_stage(candidate)
	candidate.selected_dungeon = clampi(int(candidate.selected_dungeon), 1, int(candidate.highest_dungeon_unlocked))
	candidate.current_progression_objective = str(compute_objective(candidate).id)
	if read_only or not Format.valid_rpg(candidate):
		return false
	if writer.is_valid() and not writer.call(candidate):
		return false
	data = candidate
	state_changed.emit()
	return true

func is_safe_phase() -> bool:
	return str(data.get("phase", "safe")) == "safe"

func is_dungeon_phase() -> bool:
	return str(data.get("phase", "safe")) == "dungeon"

func xp_to_next() -> int:
	return Balance.xp_for_level(int(data.hero.level))

func _can_afford(cost: Dictionary) -> bool:
	return (
		int(data.resources.wood) >= int(cost.get("wood", 0))
		and int(data.resources.stone) >= int(cost.get("stone", 0))
		and int(data.resources.gold) >= int(cost.get("gold", 0))
	)

func _spend(next: Dictionary, cost: Dictionary) -> void:
	next.resources.wood = int(next.resources.wood) - int(cost.get("wood", 0))
	next.resources.stone = int(next.resources.stone) - int(cost.get("stone", 0))
	next.resources.gold = int(next.resources.gold) - int(cost.get("gold", 0))

func building_meta(key: String) -> Dictionary:
	return Balance.BUILDING_META.get(key, {})

func building_stage(key: String) -> int:
	match key:
		"cottage": return int(data.cottage_stage)
		"smithy": return int(data.smithy_stage)
		"town_hall": return int(data.town_hall_stage)
		"barracks": return int(data.barracks_stage)
		"medical_camp": return int(data.medical_camp_stage)
		_: return 0

func building_cost(key: String) -> Dictionary:
	if key == "cottage":
		return next_cottage_cost()
	return Balance.BUILDING_COSTS.get(key, {})

func next_cottage_cost() -> Dictionary:
	var stage := int(data.cottage_stage)
	if stage < 0 or stage >= COTTAGE_COSTS.size():
		return {}
	return COTTAGE_COSTS[stage]

func can_build_cottage() -> bool:
	var cost := next_cottage_cost()
	return not cost.is_empty() and _can_afford(cost)

func smithy_unlocked() -> bool:
	return int(data.cottage_stage) >= 1

func can_build_smithy() -> bool:
	return smithy_unlocked() and int(data.smithy_stage) < int(Balance.BUILDING_META.smithy.max_stage) and _can_afford(Balance.BUILDING_COSTS.smithy)

func town_hall_unlocked() -> bool:
	return int(data.smithy_stage) >= 1

func can_build_town_hall() -> bool:
	return town_hall_unlocked() and int(data.town_hall_stage) < int(Balance.BUILDING_META.town_hall.max_stage) and _can_afford(Balance.BUILDING_COSTS.town_hall)

func barracks_unlocked() -> bool:
	return int(data.town_hall_stage) >= 1

func can_build_barracks() -> bool:
	return barracks_unlocked() and int(data.barracks_stage) < int(Balance.BUILDING_META.barracks.max_stage) and _can_afford(Balance.BUILDING_COSTS.barracks)

func medical_camp_unlocked() -> bool:
	return int(data.town_hall_stage) >= 1

func can_build_medical_camp() -> bool:
	return medical_camp_unlocked() and int(data.medical_camp_stage) < int(Balance.BUILDING_META.medical_camp.max_stage) and _can_afford(Balance.BUILDING_COSTS.medical_camp)

func can_build(key: String) -> bool:
	match key:
		"cottage": return can_build_cottage()
		"smithy": return can_build_smithy()
		"town_hall": return can_build_town_hall()
		"barracks": return can_build_barracks()
		"medical_camp": return can_build_medical_camp()
		_: return false

func max_gear_level() -> int:
	return Balance.GEAR_CAP_TOWN_HALL if int(data.town_hall_stage) >= 1 else Balance.GEAR_CAP_BASE

func forge_cost_spec() -> Dictionary:
	return Balance.forge_cost(int(data.gear_level))

func forge_upgrade_cost() -> int:
	return int(forge_cost_spec().gold)

func can_forge_upgrade() -> bool:
	if int(data.smithy_stage) < 1 or int(data.gear_level) >= max_gear_level():
		return false
	return _can_afford(forge_cost_spec())

func effective_atk() -> int:
	return int(data.hero.atk) + (Balance.BARRACKS_ATK_BONUS if int(data.barracks_stage) >= 1 else 0)

func crit_chance() -> float:
	return Balance.BARRACKS_CRIT_CHANCE if int(data.barracks_stage) >= 1 else 0.0

func roll_hero_damage(is_bow := false, force_crit := -1) -> Dictionary:
	var base: int = maxi(1, int(round(float(effective_atk()) * (0.85 if is_bow else 1.0))))
	var is_crit := false
	if force_crit == 1:
		is_crit = true
	elif force_crit == 0:
		is_crit = false
	elif crit_chance() > 0.0:
		is_crit = _rng.randf() < crit_chance()
	var dmg: int = int(round(float(base) * Balance.BARRACKS_CRIT_MULT)) if is_crit else base
	return {"damage": maxi(1, dmg), "crit": is_crit}

func gold_multiplier() -> float:
	return Balance.TOWN_HALL_GOLD_MULT if int(data.town_hall_stage) >= 1 else 1.0

func camp_regen_per_sec() -> float:
	var base := Balance.REGEN_BASE + float(int(data.cottage_stage)) * Balance.REGEN_PER_COTTAGE
	return base * (Balance.MEDICAL_REGEN_MULT if int(data.medical_camp_stage) >= 1 else 1.0)

func total_kills() -> int:
	return int(data.kills.goblin) + int(data.kills.orc) + int(data.kills.blood_monster) + int(data.kills.demon)

func _compute_unlocked_stage(d: Dictionary) -> int:
	# Flexible OR prerequisites: buildings give strong edges while players keep freedom.
	var unlocked := clampi(int(d.get("highest_dungeon_unlocked", 1)), 1, Balance.MAX_STAGE_ID)
	var cleared := maxi(0, int(d.get("highest_dungeon_cleared", 0)))
	var lv := int(d.hero.level)
	var gear := int(d.gear_level)
	var hall := int(d.town_hall_stage)
	var brks := int(d.barracks_stage)
	var med := int(d.medical_camp_stage)

	if unlocked < 2 and cleared >= 1 and (gear >= 1 or lv >= 3):
		unlocked = 2
	if unlocked >= 2 and unlocked < 3 and cleared >= 2 and (hall >= 1 or gear >= 3 or lv >= 6):
		unlocked = 3
	if unlocked >= 3 and unlocked < 4 and cleared >= 3 and (brks >= 1 or med >= 1 or gear >= 5):
		unlocked = 4
	if unlocked >= 4 and cleared >= unlocked and unlocked < Balance.MAX_STAGE_ID:
		unlocked = mini(Balance.MAX_STAGE_ID, cleared + 1)
	return unlocked

func next_unlock_hint() -> String:
	var unlocked := int(data.highest_dungeon_unlocked)
	var cleared := int(data.highest_dungeon_cleared)
	if unlocked == 1:
		return "CLR D1 + G1/LV3" if cleared < 1 else "FORGE +1 OR LV3"
	if unlocked == 2:
		return "CLR D2 + HALL/G3" if cleared < 2 else "HALL/G3/LV6 -> D3"
	if unlocked == 3:
		return "CLR D3 + BRKS/MED" if cleared < 3 else "BRKS/MED/G5 -> D4"
	return "CLR %s -> +1" % Balance.stage_tag(unlocked)

func select_dungeon(stage_id: int) -> bool:
	if not is_safe_phase():
		return false
	var clamped := clampi(stage_id, 1, int(data.highest_dungeon_unlocked))
	if clamped != stage_id:
		return false
	if int(data.selected_dungeon) == clamped:
		return true
	var next := data.duplicate(true)
	next.selected_dungeon = clamped
	next.wave = clamped
	return _commit(next)

func cycle_selected_dungeon(delta_step: int) -> bool:
	if not is_safe_phase():
		return false
	var max_u := int(data.highest_dungeon_unlocked)
	if max_u <= 1:
		return false
	var cur := int(data.selected_dungeon)
	var target := ((cur - 1 + delta_step) % max_u + max_u) % max_u + 1
	return select_dungeon(target)

func compute_objective(d: Dictionary) -> Dictionary:
	# Deterministic early-chapter objective sequence; respects manual forging & manual raids.
	var obj_id := "ready_dungeon"
	var building := ""
	var title := "RAID"
	var cost: Dictionary = {}

	var c_stage := int(d.cottage_stage)
	if c_stage == 0:
		obj_id = "build:cottage_1"
		building = "cottage"
		title = "COTTAGE"
		cost = COTTAGE_COSTS[0]
	elif int(d.smithy_stage) == 0:
		obj_id = "build:smithy"
		building = "smithy"
		title = "SMITHY"
		cost = Balance.BUILDING_COSTS.smithy
	elif int(d.town_hall_stage) == 0:
		obj_id = "build:town_hall"
		building = "town_hall"
		title = "HALL"
		cost = Balance.BUILDING_COSTS.town_hall
	elif int(d.barracks_stage) == 0:
		obj_id = "build:barracks"
		building = "barracks"
		title = "BARRACKS"
		cost = Balance.BUILDING_COSTS.barracks
	elif int(d.medical_camp_stage) == 0:
		obj_id = "build:medical_camp"
		building = "medical_camp"
		title = "MED CAMP"
		cost = Balance.BUILDING_COSTS.medical_camp
	elif c_stage < Format.MAX_COTTAGE_STAGE:
		obj_id = "build:cottage_%d" % (c_stage + 1)
		building = "cottage"
		title = "COTTAGE"
		cost = COTTAGE_COSTS[c_stage]

	if building.is_empty():
		var can_f := int(d.smithy_stage) >= 1 and int(d.gear_level) < (Balance.GEAR_CAP_TOWN_HALL if int(d.town_hall_stage) >= 1 else Balance.GEAR_CAP_BASE)
		var fcost := Balance.forge_cost(int(d.gear_level))
		if can_f and int(d.resources.gold) >= int(fcost.gold) and int(d.resources.wood) >= int(fcost.wood) and int(d.resources.stone) >= int(fcost.stone):
			return {"id": "ready_forge", "kind": "forge", "building": "", "label": "FORGE +GEAR", "need": "", "cost": {}, "missing_wood": 0, "missing_stone": 0, "missing_gold": 0}
		return {"id": "ready_dungeon", "kind": "ready", "building": "", "label": "RAID %s" % Balance.stage_tag(int(d.selected_dungeon)), "need": "", "cost": {}, "missing_wood": 0, "missing_stone": 0, "missing_gold": 0}

	var mw := maxi(0, int(cost.get("wood", 0)) - int(d.resources.wood))
	var ms := maxi(0, int(cost.get("stone", 0)) - int(d.resources.stone))
	var mg := maxi(0, int(cost.get("gold", 0)) - int(d.resources.gold))
	if mw > 0:
		return {"id": obj_id, "kind": building, "building": building, "label": "NEED %dW -> %s" % [mw, title], "need": "wood", "cost": cost, "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
	if ms > 0:
		return {"id": obj_id, "kind": building, "building": building, "label": "NEED %dS -> %s" % [ms, title], "need": "stone", "cost": cost, "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
	if mg > 0:
		return {"id": obj_id, "kind": building, "building": building, "label": "RAID %dG -> %s" % [mg, title], "need": "gold", "cost": cost, "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
	return {"id": obj_id, "kind": building, "building": building, "label": "BUILD %s" % title, "need": "", "cost": cost, "missing_wood": 0, "missing_stone": 0, "missing_gold": 0}

func next_safe_goal() -> Dictionary:
	return compute_objective(data)

func reserved_resources() -> Dictionary:
	var obj := compute_objective(data)
	var cost: Dictionary = obj.get("cost", {})
	return {
		"wood": int(cost.get("wood", 0)),
		"stone": int(cost.get("stone", 0)),
		"gold": int(cost.get("gold", 0))
	}

func can_auto_build(building_key: String) -> bool:
	if not can_build(building_key):
		return false
	var obj := compute_objective(data)
	if str(obj.building) == building_key:
		return true
	# Do not steal resources reserved for a higher-priority progression objective!
	var res := reserved_resources()
	var cost := building_cost(building_key)
	return (
		int(data.resources.wood) - int(cost.get("wood", 0)) >= int(res.wood)
		and int(data.resources.stone) - int(cost.get("stone", 0)) >= int(res.stone)
		and int(data.resources.gold) - int(cost.get("gold", 0)) >= int(res.gold)
	)

func needed_resource() -> String:
	var need := str(next_safe_goal().need)
	return need if need in ["wood", "stone"] else ""

func next_dungeon_spec() -> Dictionary:
	return Balance.dungeon_stage(int(data.selected_dungeon))

func stage_clear_count(stage_id: int) -> int:
	return int(data.stage_clears.get(str(stage_id), 0))

func start_dungeon() -> Dictionary:
	if not is_safe_phase():
		return {"ok": false}
	var stage_id := clampi(int(data.selected_dungeon), 1, int(data.highest_dungeon_unlocked))
	var spec := Balance.dungeon_stage(stage_id)
	var next := data.duplicate(true)
	next.phase = "dungeon"
	next.selected_dungeon = stage_id
	next.wave = stage_id
	if not _commit(next):
		return {"ok": false}
	spec["ok"] = true
	spec["clear_id"] = int(data.dungeon_clears) + 1
	return spec

func complete_dungeon(clear_id: int) -> Dictionary:
	if not is_dungeon_phase():
		return {"ok": false, "reason": "not_in_dungeon"}
	if clear_id <= int(data.last_clear_reward_id):
		return {"ok": false, "reason": "duplicate_clear"}
	var stage_id := int(data.selected_dungeon)
	var spec := Balance.dungeon_stage(stage_id)
	var bonus_gold := int(floor(float(int(spec.clear_gold)) * gold_multiplier()))
	var bonus_xp := int(spec.clear_xp)
	var unlocked_before := int(data.highest_dungeon_unlocked)
	var next := data.duplicate(true)
	next.phase = "safe"
	next.dungeon_clears = mini(100000, int(next.dungeon_clears) + 1)
	next.last_clear_reward_id = clear_id
	next.highest_dungeon_cleared = maxi(int(next.highest_dungeon_cleared), stage_id)
	var key := str(stage_id)
	next.stage_clears[key] = mini(100000, int(next.stage_clears.get(key, 0)) + 1)
	next.resources.gold = mini(100000000, int(next.resources.gold) + bonus_gold)
	var leveled := _apply_xp(next, bonus_xp)
	if not _commit(next):
		return {"ok": false, "reason": "commit_failed"}
	var newly_unlocked := int(data.highest_dungeon_unlocked) > unlocked_before
	return {
		"ok": true,
		"stage_id": stage_id,
		"gold": bonus_gold,
		"xp": bonus_xp,
		"leveled": leveled,
		"clears": int(data.dungeon_clears),
		"unlocked_stage": int(data.highest_dungeon_unlocked) if newly_unlocked else 0
	}

func abort_dungeon() -> bool:
	if not is_dungeon_phase():
		return false
	var next := data.duplicate(true)
	next.phase = "safe"
	return _commit(next)

func pick_enemy_kind() -> String:
	var spec := next_dungeon_spec()
	var roster: Array = spec.roster
	return str(roster[total_kills() % roster.size()])

func add_resource(kind: String, amount: int) -> bool:
	if kind not in Format.RESOURCE_KEYS or amount <= 0:
		return false
	var next := data.duplicate(true)
	next.resources[kind] = mini(100000000, int(next.resources[kind]) + amount)
	return _commit(next)

func advance_cottage() -> bool:
	if not can_build_cottage():
		return false
	var cost := next_cottage_cost()
	var next := data.duplicate(true)
	_spend(next, cost)
	next.cottage_stage = mini(Format.MAX_COTTAGE_STAGE, int(next.cottage_stage) + 1)
	next.hero.max_hp = mini(100000, int(next.hero.max_hp) + 15)
	next.hero.hp = mini(int(next.hero.max_hp), int(next.hero.hp) + 25)
	return _commit(next)

func advance_smithy() -> bool:
	if not can_build_smithy():
		return false
	var next := data.duplicate(true)
	_spend(next, Balance.BUILDING_COSTS.smithy)
	next.smithy_stage = Format.MAX_SMITHY_STAGE
	next.hero.atk = mini(10000, int(next.hero.atk) + 2)
	next.hero.def = mini(10000, int(next.hero.def) + 1)
	return _commit(next)

func advance_town_hall() -> bool:
	if not can_build_town_hall():
		return false
	var next := data.duplicate(true)
	_spend(next, Balance.BUILDING_COSTS.town_hall)
	next.town_hall_stage = Format.MAX_TOWN_HALL_STAGE
	return _commit(next)

func advance_barracks() -> bool:
	if not can_build_barracks():
		return false
	var next := data.duplicate(true)
	_spend(next, Balance.BUILDING_COSTS.barracks)
	next.barracks_stage = Format.MAX_BARRACKS_STAGE
	return _commit(next)

func advance_medical_camp() -> bool:
	if not can_build_medical_camp():
		return false
	var next := data.duplicate(true)
	_spend(next, Balance.BUILDING_COSTS.medical_camp)
	next.medical_camp_stage = Format.MAX_MEDICAL_CAMP_STAGE
	next.hero.max_hp = mini(100000, int(next.hero.max_hp) + Balance.MEDICAL_MAX_HP_BONUS)
	next.hero.hp = mini(int(next.hero.max_hp), int(next.hero.hp) + Balance.MEDICAL_MAX_HP_BONUS)
	return _commit(next)

func forge_upgrade() -> bool:
	if not can_forge_upgrade():
		return false
	var cost := forge_cost_spec()
	var next := data.duplicate(true)
	_spend(next, cost)
	next.gear_level = mini(max_gear_level(), int(next.gear_level) + 1)
	next.hero.atk = mini(10000, int(next.hero.atk) + 3)
	next.hero.def = mini(10000, int(next.hero.def) + 1)
	return _commit(next)

func damage_hero(raw: int) -> int:
	var dealt := maxi(1, raw - int(data.hero.def))
	data.hero.hp = maxi(0, int(data.hero.hp) - dealt)
	state_changed.emit()
	return dealt

func heal_hero(amount: int) -> int:
	if amount <= 0:
		return 0
	var before := int(data.hero.hp)
	data.hero.hp = mini(int(data.hero.max_hp), before + amount)
	var gained := int(data.hero.hp) - before
	if gained > 0:
		state_changed.emit()
	return gained

func set_hero_x(x: float) -> void:
	data.hero.x = clampf(x, 0.0, Format.MAX_WORLD_X)

func respawn_hero() -> bool:
	var next := data.duplicate(true)
	next.phase = "safe"
	next.hero.x = 555.0 if int(next.medical_camp_stage) >= 1 else 136.0
	var pct := 0.85 if int(next.medical_camp_stage) >= 1 else 0.65
	next.hero.hp = maxi(1, int(round(float(next.hero.max_hp) * pct)))
	return _commit(next)

func _apply_xp(next: Dictionary, amount: int) -> bool:
	next.hero.xp = int(next.hero.xp) + amount
	var leveled := false
	while next.hero.xp >= Balance.xp_for_level(int(next.hero.level)) and int(next.hero.level) < 999:
		next.hero.xp -= Balance.xp_for_level(int(next.hero.level))
		next.hero.level = int(next.hero.level) + 1
		next.hero.max_hp = mini(100000, int(next.hero.max_hp) + Balance.LEVEL_HP_GAIN)
		var burst := int(round(float(int(next.hero.max_hp)) * Balance.LEVEL_HEAL_FRACTION))
		next.hero.hp = mini(int(next.hero.max_hp), int(next.hero.hp) + maxi(Balance.LEVEL_HP_GAIN, burst))
		next.hero.atk = mini(10000, int(next.hero.atk) + Balance.LEVEL_ATK_GAIN)
		if int(next.hero.level) % 2 == 0:
			next.hero.def = mini(10000, int(next.hero.def) + 1)
		leveled = true
	return leveled

func award_kill(kind: String, stage_gold_mult := 1.0) -> Dictionary:
	if not ENEMY_TABLE.has(kind):
		return {"ok": false}
	var spec: Dictionary = ENEMY_TABLE[kind]
	var kill_key := str(spec.get("kill_key", kind))
	var base_gold := float(int(spec.gold)) * stage_gold_mult
	var earned_gold := maxi(1, int(floor(base_gold * gold_multiplier())))
	var next := data.duplicate(true)
	if next.kills.has(kill_key):
		next.kills[kill_key] = mini(100000000, int(next.kills[kill_key]) + 1)
	next.resources.gold = mini(100000000, int(next.resources.gold) + earned_gold)
	var leveled := _apply_xp(next, int(spec.xp))
	var ok := _commit(next)
	return {"ok": ok, "xp": int(spec.xp), "gold": earned_gold, "leveled": leveled}

func apply_offline(seconds: float) -> Dictionary:
	# Safe-aligned 8h cap: Wood/Stone gathering always; passive Gold tax ONLY when Town Hall is built.
	# Never auto-clears or auto-unlocks dungeon stages while offline.
	var elapsed := clampf(seconds, 0.0, Format.MAX_CATCHUP_SECONDS)
	if elapsed < 30.0:
		return {"gold": 0, "wood": 0, "stone": 0}
	var minutes := int(elapsed / 60.0)
	var gold := mini(240, int(floor(float(minutes) * gold_multiplier()))) if int(data.town_hall_stage) >= 1 else 0
	var wood := mini(12, int(minutes / 10))
	var stone := mini(10, int(minutes / 12))
	data.phase = "safe"
	data.hero.hp = int(data.hero.max_hp)
	data.resources.gold = mini(100000000, int(data.resources.gold) + gold)
	data.resources.wood = mini(100000000, int(data.resources.wood) + wood)
	data.resources.stone = mini(100000000, int(data.resources.stone) + stone)
	state_changed.emit()
	return {"gold": gold, "wood": wood, "stone": stone}

func reset_run() -> bool:
	return _commit(Format.fresh_rpg())
