extends SceneTree
const Snapshot = preload("res://rpg/TraySnapshot.gd")
const Faults = preload("res://verification/PersistenceFaults.gd")
const Balance = preload("res://rpg/RpgBalance.gd")

class TestApp extends "res://Main.gd":
	var now := 0
	var quit_called := false
	func _quit_tree() -> void:
		quit_called = true
	func _ticks() -> int:
		return now
	func _wall_time() -> int:
		return 1700000000 + int(now / 1000)

var app: TestApp
var world: Node
var total := 0
var failed := 0
var cycles := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	_run.call_deferred()

func _boot(now := 0) -> void:
	app = TestApp.new()
	app.now = now
	root.add_child(app)
	app.presentation.process_mode = Node.PROCESS_MODE_DISABLED
	world = app.presentation.world

func _run() -> void:
	var path := preload("res://verification/TestFixture.gd").isolated_root()
	if path.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(path)
	_boot()
	check("new profile defaults to 1x", app.shell.companion.size == Vector2i(360, 162))
	app._change_scale(1.0)
	app._action("quick_menu")
	app.presentation.hud._handle_settings_click(preload("res://rpg/RpgHud.gd").BTN_SCALE_2.get_center())
	check("medium settings", app.shell.companion.size == Vector2i(400, 300) and app.presentation.hud.ui_scale == 2.0)
	var anchor := app.shell.strip_screen_position()
	app.shell.set_panel_layout(96, 2.0, 1)
	check("medium dropup anchor", app.shell.strip_screen_position() == anchor and app.shell.strip_screen_offset_y() == 120)
	app._action("escape")
	app._action("expanded")
	check("medium expanded", app.shell.companion.size == Vector2i(400, 360))
	app._action("compact")
	check("medium compact", app.shell.companion.size == Vector2i(400, 180))
	for duration in [5, 29, 30, 300]:
		await _town(duration)
		await _farm(duration)
		await _combat(duration, false)
		await _combat(duration, true)
		await _portals(duration)
		await _death(duration)
	await _town(36000)
	var town_control := preload("res://rpg/RpgState.gd").new(app.rpg.data)
	town_control.apply_offline(300)
	var elapsed := float(app.world.state.elapsed_world_seconds)
	app._action("inactive")
	await process_frame
	app.now += 150000
	app._action("save")
	app.now += 150000
	app._action("quit")
	var now := app.now
	app.free()
	_boot(now)
	check("medium survives restart", app.shell.ui_scale == 2.0 and app.shell.companion.size == Vector2i(400, 180))
	check("hidden town quit counts full interval", float(app.world.state.elapsed_world_seconds) == elapsed + 300 and JSON.parse_string(JSON.stringify(app.rpg.data)) == JSON.parse_string(JSON.stringify(town_control.data)))
	await _warning_layout()
	await _failures()
	await _control()
	for phase in ["farm", "combat", "wipe", "victory", "outbreak"]:
		await _restart(phase)
	check("at least 20 full cycles", cycles >= 20)
	print("RPG_SUSPENSION_TESTS ", total - failed, "/", total)
	app.lease.release()
	quit(1 if failed else 0)

func _reset() -> void:
	app.rpg.reset_run()
	app.rpg._rng.seed = 104
	world.reset_world()

func _depart() -> void:
	_reset()
	check("expedition starts", world.request_depart_expedition("goblin_forest", 1, "balanced", true))

func _plain(value: Variant) -> bool:
	if value is Object or value is Callable or value is Signal or value is RID:
		return false
	if value is Dictionary:
		return _plain(value.keys()) and _plain(value.values())
	if value is Array:
		for item in value:
			if not _plain(item):
				return false
	return true

func _cycle(seconds: int, town := false) -> void:
	var label := "cycle %d (%ds)" % [cycles, seconds]
	var old: WeakRef = weakref(app.presentation)
	var tex: WeakRef = weakref(world.hero.actor.sprite.texture)
	var before := Snapshot.capture(world)
	var data := app.rpg.data.duplicate(true)
	var rng := app.rpg._rng.state
	var elapsed := float(app.world.state.elapsed_world_seconds)
	app._action("inactive")
	await process_frame
	check(label + " releases view", app.presentation == null and old.get_ref() == null and app.catalog.cached_count() == 0 and tex.get_ref() == null)
	check(label + " frozen", paused and not app.physics_enabled and not RenderingServer.render_loop_enabled and Engine.max_fps == 4 and _plain(app._suspended))
	app.now += seconds * 500
	app._action("inactive")
	app._action("save")
	app.now += seconds * 500
	app._action("restore")
	app.presentation.process_mode = Node.PROCESS_MODE_DISABLED
	world = app.presentation.world
	app._action("restore")
	check(label + " one active view", not paused and app.physics_enabled and RenderingServer.render_loop_enabled and Engine.max_fps == 30 and app.shell.stage.get_child_count() == 1 and world.world_changed.get_connections().size() == 1)
	check(label + " time counted once", is_equal_approx(float(app.world.state.elapsed_world_seconds) - elapsed, minf(seconds, 28800)))
	if not town:
		var after := Snapshot.capture(world)
		if before != after:
			for key in before:
				if before[key] != after[key]:
					print("DIFF ", label, " ", key)
		check(label + " exact snapshot", before == after and app.rpg.data == data and app.rpg._rng.state == rng)
	cycles += 1

func _town(seconds: int) -> void:
	_reset()
	var r := app.rpg
	r.add_resource("wood", 120)
	r.add_resource("stone", 100)
	r.add_resource("gold", 2000)
	r.advance_cottage()
	r.advance_smithy("plot_1")
	r.advance_town_hall("plot_2")
	r.advance_medical_camp("plot_5")
	r.approve_build("plot_0", "cottage")
	r.break_ground("plot_0")
	r.damage_character("founder_paladin", 25, "true")
	check("bed and project", r.assign_med_bed("founder_paladin") and r.data.projects.has("plot_0"))
	world.set_camera_follow("founder_ranger")
	var control := preload("res://rpg/RpgState.gd").new(r.data)
	control.apply_offline(seconds)
	await _cycle(seconds, true)
	check("town policy and camera", r.data == control.data and world.camera_target == "founder_ranger")

func _farm(seconds: int) -> void:
	_depart()
	for i in 4:
		app.rpg.harvest_node("oak_1")
	world._sync_resource_nodes()
	world.step_simulation(0.1)
	world.farm_timer = 32.0
	check("depleted oak", world._node_regrowth.has("oak_1"))
	await _cycle(seconds)
	check("32 seconds left", world.farm_active and world.farm_timer == 32.0)
	world._step_node_regrowth(float(world._node_regrowth.oak_1) + 0.01)
	check("oak regrows once", app.rpg.is_node_harvestable("oak_1") and not world._node_regrowth.has("oak_1"))
	for i in 65:
		world.step_simulation(0.5)
	check("one automatic breach", app.rpg.is_dungeon_phase() and world.combat_timed_mode and world.enemies.size() == 1 and not world.farm_active)

func _combat(seconds: int, outbreak: bool) -> void:
	_depart()
	if outbreak:
		app.rpg.data.outbreak.gauge = Balance.OUTBREAK_GAUGE_MAX
	check("start combat", world.start_dungeon_raid(outbreak))
	world._spawn_enemy_unit("orc", true, false, 800.0)
	if outbreak:
		world.combat_elapsed = world.combat_duration
		world._step_spawner(0.01)
	var mob: Node = world.enemies[0]
	var banner: Node = world.enemies[1]
	banner.tactic_target = world.hero.char_id
	banner.tactic_delay = 0.375
	mob._pending_target = world.hero
	mob._pending_strike = true
	mob._pending_strike_timer = 0.2
	mob.statuses.apply("marked", 3.0, 0.15)
	mob.statuses.apply("bleed", 1.0, 4, "short")
	mob.statuses.apply("bleed", 3.0, 2, "long")
	mob.statuses.apply("burn", 2.0, 3, "mage")
	mob.statuses.apply("slow", 2.0, 0.25)
	mob.statuses.apply("mres_shred", 3.0, 10)
	mob.statuses.apply("armor_shred", 1.0, 18)
	mob.statuses.apply("armor_shred", 4.0, 12)
	mob.statuses.apply("shock", 2.0, 0.2)
	mob.statuses.step(0.75)
	world.hero.statuses.apply("fire_ward", 5, 0.4)
	world.companions[0].statuses.apply("brace", 3, 0.08)
	world.hero.followup_charge = 2
	world.companions[0].followup_charge = 3
	world.hero.kill_mana_cd = 1.5
	world.hero._cooldown_credit = 0.01
	world.hero._work_combo = 1
	world.companions[0].holds_line = true
	world.companions[0].apply_shield(18, 1.5)
	world.brain.priority_enemy = mob
	world.hero.hp_pot_cd = 2.5
	world.hero.statuses.apply("weaken", 3.0, 0.15)
	world.projectiles.append({"team":"enemy", "x":world.hero.position.x + 4.0, "y":50.0, "dir":-1.0, "speed":50.0, "life":1.0, "damage":7, "damage_type":"true", "target_cid":world.hero.char_id})
	var hp := int(world.hero.hp)
	var count := int(world.enemies.size())
	var entry_gain: int = app.rpg.contract_status().gain
	await _cycle(seconds)
	check("contract entry retained", app.rpg._contract_encounter == app.rpg.encounter_id() and app.rpg.contract_status().gain == entry_gain)
	check("suspended follow-ups, shield and cooldowns", world.hero.followup_charge == 2 and world.companions[0].followup_charge == 3 and world.companions[0].holds_line and world.companions[0].shield_hp == 18 and world.companions[0].shield_timer == 1.5 and world.hero.kill_mana_cd == 1.5 and world.hero._cooldown_credit == 0.01 and world.hero._work_combo == 1)
	var restored: RefCounted = world.enemies[0].statuses
	check("no early tick and elemental effects restored", is_equal_approx(world.hero.statuses.fire_multiplier(), 0.6) and is_equal_approx(world.companions[0].statuses.direct_multiplier(), 0.92) and restored.effects.shock.duration == 1.25 and restored.step(0.24).is_empty() and restored.armor_shred() == 18)
	var due: Array = restored.step(0.01)
	check("resume tick once and expire short layers", due.size() == 2 and due[0].damage == 6 and due[1].damage == 3 and due[1].flat_shred == 10 and restored.armor_shred() == 12 and restored.effects.bleed.stacks == 1 and restored.step(0.01).is_empty())
	check("tactic and targets reconnected", world.enemies[1].tactic_target == world.hero.char_id and world.enemies[1].tactic_delay == 0.375 and world.enemies[1].tactic_index == 0 and world.enemies[0]._pending_target == world.hero and world.brain.priority_enemy == world.enemies[0] and world.enemies.size() == count)
	world._step_projectiles(0.033)
	world._step_projectiles(0.033)
	check("one hit", world.hero.hp == hp - 7 and world.projectiles.is_empty())
	if outbreak:
		check("one sealed boss", world.combat_portal_sealed and world.combat_boss_spawned and app.rpg.outbreak_gauge() == 0)
		for enemy in world.enemies.duplicate():
			world._on_enemy_died(enemy)
		world.step_simulation(0.033)
		world.step_simulation(0.033)
		check("one outbreak clear", app.rpg.pending_return_clears() == 1 and app.rpg.data.outbreak.clears == 1)
	else:
		world._step_spawner(world._spawn_timer + 0.01)
		check("wave continues", world.enemies.size() == count + 1)

func _portals(seconds: int) -> void:
	_reset()
	world.request_depart_expedition()
	world.step_simulation(0.1)
	await _cycle(seconds)
	world.step_simulation(1.8)
	check("departure finished", app.rpg.is_in_expedition() and world.farm_active)
	app.rpg.data.expedition_cargo.wood = 5
	world.request_return_to_town()
	world.step_simulation(0.1)
	await _cycle(seconds)
	world.step_simulation(1.8)
	check("return finished once", app.rpg.is_in_town() and app.rpg.data.resources.wood == 5 and not world.is_transitioning())

func _lethal() -> void:
	app.rpg.data.expedition_cargo.wood = 5
	for unit in world.party_members():
		world._apply_damage_to_hero(unit, 99999, 0.0, "true")

func _death(seconds: int) -> void:
	_depart()
	world.start_dungeon_raid()
	_lethal()
	await _cycle(seconds)
	world.step_simulation(0.033)
	check("wipe settled once", app.rpg.is_in_town() and app.rpg.data.resources.wood == 2 and app.rpg.data.dungeon_clears == 0)

func _failures() -> void:
	_depart()
	world.start_dungeon_raid()
	var old := app.repository
	var faults := Faults.new(old.directory)
	faults.lease = app.lease
	app.repository = faults
	var hash_before := FileAccess.get_sha256(old.directory.path_join("state.json"))
	faults.failure = "write"
	world._on_enemy_died(world.enemies[0])
	await _cycle(300)
	check("failed checkpoint preserves disk", app._save_failed and hash_before == FileAccess.get_sha256(old.directory.path_join("state.json")))
	app.repository = old
	world.retry_settlement()
	check("pending kill retries once", world.combat_kills == 1 and world.enemies.is_empty() and app.rpg.pending_outcome().is_empty())

func _restart(phase: String) -> void:
	_depart()
	app.rpg.data.expedition_cargo.wood = 5
	if phase == "outbreak":
		app.rpg.data.outbreak.gauge = Balance.OUTBREAK_GAUGE_MAX
	if phase != "farm":
		world.start_dungeon_raid(phase == "outbreak")
		world._on_enemy_died(world.enemies[0])
	if phase == "victory":
		app.rpg.complete_dungeon(world._dungeon_clear_id)
	if phase == "wipe":
		_lethal()
	app.rpg.damage_character("founder_paladin", 7, "true")
	var hp := int(app.rpg.character("founder_paladin").hp)
	var mana := int(app.rpg.character("founder_paladin").mp)
	var gold := int(app.rpg.data.resources.gold)
	var kills := app.rpg.total_kills()
	var gauge := app.rpg.outbreak_gauge()
	var satchel: Dictionary = app.rpg.data.expedition_satchel.duplicate()
	app._action("inactive")
	await process_frame
	app.now += 300000
	app._action("save")
	app._action("quit")
	check("quit releases lease " + phase, app.quit_called and not app.lease.owns(app.repository.directory))
	var now := app.now
	app.free()
	_boot(now)
	if phase == "wipe":
		check("cold wipe", app.rpg.is_in_town() and app.rpg.data.resources.wood == 2)
		return
	check("cold checkpoint " + phase, world.restart_checkpoint and app.rpg.is_safe_phase() and app.rpg.character("founder_paladin").hp == hp and app.rpg.cargo_total() == 5 and app.rpg.pending_return_clears() == (1 if phase == "victory" else 0))
	world.step_simulation(1.0)
	var restored: Dictionary = app.rpg.data.expedition_satchel
	var same_loot := restored.size() == satchel.size()
	for item in satchel:
		same_loot = same_loot and restored.get(item, -1) == satchel[item]
	check("gold and kills " + phase, app.rpg.data.resources.gold == gold and app.rpg.total_kills() == kills)
	check("mana " + phase, app.rpg.character("founder_paladin").mp == mana)
	check("satchel " + phase, same_loot)
	check("outbreak cost " + phase, app.rpg.outbreak_gauge() == gauge and (phase != "outbreak" or gauge == 0) and not app.rpg.is_outbreak_active())
	if phase == "combat":
		app.presentation._on_raid_requested()
		check("retry playable", app.rpg.is_dungeon_phase() and not world.enemies.is_empty())
	else:
		world.request_return_to_town()
		check("return playable", app.rpg.is_in_town() and app.rpg.data.resources.wood == 5)

func _advance(strip: Node) -> void:
	for tick in 150:
		for u in strip.party_members():
			u.actor._process(1.0 / 30.0)
		for enemy in strip.enemies:
			enemy.actor._process(1.0 / 30.0)
		strip.step_simulation(1.0 / 30.0)

func _control() -> void:
	_depart()
	world.start_dungeon_raid()
	world._reposition_party_formation(1100.0)
	_advance(world)
	var control := preload("res://rpg/WorldStrip.gd").new()
	control.state = preload("res://rpg/RpgState.gd").new(app.rpg.data)
	control.state._rng.state = app.rpg._rng.state
	control.state._crit_streaks = app.rpg._crit_streaks.duplicate()
	control.catalog = app.catalog
	control.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(control)
	Snapshot.restore(control, Snapshot.capture(world))
	_advance(control)
	_advance(world)
	check("restored clone matches original after 150 ticks", Snapshot.capture(world) == Snapshot.capture(control) and app.rpg.data == control.state.data and app.rpg._rng.state == control.state._rng.state)
	_advance(control)
	var expected := Snapshot.capture(control)
	var expected_data: Dictionary = control.state.data
	var expected_rng := int(control.state._rng.state)
	control.free()
	await _cycle(300)
	_advance(world)
	check("next 150 combat ticks match uninterrupted control", Snapshot.capture(world) == expected and app.rpg.data == expected_data and app.rpg._rng.state == expected_rng)


func _warning_layout() -> void:
	var shell := app.shell
	for height in [0, 96, 144]:
		for above in [0, 1]:
			shell.set_panel_layout(height, 1.0, above)
			shell.set_error("Incomplete session.lock. Read-only. See README for profile recovery.")
			await process_frame
			await process_frame
			var strip_top := shell.strip_offset_logical_y()
			var warning := shell.status.get_rect()
			check("warning keeps full stage %d/%d" % [height, above], shell.status.visible and shell.status.mouse_filter == Control.MOUSE_FILTER_IGNORE and shell.status.get_parent() == shell.companion and warning.position.y >= strip_top + 24 and warning.end.y <= strip_top + 120 and warning.size.y > 0)
	shell.set_error("")
	shell.set_panel_layout(0, 1.0)
	check("warning dismissed", not shell.status.visible)
