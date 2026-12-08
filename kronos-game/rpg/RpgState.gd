extends RefCounted
## Durable RPG progression authority (M2): Safe/Dungeon two-phase loop, 4 Camp buildings,
## idempotent clear rewards, forge cap/sink, Barracks crit, Medical Camp regen & safe-aligned offline catch-up.
const Format = preload("res://core/StateFormat.gd")
const Balance = preload("res://rpg/RpgBalance.gd")

const COTTAGE_STAGE_NAMES := Balance.COTTAGE_STAGE_NAMES
const COTTAGE_COSTS := Balance.COTTAGE_COSTS
const SMITHY_COST := {"wood": 4, "stone": 3, "gold": 0}
const ENEMY_TABLE := Balance.ENEMY_TABLE

signal state_changed

var data: Dictionary
var writer: Callable
var read_only := false
var _rng := RandomNumberGenerator.new()

func _init(initial: Dictionary = {}, persist: Callable = Callable()) -> void:
	data = Format.fresh_rpg() if initial.is_empty() else initial.duplicate(true)
	writer = persist
	_rng.randomize()

func _commit(candidate: Dictionary) -> bool:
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
	return 40 + (int(data.hero.level) - 1) * 30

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
	return smithy_unlocked() and int(data.smithy_stage) < Format.MAX_SMITHY_STAGE and _can_afford(Balance.BUILDING_COSTS.smithy)

func town_hall_unlocked() -> bool:
	return int(data.smithy_stage) >= 1

func can_build_town_hall() -> bool:
	return town_hall_unlocked() and int(data.town_hall_stage) < Format.MAX_TOWN_HALL_STAGE and _can_afford(Balance.BUILDING_COSTS.town_hall)

func barracks_unlocked() -> bool:
	return int(data.town_hall_stage) >= 1

func can_build_barracks() -> bool:
	return barracks_unlocked() and int(data.barracks_stage) < Format.MAX_BARRACKS_STAGE and _can_afford(Balance.BUILDING_COSTS.barracks)

func medical_camp_unlocked() -> bool:
	return int(data.town_hall_stage) >= 1

func can_build_medical_camp() -> bool:
	return medical_camp_unlocked() and int(data.medical_camp_stage) < Format.MAX_MEDICAL_CAMP_STAGE and _can_afford(Balance.BUILDING_COSTS.medical_camp)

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
	var base := 8.0 + float(int(data.cottage_stage)) * 4.0
	return base * (Balance.MEDICAL_REGEN_MULT if int(data.medical_camp_stage) >= 1 else 1.0)

func total_kills() -> int:
	return int(data.kills.goblin) + int(data.kills.orc) + int(data.kills.blood_monster) + int(data.kills.demon)

func next_safe_goal() -> Dictionary:
	# Deterministic SAFE progression order:
	# Cottage 0->1 -> 1. Blacksmith -> 2. Town Hall -> 3. Barracks -> 4. Medical Camp -> Cottage 1->4 -> Forge
	var targets: Array[Dictionary] = []
	if int(data.cottage_stage) == 0:
		targets.append({"kind": "cottage", "name": "COTTAGE", "cost": next_cottage_cost()})
	elif int(data.smithy_stage) == 0:
		targets.append({"kind": "smithy", "name": "SMITHY", "cost": Balance.BUILDING_COSTS.smithy})
	elif int(data.town_hall_stage) == 0:
		targets.append({"kind": "town_hall", "name": "HALL", "cost": Balance.BUILDING_COSTS.town_hall})
	elif int(data.barracks_stage) == 0:
		targets.append({"kind": "barracks", "name": "BARRACKS", "cost": Balance.BUILDING_COSTS.barracks})
	elif int(data.medical_camp_stage) == 0:
		targets.append({"kind": "medical_camp", "name": "MED CAMP", "cost": Balance.BUILDING_COSTS.medical_camp})
	elif not next_cottage_cost().is_empty():
		targets.append({"kind": "cottage", "name": "COTTAGE", "cost": next_cottage_cost()})
	elif int(data.gear_level) < max_gear_level():
		targets.append({"kind": "forge", "name": "FORGE", "cost": forge_cost_spec()})

	if targets.is_empty():
		return {"kind": "ready", "label": "READY TO RAID", "need": "", "missing_wood": 0, "missing_stone": 0, "missing_gold": 0}
	var goal: Dictionary = targets[0]
	var cost: Dictionary = goal.cost
	var mw := maxi(0, int(cost.get("wood", 0)) - int(data.resources.wood))
	var ms := maxi(0, int(cost.get("stone", 0)) - int(data.resources.stone))
	var mg := maxi(0, int(cost.get("gold", 0)) - int(data.resources.gold))
	if mw > 0:
		return {"kind": goal.kind, "label": "NEED %dW -> %s" % [mw, goal.name], "need": "wood", "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
	if ms > 0:
		return {"kind": goal.kind, "label": "NEED %dS -> %s" % [ms, goal.name], "need": "stone", "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
	if mg > 0:
		return {"kind": goal.kind, "label": "RAID %dG -> %s" % [mg, goal.name], "need": "gold", "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
	return {"kind": goal.kind, "label": "BUILD %s" % goal.name if goal.kind != "forge" else "FORGE +GEAR", "need": "", "missing_wood": 0, "missing_stone": 0, "missing_gold": 0}

func needed_resource() -> String:
	var need := str(next_safe_goal().need)
	return need if need in ["wood", "stone"] else ""

func next_dungeon_spec() -> Dictionary:
	return Balance.dungeon_wave(int(data.dungeon_clears))

func start_dungeon() -> Dictionary:
	if not is_safe_phase():
		return {"ok": false}
	var next := data.duplicate(true)
	next.phase = "dungeon"
	var spec := Balance.dungeon_wave(int(next.dungeon_clears))
	next.wave = int(spec.dungeon_level)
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
	var spec := Balance.dungeon_wave(int(data.dungeon_clears))
	var bonus_gold := int(floor(float(int(spec.clear_gold)) * gold_multiplier()))
	var bonus_xp := int(spec.clear_xp)
	var next := data.duplicate(true)
	next.phase = "safe"
	next.dungeon_clears = mini(100000, int(next.dungeon_clears) + 1)
	next.last_clear_reward_id = clear_id
	next.wave = int(next.dungeon_clears) + 1
	next.resources.gold = mini(100000000, int(next.resources.gold) + bonus_gold)
	var leveled := _apply_xp(next, bonus_xp)
	if not _commit(next):
		return {"ok": false, "reason": "commit_failed"}
	return {"ok": true, "gold": bonus_gold, "xp": bonus_xp, "leveled": leveled, "clears": int(data.dungeon_clears)}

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
	while next.hero.xp >= 40 + (int(next.hero.level) - 1) * 30 and int(next.hero.level) < 999:
		next.hero.xp -= 40 + (int(next.hero.level) - 1) * 30
		next.hero.level = int(next.hero.level) + 1
		next.hero.max_hp = mini(100000, int(next.hero.max_hp) + 12)
		next.hero.hp = int(next.hero.max_hp)
		next.hero.atk = mini(10000, int(next.hero.atk) + 3)
		if int(next.hero.level) % 2 == 0:
			next.hero.def = mini(10000, int(next.hero.def) + 1)
		leveled = true
	return leveled

func award_kill(kind: String) -> Dictionary:
	if not ENEMY_TABLE.has(kind):
		return {"ok": false}
	var spec: Dictionary = ENEMY_TABLE[kind]
	var earned_gold := int(floor(float(int(spec.gold)) * gold_multiplier()))
	var next := data.duplicate(true)
	next.kills[kind] = mini(100000000, int(next.kills[kind]) + 1)
	next.resources.gold = mini(100000000, int(next.resources.gold) + earned_gold)
	var leveled := _apply_xp(next, int(spec.xp))
	var ok := _commit(next)
	return {"ok": ok, "xp": int(spec.xp), "gold": earned_gold, "leveled": leveled}

func apply_offline(seconds: float) -> Dictionary:
	# Safe-aligned 8h cap: Wood/Stone gathering always; passive Gold tax ONLY when Town Hall is built.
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
