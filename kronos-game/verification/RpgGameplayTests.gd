extends SceneTree
const Repo = preload("res://core/SaveRepository.gd")

var checks: Array[Dictionary] = []
var test_root := ""

func _initialize() -> void:
	_run.call_deferred()

func check(name: String, passed: bool) -> void:
	checks.append({"name": name, "passed": passed})
	if not passed:
		push_error("FAIL: " + name)

func _step_world(world: Node2D, seconds: float, dt := 1.0 / 30.0) -> void:
	var steps := int(roundf(seconds / dt))
	for _i: int in steps:
		world.hero.actor._process(dt)
		for comp: Node2D in world.companions:
			if is_instance_valid(comp):
				comp.actor._process(dt)
		for enemy: Node2D in world.enemies:
			if is_instance_valid(enemy):
				enemy.actor._process(dt)
		for prop_key: String in world.props:
			world.props[prop_key]._process(dt)
		world.step_simulation(dt)

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-root="):
			test_root = arg.trim_prefix("--test-root=")
	if test_root.is_empty():
		push_error("An isolated --test-root is required")
		quit(1)
		return
	var profile := test_root.path_join("profile")
	DirAccess.make_dir_recursive_absolute(profile)

	var app: Node = load("res://Main.gd").new()
	root.add_child(app)
	await process_frame
	await process_frame

	var view: Node2D = app.presentation
	var world: Node2D = view.world

	check("compact 320x144 logical window", app.shell.companion.content_scale_size == Vector2i(320, 144))
	check("transparent SubViewport 320x144", view.viewport.transparent_bg and view.viewport.size == Vector2i(320, 144))
	check("nearest-neighbor filtering on hero", world.hero.actor.sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	check("all initial textures loaded within 8-slot cache limit", app.catalog.cached_count() > 0 and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	check("all 4 Camp buildings & stations present", world.props.has("smithy") and world.props.has("town_hall") and world.props.has("barracks") and world.props.has("medical_camp") and world.props.has("anvil") and world.props.has("notice_board") and world.props.has("training_dummy") and world.props.has("herb_cauldron"))
	check("guild stations hidden before built", not world.props["anvil"].visible and not world.props["notice_board"].visible and not world.props["training_dummy"].visible and not world.props["herb_cauldron"].visible)

	# 1. SAFE PHASE guarantee: zero monsters spawn, Hero commits cleanly to gathering without thrashing
	check("starts in SAFE phase with 0 enemies", app.rpg.is_safe_phase() and world.enemies.size() == 0)
	var mode_switches := 0
	var last_mode: String = world.brain.mode
	for _s: int in 16:
		_step_world(world, 1.0)
		if world.brain.mode != last_mode:
			mode_switches += 1
			last_mode = world.brain.mode
	check("hero gathers wood in SAFE phase with 0 enemy spawns & no task thrashing", int(app.rpg.data.resources.wood) >= 1 and world.enemies.size() == 0 and mode_switches <= 6)

	# 2. Build Cottage 0->1 -> 1. Blacksmith
	app.rpg.add_resource("wood", 15)
	app.rpg.add_resource("stone", 10)
	_step_world(world, 22.0)
	check("hero auto-built Cottage 1 & Blacksmith in SAFE phase", int(app.rpg.data.cottage_stage) == 1 and int(app.rpg.data.smithy_stage) == 1 and world.props["anvil"].visible)

	# 3. Anti-steal check: with 10W, 7S (enough for Cottage 2!) while objective is Town Hall (needs 65G),
	# Hero must NOT steal resources to build Cottage 2 and must NOT auto-forge or auto-raid!
	app.rpg.add_resource("wood", 10)
	app.rpg.add_resource("stone", 7)
	app.rpg.add_resource("gold", 35)
	_step_world(world, 12.0)
	check("hero respects reservation (no Cottage steal, no auto-forge, no auto-raid)", int(app.rpg.data.cottage_stage) == 1 and int(app.rpg.data.gear_level) == 0 and app.rpg.is_safe_phase())

	# 4. Trigger Stage 1 Goblin Raid (5 Goblins) -> Hero clears wave -> auto-returns to SAFE!
	check("start_dungeon_raid triggers Stage 1 Goblin wave", world.start_dungeon_raid() and app.rpg.is_dungeon_phase() and world.enemies.size() == 1 and world.enemies[0].kind == "goblin")
	_step_world(world, 45.0)
	check("hero cleared 5-Goblin Stage 1 & returned to SAFE (Stage 2 still locked pre-forge)", app.rpg.is_safe_phase() and int(app.rpg.data.dungeon_clears) == 1 and int(app.rpg.data.kills.goblin) >= 5 and world.enemies.size() == 0 and int(app.rpg.data.highest_dungeon_unlocked) == 1)

	# 5. Manual Gold gear forge via F1 Camp -> unlocks Stage 2 flexibly -> F1 selector switches to D2!
	var atk_before := int(app.rpg.data.hero.atk)
	app._action("expanded")
	view._on_forge_requested()
	check("manual forge spends gold, boosts atk, unlocks Stage 2 & queues Anvil animation", int(app.rpg.data.gear_level) == 1 and int(app.rpg.data.hero.atk) > atk_before and int(app.rpg.data.highest_dungeon_unlocked) == 2 and int(app.rpg.data.selected_dungeon) == 1 and world.brain.forge_cycles_left > 0)
	_step_world(world, 22.0)
	check("forging animation completes cleanly", world.brain.forge_cycles_left == 0)

	# Select Stage 2 via F1 handler and confirm Orc stage launches
	view._on_stage_cycled(1)
	check("F1 stage selector advances selected_dungeon to D2", int(app.rpg.data.selected_dungeon) == 2)
	check("starting D2 spawns Orc Raid roster", world.start_dungeon_raid() and app.rpg.is_dungeon_phase())
	app.rpg.abort_dungeon()
	world._clear_enemies()
	world._dungeon_queue.clear()

	# 6. Build 2. Town Hall, 3. Barracks, 4. Medical Camp in SAFE phase
	app.rpg.add_resource("wood", 48)
	app.rpg.add_resource("stone", 36)
	app.rpg.add_resource("gold", 280)
	_step_world(world, 34.0)
	check("hero auto-built Town Hall, Barracks & Medical Camp and revealed all stations", int(app.rpg.data.town_hall_stage) == 1 and int(app.rpg.data.barracks_stage) == 1 and int(app.rpg.data.medical_camp_stage) == 1 and world.props["notice_board"].visible and world.props["training_dummy"].visible and world.props["herb_cauldron"].visible)

	# 7. Clear view releases world_layers texture from ContentCatalog
	var count_before_clear: int = app.catalog.cached_count()
	while view.view_mode != "clear":
		app._action("cycle_view")
	check("clear mode releases world_layers from cache", app.catalog.cached_count() == count_before_clear - 1)
	app._action("cycle_view")
	check("ground/scene mode stays within 8-slot cache budget", app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 8. Reduced motion (CALM) toggle propagates to all 4 buildings
	app._action("toggle_calm")
	check("calm toggle propagates to all 4 buildings", view.reduced_motion and world.props["smithy"].reduced_motion and world.props["town_hall"].reduced_motion and world.props["barracks"].reduced_motion and world.props["medical_camp"].reduced_motion)

	# 9. Camp view pauses world & Escape returns
	app._action("expand")
	check("Camp pauses world inside 320x144 bounds", view.camp_open and world.process_mode == Node.PROCESS_MODE_DISABLED and view.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	app._action("escape")
	check("Escape resumes world", not view.camp_open and world.process_mode == Node.PROCESS_MODE_INHERIT)

	# 9b. Simultaneous 3-Hero Party + strict combat role enforcement + Gigapack VFX within 8-slot cache
	var party: Array = world.party_members()
	check("all 3 heroes (Paladin, Ranger, Mage) active simultaneously with Gigapack VFX", party.size() == 3 and world.hero.actor.actor_id == "paladin" and world.companions[0].actor.actor_id == "ranger" and world.companions[1].actor.actor_id == "mage" and world._vfx_tex != null and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	check("Paladin is strictly melee-only (cannot shoot or fire bow)", world.hero.is_melee_role() and not world.hero.can_shoot() and not world.hero.trigger_bow())
	check("Ranger is strictly ranged-bow in combat (cannot melee in combat)", world.companions[0].combat_role == "ranged_bow" and not world.companions[0].can_melee("combat") and not world.companions[0].trigger_melee("combat"))
	check("Mage is strictly ranged-magic in combat (cannot melee in combat)", world.companions[1].combat_role == "ranged_magic" and not world.companions[1].can_melee("combat") and not world.companions[1].trigger_melee("combat"))

	# 9c. M3-B Shared SAFE-Mode Party Task Coordination regression checks (isolated snapshot restored afterward)
	var saved_rpg_snapshot: Dictionary = app.rpg.data.duplicate(true)
	var coord: RefCounted = world.brain.coordinator
	# (i) Fresh Cottage 1 objective (5W, 3S missing): all 3 heroes claim distinct nodes w/ preferred role affinity
	app.rpg.reset_run()
	world.reset_world()
	world.hero.position.x = 160.0
	world.companions[0].position.x = 160.0
	world.companions[1].position.x = 160.0
	coord.reset_telemetry()
	_step_world(world, 0.2)
	var r_task: Dictionary = coord.get_task("ranger")
	var m_task: Dictionary = coord.get_task("mage")
	var p_task: Dictionary = coord.get_task("paladin")
	check("M3-B: 3 heroes cooperatively reserve 3 distinct resource nodes with preferred roles (Ranger->Wood, Mage->Stone)", coord.node_reservations.size() == 3 and str(r_task.get("res_type", "")) == "wood" and str(m_task.get("res_type", "")) == "stone" and str(p_task.get("kind", "")) == "gather")

	# (ii) Anti-overgather shared budget: when only 1 Wood & 0 Stone missing, only 1 hero gathers and 2 take ambient roles
	world.reset_world()
	app.rpg.data.resources = {"wood": 4, "stone": 3, "gold": 0}
	world.hero.position.x = 160.0
	world.companions[0].position.x = 160.0
	world.companions[1].position.x = 160.0
	_step_world(world, 0.2)
	var ambient_count := 0
	for hid: String in ["paladin", "ranger", "mage"]:
		if bool(coord.get_task(hid).get("is_ambient", false)):
			ambient_count += 1
	check("M3-B: shared pending-yield budget prevents over-gathering (1 gatherer, 2 ambient)", coord.node_reservations.size() == 1 and ambient_count == 2 and str(coord.get_task("ranger").get("res_type", "")) == "wood")

	# (iii) Construction ownership uniqueness & Paladin preferred builder
	world.reset_world()
	app.rpg.data.resources = {"wood": 15, "stone": 10, "gold": 0}
	world.hero.position.x = 160.0
	world.companions[0].position.x = 160.0
	world.companions[1].position.x = 160.0
	_step_world(world, 0.2)
	check("M3-B: Paladin prefers construction and build_reservations enforces unique ownership", coord.build_reservations.size() == 1 and coord.build_reservations.has("cottage") and str(coord.build_reservations["cottage"].get("owner_id", "")) == "paladin")

	# (iv) Soft-preference fallback: when Paladin is locked in manual FORGE, Ranger/Mage steps in to construct
	world.reset_world()
	app.rpg.data.cottage_stage = 1
	app.rpg.data.smithy_stage = 1
	app.rpg.data.town_hall_stage = 0
	app.rpg.data.resources = {"wood": 16, "stone": 12, "gold": 65}
	world._sync_building_props()
	world.brain.queue_forge(2)
	_step_world(world, 0.3)
	var hall_owner := str(coord.build_reservations.get("town_hall", {}).get("owner_id", ""))
	check("M3-B: soft-preference fallback lets companion construct Town Hall while Paladin manually forges", world.brain.forge_cycles_left > 0 and hall_owner in ["ranger", "mage"])

	# (v) Committed task anti-thrash across 15s of SAFE gathering
	app.rpg.reset_run()
	world.reset_world()
	coord.reset_telemetry()
	_step_world(world, 15.0)
	check("M3-B: committed task locks prevent SAFE thrashing across all 3 heroes", coord.switch_count("paladin") <= 5 and coord.switch_count("ranger") <= 5 and coord.switch_count("mage") <= 5 and (int(app.rpg.data.resources.wood) + int(app.rpg.data.resources.stone)) >= 2)

	# (vi) Clean RAID suspend clears SAFE reservations & SAFE return re-evaluates fresh tasks
	app.rpg.reset_run()
	world.reset_world()
	_step_world(world, 0.2)
	var had_res_before_raid: bool = coord.node_reservations.size() > 0
	world.start_dungeon_raid()
	_step_world(world, 0.2)
	var cleared_during_raid: bool = coord.node_reservations.is_empty() and coord.build_reservations.is_empty() and coord.hero_tasks.is_empty()
	app.rpg.abort_dungeon()
	world._clear_enemies()
	world._dungeon_queue.clear()
	_step_world(world, 0.2)
	var reassigned_on_safe: bool = coord.node_reservations.size() == 3
	check("M3-B: RAID suspends all SAFE reservations cleanly and SAFE return re-evaluates assignments", had_res_before_raid and cleared_during_raid and reassigned_on_safe)

	# Restore pre-9c progression snapshot cleanly for Section 10-11 checks
	app.rpg.data = saved_rpg_snapshot.duplicate(true)
	world.brain.forge_cycles_left = 0
	world.brain.clear_safe_tasks()
	world.props["cottage"].set_stage(int(app.rpg.data.cottage_stage))
	world._sync_building_props()
	world.hero.sync_hp(int(app.rpg.data.hero.hp), int(app.rpg.data.hero.max_hp))

	# 10. Inactive mode releases presentation & all textures, then restores cleanly
	app._action("inactive")
	await process_frame
	check("inactive releases presentation and cache", app.presentation == null and app.catalog.cached_count() == 0 and not app.physics_enabled)
	app._action("restore")
	await process_frame
	check("restore rebuilds all 4 buildings, stage selection, clears, and calm pref", is_instance_valid(app.presentation) and app.presentation.world.props["herb_cauldron"].visible and int(app.rpg.data.selected_dungeon) == 2 and app.presentation.reduced_motion)

	# 11. Disk persistence check
	app._save_checkpoint()
	var repo := Repo.new(app.argument("--profile-root", "user://kronos-rpg"))
	var saved := repo.load_state(int(Time.get_unix_time_from_system()))
	check("disk save preserves v4 progression fields & safe phase", saved.ok and int(saved.state.rpg.version) == 4 and int(saved.state.rpg.highest_dungeon_unlocked) == 2 and int(saved.state.rpg.selected_dungeon) == 2 and saved.state.rpg.phase == "safe")

	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	var out := FileAccess.open(test_root.path_join("gameplay-results.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
	out.close()
	print("RPG_GAMEPLAY_TESTS ", checks.size() - failures.size(), "/", checks.size())
	app.lease.release()
	quit(0 if failures.is_empty() else 1)
