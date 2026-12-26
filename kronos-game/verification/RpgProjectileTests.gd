extends SceneTree
const Combat = preload("res://rpg/CombatResolver.gd")
var total := 0
var failed := 0

func check(label: String, passed: bool) -> void:
	total += 1
	if not passed:
		failed += 1
		push_error("FAIL " + label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var path := preload("res://verification/TestFixture.gd").isolated_root()
	if path.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(path)
	var app := preload("res://Main.gd").new()
	root.add_child(app)
	app.presentation.process_mode = Node.PROCESS_MODE_DISABLED
	var world := app.presentation.world
	check("departure", world.request_depart_expedition("goblin_forest", 1, "balanced", true))
	check("raid", world.start_dungeon_raid())
	for critical in [false, true]:
		_runtime(world, "founder_ranger", false, critical)
		_runtime(world, "founder_mage", false, critical)
		_runtime(world, "founder_ranger", true, critical)
		for dtype in ["physical", "magic"]:
			for defense in [0, 100, 400]:
				for pen in [0.0, 0.45]:
					for shred in [0, 20]:
						for sunder in [false, true]:
							_compare(dtype, critical, defense, pen, shred, sunder)
	app.lease.release()
	print("RPG_PROJECTILE_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _runtime(world: Node, cid: String, skill: bool, critical: bool) -> void:
	var unit: Node = world._find_unit_by_id(cid)
	var enemy: Node = world.enemies[0]
	var state: RefCounted = world.state
	var magic := cid == "founder_mage"
	var label := cid + (" skill" if skill else " basic") + (" critical" if critical else " normal")
	enemy.stats.armor = 0
	enemy.stats.mres = 0
	enemy.max_hp = 10000
	enemy.hp = 10000
	enemy.statuses.clear_all()
	unit._action_context = "skill" if skill else ("ranged_magic" if magic else "ranged_bow")
	state.gain_mana(cid, 10000)
	state._rng.seed = 42
	for attempt in 32:
		world.projectiles.clear()
		state.gain_mana(cid, 10000)
		state._crit_streaks[cid] = 20
		world._on_unit_strike("attack01", 1.0, unit)
		if world.projectiles[0].crit == critical:
			break
	var p: Dictionary = world.projectiles[0]
	check(label + " launch", p.crit == critical and world.projectiles.size() == (3 if skill else 1))
	var pen := float(p.magic_pen if magic else p.armor_pen)
	var stats: Dictionary = state.character_stats(cid)
	check(label + " base pen", is_equal_approx(pen, float(stats.magic_pen if magic else stats.armor_pen) + (0.25 if skill else 0.0)))
	# Only the selected arrow connects. Change target defenses after launch.
	world.projectiles.clear()
	p.x = enemy.position.x
	world.projectiles.append(p)
	enemy.stats["mres" if magic else "armor"] = 120
	enemy.statuses.apply("mres_shred" if magic else "armor_shred", 4.0, 20.0)
	var expected := roundi(float(p.raw_post_crit) * 100.0 / (100.0 + 100.0 * (1.0 - minf(0.5, pen + (0.10 if critical else 0.0)))))
	var rng_before := int(state._rng.state)
	world._step_projectiles(0.0)
	check(label + " damage expected %d got %d" % [expected, 10000 - enemy.hp], 10000 - enemy.hp == expected)
	check(label + " no reroll", state._rng.state == rng_before and state.crit_miss_streak(cid) == (0 if critical else 21) and world.projectiles.is_empty())


func _compare(dtype: String, critical: bool, defense: int, pen: float, shred: int, sunder: bool) -> void:
	var label := str([dtype, critical, defense, pen, shred, sunder])
	var attack := {"patk": 100, "mpow": 100, "crit_dmg": 1.75,
		"armor_pen": pen if dtype == "physical" else 0.33,
		"magic_pen": pen if dtype == "magic" else 0.33,
		"signatures": ["sunder_edge"] if sunder else []}
	var ctx := {"attacker_stats": attack, "damage_type": dtype,
		"force_crit": int(critical), "skill_coeff": 1.25, "apply_variance": false}
	var launch := Combat.resolve_hit(ctx)
	ctx.defender_stats = {"armor": defense if dtype == "physical" else 7, "mres": defense if dtype == "magic" else 7}
	ctx.flat_shred = shred
	var direct := Combat.resolve_hit(ctx)
	var impact := Combat.resolve_impact({"defender_stats": ctx.defender_stats, "flat_shred": shred,
		"armor_pen": attack.armor_pen, "magic_pen": attack.magic_pen, "attacker_signatures": attack.signatures}, launch)
	var used := minf(0.5, pen + (0.10 if critical else 0.0) + (0.08 if sunder and defense > 40 else 0.0))
	var effective := maxi(0, defense - shred) * (1.0 - used)
	var raw := 125.0 * (1.75 if critical else 1.0)
	check(label + " parity", impact == direct)
	check(label + " defense", is_equal_approx(impact.penetration_used, used) and is_equal_approx(impact.effective_defense, effective))
	check(label + " damage", impact.crit == critical and impact.raw_post_crit == raw and impact.final_damage == roundi(raw * 100.0 / (100.0 + effective)))
