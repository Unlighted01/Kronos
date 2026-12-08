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

	# 1. SAFE PHASE guarantee: zero monsters spawn while gathering & building!
	check("starts in SAFE phase with 0 enemies", app.rpg.is_safe_phase() and world.enemies.size() == 0)
	_step_world(world, 14.0)
	check("hero gathers wood in SAFE phase with 0 enemy spawns", int(app.rpg.data.resources.wood) >= 1 and world.enemies.size() == 0)

	# 2. Build Cottage 0->1 -> 1. Blacksmith -> Forge
	app.rpg.add_resource("wood", 10)
	app.rpg.add_resource("stone", 8)
	_step_world(world, 22.0)
	check("hero auto-built Cottage 1 & Blacksmith in SAFE phase", int(app.rpg.data.cottage_stage) >= 1 and int(app.rpg.data.smithy_stage) == 1 and world.props["anvil"].visible)

	# 3. Gold gear forge via F1 Camp
	app.rpg.add_resource("gold", 30)
	var atk_before := int(app.rpg.data.hero.atk)
	app._action("expanded")
	view._on_forge_requested()
	check("gear forge spends gold, boosts atk & queues Anvil animation", int(app.rpg.data.gear_level) == 1 and int(app.rpg.data.hero.atk) > atk_before and not view.camp_open and world.brain.forge_cycles_left > 0)
	_step_world(world, 9.0)
	check("forging animation completes cleanly", world.brain.forge_cycles_left == 0)

	# 4. Trigger Dungeon Raid #1 -> spawns normal Goblins -> Hero clears wave -> auto-returns to SAFE!
	check("start_dungeon_raid triggers Goblin wave", world.start_dungeon_raid() and app.rpg.is_dungeon_phase() and world.enemies.size() == 1 and world.enemies[0].kind == "goblin")
	_step_world(world, 34.0)
	check("hero cleared 3-Goblin Dungeon wave & returned to SAFE phase", app.rpg.is_safe_phase() and int(app.rpg.data.dungeon_clears) == 1 and int(app.rpg.data.kills.goblin) >= 3 and world.enemies.size() == 0)

	# 5. Build 2. Town Hall, 3. Barracks, 4. Medical Camp in SAFE phase
	app.rpg.add_resource("wood", 32)
	app.rpg.add_resource("stone", 26)
	app.rpg.add_resource("gold", 110)
	_step_world(world, 28.0)
	check("hero auto-built Town Hall, Barracks & Medical Camp and revealed all stations", int(app.rpg.data.town_hall_stage) == 1 and int(app.rpg.data.barracks_stage) == 1 and int(app.rpg.data.medical_camp_stage) == 1 and world.props["notice_board"].visible and world.props["training_dummy"].visible and world.props["herb_cauldron"].visible)

	# 6. Clear view releases world_layers texture from ContentCatalog
	var count_before_clear: int = app.catalog.cached_count()
	while view.view_mode != "clear":
		app._action("cycle_view")
	check("clear mode releases world_layers from cache", app.catalog.cached_count() == count_before_clear - 1)
	app._action("cycle_view")
	check("ground/scene mode stays within 8-slot cache budget", app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 7. Reduced motion (CALM) toggle propagates to all 4 buildings
	app._action("toggle_calm")
	check("calm toggle propagates to all 4 buildings", view.reduced_motion and world.props["smithy"].reduced_motion and world.props["town_hall"].reduced_motion and world.props["barracks"].reduced_motion and world.props["medical_camp"].reduced_motion)

	# 8. Camp view pauses world & Escape returns
	app._action("expand")
	check("Camp pauses world inside 320x144 bounds", view.camp_open and world.process_mode == Node.PROCESS_MODE_DISABLED and view.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	app._action("escape")
	check("Escape resumes world", not view.camp_open and world.process_mode == Node.PROCESS_MODE_INHERIT)

	# 9. Inactive mode releases presentation & all textures, then restores cleanly
	app._action("inactive")
	await process_frame
	check("inactive releases presentation and cache", app.presentation == null and app.catalog.cached_count() == 0 and not app.physics_enabled)
	app._action("restore")
	await process_frame
	check("restore rebuilds all 4 buildings, gear, clears, and calm pref", is_instance_valid(app.presentation) and app.presentation.world.props["herb_cauldron"].visible and int(app.rpg.data.dungeon_clears) == 1 and app.presentation.reduced_motion)

	# 10. Disk persistence check
	app._save_checkpoint()
	var repo := Repo.new(app.argument("--profile-root", "user://kronos-rpg"))
	var saved := repo.load_state(int(Time.get_unix_time_from_system()))
	check("disk save preserves all 4 buildings, dungeon clears & safe phase", saved.ok and int(saved.state.rpg.town_hall_stage) == 1 and int(saved.state.rpg.barracks_stage) == 1 and int(saved.state.rpg.medical_camp_stage) == 1 and int(saved.state.rpg.dungeon_clears) == 1 and saved.state.rpg.phase == "safe")

	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	var out := FileAccess.open(test_root.path_join("gameplay-results.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
	out.close()
	print("RPG_GAMEPLAY_TESTS ", checks.size() - failures.size(), "/", checks.size())
	app.lease.release()
	quit(0 if failures.is_empty() else 1)
