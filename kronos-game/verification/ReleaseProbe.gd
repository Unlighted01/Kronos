extends Node
var _app: Node
var _file: FileAccess
var _mode := "preflight"
var checks: Array[Dictionary] = []
var _next_record_ms := 0

func _process(_delta: float) -> void:
	if _file != null and _file.is_open() and Time.get_ticks_msec() >= _next_record_ms:
		_next_record_ms = Time.get_ticks_msec() + 1000
		_record()

func _wait_wall(seconds: float) -> void:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

class Pulse extends Node:
	var ticks := 0
	func _physics_process(_delta: float) -> void:
		ticks += 1

func check(label: String, passed: bool) -> void:
	checks.append({"name": label, "passed": passed})
	if not passed:
		push_error(label)

func run(app: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_app = app
	var output: String = app.argument("--benchmark-output")
	var smoke := OS.get_cmdline_user_args().has("--smoke")
	_file = FileAccess.open(output.path_join("engine-samples.csv"), FileAccess.WRITE)
	assert(_file != null)
	_file.store_csv_line(["ticks_ms", "mode", "fps", "process_sec", "physics_sec", "engine_static_bytes", "nodes", "resources", "draw_calls", "texture_bytes", "render_bytes", "window_visible", "tree_paused", "render_loop", "physics_enabled", "presentation_live", "cache_count", "frames_drawn", "native_handle", "native_menu", "tray_visible", "world_seconds", "pinned_requested", "app_mode", "width", "height", "logical_width", "logical_height"])
	_next_record_ms = Time.get_ticks_msec() + 1000
	await _wait_wall(2.0)
	check("matching release engine", Engine.get_version_info().string == "4.7.2-stable (official)")
	check("not debug template", not OS.is_debug_build())
	check("tray restoration path", app.shell.tray_supported and app.shell.native_menu)
	for scale_value: float in [1.0, 1.25, 1.5, 2.0]:
		app._change_scale(scale_value)
		check("scale %s" % scale_value, app.shell.companion.content_scale_size == Vector2i(480, 240) and app.shell.companion.size.x >= 480)
	app._change_scale(1.0)
	app.shell.set_pinned(true)
	check("native topmost request accepted", app.shell.companion.always_on_top)
	await _wait_wall(5.0)
	app.shell.set_pinned(false)
	app.shell.companion.mode = Window.MODE_MINIMIZED
	await _wait_wall(3.0)
	check("native minimization enters inactive mode", app.mode == app.Mode.INACTIVE and not RenderingServer.render_loop_enabled)
	app.shell.tray_menu.id_pressed.emit(0)
	check("tray menu signal restores paused app", app.mode == app.Mode.COMPACT and app.shell.companion.visible and not get_tree().paused)
	var pulse := Pulse.new()
	pulse.process_mode = Node.PROCESS_MODE_PAUSABLE
	app.shell.stage.add_child(pulse)
	await _wait_wall(0.2)
	check("physics runs when visible", pulse.ticks > 0)
	var start_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for index: int in (4 if smoke else 20):
		app.set_mode(app.Mode.INACTIVE)
		await _wait_wall(0.6)
		var frozen := pulse.ticks
		var drawn := Engine.get_frames_drawn()
		await _wait_wall(0.6)
		check("inactive cycle %d" % index, pulse.ticks == frozen and Engine.get_frames_drawn() == drawn and get_tree().paused and not RenderingServer.render_loop_enabled and not app.shell.companion.visible and app.presentation == null)
		app.set_mode(app.Mode.COMPACT)
		await _wait_wall(0.1)
	check("mode cycles do not leak nodes", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) <= start_nodes + 2)
	pulse.queue_free()
	var span := 3.0 if smoke else 300.0
	await _wait_wall(2.0 if smoke else 15.0)
	_mode = "compact_visible"
	print("PHASE1_MODE=", _mode)
	await _wait_wall(span)
	_app.set_mode(_app.Mode.EXPANDED)
	_mode = "expanded_warmup"
	await _wait_wall(2.0 if smoke else 10.0)
	_mode = "expanded_visible"
	print("PHASE1_MODE=", _mode)
	await _wait_wall(span)
	_app.set_mode(_app.Mode.INACTIVE)
	_mode = "inactive_warmup"
	await _wait_wall(2.0 if smoke else 10.0)
	_mode = "inactive_tray"
	print("PHASE1_MODE=", _mode)
	var inactive_frames := Engine.get_frames_drawn()
	var inactive_world: float = _app.world.state.elapsed_world_seconds
	await _wait_wall(span)
	check("entire inactive sample draws no frames", Engine.get_frames_drawn() == inactive_frames)
	check("world does not tick in inactive mode", _app.world.state.elapsed_world_seconds == inactive_world)
	var before_resume: float = _app.world.state.elapsed_world_seconds
	_app.set_mode(_app.Mode.COMPACT)
	check("elapsed time reconciles on resume", _app.world.state.elapsed_world_seconds > before_resume)
	check("rendering restores", RenderingServer.render_loop_enabled and _app.shell.companion.visible and not get_tree().paused)
	_file.close()
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	var result := FileAccess.open(output.path_join("integration-results.json"), FileAccess.WRITE)
	result.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size(), "engine": Engine.get_version_info(), "smoke": smoke}, "\t"))
	result.close()
	print("PHASE1_COMPLETE failures=", failures.size())
	_app.request_quit()

func _record() -> void:
	var window: Window = _app.shell.companion
	_file.store_csv_line([
		str(Time.get_ticks_msec()), _mode,
		str(Performance.get_monitor(Performance.TIME_FPS)),
		str(Performance.get_monitor(Performance.TIME_PROCESS)),
		str(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)),
		str(Performance.get_monitor(Performance.MEMORY_STATIC)),
		str(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		str(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		str(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		str(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		str(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		str(window.visible), str(get_tree().paused), str(RenderingServer.render_loop_enabled),
		str(_app.physics_enabled), str(is_instance_valid(_app.presentation)),
		str(_app.catalog.cached_count()), str(Engine.get_frames_drawn()),
		str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, window.get_window_id()) if window.visible else 0),
		str(_app.shell.native_menu), str(_app.shell.tray.visible), str(_app.world.state.elapsed_world_seconds), str(_app.shell.pinned),
		str(_app.mode), str(window.size.x), str(window.size.y), str(window.content_scale_size.x), str(window.content_scale_size.y)
	])
	_file.flush()
