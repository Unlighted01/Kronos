extends "res://verification/ReleaseProbe.gd"
var _care_file: FileAccess
var _output := ""
var _stage := "capture"
var _captures: Dictionary = {}
var _fixture_step := 0

func until(predicate: Callable, seconds := 35.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if predicate.call(): return true
		await get_tree().process_frame
	return false

func capture(name_value: String) -> void:
	if _stage != "capture": return # Framebuffer readback belongs to visual review, not the memory workload.
	if not RenderingServer.render_loop_enabled: return
	await RenderingServer.frame_post_draw
	_app.shell.companion.get_texture().get_image().save_png(_output.path_join(name_value + ".png"))

func run(app: Node) -> void:
	_app = app
	# This native test window must not capture the user's normal PC input.
	app.shell.companion.hide()
	app.shell.companion.unfocusable = true
	app.shell.companion.mouse_passthrough = true
	app.shell.companion.gui_disable_input = true
	app.shell.show_companion()
	_output = app.argument("--phase4-probe")
	_stage = app.argument("--phase4-stage", "capture")
	DirAccess.make_dir_recursive_absolute(_output)
	_file = FileAccess.open(_output.path_join("engine-samples.csv"), FileAccess.WRITE)
	_file.store_csv_line(["ticks_ms", "mode", "fps", "process_sec", "physics_sec", "engine_static_bytes", "nodes", "resources", "draw_calls", "texture_bytes", "render_bytes", "window_visible", "tree_paused", "render_loop", "physics_enabled", "presentation_live", "cache_count", "frames_drawn", "native_handle", "native_menu", "tray_visible", "world_seconds", "pinned_requested", "app_mode", "width", "height", "logical_width", "logical_height"])
	_care_file = FileAccess.open(_output.path_join("care-samples.csv"), FileAccess.WRITE)
	_care_file.store_csv_line(["ticks_ms", "mode", "phase", "consumed", "trust", "food_id", "remaining", "receipts", "care_clock", "room_live", "roaming", "manual_direction", "recovery_count"])
	_next_record_ms = Time.get_ticks_msec() + 1000
	check("official release", not OS.is_debug_build() and Engine.get_version_info().string == "4.7.2-stable (official)")
	check("autonomous care is default", not app._movement_test and app.presentation.room.pet.roaming and not app.shell.game_controls_enabled)
	check("benchmark ignores physical input", app.shell.companion.unfocusable and app.shell.companion.mouse_passthrough and app.shell.companion.gui_disable_input)
	if _stage == "inactive":
		app.set_mode(app.Mode.EXPANDED)
		for page: String in ["motion", "expression", "sleep"]: app.catalog.acquire("shiba_" + page)
		await _wait_wall(3)
		app.care.data.needs.hunger = 100
		app.presentation.serve()
		check("hidden fixture preserves a partial meal", await until(func(): return int(app.care.data.bowl.get("remaining", 0)) == 2))
		var unit := int(app.care.data.bowl.id)
		var before := int(app.care.data.consumed)
		app.set_mode(app.Mode.INACTIVE)
		_mode = "inactive_warmup"
		await _wait_wall(10)
		check("hidden fixture releases room and cache", app.presentation == null and app.catalog.cached_count() == 0 and app.care.data.active.is_empty())
		var frames := Engine.get_frames_drawn()
		var clock := float(app.care.data.clock)
		_mode = "inactive_tray"
		await _wait_wall(300)
		check("hidden care renders no frames", Engine.get_frames_drawn() == frames)
		check("hidden care performs no simulation or consumption", float(app.care.data.clock) == clock and int(app.care.data.consumed) == before)
		app.shell.tray_menu.id_pressed.emit(0)
		check("care restores from tray", app.presentation != null and app.presentation.room.pet.roaming and not get_tree().paused)
		check("restored partial unit is unchanged", int(app.care.data.bowl.id) == unit and int(app.care.data.bowl.remaining) == 2)
		_mode = "restore_check"
		check("restored partial meal completes once", await until(func(): return int(app.care.data.consumed) == before + 1))
		finish()
		return
	if _stage == "restart-save":
		app.care.data.needs.hunger = 100
		app.presentation.serve()
		check("restart fixture reaches partial meal", await until(func(): return int(app.care.data.bowl.get("remaining", 0)) == 2))
		var marker := FileAccess.open(app.repository.directory.path_join("restart-marker.json"), FileAccess.WRITE)
		marker.store_string(JSON.stringify({"food_id": app.care.data.bowl.id, "consumed": app.care.data.consumed}))
		marker.close()
		app._save_checkpoint()
		finish()
		return
	if _stage == "restart-resume":
		var marker: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.repository.directory.path_join("restart-marker.json")))
		check("real process restart preserves partial unit", app.care.data.bowl.id == marker.food_id and int(app.care.data.bowl.remaining) == 2)
		check("real process restart consumes once", await until(func(): return int(app.care.data.consumed) == int(marker.consumed) + 1))
		check("same unit completes after restart", app.care.data.bowl.id == marker.food_id and int(app.care.data.bowl.remaining) == 0)
		finish()
		return
	await _wait_wall(2)
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.pressed = true
	app.shell._window_input(key)
	check("movement keys do not switch player pet to manual", app.presentation.room.pet.roaming and app.presentation.room.pet.manual_direction == 0)
	app.presentation.room.pet.actor.animation_event.connect(func(event_name: String, _token: int):
		if event_name in ["bite", "lick"] and app.presentation.room.director.kind == "feed":
			var food: String = app.care.data.bowl.kind
			if not _captures.has(food):
				_captures[food] = true
				capture.call_deferred(food + "-bite"))
	for index: int in 3:
		app.care.data.needs.hunger = 100
		app.care.data.needs.thirst = 100
		var before := int(app.care.data.consumed)
		app.presentation.food_picker.select(index)
		app.presentation.serve()
		check("prototype meal completes " + str(index), await until(func(): return int(app.care.data.consumed) == before + 1))
		check("meal finishes reaction " + str(index), await until(func(): return app.presentation.room.director.phase == "idle", 8))
	app.care.data.needs.hunger = 0
	app.presentation.food_picker.select(0)
	app.presentation.serve()
	await _wait_wall(0.2)
	await capture("refusal")
	check("full pet preserves food", int(app.care.data.bowl.remaining) == 3)
	await until(func(): return app.presentation.room.director.phase == "idle", 5)
	app.care.data.needs.hunger = 100
	app.presentation.room.director.request("feed")
	check("partial food before hide", await until(func(): return int(app.care.data.bowl.remaining) == 2))
	var food_id := int(app.care.data.bowl.id)
	var consumed_before := int(app.care.data.consumed)
	app.set_mode(app.Mode.INACTIVE)
	await _wait_wall(0.6)
	check("hide cancels action and releases care room", app.presentation == null and app.care.data.active.is_empty() and app.catalog.cached_count() == 0)
	app.set_mode(app.Mode.COMPACT)
	check("hide keeps partial food identity", int(app.care.data.bowl.id) == food_id and int(app.care.data.bowl.remaining) == 2)
	check("partial food resumes once", await until(func(): return int(app.care.data.consumed) == consumed_before + 1))
	await until(func(): return app.presentation.room.director.phase == "idle", 8)
	app.presentation.room.director.request("bed")
	check("bed approach succeeds", await until(func(): return app.presentation.room.director.phase == "sleeping"))
	await _wait_wall(0.5)
	await capture("nap")
	check("sleep body fits cushion", absf(app.presentation.room.pet.actor.position.y + 10) < 0.1)
	check("nap wakes naturally", await until(func(): return app.presentation.room.director.phase == "idle", 20))
	app.presentation.room.director.request("ball")
	check("ball play approach succeeds", await until(func(): return app.presentation.room.director.phase == "act" and app.presentation.room.director.kind == "ball"))
	await capture("ball-play")
	await until(func(): return app.presentation.room.director.phase == "idle", 8)
	await capture("compact")
	app.set_mode(app.Mode.EXPANDED)
	await _wait_wall(0.5)
	await capture("expanded")
	if checks.any(func(item: Dictionary): return not item.passed) or _stage == "capture":
		finish()
		return
	var span := clampf(float(app.argument("--phase4-sample", "900")), 30, 900)
	var stress := Timer.new()
	stress.wait_time = 12
	stress.process_mode = Node.PROCESS_MODE_PAUSABLE
	stress.timeout.connect(_exercise)
	app.presentation.add_child(stress)
	stress.start()
	app.set_mode(app.Mode.COMPACT)
	_mode = "compact_warmup"
	await _wait_wall(15)
	_mode = "compact_visible"
	await _wait_wall(span)
	app.set_mode(app.Mode.EXPANDED)
	_mode = "expanded_warmup"
	await _wait_wall(15)
	_mode = "expanded_visible"
	await _wait_wall(span)
	stress.stop()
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
		check("care world release cycle " + str(index), app.presentation == null and app.catalog.cached_count() == 0 and app.care.data.active.is_empty() and Engine.get_frames_drawn() == drawn)
		app.set_mode(app.Mode.COMPACT)
		await _wait_wall(0.2)
	check("care nodes remain bounded", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) <= start_nodes)
	app.set_mode(app.Mode.INACTIVE)
	_mode = "inactive_warmup"
	await _wait_wall(10)
	var drawn := Engine.get_frames_drawn()
	var clock_before := float(app.care.data.clock)
	consumed_before = int(app.care.data.consumed)
	_mode = "inactive_tray"
	await _wait_wall(300 if span == 900 else span)
	check("hidden care renders no frames", Engine.get_frames_drawn() == drawn)
	check("hidden care performs no simulation or consumption", float(app.care.data.clock) == clock_before and int(app.care.data.consumed) == consumed_before)
	app.shell.tray_menu.id_pressed.emit(0)
	check("care restores from tray", app.presentation != null and app.presentation.room.pet.roaming and not get_tree().paused)
	finish()

func _exercise() -> void:
	if not is_instance_valid(_app.presentation): return
	var director: Node = _app.presentation.room.director
	if director.phase != "idle": return
	if not _app.care.data.bowl.is_empty() and int(_app.care.data.bowl.remaining) > 0:
		_app.care.data.needs.hunger = 80
		_app.care.data.needs.thirst = 80
		director.request("feed")
		return
	var index := _fixture_step % 5
	_fixture_step += 1
	if index < 3:
		# Isolated soak fixture: keep all three prototypes exercised without starving.
		_app.care.data.needs.hunger = 80
		_app.care.data.needs.thirst = 80
		_app.presentation.food_picker.select(index)
		_app.presentation.serve()
	else: director.request("bed" if index == 3 else "ball")

func finish() -> void:
	_file.close()
	_care_file.close()
	var failed := checks.filter(func(item: Dictionary): return not item.passed)
	var result := FileAccess.open(_output.path_join("integration-results.json"), FileAccess.WRITE)
	result.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failed.size(), "failed": failed.size(), "stage": _stage, "sample_seconds": float(_app.argument("--phase4-sample", "900")), "consumed": _app.care.data.consumed, "trust": _app.care.data.trust, "receipts": _app.care.data.receipts.size()}, "\t"))
	result.close()
	_app.request_quit()

func _record() -> void:
	super._record()
	var live := is_instance_valid(_app.presentation)
	var data: Dictionary = _app.care.data
	var bowl: Dictionary = data.bowl
	_care_file.store_csv_line([str(Time.get_ticks_msec()), _mode, str(_app.presentation.room.director.phase if live else "hidden"), str(data.consumed), str(data.trust), str(bowl.get("id", 0)), str(bowl.get("remaining", 0)), str(data.receipts.size()), str(data.clock), str(live), str(_app.presentation.room.pet.roaming if live else false), str(_app.presentation.room.pet.manual_direction if live else 0), str(_app.presentation.room.pet.recovery_count if live else 0)])
	_care_file.flush()
