extends "res://verification/ReleaseProbe.gd"
const Animations = preload("res://pet/ShibaAnimations.gd")
var output := ""

func run(app: Node) -> void:
	_app = app
	output = app.argument("--phase2-probe")
	var span := clampf(float(app.argument("--phase2-span", "300")), 30, 300)
	var motion_span := clampf(float(app.argument("--phase2-motion-span", "60")), 15, 60)
	DirAccess.make_dir_recursive_absolute(output)
	_file = FileAccess.open(output.path_join("engine-samples.csv"), FileAccess.WRITE)
	_file.store_csv_line(["ticks_ms", "mode", "fps", "process_sec", "physics_sec", "engine_static_bytes", "nodes", "resources", "draw_calls", "texture_bytes", "render_bytes", "window_visible", "tree_paused", "render_loop", "physics_enabled", "presentation_live", "cache_count", "frames_drawn", "native_handle", "native_menu", "tray_visible", "world_seconds", "pinned_requested", "app_mode", "width", "height", "logical_width", "logical_height"])
	_next_record_ms = Time.get_ticks_msec() + 1000
	check("matching release engine", Engine.get_version_info().string == "4.7.2-stable (official)" and not OS.is_debug_build())
	check("native tray available", app.shell.tray_supported and app.shell.native_menu)
	app.presentation.motion_only = true
	app.presentation.actor.motion_only = true
	await _wait_wall(5)
	_mode = "motion_only"
	await _wait_wall(motion_span)
	check("single page at motion stage", app.catalog.cached_count() == 1)
	app.presentation.motion_only = false
	app.presentation.actor.motion_only = false
	app.presentation.actor.play("eat")
	app.presentation.actor.play("sleep")
	app.presentation.actor.play("idle")
	check("three pages at full art stage", app.catalog.cached_count() == 3)
	_mode = "compact_warmup"
	await _wait_wall(15)
	_mode = "compact_visible"
	await _wait_wall(span)
	app.set_mode(app.Mode.EXPANDED)
	var stress := Timer.new()
	stress.wait_time = 2
	var clips := Animations.clips()
	var cursor := [0]
	stress.timeout.connect(func():
		if is_instance_valid(app.presentation):
			app.presentation.actor.play(clips[cursor[0] % clips.size()])
			cursor[0] += 1)
	app.presentation.add_child(stress)
	stress.start()
	_mode = "expanded_warmup"
	await _wait_wall(10)
	_mode = "expanded_visible"
	await _wait_wall(span)
	stress.stop()
	app.shell.set_pinned(true)
	_mode = "cycle_checks"
	await _wait_wall(5)
	app.shell.set_pinned(false)
	var start_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for index: int in 20:
		app.set_mode(app.Mode.INACTIVE)
		await _wait_wall(0.6)
		var frames := Engine.get_frames_drawn()
		await _wait_wall(0.6)
		check("hidden art cycle " + str(index), Engine.get_frames_drawn() == frames and app.catalog.cached_count() == 0 and app.presentation == null and get_tree().paused and not app.physics_enabled)
		app.set_mode(app.Mode.COMPACT)
		await _wait_wall(0.1)
	check("no retained actor nodes after 20 cycles", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) <= start_nodes)
	app.set_mode(app.Mode.INACTIVE)
	_mode = "inactive_warmup"
	await _wait_wall(10)
	var frames_before := Engine.get_frames_drawn()
	var world_before: float = app.world.state.elapsed_world_seconds
	_mode = "inactive_tray"
	await _wait_wall(span)
	check("no frames during entire inactive sample", Engine.get_frames_drawn() == frames_before)
	check("world stopped for inactive sample", app.world.state.elapsed_world_seconds == world_before)
	app.shell.tray_menu.id_pressed.emit(0)
	check("restore recreates Shiba from native tray callback", is_instance_valid(app.presentation) and app.presentation.actor != null and not get_tree().paused and RenderingServer.render_loop_enabled)
	check("restore accounts elapsed time", app.world.state.elapsed_world_seconds > world_before)
	_file.close()
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	var result := FileAccess.open(output.path_join("integration-results.json"), FileAccess.WRITE)
	result.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size(), "engine": Engine.get_version_info(), "smoke": false}, "\t"))
	result.close()
	app.request_quit()
