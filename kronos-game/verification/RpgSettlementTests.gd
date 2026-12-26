extends SceneTree
const Format = preload("res://core/StateFormat.gd")
const State = preload("res://rpg/RpgState.gd")
const Faults = preload("res://verification/PersistenceFaults.gd")
var app: Node
var world: Node
var repo: Faults
var total := 0
var failed := 0

func check(label: String, passed: bool) -> void:
	total += 1
	if not passed:
		failed += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	_run.call_deferred()

func _setup() -> void:
	app.rpg.reset_run()
	app.rpg._rng.seed = 321
	world.reset_world()
	world.request_depart_expedition("goblin_forest", 1, "balanced", true)
	app.rpg.data.expedition_cargo = {"wood": 5, "stone": 3}
	app.rpg.data.expedition_satchel = {"goblin_fang": 3}
	check("raid starts", world.start_dungeon_raid())

func _lethal() -> void:
	for unit in world.party_members():
		world._apply_damage_to_hero(unit, 99999, 0.0, "true")

func _run() -> void:
	var path := preload("res://verification/TestFixture.gd").isolated_root()
	if path.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(path)
	app = load("res://Main.gd").new()
	root.add_child(app)
	app.presentation.process_mode = Node.PROCESS_MODE_DISABLED
	world = app.presentation.world
	repo = Faults.new(app.repository.directory)
	repo.lease = app.lease
	app.repository = repo
	_test_outcomes()
	_test_retries()
	_test_events()
	_test_banks()
	print("RPG_SETTLEMENT_TESTS ", total - failed, "/", total)
	app.lease.release()
	quit(1 if failed else 0)

func _paid(wipe: bool) -> bool:
	var d: Dictionary = app.rpg.data
	return app.rpg.is_in_town() and app.rpg.cargo_total() == 0 and app.rpg.satchel_total() == 0 and int(d.resources.wood) == (2 if wipe else 5) and int(d.resources.stone) == (1 if wipe else 3) and int(d.materials.get("goblin_fang", 0)) == (1 if wipe else 3) and int(d.dungeon_clears) == 0 and app.rpg.any_active_alive()

func _test_outcomes() -> void:
	_setup()
	var unit: Node = world.hero
	world._apply_damage_to_hero(unit, 99999, 0.0, "true")
	app.presentation._on_return_to_town()
	check("one casualty permits full extraction", _paid(false))
	check("duplicate return ignored", not world.request_return_to_town(true).ok and _paid(false))
	for delay in [0.0, 0.4, 0.9]:
		for action in ["return", "abort"]:
			_setup()
			_lethal()
			for hero in world.party_members():
				hero.tick_timers(delay)
			if action == "return":
				app.presentation._on_return_to_town()
			else:
				app.presentation._on_abort_raid_requested()
			check("%s at %s seconds settles wipe" % [action, delay], _paid(true))
			world._on_hero_death_finished(world.hero)
			world.request_return_to_town(true)
			check("duplicate death and extraction ignored", _paid(true))
	_setup()
	_lethal()
	check("lethal state rejects victory", not app.rpg.complete_dungeon(world._dungeon_clear_id).ok)
	check("state abort settles wipe", app.rpg.abort_dungeon() and _paid(true) and not app.rpg.return_to_town().ok)
	_setup()
	# Last enemy dies in the AI pass while an enemy projectile strikes the last hero.
	for h in world.companions:
		world._apply_damage_to_hero(h, 99999, 0.0, "true")
	world.combat_portal_sealed = true
	var enemy: Node = world.enemies[0]
	enemy.apply_resolved_damage(99999, 1.0)
	enemy._death_timer = 0.001
	world.projectiles.append({"team":"enemy", "x":world.hero.position.x, "y":50.0, "dir":1.0, "speed":0.0, "life":1.0, "damage":99999, "damage_type":"true"})
	world.step_simulation(0.033)
	check("simultaneous deaths prevent clear", app.rpg.wipe_due() and app.rpg.pending_return_clears() == 0)
	world.step_simulation(0.033)
	check("tie evacuates party without clear", app.rpg.is_in_town() and app.rpg.data.dungeon_clears == 0 and app.rpg.data.resources.wood == 2)

func _retry_key() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_R
	event.pressed = true
	app.presentation.handle_key(event)

func _test_retries() -> void:
	for fault in ["write", "promote", "unavailable"]:
		for wipe in [false, true]:
			_setup()
			world.projectiles.append({"marker":1})
			var enemy: Node = world.enemies[0]
			if wipe:
				_lethal()
			var before: Dictionary = app.rpg.data.duplicate(true)
			repo.failure = fault
			check("failed return " + fault, not world.request_return_to_town(true).ok)
			world.step_simulation(1.0)
			check("state and encounter retained", app._save_failed and before == app.rpg.data and enemy in world.enemies and world.projectiles.size() == 1 and app.rpg.pending_outcome() == "return")
			repo.failure = ""
			_retry_key()
			check("R retries original payout", not app._save_failed and _paid(wipe) and world.enemies.is_empty() and world.projectiles.is_empty())
			var restored := State.new(repo.load_state(1000).state.rpg)
			check("reloaded return cannot repeat", not restored.return_to_town().ok and restored.cargo_total() == 0 and int(restored.data.resources.wood) == (2 if wipe else 5))
	_setup()
	repo.failure = "write"
	check("abort failure preserves encounter", not world.abort_dungeon_raid() and not world.enemies.is_empty())
	repo.failure = ""
	_retry_key()
	check("abort retry leaves safe exploration", app.rpg.is_safe_phase() and app.rpg.is_in_expedition() and app.rpg.cargo_total() == 8)
	_setup()
	world.abort_dungeon_raid()
	world.farm_active = true
	world.farm_timer = 0.001
	repo.failure = "write"
	world.step_simulation(0.033)
	check("failed auto breach retains transition", world._breach_pending and world.farm_active and app.rpg.is_safe_phase())
	repo.failure = ""
	_retry_key()
	check("retry starts combat once", not world._breach_pending and app.rpg.is_dungeon_phase() and world.enemies.size() == 1)

func _test_events() -> void:
	_setup()
	var old := int(world._dungeon_clear_id)
	var stale: Node = world.enemies[0]
	world.abort_dungeon_raid()
	world.start_dungeon_raid()
	world._on_enemy_died(stale)
	check("stale death, clear, abort and return ignored", world.combat_kills == 0 and not app.rpg.complete_dungeon(old).ok and not world.abort_dungeon_raid(old) and not world.request_return_to_town(true, old).ok)
	var enemy: Node = world.enemies[0]
	enemy.apply_resolved_damage(99999, 1.0)
	repo.failure = "write"
	world._on_enemy_died(enemy)
	check("kill waits for save", world.combat_kills == 0 and enemy in world.enemies and app.rpg.pending_outcome() == "kill")
	repo.failure = ""
	_retry_key()
	var gold := int(app.rpg.data.resources.gold)
	world._on_enemy_died(enemy)
	check("kill reward once", gold > 0 and app.rpg.data.resources.gold == gold and world.combat_kills == 1)
	world.combat_portal_sealed = true
	repo.failure = "promote"
	world.step_simulation(0.033)
	check("failed clear remains unbanked", app.rpg.pending_outcome() == "clear" and app.rpg.pending_return_clears() == 0)
	repo.failure = ""
	_retry_key()
	world._finalize_dungeon_clear()
	check("retry and duplicate clear bank once", app.rpg.pending_return_clears() == 1 and int(app.rpg.data.dungeon_clears) == 1)
	app.rpg.data.outbreak.gauge = preload("res://rpg/RpgBalance.gd").OUTBREAK_GAUGE_MAX
	check("outbreak starts", world.start_dungeon_raid(true) and app.rpg.is_outbreak_active())
	check("abort clears outbreak", world.abort_dungeon_raid() and not app.rpg.is_outbreak_active())

func _test_banks() -> void:
	var r: RefCounted = app.rpg
	r.reset_run()
	r.add_resource("wood", 120)
	r.add_resource("stone", 100)
	r.add_resource("gold", 2000)
	r.advance_cottage()
	r.advance_smithy("plot_1")
	r.advance_town_hall("plot_2")
	r.advance_barracks("plot_3")
	r.advance_tavern("plot_4")
	r.approve_build("plot_0", "cottage")
	r.break_ground("plot_0")
	r.data.tavern_clear_counter = 2
	var civ := preload("res://rpg/CharacterGenerator.gd").generate_civilian("civ_test", 7777)
	civ.assignment = "reserve"
	civ.party_slot = -1
	r.data.characters["civ_test"] = civ
	if not r.start_training("civ_test", "mage"):
		check("trainee enrolled", false)
		return
	check("trainee enrolled", true)
	r.enter_expedition()
	for i in 2:
		var raid: Dictionary = r.start_dungeon()
		check("bank earlier stage", raid.ok and r.complete_dungeon(raid.clear_id).ok)
	r.start_dungeon()
	for cid in r.active_party_ids():
		r.damage_character(cid, 99999, "true")
	var index := int(r.data.wares.refresh_index)
	repo.failure = "promote"
	check("service progress withheld", not r.return_to_town().ok and r.pending_return_clears() == 2 and r.tavern_visitors().is_empty() and int(r.data.cottage_stage) == 1)
	repo.failure = ""
	var receipt: Dictionary = r.return_to_town()
	check("wipe honors only earlier clears", receipt.ok and receipt.is_wipe and receipt.applied_clears == 2 and r.data.dungeon_clears == 2)
	check("services settled together", r.data.cottage_stage == 2 and r.character("civ_test").class_id == "mage" and r.tavern_visitors().size() == 1 and r.data.wares.refresh_index == index + 1)
	var reload := State.new(repo.load_state(1000).state.rpg)
	check("no service replay", not reload.return_to_town().ok and reload.pending_return_clears() == 0 and reload.data.wares.refresh_index == index + 1 and reload.tavern_visitors().size() == 1 and reload.data.cottage_stage == 2)
