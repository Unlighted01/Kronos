extends "res://room/RoomView.gd"
const CareRoom = preload("res://care/CareRoom.gd")
const Wardrobe = preload("res://costumes/Wardrobe.gd")
const CostumeSet = preload("res://costumes/CostumeSet.gd")
const WardrobeMenu = preload("res://costumes/WardrobeMenu.gd")
const ExplorationState = preload("res://exploration/ExplorationState.gd")
const RoomExplorer = preload("res://exploration/RoomExplorer.gd")
const WoodlandSkin = preload("res://desktop/WoodlandTheme.gd")
const PetButton = preload("res://desktop/PetButton.gd")
signal menu_requested
signal move_requested(event: InputEvent)
var ledger: RefCounted
var exploration: RefCounted
var explorer: RoomExplorer
var busy := false
var _generation := 0
var room_picker: OptionButton
var home_button: Button
var location: Label
var wardrobe: RefCounted
var outfit: CostumeSet
var wardrobe_menu: WardrobeMenu
var toolbar: HBoxContainer
var backdrop: Panel
var tabs: HBoxContainer
var tab_buttons: Array[Button] = []
var wardrobe_open := false
var _last_size := Vector2(320, 144)
var care_room: CareRoom
var food_picker: OptionButton
var info: Label

func _ready() -> void:
	if wardrobe == null: wardrobe = Wardrobe.new()
	if exploration == null: exploration = ExplorationState.new()
	_build_room()
	display = TextureRect.new()
	display.texture = viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)
	backdrop = Panel.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = WoodlandSkin.PAPER
	paper.set_corner_radius_all(8)
	backdrop.add_theme_stylebox_override("panel", paper)
	add_child(backdrop)
	controls = HBoxContainer.new()
	controls.add_theme_constant_override("separation", 4)
	var theme_value := WoodlandSkin.make()
	controls.theme = theme_value
	add_child(controls)
	food_picker = OptionButton.new()
	for label: String in ["Berry", "Porridge", "Water"]: food_picker.add_item(label)
	food_picker.tooltip_text = "Choose a snack from the pantry"
	food_picker.custom_minimum_size = Vector2(80, 24)
	controls.add_child(food_picker)
	var serve_button := _button("Serve")
	WoodlandSkin.primary(serve_button)
	serve_button.pressed.connect(serve)
	_button("Nap").pressed.connect(func(): request_care("bed"))
	_button("Play").pressed.connect(func(): request_care("ball"))
	_button("Wake").pressed.connect(func():
		if is_instance_valid(care_room): care_room.director.wake())
	room_picker = OptionButton.new()
	room_picker.add_item("Home")
	room_picker.add_item("Moss Garden")
	room_picker.tooltip_text = "Choose a room; Shiba walks to its doorway"
	room_picker.item_selected.connect(func(index: int):
		if explorer != null: explorer.request_room("room_home" if index == 0 else "room_garden"))
	controls.add_child(room_picker)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color("3f392e"))
	info.clip_text = true
	add_child(info)
	wardrobe_menu = WardrobeMenu.new()
	wardrobe_menu.wardrobe = wardrobe
	wardrobe_menu.theme = theme_value
	add_child(wardrobe_menu)
	tabs = HBoxContainer.new()
	tabs.theme = theme_value
	tabs.add_theme_constant_override("separation", 8)
	add_child(tabs)
	for label: String in ["Care", "Wardrobe"]:
		var tab := Button.new()
		tab.text = label
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(90, 26)
		tab.pressed.connect(func(): show_wardrobe(label == "Wardrobe"))
		tabs.add_child(tab)
		tab_buttons.append(tab)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	room_picker.reparent(tabs)
	toolbar = HBoxContainer.new()
	toolbar.theme = theme_value
	toolbar.add_theme_constant_override("separation", 4)
	add_child(toolbar)
	home_button = PetButton.new()
	home_button.kind = "home"
	home_button.accessibility_name = "Call Shiba home"
	home_button.tooltip_text = "Call Shiba home through the doorway"
	home_button.pressed.connect(func(): explorer.request_room("room_home"))
	toolbar.add_child(home_button)
	var move := PetButton.new()
	move.kind = "move"
	move.accessibility_name = "Move window"
	move.tooltip_text = "Drag to move Kronos"
	move.gui_input.connect(func(event: InputEvent): move_requested.emit(event))
	toolbar.add_child(move)
	var menu := PetButton.new()
	menu.accessibility_name = "Open pet menu"
	menu.tooltip_text = "Care and wardrobe (F1)"
	menu.pressed.connect(func(): menu_requested.emit())
	toolbar.add_child(menu)
	location = Label.new()
	location.add_theme_font_size_override("font_size", 10)
	location.add_theme_color_override("font_color", Color("3f392e"))
	location.add_theme_stylebox_override("normal", paper)
	location.clip_text = true
	add_child(location)
	explorer = RoomExplorer.new()
	explorer.view = self
	explorer.state = exploration
	explorer.ledger = ledger
	explorer.wardrobe = wardrobe
	explorer.changed.connect(_refresh_info)
	exploration.arrived.connect(_switch_room)
	add_child(explorer)
	_refresh_info()

func _build_room() -> void:
	viewport = SubViewport.new()
	viewport.size = Layout.SIZE
	viewport.transparent_bg = true
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	care_room = CareRoom.new()
	care_room.catalog = catalog
	care_room.ledger = ledger
	care_room.room_id = exploration.data.current
	care_room.room_seed = exploration.data.states[exploration.data.current]
	viewport.add_child(care_room)
	room = care_room
	ledger.room_snapshot(room.snapshot())
	outfit = CostumeSet.new()
	outfit.actor = room.pet.actor
	outfit.wardrobe = wardrobe
	outfit.catalog = catalog
	room.add_child(outfit)
	care_room.director.changed.connect(_refresh_info)
	if display != null: display.texture = viewport.get_texture()

func _switch_room(destination: String, _token: int) -> void:
	if busy: return
	busy = true
	_generation += 1
	var ticket := _generation
	var old_id: String = care_room.room_id
	care_room.director.suspend()
	display.texture = null
	viewport.queue_free()
	viewport = null
	room = null
	care_room = null
	outfit = null
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or ticket != _generation or exploration.data.current != destination: return
	catalog.release("art_" + old_id)
	_build_room()
	room.pet.actor.set_facing(destination == "room_home")
	busy = false
	explorer.bind_room()
	_refresh_info()

func request_care(kind: String) -> void:
	if busy: return
	if exploration.data.current == "room_garden" and kind in ["bed", "feed"]:
		explorer.request_room("room_home", kind)
	elif explorer.cancel(): care_room.director.request(kind)

func _refresh_info() -> void:
	if info != null:
		var text_value: String = care_room.director.status if is_instance_valid(care_room) else "Arriving..."
		if explorer != null and not exploration.data.pending.is_empty(): text_value = explorer.status
		info.text = text_value
		info.tooltip_text = info.text
	if location != null:
		location.text = ExplorationState.NAMES[exploration.data.current] if exploration.data.pending.is_empty() else "To " + str(ExplorationState.NAMES[exploration.data.pending.to])
		location.tooltip_text = location.text
		home_button.visible = exploration.data.current != "room_home" or not exploration.data.pending.is_empty()
		toolbar.position.x = maxf(0, display.size.x - toolbar.get_combined_minimum_size().x - 4)
		location.size.x = minf(120, maxf(40, display.size.x - toolbar.get_combined_minimum_size().x - 12))
		location.visible = _last_size.y <= 200 and (exploration.data.current != "room_home" or not exploration.data.pending.is_empty())
		room_picker.select(0 if exploration.data.current == "room_home" else 1)
		room_picker.disabled = busy

func _button(label: String) -> Button:
	var button := super._button(label)
	button.focus_mode = Control.FOCUS_ALL
	return button

func serve() -> void:
	if busy: return
	var food: String = ["berry", "porridge", "water"][food_picker.selected]
	if ledger.prepare(food):
		care_room.props.refresh()
		if exploration.data.current == "room_garden": request_care("feed")
		elif care_room.director.phase == "idle": request_care("feed")
		else: care_room.director.status = "A portion is ready for later"
	else:
		care_room.director.status = ledger.last_error
	_refresh_info()

func show_wardrobe(open: bool) -> void:
	wardrobe_open = open
	if not open and not wardrobe.preview.is_empty(): wardrobe.cancel_preview()
	resize(_last_size)

func resize(size_value: Vector2) -> void:
	if display == null: return
	_last_size = size_value
	var expanded := size_value.y > 200
	controls.visible = expanded and not wardrobe_open
	info.visible = expanded and not wardrobe_open
	wardrobe_menu.visible = expanded and wardrobe_open
	tabs.visible = expanded
	backdrop.visible = expanded
	toolbar.visible = not expanded
	location.visible = not expanded and (exploration.data.current != "room_home" or not exploration.data.pending.is_empty())
	location.position = Vector2(4, 4)
	location.size = Vector2(minf(120, size_value.x - toolbar.get_combined_minimum_size().x - 12), 20)
	toolbar.position = Vector2(maxf(0, size_value.x - toolbar.get_combined_minimum_size().x - 4), 4)
	display.size = Vector2(size_value.x, maxf(20, size_value.y - 154) if expanded else size_value.y)
	tabs.position = Vector2(10, display.size.y + 8)
	tabs.size.x = size_value.x - 20
	for index: int in tab_buttons.size(): tab_buttons[index].set_pressed_no_signal(wardrobe_open == (index == 1))
	controls.position = Vector2(10, display.size.y + 48)
	controls.size.x = size_value.x - 20
	info.position = Vector2(12, display.size.y + 86)
	info.size = Vector2(size_value.x - 24, 22)
	wardrobe_menu.position = Vector2(6, display.size.y + 40)
	wardrobe_menu.size = Vector2(size_value.x - 12, 110)
	backdrop.position = Vector2(4, display.size.y)
	backdrop.size = Vector2(size_value.x - 8, size_value.y - display.size.y)
	if not expanded and not wardrobe.preview.is_empty(): wardrobe.cancel_preview()
	var factor := minf(display.size.x / Layout.SIZE.x, display.size.y / Layout.SIZE.y)
	var fitted := Vector2(Layout.SIZE) * factor
	_display_rect = Rect2((display.size - fitted) * 0.5, fitted)
func handle_pointer(event: InputEvent) -> void:
	if busy or not is_instance_valid(care_room): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed: care_room.pointer_up()
		elif _display_rect.has_point(event.position): care_room.pointer_down(room_point(event.position))
	elif event is InputEventMouseMotion:
		if _display_rect.has_point(event.position): care_room.pointer_move(room_point(event.position))
		else:
			care_room.props.set_hover("")
			care_room.pointer_up(false)

func handle_key(event: InputEvent) -> void:
	# Production pets are autonomous. Movement keys exist only in --movement-test.
	if is_instance_valid(care_room) and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		care_room.pointer_up()

func snapshot() -> Dictionary:
	_generation += 1
	if explorer != null: explorer.suspend()
	return care_room.snapshot() if is_instance_valid(care_room) else exploration.data.states[exploration.data.current].duplicate(true)

func release_controls() -> void:
	if is_instance_valid(care_room): super.release_controls()

