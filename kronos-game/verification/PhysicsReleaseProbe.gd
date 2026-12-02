extends "res://verification/ReleaseProbe.gd"
var _physics_file: FileAccess

func run(app: Node) -> void:
	_app = app
	var output: String = app.argument("--phase3-probe")
	var span := clampf(float(app.argument("--phase3-sample", "300")), 30, 300)
	DirAccess.make_dir_recursive_absolute(output)
	_file = FileAccess.open(output.path_join("engine-samples.csv"), FileAccess.WRITE)
	_file.store_csv_line(["ticks_ms", "mode", "fps", "process_sec", "physics_sec", "engine_static_bytes", "nodes", "resources", "draw_calls", "texture_bytes", "render_bytes", "window_visible", "tree_paused", "render_loop", "physics_enabled", "presentation_live", "cache_count", "frames_drawn", "native_handle", "native_menu", "tray_visible", "world_seconds", "pinned_requested", "app_mode", "width", "height", "logical_width", "logical_height"])
	_physics_file = FileAccess.open(output.path_join("physics-samples.csv"), FileAccess.WRITE)
	_physics_file.store_csv_line(["ticks_ms", "mode", "physics_hz", "pet_ticks", "x", "y", "pet_recoveries", "ball_ticks", "ball_sleeping", "ball_dragging", "ball_speed", "room_live"])
	_next_record_ms = Time.get_ticks_msec() + 1000
	check("official matching release", not OS.is_debug_build() and Engine.get_version_info().string == "4.7.2-stable (official)")
	await _wait_wall(2)
	var view: Node = app.presentation
	check("scaled room maps center correctly", view.room_point(view._display_rect.get_center()).distance_to(Vector2(240, 90)) < 0.01)
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.pressed = true
	view.handle_key(key)
	await _wait_wall(0.3)
	check("window-local walk input", view.room.pet.velocity.x > 0 and not view.room.pet.roaming)
	view.release_controls()
	check("focus release clears held controls", view.room.pet.manual_direction == 0)
	view.room.pointer_down(view.room.ball.position)
	check("pointer owns ball", view.room.held == view.room.ball)
	app.set_mode(app.Mode.INACTIVE)
	await _wait_wall(0.6)
	check("hide while dragging frees world and cache", app.presentation == null and app.catalog.cached_count() == 0 and not app.physics_enabled)
	app.set_mode(app.Mode.COMPACT)
	await _wait_wall(0.3)
	check("restore drops held toy safely", app.presentation.room.held == null and not app.presentation.room.ball.dragging and app.presentation.room.ball.linear_velocity.length() <= 300.1)
	for page: String in ["motion", "expression", "sleep"]:
		app.catalog.acquire("shiba_" + page)
	app.presentation.room.pet.roaming = true
	app.presentation.roam.set_pressed_no_signal(true)
	await _wait_wall(2)
	await RenderingServer.frame_post_draw
	app.shell.companion.get_texture().get_image().save_png(output.path_join("compact.png"))
	app.set_mode(app.Mode.EXPANDED)
	await _wait_wall(1)
	await RenderingServer.frame_post_draw
	app.shell.companion.get_texture().get_image().save_png(output.path_join("expanded.png"))
	if app.argument("--phase3-capture-only") != "true":
		app.set_mode(app.Mode.COMPACT)
		_mode = "compact_warmup"
		await _wait_wall(10)
		_mode = "compact_visible"
		await _wait_wall(span)
		app.set_mode(app.Mode.EXPANDED)
		_mode = "expanded_warmup"
		await _wait_wall(10)
		_mode = "expanded_visible"
		var caps := [15, 30, 60]
		var cap_index := [0]
		var render_stress := Timer.new()
		render_stress.wait_time = 30
		render_stress.timeout.connect(func():
			Engine.max_fps = caps[cap_index[0] % 3]
			OS.low_processor_usage_mode_sleep_usec = 1000000 / Engine.max_fps
			cap_index[0] += 1)
		app.presentation.add_child(render_stress)
		render_stress.start()
		await _wait_wall(span)
		render_stress.stop()
		_mode = "cycle_checks"
		app.shell.set_pinned(true)
		await _wait_wall(5)
		app.shell.set_pinned(false)
		var start_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		for index: int in 20:
			app.set_mode(app.Mode.INACTIVE)
			await _wait_wall(0.6)
			var drawn := Engine.get_frames_drawn()
			await _wait_wall(0.6)
			check("room released cycle " + str(index), app.presentation == null and app.catalog.cached_count() == 0 and Engine.get_frames_drawn() == drawn and get_tree().paused and not app.physics_enabled)
			app.set_mode(app.Mode.COMPACT)
			await _wait_wall(0.2)
		check("world nodes do not accumulate", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) <= start_nodes)
		app.set_mode(app.Mode.INACTIVE)
		_mode = "inactive_warmup"
		await _wait_wall(10)
		var drawn := Engine.get_frames_drawn()
		var world_time: float = app.world.state.elapsed_world_seconds
		_mode = "inactive_tray"
		await _wait_wall(span)
		check("hidden room renders no frames", Engine.get_frames_drawn() == drawn)
		check("hidden world time remains stopped", app.world.state.elapsed_world_seconds == world_time)
		app.shell.tray_menu.id_pressed.emit(0)
		check("tray restores fresh physics room", app.presentation != null and app.presentation.room.pet != null and not get_tree().paused)
	_file.close()
	_physics_file.close()
	var failed := checks.filter(func(item: Dictionary): return not item.passed)
	var result := FileAccess.open(output.path_join("integration-results.json"), FileAccess.WRITE)
	result.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failed.size(), "failed": failed.size(), "sample_seconds": span, "capture_only": app.argument("--phase3-capture-only") == "true"}, "\t"))
	result.close()
	app.request_quit()

func _record() -> void:
	super._record()
	var present := is_instance_valid(_app.presentation)
	var pet: Node = _app.presentation.room.pet if present else null
	var ball: Node = _app.presentation.room.ball if present else null
	_physics_file.store_csv_line([str(Time.get_ticks_msec()), _mode, str(Engine.physics_ticks_per_second), str(pet.physics_ticks if present else 0), str(pet.position.x if present else 0), str(pet.position.y if present else 0), str(pet.recovery_count if present else 0), str(ball.physics_ticks if present else 0), str(ball.sleeping if present else false), str(ball.dragging if present else false), str(ball.linear_velocity.length() if present else 0), str(present)])
	_physics_file.flush()
