extends SceneTree

const Combat = preload("res://rpg/CombatResolver.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Statuses = preload("res://rpg/StatusSystem.gd")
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
	_ticks()
	_volleys(world)
	_edges(world)
	_modifiers(world)
	app.lease.release()
	print("RPG_INTEGRITY_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _ticks() -> void:
	for id in ["burn", "bleed"]:
		for duration: float in [0.99, 1.0, 3.7, 4.0]:
			for frames: int in [1, 120, 240]:
				var status := Statuses.new()
				status.apply(id, duration, 5.0, "test")
				var count := 0
				for frame in frames:
					count += status.step(10.0 if frames == 1 else 4.0 / frames).size()
				check("%s %.2fs / %d frames got %d ticks" % [id, duration, frames, count], count == floori(duration))
				check("%s %.2fs expired / %d frames" % [id, duration, frames], not status.has(id) and status.step(2.0).is_empty())

func _edges(world: Node) -> void:
	var mage: Node = world._find_unit_by_id("founder_mage")
	var paladin: Node = world._find_unit_by_id("founder_paladin")
	var enemy: Node = world.enemies[0]
	mage.position.x = 640
	enemy.position.x = 690
	for frame in 120:
		enemy.step_ai(1.0 / 30, [mage])
		if enemy._pending_strike:
			break
	check("enemy can attack at left edge", enemy._pending_strike)
	enemy.position.x = 656
	world.brain._do_role_combat(1.0 / 30, mage, enemy)
	check("cornered mage fires", mage._pending_strike)
	mage.take_hit(-1, mage.hp - 1, 10)
	check("hero knockback stays in arena", mage.position.x == 640)
	enemy.position.x = 1220
	paladin.position.x = 1175
	for frame in 60:
		world.brain._do_role_combat(1.0 / 30, paladin, enemy)
		if paladin._pending_strike:
			break
	check("melee reaches right wall", paladin._pending_strike)

func _volleys(world: Node) -> void:
	var cid := "founder_ranger"
	var unit: Node = world._find_unit_by_id(cid)
	var enemy: Node = world.enemies[0]
	var state: RefCounted = world.state
	enemy.max_hp = 10000
	enemy.stats.armor = 0
	unit.position.x = 1140
	for skill in [false, true]:
		for critical in [false, true]:
			var label := "rain=%s crit=%s " % [skill, critical]
			enemy.hp = enemy.max_hp
			enemy.position.x = 1220
			enemy.statuses.clear_all()
			unit._action_context = "skill" if skill else "ranged_bow"
			state._rng.seed = 42
			for attempt in 32:
				world.projectiles.clear()
				state.character(cid).mp = 0
				if skill:
					state.gain_mana(cid, 10000)
				state._crit_streaks[cid] = 20
				world._on_unit_strike("attack04", 1.0, unit)
				if world.projectiles[0].crit == critical:
					break
			var count := 3 if skill else 1
			var first: Dictionary = world.projectiles[0]
			var real := 0
			var shared := true
			for shot: Dictionary in world.projectiles:
				shot.x = enemy.position.x
				if not shot.get("visual_only", false):
					real += 1
					shared = shared and shot.crit == critical and shot.raw_post_crit == first.raw_post_crit
			check(label + "projectile count", real == count and world.projectiles.size() == (3 if skill else 5))
			check(label + "one roll", shared and state.crit_miss_streak(cid) == (0 if critical else 21))
			check(label + "no mana on launch", state.character(cid).mp == 0)
			var rng_before := int(state._rng.state)
			world._step_projectiles(0.0)
			var expected := roundi(float(first.raw_post_crit)) + (count - 1) * roundi(float(first.raw_post_crit) * 1.15)
			check(label + "real damage and mark", enemy.max_hp - enemy.hp == expected and enemy.statuses.has("marked"))
			var reward := 0 if skill else (24 if critical else 16)
			check(label + "only basics earn mana", state.character(cid).mp == reward)
			check(label + "impact keeps RNG", state._rng.state == rng_before and world.projectiles.is_empty())
			world._step_projectiles(0.0)
			check(label + "no replay", enemy.max_hp - enemy.hp == expected and state.character(cid).mp == reward)

func _modifiers(world: Node) -> void:
	var ranger: Node = world._find_unit_by_id("founder_ranger")
	var enemy: Node = world.enemies[0]
	enemy.hp = 3000
	enemy.statuses.apply("armor_shred", 4, 12)
	enemy.statuses.apply("mres_shred", 4, 7)
	ranger.statuses.apply("weaken", 4, 0.15)
	var ctx: Dictionary = world._direct_hit_context(ranger, enemy, 18.0, true)
	check("target health", is_equal_approx(ctx.defender_hp_ratio, 0.3))
	check("magic shred", ctx.flat_shred == 25)
	check("physical shred", world._direct_hit_context(ranger, enemy, 10.0).flat_shred == 22)
	check("weaken and mark", is_equal_approx(ctx.damage_dealt_mult, 0.85) and is_equal_approx(ctx.dmg_taken_mult, 1.15))
	ctx.attacker_signatures = ["executioner"]
	var roll := {"damage_type": "magic", "raw_post_crit": 100.0}
	var low: Dictionary = Combat.resolve_impact(ctx, roll)
	ctx.defender_hp_ratio = Combat.SIG_EXECUTIONER_HP_RATIO
	check("executioner threshold", low.final_damage > Combat.resolve_impact(ctx, roll).final_damage)
	for cls in ["paladin", "mage", "ranger", "assassin"]:
		var cd := Balance.basic_attack_cd(cls)
		check(cls + " base", cd == Balance.CLASS_SPECS[cls].base_cd)
		check(cls + " slow floor", is_equal_approx(Combat.attack_cooldown(cd, 0.1), cd / 0.5))
		check(cls + " speed cap", is_equal_approx(Combat.attack_cooldown(cd, 5), cd / 2.5))
	ranger.statuses.apply("slow", 4, 0.25)
	ranger.attack_speed_mult = 2.0
	check("slowed skill", ranger.trigger_signature_skill() and is_equal_approx(ranger._bow_cd, 1.25 / 1.5))
	check("pending action blocks new strike", not ranger.trigger_ranged())
