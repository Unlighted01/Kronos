extends Node
signal action_requested(action: String)
signal scale_requested(value: float)
signal game_input(event: InputEvent)
signal controls_released

const COMPACT_SIZE := Vector2i(480, 240)
const EXPANDED_SIZE := Vector2i(768, 432)
var companion: Window
var stage: Control
var status: Label
var tray: StatusIndicator
var tray_menu: PopupMenu
var tray_supported := false
var native_menu := false
var pinned := false
var ui_scale := 1.0
var expanded := false
var game_controls_enabled := true
var compact_size := COMPACT_SIZE
var expanded_size := EXPANDED_SIZE
var pet_surface := false
var header: HBoxContainer
var chrome: Control
var _drag_start := Vector2i.ZERO
var _drag_origin := Vector2i.ZERO
var _dragging := false
var _size_button: Button
var _pin_button: Button
var _scale_picker: OptionButton
var _last_dpi := 96

func build() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Root remains an unfocusable, minimized host; only the native child is shown.
	get_tree().root.unfocusable = true
	get_tree().root.mode = Window.MODE_MINIMIZED
	companion = Window.new()
	companion.name = "Companion"
	companion.title = "Kronos"
	companion.visible = false
	companion.borderless = true
	companion.transparent = true
	companion.transparent_bg = true
	companion.unresizable = true
	companion.transient = false
	companion.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	companion.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var woodland_theme := preload("res://desktop/WoodlandTheme.gd").make(12)
	companion.theme = woodland_theme
	add_child(companion)
	companion.close_requested.connect(func(): action_requested.emit("inactive"))
	companion.window_input.connect(_window_input)
	companion.focus_exited.connect(func(): controls_released.emit())
	var surface := PanelContainer.new()
	var background := StyleBoxFlat.new()
	background.bg_color = Color.TRANSPARENT if pet_surface else Color("f3eddc")
	surface.add_theme_stylebox_override("panel", background)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	companion.add_child(surface)
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 0 if pet_surface else 12)
	surface.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0 if pet_surface else 8)
	margin.add_child(column)
	header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	if pet_surface:
		var paper := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("f3eddc")
		paper.add_theme_stylebox_override("panel", style)
		column.add_child(paper)
		paper.add_child(header)
		chrome = paper
	else:
		column.add_child(header)
		chrome = header
	var title := Label.new()
	title.text = "Kronos"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title.gui_input.connect(_drag_input)
	header.add_child(title)
	_size_button = _button("Expand", "expand", header)
	_pin_button = _button("Pin", "pin", header)
	if not pet_surface:
		_button("Hide", "inactive", header)
		_button("Quit", "quit", header)
	var sizes := OptionButton.new()
	_scale_picker = sizes
	for value: int in [100, 125, 150, 200]:
		sizes.add_item(str(value) + "%")
	sizes.tooltip_text = "Window size"
	sizes.item_selected.connect(func(index: int): scale_requested.emit([1.0, 1.25, 1.5, 2.0][index]))
	header.add_child(sizes)
	stage = Control.new()
	stage.name = "WorldView"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	stage.clip_contents = true
	column.add_child(stage)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.hide()
	column.add_child(status)
	_setup_tray()
	var bounds_timer := Timer.new()
	bounds_timer.wait_time = 2.0
	bounds_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	bounds_timer.timeout.connect(_display_watch)
	add_child(bounds_timer)
	bounds_timer.start()

func _button(label: String, action: String, parent: Node) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 32
	button.pressed.connect(func(): action_requested.emit(action))
	parent.add_child(button)
	return button

func _setup_tray() -> void:
	tray_supported = DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR)
	if not tray_supported:
		return
	tray_menu = PopupMenu.new()
	tray_menu.name = "TrayMenu"
	tray_menu.prefer_native_menu = true
	tray_menu.add_item("Show companion", 0)
	tray_menu.add_item("Expand", 1)
	tray_menu.add_check_item("Always on top", 2)
	tray_menu.add_separator()
	tray_menu.add_item("Quit", 3)
	add_child(tray_menu)
	tray_menu.id_pressed.connect(func(id: int):
		action_requested.emit({0: "compact", 1: "expanded", 2: "pin", 3: "quit"}.get(id, "compact")))
	tray = StatusIndicator.new()
	tray.name = "Tray"
	# Functional placeholder icon, 1 KiB; no art files or legacy artwork.
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.9, 0.92, 0.93))
	image.fill_rect(Rect2i(4, 4, 8, 8), Color(0.15, 0.18, 0.2))
	tray.icon = ImageTexture.create_from_image(image)
	tray.tooltip = "Kronos"
	add_child(tray)
	if NativeMenu.has_feature(NativeMenu.FEATURE_POPUP_MENU):
		tray.menu = tray.get_path_to(tray_menu)
		native_menu = tray_menu.is_native_menu()
	tray.pressed.connect(func(_button: int, _position: Vector2i): action_requested.emit("restore"))
	tray.visible = true

func set_layout(is_expanded: bool, scale_value: float) -> void:
	var was_visible := companion.visible
	if was_visible:
		companion.hide()
	expanded = is_expanded
	ui_scale = scale_value
	var logical := EXPANDED_SIZE if expanded else compact_size
	if expanded: logical = expanded_size
	if pet_surface: chrome.visible = expanded
	companion.content_scale_size = logical
	_last_dpi = DisplayServer.screen_get_dpi(companion.current_screen)
	var dpi_scale := maxf(1.0, float(_last_dpi) / 96.0)
	companion.size = Vector2i(Vector2(logical) * scale_value * dpi_scale)
	_scale_picker.select([1.0, 1.25, 1.5, 2.0].find(scale_value))
	_size_button.text = "Compact" if expanded else "Expand"
	if pet_surface: _size_button.text = "Back to pet" if expanded else "Menu"
	clamp_to_display()
	if was_visible:
		show_companion()

func _display_watch() -> void:
	if companion.mode == Window.MODE_MINIMIZED:
		action_requested.emit("inactive")
		return
	if DisplayServer.screen_get_dpi(companion.current_screen) != _last_dpi:
		set_layout(expanded, ui_scale)
	clamp_to_display()

static func bounded_position(pos: Vector2i, window_size: Vector2i, usable: Rect2i) -> Vector2i:
	return Vector2i(clampi(pos.x, usable.position.x, usable.end.x - mini(window_size.x, usable.size.x)), clampi(pos.y, usable.position.y, usable.end.y - mini(window_size.y, usable.size.y)))

func clamp_to_display() -> void:
	if companion == null or DisplayServer.get_name() == "headless":
		return
	var usable := DisplayServer.screen_get_usable_rect(companion.current_screen)
	if companion.size.x > usable.size.x or companion.size.y > usable.size.y:
		var was_visible := companion.visible
		if was_visible:
			companion.hide()
		companion.size = companion.size.min(usable.size)
		if was_visible:
			show_companion()
	var bounded := bounded_position(companion.position, companion.size, usable)
	if companion.position != bounded:
		companion.position = bounded

func set_pinned(value: bool) -> void:
	pinned = value
	# Apply native style flags before showing the window. Changing layered-window
	# flags in place can clear WS_VISIBLE on Windows, despite Window.visible.
	var was_visible := companion.visible
	if was_visible:
		companion.hide()
	companion.always_on_top = value
	if was_visible:
		show_companion()
	_pin_button.text = "Unpin" if value else "Pin"
	if tray_menu != null:
		tray_menu.set_item_checked(tray_menu.get_item_index(2), value)

func show_companion() -> void:
	if companion.visible and companion.mode == Window.MODE_WINDOWED:
		return
	if companion.visible:
		companion.hide()
	companion.mode = Window.MODE_WINDOWED
	clamp_to_display()
	companion.show()

func hide_companion() -> void:
	_dragging = false
	if tray_supported:
		companion.hide()
	else:
		# Keep a taskbar restoration path on unsupported platforms.
		companion.mode = Window.MODE_MINIMIZED

func set_error(message: String) -> void:
	status.text = message
	status.visible = not message.is_empty()
	if tray != null:
		tray.tooltip = "Kronos" if message.is_empty() else "Kronos — progress needs attention"

func _drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_drag_start = DisplayServer.mouse_get_position()
		_drag_origin = companion.position
	if event is InputEventMouseMotion and _dragging:
		companion.position = _drag_origin + DisplayServer.mouse_get_position() - _drag_start

func _window_input(event: InputEvent) -> void:
	game_input.emit(event)
	if game_controls_enabled and event is InputEventKey and event.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_UP, KEY_W, KEY_R, KEY_T]:
		# Game controls take precedence over a focused header button's ui_accept.
		companion.set_input_as_handled()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dragging = false
		clamp_to_display()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			action_requested.emit("inactive")
		elif event.keycode == KEY_Q and event.ctrl_pressed:
			action_requested.emit("quit")
		elif event.keycode == KEY_F1:
			action_requested.emit("expand")
