extends Node
const Format = preload("res://core/StateFormat.gd")
const Repository = preload("res://core/SaveRepository.gd")
const Lease = preload("res://core/ProfileLease.gd")
const World = preload("res://core/WorldSession.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Shell = preload("res://desktop/DesktopShell.gd")
const RpgState = preload("res://rpg/RpgState.gd")
const Snapshot = preload("res://rpg/TraySnapshot.gd")
const RpgView = preload("res://rpg/RpgView.gd")

enum Mode { COMPACT, EXPANDED, INACTIVE }
signal mode_changed(value: int)

var repository: Repository
var lease: Lease
var world: World
var catalog := Catalog.new()
var shell: Shell
var rpg: RpgState
var presentation: RpgView
var mode := Mode.COMPACT
var last_visible_mode := Mode.COMPACT
var physics_enabled := true
var _quitting := false
var _can_save := false
var _save_failed := false
var _suspended: Dictionary = {}

func _ticks() -> int:
	return Time.get_ticks_msec()

func _wall_time() -> int:
	return int(Time.get_unix_time_from_system())

static func argument(prefix: String, fallback: String = "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix + "="):
			return arg.substr(prefix.length() + 1)
	return fallback

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	var profile := argument("--profile-root", "user://kronos-rpg")
	lease = Lease.new()
	_can_save = lease.acquire(profile)
	repository = Repository.new(profile)
	repository.lease = lease
	var now_unix := _wall_time()
	var loaded := repository.load_state(now_unix)
	repository.read_only = repository.read_only or not _can_save
	world = World.new(loaded.state, now_unix, _ticks())
	rpg = RpgState.new(world.state.rpg, _persist_rpg)
	rpg.read_only = repository.read_only
	rpg.apply_offline(float(world.state.elapsed_world_seconds) - float(loaded.state.elapsed_world_seconds))

	shell = Shell.new()
	shell.compact_size = Vector2i(320, 144)
	shell.expanded_size = Vector2i(320, 288)
	shell.hide_chrome = true
	add_child(shell)
	shell.build()
	shell.action_requested.connect(_action)
	shell.scale_requested.connect(_change_scale)
	shell.stage.resized.connect(_position_presentation)
	shell.stage.gui_input.connect(func(event: InputEvent):
		if is_instance_valid(presentation): presentation.handle_pointer(event))
	shell.game_input.connect(func(event: InputEvent):
		if is_instance_valid(presentation): presentation.handle_key(event))
	shell.controls_released.connect(func():
		if is_instance_valid(presentation): presentation.release_controls())
	shell.position_changed.connect(_sync_dock_layout)

	var prefs: Dictionary = world.state.preferences
	# Retire the preview setting without changing existing 1/2/3 choices.
	if prefs.get("scale_150", false) == true:
		prefs.ui_scale = 2.0
	prefs.erase("scale_150")
	last_visible_mode = Mode.COMPACT
	shell.set_pinned(bool(prefs.pinned))
	if prefs.has("window_position"):
		shell.companion.position = Vector2i(int(prefs.window_position[0]), int(prefs.window_position[1]))
	else:
		var rect := DisplayServer.screen_get_usable_rect()
		shell.companion.position = rect.position + Vector2i(16, maxi(0, rect.size.y - 160))

	if lease.incomplete:
		shell.set_error("Incomplete session.lock. Read-only. See README for profile recovery.")
	elif not _can_save:
		shell.set_error("This profile is already open or cannot be saved. Progress is read-only.")
	elif not loaded.ok:
		shell.set_error("Save could not be loaded. Existing save files were protected.")
	elif loaded.source != "primary" and loaded.source != "fresh":
		shell.set_error("Progress recovered from backup.")

	set_mode(last_visible_mode)
	if rpg.wipe_due():
		presentation.world.request_return_to_town(true)
	elif rpg.is_in_expedition():
		presentation.world.show_restart_checkpoint()
	_save_checkpoint()

	var autosave := Timer.new()
	autosave.wait_time = 30.0
	autosave.process_mode = Node.PROCESS_MODE_PAUSABLE
	autosave.timeout.connect(_save_checkpoint)
	add_child(autosave)
	autosave.start()
	get_tree().root.close_requested.connect(request_quit)

func set_mode(value: int) -> void:
	if value not in [Mode.COMPACT, Mode.EXPANDED, Mode.INACTIVE]:
		return
	if value == Mode.INACTIVE:
		if mode == Mode.INACTIVE:
			return
		if is_instance_valid(presentation):
			var strip := presentation.world
			if rpg.is_in_expedition() or rpg.is_dungeon_phase() or strip.is_transitioning() or not rpg.pending_outcome().is_empty():
				_suspended = Snapshot.capture(strip)
			presentation.process_mode = Node.PROCESS_MODE_DISABLED
		_save_checkpoint()
		mode = Mode.INACTIVE
		shell.hide_companion()
		if is_instance_valid(presentation):
			presentation.queue_free()
			presentation = null
		catalog.release_all()
		get_tree().paused = true
		PhysicsServer2D.set_active(false)
		physics_enabled = false
		RenderingServer.render_loop_enabled = false
		Engine.max_fps = 4
		OS.low_processor_usage_mode = true
		OS.low_processor_usage_mode_sleep_usec = 250000
	else:
		var was_inactive := mode == Mode.INACTIVE
		RenderingServer.render_loop_enabled = true
		Engine.max_fps = 30
		OS.low_processor_usage_mode_sleep_usec = 33333
		get_tree().paused = false
		PhysicsServer2D.set_active(true)
		physics_enabled = true
		mode = value as Mode
		last_visible_mode = mode
		var elapsed_before := float(world.state.elapsed_world_seconds)
		world.checkpoint(_wall_time(), _ticks())
		if was_inactive and _suspended.is_empty():
			rpg.apply_offline(float(world.state.elapsed_world_seconds) - elapsed_before)
		world.state.preferences.last_visible_mode = mode
		var target_h := 144 if mode == Mode.EXPANDED else (96 if (is_instance_valid(presentation) and presentation.camp_open) else 0)
		shell.set_panel_layout(target_h, float(world.state.preferences.ui_scale))
		if not is_instance_valid(presentation):
			presentation = RpgView.new()
			presentation.catalog = catalog
			presentation.state = rpg
			presentation.view_mode = str(world.state.preferences.get("view_mode", "ground"))
			presentation.reduced_motion = bool(world.state.preferences.get("reduced_motion", false))
			presentation.ui_scale = shell.ui_scale
			presentation.pinned = bool(world.state.preferences.get("pinned", true))
			presentation.initial_camera_mode = str(world.state.preferences.get("camera_mode", "follow"))
			presentation.initial_camera_target = str(world.state.preferences.get("camera_target", "founder_paladin"))
			shell.stage.add_child(presentation)
			if not _suspended.is_empty():
				Snapshot.restore(presentation.world, _suspended)
				_suspended = {}
			presentation.camp_requested.connect(func(): _action("quick_menu"))
			presentation.panel_mode_requested.connect(func(open: bool): set_mode(Mode.EXPANDED if open else Mode.COMPACT))
			presentation.move_requested.connect(shell._drag_input)
			presentation.action_requested.connect(_action)
			presentation.scale_requested.connect(_change_scale)
			presentation.camera_pref_changed.connect(_on_camera_pref_changed)
		presentation.set_ui_scale(shell.ui_scale)
		presentation.set_panel_open(mode == Mode.EXPANDED)
		_sync_dock_layout()
		shell.show_companion()
	mode_changed.emit(mode)

func _active_menu_height() -> int:
	if mode == Mode.EXPANDED:
		return 144
	if is_instance_valid(presentation) and presentation.camp_open:
		return 96
	return 0

func _sync_dock_layout() -> void:
	if not is_instance_valid(presentation):
		return
	presentation.position = Vector2.ZERO
	presentation.set_dock_layout(shell.menu_height, shell.menu_above, shell.will_drop_up(96))
	presentation.resize(shell.stage.size)

func _position_presentation() -> void:
	_sync_dock_layout()

func _set_quick_menu(open: bool) -> void:
	if mode == Mode.INACTIVE:
		set_mode(Mode.COMPACT)
	elif mode == Mode.EXPANDED:
		mode = Mode.COMPACT
		last_visible_mode = mode
		world.state.preferences.last_visible_mode = mode
		if is_instance_valid(presentation):
			presentation.set_panel_open(false)
		mode_changed.emit(mode)
	if is_instance_valid(presentation):
		presentation.set_camp_open(open)
		shell.set_panel_layout(96 if open else 0, float(world.state.preferences.ui_scale))
		presentation.set_ui_scale(shell.ui_scale)
		_sync_dock_layout()

func _action(action: String) -> void:
	match action:
		"escape":
			if mode == Mode.EXPANDED:
				set_mode(Mode.COMPACT)
			elif is_instance_valid(presentation) and presentation.camp_open:
				_set_quick_menu(false)
			else:
				set_mode(Mode.INACTIVE)
		"quick_menu":
			var should_open := true
			if mode == Mode.COMPACT and is_instance_valid(presentation) and presentation.camp_open:
				should_open = false
			_set_quick_menu(should_open)
		"quick_menu_open":
			_set_quick_menu(true)
		"compact":
			if is_instance_valid(presentation):
				presentation.set_camp_open(false)
			set_mode(Mode.COMPACT)
		"expanded": set_mode(Mode.EXPANDED)
		"expand": set_mode(Mode.COMPACT if mode == Mode.EXPANDED else Mode.EXPANDED)
		"restore": set_mode(last_visible_mode)
		"inactive": set_mode(Mode.INACTIVE)
		"pin":
			shell.set_pinned(not shell.pinned)
			world.state.preferences.pinned = shell.pinned
			if is_instance_valid(presentation):
				presentation.set_pinned(shell.pinned)
			_save_checkpoint()
		"cycle_view":
			if is_instance_valid(presentation):
				var idx: int = Format.VIEW_MODES.find(presentation.view_mode)
				var next: String = Format.VIEW_MODES[(idx + 1) % Format.VIEW_MODES.size()]
				presentation.set_view_mode(next)
				world.state.preferences.view_mode = next
				_save_checkpoint()
		"toggle_calm":
			if is_instance_valid(presentation):
				var calm := not presentation.reduced_motion
				presentation.set_reduced_motion(calm)
				world.state.preferences.reduced_motion = calm
				_save_checkpoint()
		"save":
			_save_checkpoint()
		"quit": request_quit()

func _change_scale(value: float) -> void:
	if value not in Format.VALID_SCALES:
		return
	world.state.preferences.ui_scale = value
	shell.set_panel_layout(_active_menu_height(), value)
	if is_instance_valid(presentation):
		presentation.set_ui_scale(shell.ui_scale)
		_sync_dock_layout()
	_save_checkpoint()

func _on_camera_pref_changed(cam_mode: String, cam_target: String) -> void:
	if cam_mode in Format.CAMERA_MODES:
		world.state.preferences.camera_mode = cam_mode
	if not cam_target.is_empty():
		world.state.preferences.camera_target = cam_target
	_save_checkpoint()

func _persist_rpg(candidate: Dictionary) -> bool:
	if repository == null or repository.read_only:
		return false
	var before: Dictionary = world.state.rpg
	world.state.rpg = candidate.duplicate(true)
	var result := repository.save_state(world.checkpoint(_wall_time(), _ticks()))
	if result != OK:
		world.state.rpg = before
	_report_save_result(result)
	return result == OK

func _report_save_result(result: Error) -> void:
	if shell == null:
		return
	if result != OK:
		_save_failed = true
		shell.set_error("Progress could not be saved.")
	elif _save_failed:
		_save_failed = false
		shell.set_error("")

func _save_checkpoint() -> bool:
	if repository == null or world == null or repository.read_only:
		return false
	var pos := shell.strip_screen_position()
	world.state.preferences.window_position = [pos.x, pos.y]
	if rpg != null:
		world.state.rpg = rpg.data.duplicate(true)
	# A hidden save or quit must leave the original hide timestamp intact.
	var checkpoint := world.state.duplicate(true) if mode == Mode.INACTIVE else world.checkpoint(_wall_time(), _ticks())
	var result := repository.save_state(checkpoint)
	if result != OK or rpg == null or rpg.pending_outcome().is_empty():
		_report_save_result(result)
	return result == OK

func request_quit() -> void:
	if _quitting:
		return
	_quitting = true
	_save_checkpoint()
	lease.release()
	_quit_tree()

func _quit_tree() -> void:
	get_tree().quit()

func _exit_tree() -> void:
	if lease != null:
		lease.release()
