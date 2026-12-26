extends SceneTree

const Catalog = preload("res://rpg/ExpeditionCatalog.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const State = preload("res://rpg/RpgState.gd")

class Mob extends Node2D:
	var alive := true

class Arena extends "res://rpg/WorldStrip.gd":
	var waves := []
	func _spawn_enemy_unit(kind: String, elite: bool, boss: bool, _x := 0.0, hp := 1.0, atk := 1.0) -> void:
		var unit := Mob.new()
		add_child(unit)
		enemies.append(unit)
		_spawned_count += 1
		waves.append([kind, elite, boss, hp, atk])

var passed := 0
var total := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		push_error("FAIL " + label)

func _initialize() -> void:
	if preload("res://verification/TestFixture.gd").isolated_root().is_empty():
		quit(1)
		return
	for region in Catalog.REGION_ORDER:
		var previous_hp := 0
		var previous_atk := 0
		for stage in range(1, 6):
			var spec := Catalog.stage_spec(region, stage)
			var base := Balance.scaled_enemy_spec(spec.core_kind, spec.hp_mult, spec.atk_mult)
			check(spec.tag + " scaling", base.max_hp > previous_hp and base.atk >= previous_atk)
			previous_atk = base.atk
			previous_hp = base.max_hp
			check(spec.tag + " finale", spec.spawns_boss_at_end == (stage == 5) and spec.max_concurrent >= 2)
		_pressure(Catalog.stage_spec(region, 5))
		_pressure(Catalog.stage_spec(region, 1, 0, true))
	print("RPG_ENCOUNTER_TESTS ", passed, "/", total)
	quit(0 if passed == total else 1)

func _pressure(spec: Dictionary) -> void:
	var w := Arena.new()
	w.state = State.new()
	w.state.data.phase = "dungeon"
	w.combat_timed_mode = true
	w.combat_phase = 3
	w.combat_elapsed = spec.combat_duration
	w.combat_duration = spec.combat_duration
	w._dungeon_max_concurrent = spec.max_concurrent
	w._combat_core_kind = spec.core_kind
	w._combat_boss_kind = spec.boss_kind
	w._combat_elite_times.assign(spec.elite_times)
	w._combat_spawns_boss = true
	for i in spec.max_concurrent:
		w._spawn_enemy_unit(spec.core_kind, false, false)
	w._step_spawner(0.1)
	check(spec.tag + " defer", w.waves.size() == spec.max_concurrent and not w.combat_portal_sealed and w._combat_elite_times == spec.elite_times)
	var n: int = spec.elite_times.size()
	for i in n:
		w.enemies[i].alive = false
		w._step_spawner(0.1)
		check(spec.tag + " elite priority", w.waves.size() == spec.max_concurrent + i + 1 and w.waves[-1] == [spec.core_kind, true, false, 1.16, 1.12])
	w.enemies[n].alive = false
	w._step_spawner(0.1)
	check(spec.tag + " wait for escort", not w.combat_boss_spawned and not w.combat_portal_sealed and w.waves.size() == spec.max_concurrent + n)
	w.enemies[n + 1].alive = false
	w._step_spawner(0.1)
	check(spec.tag + " boss", w.combat_boss_spawned and w.combat_portal_sealed and w.waves[-2] == [spec.boss_kind, false, true, 1.0, 1.0])
	w._step_spawner(5.0)
	check(spec.tag + " one escort", w.waves.size() == spec.max_concurrent + n + 2 and w.waves[-1] == [spec.core_kind, false, false, 1.0, 1.0])
	w.free()
