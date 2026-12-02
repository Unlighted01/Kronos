extends Node2D
var room_id := "room_home"
var catalog: RefCounted
var texture: Texture2D
var manifest: Dictionary
var highlighted := false
var plant_angle := 0.0:
	set(value):
		plant_angle = value
		queue_redraw()
var _sway: Tween

func _ready() -> void:
	var id := "art_" + room_id
	catalog.register(id, "res://content/rooms/" + ("home-flat" if room_id == "room_home" else "garden") + ".png")
	texture = catalog.acquire(id) as Texture2D
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://content/rooms/" + ("home-flat" if room_id == "room_home" else "frames") + ".json"))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 0

func hit(point: Vector2) -> bool:
	return Rect2(400 if room_id == "room_home" else 0, 90, 80, 80).has_point(point)

func plant_hit(point: Vector2) -> bool:
	return room_id == "room_home" and Rect2(282, 130, 36, 40).has_point(point)

func nudge_plant() -> void:
	if is_instance_valid(_sway): _sway.kill()
	_sway = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for angle: float in [-0.10, 0.07, -0.035, 0.0]: _sway.tween_property(self, "plant_angle", angle, 0.13)

func source(index: int) -> Rect2:
	var r: Array = manifest.frames[index]
	var ratio := texture.get_size() / Vector2(float(manifest.size[0]), float(manifest.size[1]))
	return Rect2(Vector2(float(r[0]), float(r[1])) * ratio, Vector2(float(r[2]), float(r[3])) * ratio)

func sprite(index: int, bottom: Vector2, width: float, tint := Color.WHITE) -> void:
	var src := source(index)
	var size_value := Vector2(width, width * src.size.y / src.size.x)
	draw_texture_rect_region(texture, Rect2(bottom - Vector2(width * 0.5, size_value.y), size_value), src, tint)

func _draw() -> void:
	if texture == null: return
	var home := room_id == "room_home"
	sprite(0, Vector2(440 if home else 40, 170), 78 if home else 80)
	if home:
		sprite(1, Vector2(16, 170), 24)
		draw_set_transform(Vector2(300, 170), plant_angle)
		sprite(1, Vector2.ZERO, 34)
		draw_set_transform(Vector2.ZERO)
	else:
		for spot: Vector2 in [Vector2(163, 170), Vector2(295, 170)]: sprite(1, spot, 33)
	if highlighted:
		var center := Vector2(440 if home else 40, 167)
		draw_arc(center, 12, PI, TAU, 12, Color("e5c77c"), 1.5, true)
