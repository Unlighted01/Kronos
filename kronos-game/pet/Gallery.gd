extends Control
const Actor = preload("res://pet/ShibaActor.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Animations = preload("res://pet/ShibaAnimations.gd")
var _catalog := Catalog.new()
var _actors: Array[Actor] = []
var _status: Label
var _selector: OptionButton
var _pause: CheckButton
var _sockets: CheckButton
var _proxies: CheckButton
var _speed: OptionButton
var _loop: CheckButton
var _event_count := 0

func _ready() -> void:
	var window := get_window()
	window.unfocusable = false
	window.borderless = false
	window.transparent = false
	window.transparent_bg = false
	window.title = "Kronos — Shiba animation gallery"
	window.content_scale_size = Vector2i(1040, 720)
	window.size = Vector2i(1040, 720)
	window.min_size = Vector2i(880, 620)
	window.mode = Window.MODE_WINDOWED
	var theme_value := Theme.new()
	theme_value.default_font_size = 15
	theme_value.set_color("font_color", "Label", Color("3f392e"))
	theme_value.set_color("font_color", "CheckButton", Color("3f392e"))
	for role: String in ["font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		theme_value.set_color(role, "CheckButton", Color("3f392e"))
	theme = theme_value
	var background := ColorRect.new()
	background.color = Color("f3eddc")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	var title := Label.new()
	title.text = "A little mischief in the woodland"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var intro := Label.new()
	intro.text = "Shiba motion study · painted russet, cream and warm brown · one character, shared atlases"
	column.add_child(intro)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	column.add_child(controls)
	_selector = OptionButton.new()
	for name_value: String in Animations.clips():
		_selector.add_item(name_value.capitalize())
	_selector.custom_minimum_size.x = 160
	_selector.item_selected.connect(func(_i: int): _play_selected())
	controls.add_child(_selector)
	_speed = OptionButton.new()
	for label: String in ["¼ speed", "½ speed", "Normal speed", "2× speed"]:
		_speed.add_item(label)
	_speed.select(2)
	_speed.item_selected.connect(func(_i: int): _update_controls())
	controls.add_child(_speed)
	_pause = _toggle("Pause", controls)
	_loop = _toggle("Loop clip", controls)
	_loop.set_pressed_no_signal(true)
	var step := Button.new()
	step.text = "Next pose"
	step.pressed.connect(func():
		_pause.set_pressed_no_signal(true)
		_update_controls()
		for actor: Actor in _actors:
			actor._advance())
	controls.add_child(step)
	var overlays := HBoxContainer.new()
	overlays.add_theme_constant_override("separation", 16)
	column.add_child(overlays)
	_sockets = _toggle("Attachment points", overlays)
	_proxies = _toggle("Costume / bite probes", overlays)
	var cancel := Button.new()
	cancel.text = "Cancel action → idle"
	cancel.pressed.connect(func():
		_selector.select(0)
		_play_selected()
		_status.text = "Action cancelled. Old animation cues cannot commit game items.")
	overlays.add_child(cancel)
	var previews := HBoxContainer.new()
	previews.size_flags_vertical = Control.SIZE_EXPAND_FILL
	previews.add_theme_constant_override("separation", 12)
	column.add_child(previews)
	for index: int in 4:
		var lane := VBoxContainer.new()
		lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		previews.add_child(lane)
		var label := Label.new()
		label.text = ["Native · ~64 px", "Detail · 2×", "Facing left · 2×", "Silhouette · 2×"][index]
		lane.add_child(label)
		var stage := Control.new()
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.clip_contents = true
		lane.add_child(stage)
		var baseline := HSeparator.new()
		baseline.position = Vector2(0, 220)
		baseline.custom_minimum_size.x = 210
		stage.add_child(baseline)
		var actor := Actor.new()
		actor.setup(_catalog)
		actor.position = Vector2(100, 220)
		actor.scale = Vector2.ONE * (1 if index == 0 else 2)
		actor.facing_left = index == 2
		if index == 3:
			var silhouette := ShaderMaterial.new()
			silhouette.shader = load("res://pet/silhouette.gdshader")
			actor.material = silhouette
		stage.add_child(actor)
		_actors.append(actor)
		actor.animation_finished.connect(func(name_value: String, _id: int):
			if _loop.button_pressed:
				actor.play(name_value))
	_actors[0].animation_event.connect(func(name_value: String, id_value: int):
		_event_count += 1
		_status.text = "%s · action %d · cue %d" % [name_value, id_value, _event_count])
	var palette := HBoxContainer.new()
	palette.add_theme_constant_override("separation", 8)
	column.add_child(palette)
	for hex: String in ["3f392e", "7c442c", "b96332", "de9b53", "f4dcb5", "f3eddc", "55755c"]:
		var swatch := ColorRect.new()
		swatch.color = Color(hex)
		swatch.custom_minimum_size = Vector2(36, 18)
		swatch.tooltip_text = "#" + hex
		palette.add_child(swatch)
	_status = Label.new()
	_status.text = "Choose a clip. Use slow playback and probes to inspect grounding, mirroring and attachment drift."
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	var note := Label.new()
	note.text = "Probes are QA geometry. Food, costumes, rooms and movement physics are later phases."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	_update_controls()
	var capture := _argument("--gallery-capture")
	if not capture.is_empty():
		_capture_gallery.call_deferred(capture)

func _toggle(text_value: String, parent: Node) -> CheckButton:
	var button := CheckButton.new()
	button.text = text_value
	button.toggled.connect(func(_on: bool): _update_controls())
	parent.add_child(button)
	return button

func _play_selected() -> void:
	for index: int in _actors.size():
		_actors[index].facing_left = index == 2
		_actors[index].play(Animations.clips()[_selector.selected])
	_update_controls()

func _update_controls() -> void:
	if _speed == null or _pause == null or _sockets == null or _proxies == null:
		return
	for actor: Actor in _actors:
		actor.set_playback([0.25, 0.5, 1.0, 2.0][_speed.selected], _pause.button_pressed)
		actor.set_overlays(_sockets.button_pressed, _proxies.button_pressed)

func _argument(prefix: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix + "="):
			return arg.substr(prefix.length() + 1)
	return ""

func _capture_gallery(directory: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	await get_tree().process_frame
	await get_tree().process_frame
	for name_value: String in ["idle", "walk", "sleep", "eat", "turn"]:
		_selector.select(Animations.clips().find(name_value))
		_play_selected()
		if name_value == "sleep":
			for actor: Actor in _actors:
				actor._advance()
		_pause.set_pressed_no_signal(true)
		_sockets.set_pressed_no_signal(name_value == "eat")
		_proxies.set_pressed_no_signal(name_value == "eat")
		_update_controls()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(directory.path_join(name_value + ".png"))
	get_tree().quit()
