extends Node
const Repository = preload("res://core/SaveRepository.gd")
const Lease = preload("res://core/ProfileLease.gd")
const World = preload("res://core/WorldSession.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Shell = preload("res://desktop/DesktopShell.gd")
const RoomView = preload("res://room/RoomView.gd")
const CareView = preload("res://care/CareView.gd")
const Care = preload("res://care/CareLedger.gd")
const Wardrobe = preload("res://costumes/Wardrobe.gd")
const ExplorationState = preload("res://exploration/ExplorationState.gd")
enum Mode { COMPACT, EXPANDED, INACTIVE }
signal mode_changed(value: int)
var repository: Repository
var lease: Lease
var world: World
var catalog := Catalog.new()
var shell: Shell
var mode := Mode.COMPACT
var last_visible_mode := Mode.COMPACT
var presentation: Node2D
var physics_enabled := true
var _quitting := false
var _can_save := false
var _room_snapshot: Dictionary = {}
var care: Care
var wardrobe: Wardrobe
var exploration: ExplorationState
var _movement_test := false

static func argument(prefix: String, fallback: String = "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix + "="):
			return arg.substr(prefix.length() + 1)
	return fallback

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	var profile := argument("--profile-root", "user://game-only")
	lease = Lease.new()
	_can_save = lease.acquire(profile)
	repository = Repository.new(profile)
	var loaded := repository.load_state(int(Time.get_unix_time_from_system()))
	repository.read_only = repository.read_only or not _can_save
	world = World.new(loaded.state, int(Time.get_unix_time_from_system()), Time.get_ticks_msec())
	care = Care.new(world.state.care, _persist_care)
	care.read_only = repository.read_only
	wardrobe = Wardrobe.new(world.state.wardrobe, _persist_wardrobe)
	wardrobe.read_only = repository.read_only
	exploration = ExplorationState.new(world.state.exploration, _persist_exploration)
	exploration.read_only = repository.read_only
	care.offline(float(world.state.elapsed_world_seconds) - float(loaded.state.elapsed_world_seconds))
	exploration.reconcile(float(care.data.clock))
	_movement_test = argument("--movement-test") == "true"
	shell = Shell.new()
	shell.pet_surface = not _movement_test
	if not _movement_test:
		shell.compact_size = Vector2i(320, 144)
		shell.expanded_size = Vector2i(420, 320)
	add_child(shell)
	shell.build()
	shell.game_controls_enabled = _movement_test
	shell.action_requested.connect(_action)
	shell.scale_requested.connect(_change_scale)
	shell.stage.resized.connect(_position_placeholder)
	shell.stage.gui_input.connect(func(event: InputEvent):
		if is_instance_valid(presentation): presentation.handle_pointer(event))
	shell.game_input.connect(func(event: InputEvent):
		if is_instance_valid(presentation): presentation.handle_key(event))
	shell.controls_released.connect(func():
		if is_instance_valid(presentation): presentation.release_controls())
	shell.stage.mouse_exited.connect(func():
		if is_instance_valid(presentation) and is_instance_valid(presentation.room): presentation.room.pointer_up(false))
	var prefs: Dictionary = world.state.preferences
	last_visible_mode = int(prefs.last_visible_mode)
	if not _movement_test: last_visible_mode = Mode.COMPACT
	shell.set_pinned(prefs.pinned)
	if prefs.has("window_position"):
		shell.companion.position = Vector2i(int(prefs.window_position[0]), int(prefs.window_position[1]))
	else:
		var rect := DisplayServer.screen_get_usable_rect()
		shell.companion.position = rect.position + Vector2i(16, maxi(0, rect.size.y - 160))
	if not _can_save:
		shell.set_error("This profile is already open or cannot be saved. Existing progress is protected.")
	elif not loaded.ok:
		shell.set_error("Your progress could not be loaded. Existing save files have been kept.")
	elif loaded.source != "primary" and loaded.source != "fresh":
		shell.set_error("Your progress was recovered from a backup.")
	set_mode(last_visible_mode)
	_save_checkpoint()
	var autosave := Timer.new()
	autosave.wait_time = 60.0
	autosave.process_mode = Node.PROCESS_MODE_PAUSABLE
	autosave.timeout.connect(_save_checkpoint)
	add_child(autosave)
	autosave.start()
	get_tree().root.close_requested.connect(request_quit)
	if OS.has_feature("phase1_benchmark") and not argument("--phase4-probe").is_empty():
		var path := "res://verification/CareReleaseProbe.gd"
		var runner: Node = load(path).new()
		add_child(runner)
		runner.call_deferred("run", self)
	if OS.has_feature("phase1_benchmark") and not argument("--phase5-probe").is_empty():
		var runner: Node = load("res://verification/CostumeReleaseProbe.gd").new()
		add_child(runner)
		runner.call_deferred("run", self)
	if OS.has_feature("phase1_benchmark") and not argument("--phase6-probe").is_empty():
		var runner: Node = load("res://verification/ExplorationReleaseProbe.gd").new()
		add_child(runner)
		runner.call_deferred("run", self)

	if OS.has_feature("phase1_benchmark") and not argument("--phase7-probe").is_empty():
		var runner: Node = load("res://verification/WoodlandReleaseProbe.gd").new()
		add_child(runner)
		runner.call_deferred("run", self)
func set_mode(value: int) -> void:
	if value not in [Mode.COMPACT, Mode.EXPANDED, Mode.INACTIVE]:
		return
	if value == Mode.COMPACT and wardrobe != null: wardrobe.cancel_preview()
	if value == Mode.INACTIVE:
		wardrobe.cancel_preview()
		if is_instance_valid(presentation):
			_room_snapshot = presentation.snapshot()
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
		# Rendering must be enabled before showing a native child window.
		RenderingServer.render_loop_enabled = true
		Engine.max_fps = 30
		OS.low_processor_usage_mode_sleep_usec = 33333
		get_tree().paused = false
		PhysicsServer2D.set_active(true)
		physics_enabled = true
		mode = value as Mode
		last_visible_mode = mode
		var elapsed_before := float(world.state.elapsed_world_seconds)
		world.checkpoint(int(Time.get_unix_time_from_system()), Time.get_ticks_msec())
		if was_inactive:
			care.offline(float(world.state.elapsed_world_seconds) - elapsed_before)
			exploration.reconcile(float(care.data.clock))
		world.state.preferences.last_visible_mode = mode
		shell.set_layout(mode == Mode.EXPANDED, float(world.state.preferences.ui_scale))
		if not is_instance_valid(presentation):
			presentation = RoomView.new() if _movement_test else CareView.new()
			presentation.catalog = catalog
			if _movement_test: presentation.snapshot_seed = _room_snapshot
			else:
				presentation.ledger = care
				presentation.wardrobe = wardrobe
				presentation.exploration = exploration
			shell.stage.add_child(presentation)
			if not _movement_test:
				presentation.menu_requested.connect(func(): _action("expand"))
				presentation.move_requested.connect(shell._drag_input)
		_position_placeholder()
		shell.show_companion()
	mode_changed.emit(mode)

func _position_placeholder() -> void:
	if is_instance_valid(presentation):
		presentation.position = Vector2.ZERO
		presentation.resize(shell.stage.size)

func _action(action: String) -> void:
	match action:
		"compact": set_mode(Mode.COMPACT)
		"expanded": set_mode(Mode.EXPANDED)
		"expand": set_mode(Mode.COMPACT if mode == Mode.EXPANDED else Mode.EXPANDED)
		"restore": set_mode(last_visible_mode)
		"inactive": set_mode(Mode.INACTIVE)
		"pin":
			shell.set_pinned(not shell.pinned)
			world.state.preferences.pinned = shell.pinned
			_save_checkpoint()
		"quit": request_quit()

func _change_scale(value: float) -> void:
	if value not in [1.0, 1.25, 1.5, 2.0]:
		return
	world.state.preferences.ui_scale = value
	shell.set_layout(mode == Mode.EXPANDED, value)
	_save_checkpoint()

func _save_checkpoint() -> bool:
	if repository == null or world == null or repository.read_only:
		return false
	var pos := shell.companion.position
	world.state.preferences.window_position = [pos.x, pos.y]
	if care != null:
		if not _movement_test and is_instance_valid(presentation) and is_instance_valid(presentation.room): care.room_snapshot(presentation.room.snapshot())
		world.state.care = care.data.duplicate(true)
	_capture_exploration()
	var result := repository.save_state(world.checkpoint(int(Time.get_unix_time_from_system()), Time.get_ticks_msec()))
	if result != OK:
		shell.set_error("Your progress could not be saved. Please check available storage.")
	return result == OK

func _capture_exploration() -> void:
	if exploration == null: return
	if not _movement_test and is_instance_valid(presentation) and is_instance_valid(presentation.room) and presentation.room.room_id == exploration.data.current:
		exploration.snapshot(exploration.data.current, presentation.room.snapshot())
	world.state.exploration = exploration.data.duplicate(true)
	world.state.pet.room_id = exploration.data.current
	for id: String in ExplorationState.IDS: world.state.rooms[id] = {"discovered": exploration.data.discovered[id]}

func _persist_exploration(candidate: Dictionary) -> bool:
	if repository == null or repository.read_only: return false
	var previous: Dictionary = world.state.exploration
	var pet_before: Dictionary = world.state.pet.duplicate(true)
	var rooms_before: Dictionary = world.state.rooms.duplicate(true)
	world.state.exploration = candidate.duplicate(true)
	world.state.pet.room_id = candidate.current
	for id: String in ExplorationState.IDS: world.state.rooms[id] = {"discovered": candidate.discovered[id]}
	world.state.care = care.data.duplicate(true)
	world.state.wardrobe = wardrobe.data.duplicate(true)
	var result := repository.save_state(world.checkpoint(int(Time.get_unix_time_from_system()), Time.get_ticks_msec()))
	if result != OK:
		world.state.exploration = previous
		world.state.pet = pet_before
		world.state.rooms = rooms_before
		if shell != null: shell.set_error("Your journey could not be saved. Staying in this room.")
	return result == OK

func _persist_wardrobe(candidate: Dictionary) -> bool:
	if repository == null or repository.read_only: return false
	var before: Dictionary = world.state.wardrobe
	world.state.wardrobe = candidate.duplicate(true)
	# Keep current care progress when an outfit is equipped mid-meal.
	world.state.care = care.data.duplicate(true)
	_capture_exploration()
	var result := repository.save_state(world.checkpoint(int(Time.get_unix_time_from_system()), Time.get_ticks_msec()))
	if result != OK:
		world.state.wardrobe = before
		shell.set_error("Your outfit could not be saved. Please check available storage.")
	return result == OK

func _persist_care(candidate: Dictionary) -> bool:
	if repository == null or repository.read_only: return false
	var before: Dictionary = world.state.care
	world.state.care = candidate.duplicate(true)
	_capture_exploration()
	var result := repository.save_state(world.checkpoint(int(Time.get_unix_time_from_system()), Time.get_ticks_msec()))
	if result != OK:
		world.state.care = before
		if shell != null: shell.set_error("Care progress could not be saved. Your previous progress is protected.")
	return result == OK

func request_quit() -> void:
	if _quitting:
		return
	_quitting = true
	if is_instance_valid(presentation): _room_snapshot = presentation.snapshot()
	_save_checkpoint()
	lease.release()
	get_tree().quit()

func _exit_tree() -> void:
	if lease != null:
		lease.release()
