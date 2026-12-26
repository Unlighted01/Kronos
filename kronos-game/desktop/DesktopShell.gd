extends Node
signal action_requested(action: String)
signal scale_requested(value: float)
signal game_input(event: InputEvent)
signal controls_released
signal position_changed

# The three saved preset IDs select compact, evenly spaced desktop sizes.
const SIZE_FACTORS := [1.125, 1.25, 1.375]
const STRIP_SIZE := Vector2i(320, 144)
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
var menu_height := 0
var menu_above := false
var _strip_offset_y := 0
var compact_size := STRIP_SIZE
var expanded_size := Vector2i(320, 288)
var hide_chrome := true
var _drag_start := Vector2i.ZERO
var _drag_origin := Vector2i.ZERO
var _dragging := false
var _last_dpi := 96

func build() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Root remains an unfocusable, minimized host; only the native child is shown.
	get_tree().root.unfocusable = true
	get_tree().root.mode = Window.MODE_MINIMIZED
	companion = Window.new()
	companion.name = "KronosWindow"
	companion.title = "Kronos"
	companion.visible = false
	companion.borderless = true
	companion.transparent = true
	companion.transparent_bg = true
	companion.unresizable = true
	companion.transient = false
	companion.unfocusable = true
	companion.minimize_disabled = true
	companion.maximize_disabled = true
	companion.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	companion.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	companion.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(companion)
	companion.close_requested.connect(func(): action_requested.emit("inactive"))
	companion.window_input.connect(_window_input)
	companion.focus_exited.connect(func(): controls_released.emit())

	var surface := PanelContainer.new()
	var background := StyleBoxFlat.new()
	background.bg_color = Color.TRANSPARENT
	surface.add_theme_stylebox_override("panel", background)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	companion.add_child(surface)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	surface.add_child(column)

	stage = Control.new()
	stage.name = "WorldView"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	stage.clip_contents = true
	column.add_child(stage)

	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Keep the warning outside the size-negotiating column. Shrinking the stage
	# clips the fixed-height HUD and the Save/Quit row during a write failure.
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", Color("ffdfad"))
	var warning := StyleBoxFlat.new()
	warning.bg_color = Color("291617f5")
	warning.set_content_margin_all(3.0)
	status.add_theme_stylebox_override("normal", warning)
	status.hide()
	companion.add_child(status)

	_setup_tray()
	if DisplayServer.get_name() != "headless":
		var app_tex := ResourceLoader.load("res://content/app_icon.png") as Texture2D
		if app_tex != null:
			var app_img := app_tex.get_image()
			if app_img != null and not app_img.is_empty():
				DisplayServer.set_icon(app_img)
	var bounds_timer := Timer.new()
	bounds_timer.wait_time = 2.0
	bounds_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	bounds_timer.timeout.connect(_display_watch)
	add_child(bounds_timer)
	bounds_timer.start()

func _setup_tray() -> void:
	tray_supported = DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR)
	if not tray_supported:
		return
	tray_menu = PopupMenu.new()
	tray_menu.name = "TrayMenu"
	tray_menu.prefer_native_menu = true
	tray_menu.add_item("Show Kronos", 0)
	tray_menu.add_item("Town Panel", 1)
	tray_menu.add_item("Settings (F1)", 4)
	tray_menu.add_check_item("Always on top", 2)
	tray_menu.add_separator()
	tray_menu.add_item("Scale 1x", 10)
	tray_menu.add_item("Scale 2x", 11)
	tray_menu.add_item("Scale 3x", 12)
	tray_menu.add_separator()
	tray_menu.add_item("Quit", 3)
	add_child(tray_menu)
	tray_menu.id_pressed.connect(func(id: int):
		if id == 10: scale_requested.emit(1.0)
		elif id == 11: scale_requested.emit(2.0)
		elif id == 12: scale_requested.emit(3.0)
		else: action_requested.emit({0: "compact", 1: "expanded", 2: "pin", 3: "quit", 4: "quick_menu"}.get(id, "compact")))

	tray = StatusIndicator.new()
	tray.name = "Tray"
	var tray_tex := ResourceLoader.load("res://content/app_icon_16.png") as Texture2D
	if tray_tex != null:
		tray.icon = tray_tex
	else:
		var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
		image.fill(Color("35404a"))
		image.fill_rect(Rect2i(3, 3, 10, 10), Color("c49767"))
		image.fill_rect(Rect2i(6, 5, 4, 6), Color("f0ead8"))
		tray.icon = ImageTexture.create_from_image(image)
	tray.tooltip = "Kronos RPG"
	add_child(tray)
	if NativeMenu.has_feature(NativeMenu.FEATURE_POPUP_MENU):
		tray.menu = tray.get_path_to(tray_menu)
		native_menu = tray_menu.is_native_menu()
	tray.pressed.connect(func(_button: int, _position: Vector2i): action_requested.emit("restore"))
	tray.visible = true

static func choose_dropup(strip_top: int, phys_strip_h: int, phys_menu_h: int, usable: Rect2i) -> bool:
	if phys_menu_h <= 0:
		return false
	var space_below := usable.end.y - (strip_top + phys_strip_h)
	var space_above := strip_top - usable.position.y
	if space_below >= phys_menu_h:
		return false
	if space_above >= phys_menu_h:
		return true
	return space_above > space_below

func strip_offset_logical_y() -> int:
	return _strip_offset_y

func _size_factor() -> float:
	return SIZE_FACTORS[roundi(ui_scale) - 1]

func strip_screen_offset_y() -> int:
	return roundi(_strip_offset_y * _size_factor())

func strip_screen_position() -> Vector2i:
	if companion == null:
		return Vector2i.ZERO
	return Vector2i(companion.position.x, companion.position.y + strip_screen_offset_y())

func will_drop_up(preview_menu_h := 96) -> bool:
	if companion == null or DisplayServer.get_name() == "headless":
		return false
	var usable := DisplayServer.screen_get_usable_rect(companion.current_screen)
	var strip_top := companion.position.y + strip_screen_offset_y()
	return choose_dropup(strip_top, roundi(compact_size.y * _size_factor()), roundi(preview_menu_h * _size_factor()), usable)

func set_layout(is_expanded: bool, scale_value: float) -> void:
	var mh := maxi(0, expanded_size.y - compact_size.y) if is_expanded else 0
	set_panel_layout(mh, scale_value)

func set_panel_layout(target_menu_height: int, scale_value: float, force_above := -1) -> void:
	var was_visible := companion.visible
	var strip_top := companion.position.y + strip_screen_offset_y()
	menu_height = maxi(0, target_menu_height)
	expanded = menu_height >= 144

	ui_scale = float(clampi(roundi(scale_value), 1, SIZE_FACTORS.size()))
	var logical := Vector2i(compact_size.x, compact_size.y + menu_height)
	companion.content_scale_size = logical
	_last_dpi = DisplayServer.screen_get_dpi(companion.current_screen)

	var target_size := Vector2i(Vector2(logical) * _size_factor())
	var usable := Rect2i(0, 0, 1920, 1080)
	if DisplayServer.get_name() != "headless":
		usable = DisplayServer.screen_get_usable_rect(companion.current_screen)
		while ui_scale > 1 and (target_size.x > usable.size.x or target_size.y > usable.size.y):
			ui_scale -= 1.0
			target_size = Vector2i(Vector2(logical) * _size_factor())

	if menu_height <= 0:
		menu_above = false
	elif force_above == 1:
		menu_above = true
	elif force_above == 0:
		menu_above = false
	elif DisplayServer.get_name() != "headless":
		menu_above = choose_dropup(strip_top, roundi(compact_size.y * _size_factor()), roundi(menu_height * _size_factor()), usable)
	else:
		menu_above = false

	_strip_offset_y = menu_height if menu_above else 0
	status.position = Vector2(4, _strip_offset_y + 26)
	status.size = Vector2(logical.x - 8, 0)
	companion.size = target_size
	var new_y := strip_top - strip_screen_offset_y()
	companion.position = Vector2i(companion.position.x, new_y)
	clamp_to_display()
	if was_visible and not companion.visible:
		show_companion()

func _display_watch() -> void:
	if companion.mode == Window.MODE_MINIMIZED:
		action_requested.emit("inactive")
		return
	if DisplayServer.screen_get_dpi(companion.current_screen) != _last_dpi:
		set_panel_layout(menu_height, ui_scale)
	clamp_to_display()

static func bounded_position(pos: Vector2i, window_size: Vector2i, usable: Rect2i) -> Vector2i:
	return Vector2i(
		clampi(pos.x, usable.position.x, usable.end.x - mini(window_size.x, usable.size.x)),
		clampi(pos.y, usable.position.y, usable.end.y - mini(window_size.y, usable.size.y))
	)

func clamp_to_display() -> void:
	if companion == null or DisplayServer.get_name() == "headless":
		return
	var usable := DisplayServer.screen_get_usable_rect(companion.current_screen)
	if usable.size.x < 64 or usable.size.y < 64:
		return
	if companion.size.x > usable.size.x or companion.size.y > usable.size.y:
		companion.size = companion.size.min(usable.size)
	var bounded := bounded_position(companion.position, companion.size, usable)
	if companion.position != bounded:
		companion.position = bounded

func set_pinned(value: bool) -> void:
	pinned = value
	if companion != null:
		var was_visible := companion.visible
		var prev_pos := companion.position
		var prev_size := companion.size
		if was_visible and DisplayServer.get_name() != "headless":
			# Godot 4.7.2 Win32 quirk: toggling always_on_top on a visible unfocusable
			# borderless subwindow can silently clear WS_VISIBLE on the native HWND.
			# Update the flag while hidden, then re-show cleanly at the preserved anchor & scale.
			companion.hide()
			companion.always_on_top = value
			companion.mode = Window.MODE_WINDOWED
			companion.size = prev_size
			companion.position = prev_pos
			clamp_to_display()
			companion.show()
		else:
			companion.always_on_top = value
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
		companion.mode = Window.MODE_MINIMIZED

func set_error(message: String) -> void:
	status.text = message
	status.size.y = 0
	status.visible = not message.is_empty()
	if tray != null:
		tray.tooltip = "Kronos RPG" if message.is_empty() else "Kronos RPG — save needs attention"

func _drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_drag_start = DisplayServer.mouse_get_position()
		_drag_origin = companion.position
	if event is InputEventMouseMotion and _dragging:
		companion.position = _drag_origin + DisplayServer.mouse_get_position() - _drag_start

func _window_input(event: InputEvent) -> void:
	game_input.emit(event)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _dragging:
			_dragging = false
			clamp_to_display()
			position_changed.emit()
		else:
			clamp_to_display()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			action_requested.emit("escape")
		elif event.keycode == KEY_Q and event.ctrl_pressed:
			action_requested.emit("quit")
		elif event.keycode == KEY_F1:
			action_requested.emit("quick_menu")
