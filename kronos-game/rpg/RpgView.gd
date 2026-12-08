extends Node2D
## Hosts the 320x144 RPG SubViewport, crisp nearest-neighbor display, HUD, and non-overlay Camp/Forge view.
const Strip = preload("res://rpg/WorldStrip.gd")
const Hud = preload("res://rpg/RpgHud.gd")

signal camp_requested
signal move_requested(event: InputEvent)
signal action_requested(action: String)

var catalog: RefCounted
var state: RefCounted
var viewport: SubViewport
var world: Strip
var display: TextureRect
var hud: Hud
var camp_open := false
var view_mode := "ground"
var reduced_motion := false

var _origin := Vector2.ZERO
var _size := Vector2(320, 144)
var _dragging := false
var _drag_started := false
var _drag_event: InputEventMouseButton
var _drag_point := Vector2.ZERO

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport = SubViewport.new()
	viewport.size = Vector2i(320, 144)
	viewport.world_2d = World2D.new()
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	world = Strip.new()
	world.catalog = catalog
	world.state = state
	world.view_mode = view_mode
	world.reduced_motion = reduced_motion
	viewport.add_child(world)
	world.world_changed.connect(_sync_hud)

	display = TextureRect.new()
	display.texture = viewport.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)

	hud = Hud.new()
	var icons_tex := catalog.acquire("rpg_icons") as Texture2D
	hud.setup(state, icons_tex, world.manifest.icons.items)
	hud.view_mode = view_mode
	hud.reduced_motion = reduced_motion
	hud.camp_toggled.connect(func(): camp_requested.emit())
	hud.view_cycled.connect(func(): action_requested.emit("cycle_view"))
	hud.reduced_motion_toggled.connect(func(): action_requested.emit("toggle_calm"))
	hud.forge_requested.connect(_on_forge_requested)
	hud.raid_requested.connect(_on_raid_requested)
	hud.stage_cycled.connect(_on_stage_cycled)
	hud.reset_confirmed.connect(_on_reset_confirmed)
	hud.quit_requested.connect(func(): action_requested.emit("quit"))
	add_child(hud)

	resize(_size)
	_sync_hud()

func _sync_hud() -> void:
	if hud == null or world == null:
		return
	hud.hero_mode = world.brain.mode
	hud.view_mode = view_mode
	hud.reduced_motion = reduced_motion
	hud.dungeon_remaining = world.dungeon_remaining_count()
	hud.queue_redraw()

func set_view_mode(value: String) -> void:
	view_mode = value
	if world != null:
		world.set_view_mode(value)
	if hud != null:
		hud.view_mode = value
		hud.queue_redraw()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if world != null:
		world.set_reduced_motion(value)
	if hud != null:
		hud.reduced_motion = value
		hud.queue_redraw()

func set_camp_open(open: bool) -> void:
	if world == null or open == camp_open:
		return
	camp_open = open
	world.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
	PhysicsServer2D.space_set_active(viewport.world_2d.space, not open)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED if open else SubViewport.UPDATE_ALWAYS
	display.visible = not open
	hud.set_camp_open(open)

func resize(value: Vector2) -> void:
	_size = value
	_origin = Vector2(floorf((value.x - 320.0) * 0.5), floorf((value.y - 144.0) * 0.5))
	if display != null:
		display.position = _origin
		display.size = Vector2(320, 144)
	if hud != null:
		hud.position = _origin

func handle_pointer(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			if _drag_started:
				move_requested.emit(event)
			_dragging = false
			_drag_started = false
			return
		var local: Vector2 = event.position - _origin
		if hud != null and hud.handle_click(local):
			return
		if camp_open:
			return
		if world != null and world.click_world(local):
			return
		_dragging = true
		_drag_point = event.position
		_drag_event = event.duplicate()
	elif event is InputEventMouseMotion:
		if hud != null:
			hud.set_hover(event.position - _origin)
		if _dragging:
			if not _drag_started and event.position.distance_to(_drag_point) >= 4.0:
				move_requested.emit(_drag_event)
				_drag_started = true
			if _drag_started:
				move_requested.emit(event)

func handle_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			action_requested.emit("cycle_view")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_D and not camp_open:
			_on_raid_requested()
			get_viewport().set_input_as_handled()

func release_controls() -> void:
	_dragging = false
	_drag_started = false

func _on_forge_requested() -> void:
	if state.forge_upgrade():
		world.trigger_forge_sequence(2)
		world._add_popup(world.props["anvil"].position + Vector2(0, -32), "GEAR +%d!" % int(state.data.gear_level), Color("ffe28a"))
		camp_requested.emit()

func _on_raid_requested() -> void:
	if world != null and state != null and state.is_safe_phase():
		world.start_dungeon_raid()

func _on_stage_cycled(delta_step: int) -> void:
	if state != null and state.cycle_selected_dungeon(delta_step):
		_sync_hud()

func _on_reset_confirmed() -> void:
	if state.reset_run():
		world.reset_world()
		camp_requested.emit()
