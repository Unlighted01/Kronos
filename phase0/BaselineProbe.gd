extends Node
## Measurement-only autoload, copied into the disposable snapshot; never production.
var _file: FileAccess
var _mode := "startup"
var _sample := 0

func _ready() -> void:
	_file = FileAccess.open(OS.get_environment("KRONOS_PHASE0_ENGINE_CSV"), FileAccess.WRITE)
	assert(_file != null, "Benchmark CSV must be writable")
	_file.store_csv_line(["ticks_ms", "mode", "fps", "process_sec", "physics_sec", "engine_static_bytes", "nodes", "resources", "draw_calls", "texture_bytes", "render_bytes", "left_open", "right_open", "studio_visible", "window_mode", "window_width", "window_height"])
	print("PHASE0_PROFILE=", OS.get_user_data_dir())
	print("PHASE0_VERSION=", Engine.get_version_info())
	_run.call_deferred()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_record)
	add_child(timer)
	timer.start()

func _record() -> void:
	var workspace := get_tree().current_scene
	if workspace == null:
		return
	var studio := workspace.get("studio_window") as Window
	var window_size := DisplayServer.window_get_size()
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
		str(workspace.get("is_left_open")), str(workspace.get("is_right_open")),
		str(studio != null and studio.visible), str(DisplayServer.window_get_mode()),
		str(window_size.x), str(window_size.y)
	])
	_file.flush()
	_sample += 1

func _run() -> void:
	await get_tree().create_timer(30.0).timeout
	var workspace := get_tree().current_scene
	workspace.set("is_left_open", false)
	workspace.set("is_right_open", false)
	workspace.call("_update_layout")
	get_window().show()
	_mode = "compact_visible"
	print("PHASE0_MODE=", _mode)
	await get_tree().create_timer(300.0).timeout
	workspace.call("toggle_left_panel")
	workspace.call("toggle_right_panel")
	workspace.call("open_productivity_studio", "dtr")
	_mode = "expanded_warmup"
	await get_tree().create_timer(15.0).timeout
	_mode = "expanded_legacy_studio_idle"
	print("PHASE0_MODE=", _mode)
	await get_tree().create_timer(300.0).timeout
	(workspace.get("studio_window") as Window).hide()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	_mode = "minimized_warmup"
	await get_tree().create_timer(15.0).timeout
	_mode = "minimized_legacy"
	print("PHASE0_MODE=", _mode)
	await get_tree().create_timer(300.0).timeout
	_mode = "complete"
	print("PHASE0_COMPLETE")
	_file.close()
	get_tree().quit()
