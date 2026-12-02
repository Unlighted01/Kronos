extends Node2D
const Animations = preload("res://pet/ShibaAnimations.gd")
signal animation_event(event_name: String, action_id: int)
signal animation_finished(clip_name: String, action_id: int)
signal animation_cancelled(clip_name: String, action_id: int)
signal pose_changed
var catalog: RefCounted
var clip := "idle"
var frame_index := 0
var facing_left := false
var playback_speed := 1.0
var paused := false
var show_sockets := false
var show_proxies := false
var motion_only := false
var authoritative_motion := false
var action_id := 0
var _frames: Dictionary = {}
var _frame: Dictionary = {}
var _texture: Texture2D
var _clock: Timer
var _flip_on_turn := false
var _completed := false
var attachments: Dictionary = {}

func setup(content_catalog: RefCounted, only_motion := false) -> void:
	catalog = content_catalog
	motion_only = only_motion
	for page: String in ["motion", "expression", "sleep"]:
		catalog.register("shiba_" + page, "res://content/shiba/" + page + ".png")
	var file := FileAccess.open("res://content/shiba/frames.json", FileAccess.READ)
	var manifest: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	for frame: Dictionary in manifest.frames:
		_frames[frame.id] = frame

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_clock = Timer.new()
	_clock.one_shot = true
	_clock.timeout.connect(_advance)
	add_child(_clock)
	for socket_name: String in ["body", "neck", "head", "face"]:
		var anchor := Node2D.new()
		anchor.name = socket_name.capitalize() + "Socket"
		anchor.z_index = {"body": 5, "neck": 10, "head": 20, "face": 30}[socket_name]
		add_child(anchor)
		attachments[socket_name] = anchor
	play("idle")

func play(name: String) -> bool:
	if not Animations.CLIPS.has(name) or (motion_only and name not in Animations.MOTION_ONLY):
		return false
	var previous := action_id
	var old_clip := clip
	action_id += 1
	if previous > 0 and not _completed:
		animation_cancelled.emit(old_clip, previous)
	_completed = false
	clip = name
	frame_index = 0
	_flip_on_turn = false
	_apply_frame()
	return true

func set_playback(value: float, is_paused: bool) -> void:
	playback_speed = clampf(value, 0.1, 4.0)
	paused = is_paused
	if _clock != null:
		_clock.paused = paused
		if not paused:
			_schedule()

func set_facing(left: bool) -> void:
	facing_left = left
	_update_attachments()
	pose_changed.emit()
	queue_redraw()

func set_overlays(sockets: bool, proxies: bool) -> void:
	show_sockets = sockets
	show_proxies = proxies
	queue_redraw()

func frame_data() -> Dictionary:
	return _frame

func socket_position(socket_name: String) -> Vector2:
	if _frame.is_empty() or not _frame.sockets.has(socket_name):
		return Vector2.ZERO
	var point: Array = _frame.sockets[socket_name]
	return Vector2(-float(point[0]) if facing_left else float(point[0]), float(point[1]) + _pose_lift())

func attach(node: Node2D, socket_name: String, behind := false) -> bool:
	if not attachments.has(socket_name):
		return false
	attachments[socket_name].add_child(node)
	if behind:
		attachments[socket_name].z_index = -1
	return true

func _update_attachments() -> void:
	for socket_name: String in attachments:
		attachments[socket_name].position = socket_position(socket_name)
		attachments[socket_name].scale.x = -1 if facing_left else 1

func _pose_lift() -> float:
	if authoritative_motion:
		return 0.0
	return -12.0 if clip == "jump" and frame_index == 1 else (-8.0 if clip == "fall" else 0.0)

func hold_motion_pose(index: int) -> void:
	# Physics owns travel cadence; gallery playback keeps its authored timer.
	var next := clampi(index, 0, Animations.CLIPS[clip].size() - 1)
	if frame_index != next:
		frame_index = next
		_apply_frame()
	_clock.stop()

func _schedule() -> void:
	if _clock == null:
		return
	_clock.start(maxf(0.016, float(Animations.CLIPS[clip][frame_index][1]) / playback_speed))
	_clock.paused = paused

func _advance() -> void:
	frame_index += 1
	if frame_index >= Animations.CLIPS[clip].size():
		if clip in Animations.LOOPS:
			frame_index = 1 if clip in ["sleep", "sit"] else 0
		else:
			var finished_id := action_id
			_completed = true
			animation_finished.emit(clip, finished_id)
			# A listener may have started a new action during the signal.
			if action_id == finished_id:
				play("idle")
			return
	_apply_frame()

func _apply_frame() -> void:
	var step: Array = Animations.CLIPS[clip][frame_index]
	_frame = _frames[step[0]]
	_texture = catalog.acquire("shiba_" + str(_frame.page)) as Texture2D
	if step.size() > 2:
		if step[2] == "face_opposite":
			if not _flip_on_turn:
				facing_left = not facing_left
				_flip_on_turn = true
		else:
			animation_event.emit(step[2], action_id)
	_update_attachments()
	queue_redraw()
	_schedule()
	pose_changed.emit()

func _draw() -> void:
	if _texture == null or _frame.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2(-1 if facing_left else 1, 1))
	var r: Array = _frame.rect
	var dimensions: Array = _frame.page_size
	var ratio := _texture.get_size() / Vector2(float(dimensions[0]), float(dimensions[1]))
	var src := Rect2(Vector2(float(r[0]), float(r[1])) * ratio, Vector2(float(r[2]), float(r[3])) * ratio)
	var offset: Array = _frame.offset
	var size_value: Array = _frame.size
	var lift := _pose_lift()
	var dest := Rect2(Vector2(float(offset[0]), float(offset[1]) + lift), Vector2(float(size_value[0]), float(size_value[1])))
	draw_texture_rect_region(_texture, dest, src)
	for socket_name: String in _frame.sockets:
		var a: Array = _frame.sockets[socket_name]
		var point := Vector2(float(a[0]), float(a[1]) + lift)
		if show_sockets:
			draw_circle(point, 1.8, Color("426f5a"))
			draw_line(point - Vector2(3, 0), point + Vector2(3, 0), Color("faf2df"), 0.7)
		if show_proxies:
			# QA geometry only: attachment/occlusion probes, not costume/food art.
			if socket_name == "head":
				draw_rect(Rect2(point - Vector2(6, 8), Vector2(12, 6)), Color("557c64"), false, 1.2)
			elif socket_name == "neck":
				draw_line(point - Vector2(6, 0), point + Vector2(6, 2), Color("a24e35"), 2.0)
			elif socket_name == "face":
				draw_circle(point + Vector2(4, 2), 2.5, Color("8b603c"), false, 1)
	draw_set_transform(Vector2.ZERO)
