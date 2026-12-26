extends SceneTree
## Captures live ANGLE/D3D11 native 320x144 frames of M2:
## 1. Camp Left (Cottage + Blacksmith forging + Town Hall in SCENE mode)
## 2. Camp Right (Town Hall + Barracks + Training Dummy + Medical Camp + Cauldron in SCENE mode)
## 3. Transparent-sky GROUND mode (Barracks + Medical Camp)
## 4. Active Dungeon Goblin Raid at Mine Frontier (DNG1 · LEFT HUD)
## 5. Non-overlay F1 Camp UI (4 Buildings Grid + SAFE Goal + Forge Cap + CALM)
func _initialize() -> void:
	_run.call_deferred()

func _arg(prefix: String, fallback := "") -> String:
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with(prefix + "="):
			return value.trim_prefix(prefix + "=")
	return fallback

func _step(world: Node2D, seconds: float, dt := 1.0 / 30.0) -> void:
	var n := int(roundf(seconds / dt))
	for _i: int in n:
		world.hero.actor._process(dt)
		for comp: Node2D in world.companions:
			if is_instance_valid(comp):
				comp.actor._process(dt)
		for enemy: Node2D in world.enemies:
			if is_instance_valid(enemy):
				enemy.actor._process(dt)
		for key: String in world.props:
			world.props[key]._process(dt)
		world.step_simulation(dt)

func _grab(app: Node, out_path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = app.shell.companion.get_texture().get_image()
	img.save_png(out_path)

func _run() -> void:
	var out_dir := _arg("--out")
	if out_dir.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)

	var app: Node = load("res://Main.gd").new()
	root.add_child(app)
	await process_frame
	await process_frame

	var view: Node2D = app.presentation
	var world: Node2D = view.world
	app.shell.companion.unfocusable = true

	# Populate full 4-building M2 Camp state
	app.rpg.data.cottage_stage = 4
	app.rpg.data.smithy_stage = 1
	app.rpg.data.town_hall_stage = 1
	app.rpg.data.barracks_stage = 1
	app.rpg.data.medical_camp_stage = 1
	app.rpg.data.gear_level = 5
	app.rpg.data.dungeon_clears = 6
	app.rpg.data.highest_dungeon_unlocked = 4
	app.rpg.data.highest_dungeon_cleared = 3
	app.rpg.data.selected_dungeon = 4
	app.rpg.data.resources = {"wood": 12, "stone": 9, "gold": 145}
	app.rpg.data.hero.level = 4
	app.rpg.data.hero.hp = 162
	app.rpg.data.hero.max_hp = 178
	app.rpg.data.hero.atk = 30
	app.rpg.data.hero.def = 7
	app.rpg.data.kills = {"goblin": 6, "orc": 2, "blood_monster": 0, "demon": 0}
	world.props["cottage"].set_stage(4)
	world._sync_building_props()
	world.hero.sync_hp(162, 178)

	# 1. Camp Left: 3-Hero Party at Cottage + Blacksmith Forging + Town Hall (SAFE PHASE, SCENE mode)
	view.set_view_mode("scene")
	world.hero.position.x = world.brain.ANVIL_STAND_X
	world.hero.face_x(world.brain.ANVIL_STAND_X + 20.0)
	world.companions[0].position.x = world.brain.ANVIL_STAND_X - 28.0
	world.companions[0].face_x(world.brain.ANVIL_STAND_X)
	world.companions[1].position.x = world.brain.ANVIL_STAND_X - 54.0
	world.companions[1].face_x(world.brain.ANVIL_STAND_X)
	world.brain.mode = "FORGE"
	world.brain.forge_cycles_left = 2
	world.brain.forge_cycle_idx = 6
	world._on_forge_impact(world.brain.ANVIL_STAND_X + 16.0)
	world.camera_x = 40.0
	world._world_layer.position.x = -40.0
	world._backdrop_layer.queue_redraw()
	world._fx_layer.queue_redraw()
	view._sync_hud()
	await _grab(app, out_dir.path_join("live_m2_camp_smithy_hall.png"))

	# 2. Camp Right: 3-Hero Party at Barracks + Training Dummy + Medical Camp (SAFE PHASE, SCENE mode)
	world.brain.forge_cycles_left = 0
	world.brain.mode = "TRAIN"
	world.hero.position.x = world.brain.DUMMY_STAND_X
	world.hero.face_x(496.0)
	world.companions[0].position.x = world.brain.DUMMY_STAND_X - 26.0
	world.companions[0].face_x(496.0)
	world.companions[1].position.x = world.brain.DUMMY_STAND_X - 50.0
	world.companions[1].face_x(496.0)
	world.hero.trigger_melee("train:dummy")
	world.props["training_dummy"].trigger_flash(0.35)
	_step(world, 0.25)
	world.camera_x = 340.0
	world._world_layer.position.x = -340.0
	world._backdrop_layer.queue_redraw()
	world._fx_layer.queue_redraw()
	view._sync_hud()
	await _grab(app, out_dir.path_join("live_m2_camp_barracks_med.png"))

	# 3. Transparent-sky GROUND mode showing Barracks & Medical Camp over desktop
	view.set_view_mode("ground")
	world.camera_x = 340.0
	world._world_layer.position.x = -340.0
	world._backdrop_layer.queue_redraw()
	world._fx_layer.queue_redraw()
	view._sync_hud()
	await _grab(app, out_dir.path_join("live_m2_ground_transparent.png"))

	# 4. Active Stage 4 Demon Overlord Boss Raid: 3-Hero Battle Line (Mage -> Ranger -> Paladin vs Boss!)
	view.set_view_mode("scene")
	app.rpg.data.selected_dungeon = 4
	world.start_dungeon_raid()
	world._clear_enemies()
	world._dungeon_queue.assign(["demon_boss"])
	world._spawn_next_from_queue(1120.0)
	var enemy: Node2D = world.enemies[0]
	world.hero.position.x = 1092.0
	world.hero.face_x(1120.0)
	world.companions[0].position.x = 1054.0
	world.companions[0].face_x(1120.0)
	world.companions[1].position.x = 1024.0
	world.companions[1].face_x(1120.0)
	enemy.actor.set_facing(true)
	world.hero.trigger_melee("combat")
	world.companions[0].trigger_ranged()
	world.companions[1].trigger_ranged()
	_step(world, 0.55)
	world.camera_x = 960.0
	world._world_layer.position.x = -960.0
	world._backdrop_layer.queue_redraw()
	world._fx_layer.queue_redraw()
	view._sync_hud()
	await _grab(app, out_dir.path_join("live_m3a_demon_boss_raid.png"))

	# 5. Non-overlay F1 Camp UI showing <- D4 BOSS -> stage selector, 4 buildings, SAFE goal & Exit X
	app.rpg.data.phase = "safe"
	app.rpg.data.highest_dungeon_unlocked = 4
	app.rpg.data.selected_dungeon = 4
	app._action("expanded")
	await _grab(app, out_dir.path_join("live_m3a_camp_menu_f1.png"))

	app.lease.release()
	quit(0)
