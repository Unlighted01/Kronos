extends Node2D
const Layout = preload("res://room/RoomLayout.gd")
const Room = preload("res://room/TestRoom.gd")
var catalog: RefCounted
var snapshot_seed: Dictionary = {}
var viewport: SubViewport
var room: Room
var display: TextureRect
var controls: HBoxContainer
var roam: CheckButton
var _left := false
var _right := false
var _display_rect := Rect2()

func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = Layout.SIZE
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	room = Room.new()
	room.catalog = catalog
	room.initial_state = snapshot_seed
	viewport.add_child(room)
	display = TextureRect.new()
	display.texture = viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)
	controls = HBoxContainer.new()
	var control_theme := Theme.new()
	control_theme.default_font_size = 12
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("526650" if state == "normal" else "3d553e")
		style.content_margin_left = 6
		style.content_margin_right = 6
		control_theme.set_stylebox(state, "Button", style)
	for role: String in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		control_theme.set_color(role, "Button", Color.WHITE)
	for kind: String in ["Label", "CheckButton"]:
		for role: String in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			control_theme.set_color(role, kind, Color.WHITE if kind == "CheckButton" else Color("3f392e"))
	controls.theme = control_theme
	controls.add_theme_constant_override("separation", 5)
	add_child(controls)
	for direction: int in [-1, 1]:
		var button := _button("Left" if direction < 0 else "Right")
		button.button_down.connect(func(): _walk_button(direction, true))
		button.button_up.connect(func(): _walk_button(direction, false))
	var jump := _button("Jump")
	jump.pressed.connect(_jump)
	roam = CheckButton.new()
	roam.text = "Roam"
	roam.focus_mode = Control.FOCUS_NONE
	roam.tooltip_text = "Toggle autonomous exploration (T)"
	roam.add_theme_font_size_override("font_size", 12)
	roam.set_pressed_no_signal(room.pet.roaming)
	roam.toggled.connect(func(on: bool):
		room.pet.roaming = on
		room.pet.manual_direction = 0
		room.pet.path.clear())
	controls.add_child(roam)
	_button("Reset").pressed.connect(room.reset_room)
	var hint := Label.new()
	hint.text = "Drag toys"
	hint.add_theme_font_size_override("font_size", 12)
	hint.tooltip_text = "A/D or arrows: walk. Space: jump. Click a perch to explore."
	controls.add_child(hint)

func _button(label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 12)
	button.custom_minimum_size.y = 22
	controls.add_child(button)
	return button

func resize(size_value: Vector2) -> void:
	if display == null:
		return
	display.size = Vector2(size_value.x, maxf(20, size_value.y - 30))
	controls.position = Vector2(0, display.size.y + 4)
	controls.size.x = size_value.x
	var factor := minf(display.size.x / Layout.SIZE.x, display.size.y / Layout.SIZE.y)
	var fitted := Vector2(Layout.SIZE) * factor
	_display_rect = Rect2((display.size - fitted) * 0.5, fitted)

func room_point(point: Vector2) -> Vector2:
	return (point - _display_rect.position) * Vector2(Layout.SIZE) / _display_rect.size

func handle_pointer(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			room.pointer_up()
		elif _display_rect.has_point(event.position):
			room.pointer_down(room_point(event.position))
			roam.set_pressed_no_signal(room.pet.roaming)
	elif event is InputEventMouseMotion:
		if _display_rect.has_point(event.position):
			room.pointer_move(room_point(event.position))
		else:
			room.pointer_up(false)

func handle_key(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		room.pointer_up()
	if not event is InputEventKey or event.echo:
		return
	if event.keycode in [KEY_A, KEY_LEFT]:
		_walk_button(-1, event.pressed)
	elif event.keycode in [KEY_D, KEY_RIGHT]:
		_walk_button(1, event.pressed)
	elif event.pressed and event.keycode in [KEY_SPACE, KEY_UP, KEY_W]:
		_jump()
	elif event.pressed and event.keycode == KEY_R:
		room.reset_room()
	elif event.pressed and event.keycode == KEY_T:
		roam.button_pressed = not roam.button_pressed

func _walk_button(direction: int, down: bool) -> void:
	if direction < 0:
		_left = down
	else:
		_right = down
	roam.set_pressed_no_signal(false)
	room.pet.set_manual(float(_right) - float(_left))

func _jump() -> void:
	roam.set_pressed_no_signal(false)
	room.pet.set_manual(float(_right) - float(_left))
	room.pet.request_jump()

func release_controls() -> void:
	_left = false
	_right = false
	room.pet.manual_direction = 0
	room.pointer_up(false)

func snapshot() -> Dictionary:
	release_controls()
	return room.snapshot()
