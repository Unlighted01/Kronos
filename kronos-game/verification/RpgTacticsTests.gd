extends SceneTree

var total := 0
var failed := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if not ok:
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
	check("depart", world.request_depart_expedition("goblin_forest", 1, "balanced", true))
	check("raid", world.start_dungeon_raid())
	var party: Array = world.party_members()
	var tank: Node = party[0]
	var rear: Node = party[1]
	var far: Node = party[2]
	var mob: Node = world.enemies[0]
	mob.position.x = 950
	tank.position.x = 940
	rear.position.x = 775
	far.position.x = 774
	check("inclusive range and ignore unreachable", mob._pick_farthest_living(party) == rear)
	rear.incapacitated = true
	check("no downed selection", mob._pick_farthest_living(party) == tank)
	rear.incapacitated = false
	world._step_tactic(mob, party, 1.0)
	check("ordinary mob", mob.tactic_index == 0 and mob.tactic_target == "")
	mob.last_attack_clip = "attack04"
	world._on_enemy_strike(mob, tank, 1, -1.0)
	check("goblin mark", tank.statuses.has("marked"))
	tank.position.x = 940
	var elites := {"goblin": "SCOUT", "orc": "BANNER", "blood_monster": "HEX", "demon": "SUNDER"}
	for kind in elites:
		world._spawn_enemy_unit(kind, true, false, 950.0)
		var e: Node = world.enemies.back()
		rear.statuses.clear_all()
		tank.apply_shield(20, 3)
		var hp := int(tank.hp)
		check(kind + " identity", e.next_tactic() == elites[kind])
		world._step_tactic(e, party, 0.01)
		check(kind + " lock", e.tactic_target == (tank.char_id if kind in ["orc", "demon"] else rear.char_id))
		world._step_tactic(e, party, 0.79)
		check(kind + " windup", e.tactic_index == 0)
		world._step_tactic(e, party, 0.01)
		match kind:
			"goblin": check("marked", rear.statuses.has("marked"))
			"orc": check("support", mob.statuses.has("brace") and e.statuses.has("brace"))
			"blood_monster": check("hex", rear.statuses.has("weaken"))
			"demon": check("no shield overflow", tank.shield_hp == 13 and tank.hp == hp)
		world._step_tactic(e, party, 20.0)
		check(kind + " exactly once", e.next_tactic().is_empty() and e.tactic_index == 1)
	var bosses := {"goblin": ["HUNT", "AMBUSH"], "orc": ["RALLY", "CRUSH"], "blood_monster": ["CURSE", "DRAIN"], "demon_boss": ["BREAK", "INFERNO"]}
	for kind in bosses:
		world._spawn_enemy_unit(kind, false, true, 950.0)
		var boss: Node = world.enemies.back()
		boss.max_hp = 100
		boss.hp = 71
		world._step_tactic(boss, party, 1.0)
		check(kind + " wait above threshold", boss.tactic_target == "")
		for phase in 2:
			tank.statuses.clear_all()
			rear.statuses.clear_all()
			tank.apply_shield(20, 3)
			rear.apply_shield(20, 3)
			var move: String = bosses[kind][phase]
			check(move + " planned", boss.next_tactic() == move)
			boss.hp = 70 if phase == 0 else 35
			if phase == 1:
				world._step_tactic(boss, party, 1.99)
				check(move + " recovery", boss.tactic_target == "")
			world._step_tactic(boss, party, 0.01)
			check(move + " warning", boss.tactic_target != "" and boss.tactic_delay == 1.2)
			world._step_tactic(boss, party, 1.19)
			check(move + " still pending", boss.tactic_index == phase)
			world._step_tactic(boss, party, 0.01)
			check(move + " resolved", boss.tactic_index == phase + 1 and boss.tactic_target == "")
			match move:
				"HUNT": check(move, rear.statuses.has("marked"))
				"AMBUSH": check(move, rear.statuses.has("slow"))
				"RALLY": check(move, boss.statuses.has("brace"))
				"CRUSH": check(move, tank.statuses.armor_shred() == 12)
				"CURSE": check(move, rear.statuses.has("weaken"))
				"DRAIN": check(move, rear.shield_hp == 10 and rear.statuses.has("slow"))
				"BREAK": check(move, tank.shield_hp == 10 and tank.statuses.mres_shred() == 12)
				"INFERNO": check(move, rear.statuses.has("burn"))
		check(kind + " no repeat", boss.next_tactic().is_empty())
	mob.is_boss = true
	mob.hp = 1
	tank.statuses.clear_all()
	rear.statuses.clear_all()
	world._step_tactic(mob, party, 0.1)
	rear.position.x = 740
	world._step_tactic(mob, party, 5.0)
	check("out of range no redirect", mob.tactic_index == 1 and not tank.statuses.has("marked") and not rear.statuses.has("marked"))
	world._step_tactic(mob, party, 2.0)
	check("second phase waits for own warning", mob.tactic_target == tank.char_id and not tank.statuses.has("slow"))
	mob.apply_resolved_damage(5, 0.0)
	world._step_tactic(mob, party, 3.0)
	check("death cancels", mob.tactic_target == "" and not tank.statuses.has("slow"))
	app.lease.release()
	print("RPG_TACTICS_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)
